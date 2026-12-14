BEGIN;

SET LOCAL statement_timeout='60s';
SET LOCAL lock_timeout='5s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 32 THEN
        RAISE EXCEPTION 'Expected 32 registered migrations';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name='032-phase-04-selling-mutation-access.sql'
          AND upper(checksum_sha256)=
              'D276EC703B936F9DE7C0490B790152F8662C89996B5D76B4C08FAC2689F50DA8'
    ) THEN
        RAISE EXCEPTION 'Migration baseline mismatch';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('finance','analytics','reporting')
    ) THEN
        RAISE EXCEPTION 'Phase 5 schema already exists';
    END IF;
END
$guard$;

SET LOCAL ROLE prime_press_owner;

CREATE SCHEMA finance AUTHORIZATION prime_press_owner;
CREATE SCHEMA analytics AUTHORIZATION prime_press_owner;
CREATE SCHEMA reporting AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA finance, analytics, reporting FROM PUBLIC;

CREATE TABLE finance.accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    parent_id UUID,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(160) NOT NULL,
    account_type VARCHAR(20) NOT NULL CHECK (
        account_type IN (
            'ASSET','LIABILITY','EQUITY','REVENUE','EXPENSE'
        )
    ),
    normal_side VARCHAR(6) NOT NULL CHECK (
        normal_side IN ('DEBIT','CREDIT')
    ),
    is_postable BOOLEAN NOT NULL DEFAULT true,
    status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,code),
    FOREIGN KEY(company_id,parent_id)
        REFERENCES finance.accounts(company_id,id),
    CHECK(parent_id IS DISTINCT FROM id)
);

CREATE TABLE finance.fiscal_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    name VARCHAR(80) NOT NULL,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'OPEN'
        CHECK(status IN ('OPEN','CLOSED')),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,name),
    CHECK(ends_on >= starts_on)
);

CREATE TABLE finance.financial_periods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    fiscal_year_id UUID NOT NULL,
    name VARCHAR(80) NOT NULL,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'OPEN'
        CHECK(status IN ('OPEN','CLOSED')),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,fiscal_year_id,name),
    FOREIGN KEY(company_id,fiscal_year_id)
        REFERENCES finance.fiscal_years(company_id,id),
    CHECK(ends_on >= starts_on)
);

CREATE TABLE finance.journal_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    period_id UUID NOT NULL,
    journal_number VARCHAR(80) NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    description VARCHAR(500) NOT NULL,
    source_type VARCHAR(60) NOT NULL,
    source_id UUID NOT NULL,
    source_event VARCHAR(60) NOT NULL,
    reversal_of UUID,
    approval_request_id UUID,
    created_by UUID NOT NULL,
    posted_by UUID,
    status VARCHAR(12) NOT NULL DEFAULT 'DRAFT'
        CHECK(status IN ('DRAFT','POSTED')),
    posted_at TIMESTAMPTZ,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,journal_number),
    UNIQUE(company_id,source_type,source_id,source_event),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,period_id)
        REFERENCES finance.financial_periods(company_id,id),
    FOREIGN KEY(company_id,branch_id,reversal_of)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    FOREIGN KEY(company_id,created_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,posted_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    CHECK(reversal_of IS DISTINCT FROM id),
    CHECK(
        (status='DRAFT' AND posted_at IS NULL AND posted_by IS NULL)
        OR
        (status='POSTED' AND posted_at IS NOT NULL AND posted_by IS NOT NULL)
    )
);

CREATE UNIQUE INDEX finance_one_full_reversal
ON finance.journal_entries(company_id,reversal_of)
WHERE reversal_of IS NOT NULL;

CREATE TABLE finance.journal_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    journal_id UUID NOT NULL,
    account_id UUID NOT NULL,
    line_number INTEGER NOT NULL CHECK(line_number > 0),
    debit_minor BIGINT NOT NULL DEFAULT 0 CHECK(debit_minor >= 0),
    credit_minor BIGINT NOT NULL DEFAULT 0 CHECK(credit_minor >= 0),
    description VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,journal_id,line_number),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    FOREIGN KEY(company_id,account_id)
        REFERENCES finance.accounts(company_id,id),
    CHECK(
        (debit_minor > 0 AND credit_minor = 0)
        OR
        (credit_minor > 0 AND debit_minor = 0)
    )
);

CREATE TABLE finance.posting_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    event_type VARCHAR(60) NOT NULL,
    debit_account_id UUID NOT NULL,
    credit_account_id UUID NOT NULL,
    rule_version INTEGER NOT NULL CHECK(rule_version > 0),
    is_enabled BOOLEAN NOT NULL DEFAULT false,
    effective_from TIMESTAMPTZ NOT NULL DEFAULT now(),
    effective_to TIMESTAMPTZ,
    UNIQUE(company_id,id),
    UNIQUE(company_id,event_type,rule_version),
    FOREIGN KEY(company_id,debit_account_id)
        REFERENCES finance.accounts(company_id,id),
    FOREIGN KEY(company_id,credit_account_id)
        REFERENCES finance.accounts(company_id,id),
    CHECK(debit_account_id <> credit_account_id),
    CHECK(effective_to IS NULL OR effective_to > effective_from)
);

CREATE TABLE finance.posting_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    event_key VARCHAR(160) NOT NULL,
    source_type VARCHAR(60) NOT NULL,
    source_id UUID NOT NULL,
    payload_digest BYTEA NOT NULL
        CHECK(octet_length(payload_digest)=32),
    journal_id UUID,
    status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
        CHECK(status IN ('PENDING','POSTED','REJECTED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,event_key),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    CHECK(status <> 'POSTED' OR journal_id IS NOT NULL)
);

CREATE TABLE finance.account_balances (
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    account_id UUID NOT NULL,
    period_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    debit_minor BIGINT NOT NULL DEFAULT 0 CHECK(debit_minor >= 0),
    credit_minor BIGINT NOT NULL DEFAULT 0 CHECK(credit_minor >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY(company_id,branch_id,account_id,period_id,currency_code),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,account_id)
        REFERENCES finance.accounts(company_id,id),
    FOREIGN KEY(company_id,period_id)
        REFERENCES finance.financial_periods(company_id,id)
);

CREATE TABLE finance.expense_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    account_id UUID NOT NULL,
    name VARCHAR(120) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT true,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    UNIQUE(company_id,id),
    UNIQUE(company_id,name),
    FOREIGN KEY(company_id,account_id)
        REFERENCES finance.accounts(company_id,id)
);

CREATE TABLE finance.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    category_id UUID NOT NULL,
    expense_number VARCHAR(80) NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    amount_minor BIGINT NOT NULL CHECK(amount_minor > 0),
    description VARCHAR(500) NOT NULL,
    journal_id UUID,
    approval_request_id UUID,
    created_by UUID NOT NULL,
    status VARCHAR(12) NOT NULL DEFAULT 'DRAFT'
        CHECK(status IN ('DRAFT','POSTED','CANCELLED')),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,expense_number),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,category_id)
        REFERENCES finance.expense_categories(company_id,id),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    FOREIGN KEY(company_id,created_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    CHECK(status <> 'POSTED' OR journal_id IS NOT NULL)
);

CREATE TABLE finance.receivables (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    counterparty_id UUID NOT NULL,
    source_type VARCHAR(60) NOT NULL,
    source_id UUID NOT NULL,
    journal_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    original_minor BIGINT NOT NULL CHECK(original_minor > 0),
    issued_on DATE NOT NULL,
    due_on DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,id,currency_code),
    UNIQUE(company_id,source_type,source_id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    CHECK(due_on >= issued_on)
);

CREATE TABLE finance.receivable_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    receivable_id UUID NOT NULL,
    journal_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK(amount_minor > 0),
    idempotency_key VARCHAR(160) NOT NULL,
    created_by UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,idempotency_key),
    FOREIGN KEY(company_id,branch_id,receivable_id,currency_code)
        REFERENCES finance.receivables(company_id,branch_id,id,currency_code),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    FOREIGN KEY(company_id,created_by)
        REFERENCES identity.users(company_id,id)
);

CREATE INDEX receivable_due_idx
ON finance.receivables(company_id,branch_id,due_on);

CREATE INDEX receivable_allocation_idx
ON finance.receivable_allocations(company_id,receivable_id);

CREATE TABLE finance.payables (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    counterparty_id UUID NOT NULL,
    source_type VARCHAR(60) NOT NULL,
    source_id UUID NOT NULL,
    journal_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    original_minor BIGINT NOT NULL CHECK(original_minor > 0),
    issued_on DATE NOT NULL,
    due_on DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,id,currency_code),
    UNIQUE(company_id,source_type,source_id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    CHECK(due_on >= issued_on)
);

CREATE TABLE finance.payable_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    payable_id UUID NOT NULL,
    journal_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK(amount_minor > 0),
    idempotency_key VARCHAR(160) NOT NULL,
    created_by UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,idempotency_key),
    FOREIGN KEY(company_id,branch_id,payable_id,currency_code)
        REFERENCES finance.payables(company_id,branch_id,id,currency_code),
    FOREIGN KEY(company_id,branch_id,journal_id)
        REFERENCES finance.journal_entries(company_id,branch_id,id),
    FOREIGN KEY(company_id,created_by)
        REFERENCES identity.users(company_id,id)
);

CREATE INDEX payable_due_idx
ON finance.payables(company_id,branch_id,due_on);

CREATE INDEX payable_allocation_idx
ON finance.payable_allocations(company_id,payable_id);

CREATE TABLE finance.bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    account_id UUID NOT NULL,
    name VARCHAR(120) NOT NULL,
    bank_name VARCHAR(120) NOT NULL,
    masked_reference VARCHAR(40),
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    is_active BOOLEAN NOT NULL DEFAULT true,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    UNIQUE(company_id,id),
    UNIQUE(company_id,id,currency_code),
    FOREIGN KEY(company_id,account_id)
        REFERENCES finance.accounts(company_id,id)
);

CREATE TABLE finance.bank_statement_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    bank_account_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    external_reference VARCHAR(160) NOT NULL,
    transaction_date DATE NOT NULL,
    amount_minor BIGINT NOT NULL CHECK(amount_minor <> 0),
    description VARCHAR(500),
    imported_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,bank_account_id,id),
    UNIQUE(company_id,bank_account_id,external_reference),
    FOREIGN KEY(company_id,bank_account_id,currency_code)
        REFERENCES finance.bank_accounts(company_id,id,currency_code)
);

CREATE TABLE finance.reconciliations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    bank_account_id UUID NOT NULL,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    status VARCHAR(12) NOT NULL DEFAULT 'DRAFT'
        CHECK(status IN ('DRAFT','COMPLETED')),
    created_by UUID NOT NULL,
    completed_at TIMESTAMPTZ,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,bank_account_id,id),
    FOREIGN KEY(company_id,bank_account_id)
        REFERENCES finance.bank_accounts(company_id,id),
    FOREIGN KEY(company_id,created_by)
        REFERENCES identity.users(company_id,id),
    CHECK(ends_on >= starts_on),
    CHECK(
        (status='DRAFT' AND completed_at IS NULL)
        OR
        (status='COMPLETED' AND completed_at IS NOT NULL)
    )
);

CREATE TABLE finance.reconciliation_matches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    bank_account_id UUID NOT NULL,
    reconciliation_id UUID NOT NULL,
    statement_line_id UUID NOT NULL,
    journal_line_id UUID NOT NULL,
    amount_minor BIGINT NOT NULL CHECK(amount_minor > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,statement_line_id),
    UNIQUE(company_id,journal_line_id),
    FOREIGN KEY(company_id,bank_account_id,reconciliation_id)
        REFERENCES finance.reconciliations(company_id,bank_account_id,id),
    FOREIGN KEY(company_id,bank_account_id,statement_line_id)
        REFERENCES finance.bank_statement_lines(company_id,bank_account_id,id),
    FOREIGN KEY(company_id,journal_line_id)
        REFERENCES finance.journal_lines(company_id,id)
);

CREATE TABLE finance.period_closures (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    period_id UUID NOT NULL,
    requested_by UUID NOT NULL,
    approved_by UUID NOT NULL,
    approval_request_id UUID NOT NULL,
    closed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,period_id),
    UNIQUE(company_id,approval_request_id),
    FOREIGN KEY(company_id,period_id)
        REFERENCES finance.financial_periods(company_id,id),
    FOREIGN KEY(company_id,requested_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,approved_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    CHECK(requested_by <> approved_by)
);

CREATE TABLE analytics.daily_sales_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    order_count BIGINT NOT NULL CHECK(order_count >= 0),
    gross_sales_minor BIGINT NOT NULL CHECK(gross_sales_minor >= 0),
    discount_minor BIGINT NOT NULL CHECK(discount_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK(tax_minor >= 0),
    net_sales_minor BIGINT NOT NULL,
    refund_minor BIGINT NOT NULL CHECK(refund_minor >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code),
    
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX daily_sales_metrics_date_idx
ON analytics.daily_sales_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.product_sales_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    variant_id UUID NOT NULL,
    sold_quantity NUMERIC(20,6) NOT NULL CHECK(sold_quantity >= 0),
    sales_minor BIGINT NOT NULL,
    cost_minor BIGINT CHECK(cost_minor >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,variant_id),
    FOREIGN KEY(company_id,variant_id) REFERENCES menu.item_variants(company_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX product_sales_metrics_date_idx
ON analytics.product_sales_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.payment_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    payment_method_id UUID NOT NULL,
    payment_count BIGINT NOT NULL CHECK(payment_count >= 0),
    confirmed_minor BIGINT NOT NULL CHECK(confirmed_minor >= 0),
    refund_minor BIGINT NOT NULL CHECK(refund_minor >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,payment_method_id),
    FOREIGN KEY(company_id,payment_method_id) REFERENCES payments.payment_methods(company_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX payment_metrics_date_idx
ON analytics.payment_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.inventory_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    ingredient_id UUID NOT NULL,
    received_quantity NUMERIC(20,6) NOT NULL CHECK(received_quantity >= 0),
    consumed_quantity NUMERIC(20,6) NOT NULL CHECK(consumed_quantity >= 0),
    wasted_quantity NUMERIC(20,6) NOT NULL CHECK(wasted_quantity >= 0),
    consumption_cost_minor BIGINT CHECK(consumption_cost_minor >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,ingredient_id),
    FOREIGN KEY(company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX inventory_metrics_date_idx
ON analytics.inventory_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.staff_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    user_id UUID NOT NULL,
    served_order_count BIGINT NOT NULL CHECK(served_order_count >= 0),
    worked_seconds BIGINT CHECK(worked_seconds >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,user_id),
    FOREIGN KEY(company_id,user_id) REFERENCES identity.users(company_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX staff_metrics_date_idx
ON analytics.staff_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.table_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    table_id UUID NOT NULL,
    session_count BIGINT NOT NULL CHECK(session_count >= 0),
    occupied_seconds BIGINT NOT NULL CHECK(occupied_seconds >= 0),
    guest_count BIGINT NOT NULL CHECK(guest_count >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,table_id),
    FOREIGN KEY(company_id,branch_id,table_id) REFERENCES dining.tables(company_id,branch_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX table_metrics_date_idx
ON analytics.table_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.kitchen_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    station_id UUID NOT NULL,
    completed_ticket_count BIGINT NOT NULL CHECK(completed_ticket_count >= 0),
    preparation_seconds BIGINT NOT NULL CHECK(preparation_seconds >= 0),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code,station_id),
    FOREIGN KEY(company_id,branch_id,station_id) REFERENCES kitchen.stations(company_id,branch_id,id),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX kitchen_metrics_date_idx
ON analytics.kitchen_metrics(company_id,business_date,branch_id);

CREATE TABLE analytics.customer_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    business_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    customer_count BIGINT NOT NULL CHECK(customer_count >= 0),
    returning_customer_count BIGINT NOT NULL CHECK(returning_customer_count >= 0),
    loyalty_earned BIGINT CHECK(loyalty_earned >= 0),
    loyalty_redeemed BIGINT CHECK(loyalty_redeemed >= 0),
    CHECK(returning_customer_count <= customer_count),
    source_watermark TIMESTAMPTZ NOT NULL,
    calculated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_complete BOOLEAN NOT NULL DEFAULT false,
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,business_date,currency_code),
    
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE INDEX customer_metrics_date_idx
ON analytics.customer_metrics(company_id,business_date,branch_id);

CREATE TABLE reporting.report_definitions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    code VARCHAR(80) NOT NULL,
    name VARCHAR(160) NOT NULL,
    implementation_key VARCHAR(100) NOT NULL,
    required_permission VARCHAR(100) NOT NULL,
    max_date_range_days INTEGER NOT NULL DEFAULT 366
        CHECK(max_date_range_days BETWEEN 1 AND 3660),
    is_enabled BOOLEAN NOT NULL DEFAULT false,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    UNIQUE(company_id,id),
    UNIQUE(company_id,code)
);

CREATE TABLE reporting.saved_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    report_id UUID NOT NULL,
    owner_user_id UUID NOT NULL,
    name VARCHAR(160) NOT NULL,
    filters JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK(jsonb_typeof(filters)='object'),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,owner_user_id,name),
    FOREIGN KEY(company_id,report_id)
        REFERENCES reporting.report_definitions(company_id,id),
    FOREIGN KEY(company_id,owner_user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE reporting.report_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    saved_report_id UUID NOT NULL,
    owner_user_id UUID NOT NULL,
    frequency VARCHAR(10) NOT NULL
        CHECK(frequency IN ('DAILY','WEEKLY','MONTHLY')),
    timezone VARCHAR(80) NOT NULL,
    next_run_at TIMESTAMPTZ NOT NULL,
    is_enabled BOOLEAN NOT NULL DEFAULT false,
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    UNIQUE(company_id,id),
    FOREIGN KEY(company_id,saved_report_id)
        REFERENCES reporting.saved_reports(company_id,id),
    FOREIGN KEY(company_id,owner_user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE reporting.report_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID,
    report_id UUID NOT NULL,
    requested_by UUID NOT NULL,
    filters JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK(jsonb_typeof(filters)='object'),
    idempotency_key VARCHAR(160) NOT NULL,
    status VARCHAR(12) NOT NULL DEFAULT 'QUEUED'
        CHECK(status IN ('QUEUED','RUNNING','COMPLETED','FAILED','CANCELLED')),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    started_at TIMESTAMPTZ,
    finished_at TIMESTAMPTZ,
    row_count BIGINT CHECK(row_count >= 0),
    error_code VARCHAR(80),
    UNIQUE(company_id,id),
    UNIQUE(company_id,idempotency_key),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,report_id)
        REFERENCES reporting.report_definitions(company_id,id),
    FOREIGN KEY(company_id,requested_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE reporting.report_exports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    report_run_id UUID NOT NULL,
    stored_file_id UUID NOT NULL,
    format VARCHAR(5) NOT NULL
        CHECK(format IN ('CSV','XLSX','PDF')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    UNIQUE(company_id,id),
    UNIQUE(company_id,report_run_id,format),
    FOREIGN KEY(company_id,report_run_id)
        REFERENCES reporting.report_runs(company_id,id),
    FOREIGN KEY(company_id,stored_file_id)
        REFERENCES platform.stored_files(company_id,id),
    CHECK(expires_at > created_at)
);

CREATE TABLE reporting.dashboard_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    user_id UUID NOT NULL,
    dashboard_code VARCHAR(80) NOT NULL,
    preferences JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK(jsonb_typeof(preferences)='object'),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,user_id,dashboard_code),
    FOREIGN KEY(company_id,user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE reporting.aggregation_checkpoints (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    projection_code VARCHAR(100) NOT NULL,
    source_sequence BIGINT NOT NULL DEFAULT 0
        CHECK(source_sequence >= 0),
    source_watermark TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    version BIGINT NOT NULL DEFAULT 1 CHECK(version > 0),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,projection_code),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE FUNCTION finance.reject_history_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
BEGIN
    RAISE EXCEPTION 'Financial history is immutable'
        USING ERRCODE='23514';
END
$fn$;

CREATE FUNCTION finance.protect_journal()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
DECLARE
    p finance.financial_periods%ROWTYPE;
    line_count BIGINT;
    debit_total NUMERIC;
    credit_total NUMERIC;
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Journal deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='INSERT' AND NEW.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Journal must begin as draft'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='UPDATE' THEN
        IF OLD.status='POSTED' THEN
            RAISE EXCEPTION 'Posted journal is immutable'
                USING ERRCODE='23514';
        END IF;

        IF ROW(
            NEW.id,NEW.company_id,NEW.branch_id,
            NEW.currency_code,NEW.source_type,
            NEW.source_id,NEW.source_event
        ) IS DISTINCT FROM ROW(
            OLD.id,OLD.company_id,OLD.branch_id,
            OLD.currency_code,OLD.source_type,
            OLD.source_id,OLD.source_event
        ) THEN
            RAISE EXCEPTION 'Journal identity is immutable'
                USING ERRCODE='23514';
        END IF;
    END IF;

    SELECT * INTO p
    FROM finance.financial_periods
    WHERE company_id=NEW.company_id
      AND id=NEW.period_id
    FOR UPDATE;

    IF NOT FOUND OR p.status <> 'OPEN'
       OR NEW.business_date NOT BETWEEN p.starts_on AND p.ends_on
    THEN
        RAISE EXCEPTION 'Invalid or closed financial period'
            USING ERRCODE='23514';
    END IF;

    IF NEW.status='POSTED' THEN
        SELECT count(*),sum(debit_minor),sum(credit_minor)
        INTO line_count,debit_total,credit_total
        FROM finance.journal_lines
        WHERE company_id=NEW.company_id
          AND journal_id=NEW.id;

        IF line_count < 2
           OR debit_total IS DISTINCT FROM credit_total
           OR debit_total <= 0
        THEN
            RAISE EXCEPTION 'Unbalanced journal'
                USING ERRCODE='23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM finance.journal_lines l
            JOIN finance.accounts a
              ON a.company_id=l.company_id
             AND a.id=l.account_id
            WHERE l.company_id=NEW.company_id
              AND l.journal_id=NEW.id
              AND (a.status <> 'ACTIVE' OR NOT a.is_postable)
        ) THEN
            RAISE EXCEPTION 'Invalid posting account'
                USING ERRCODE='23514';
        END IF;

        -- Fail closed until posting, approval binding,
        -- reversal and source verification are implemented.
        RAISE EXCEPTION 'Financial posting is disabled'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE FUNCTION finance.protect_journal_line()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
DECLARE
    parent_status TEXT;
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Journal line deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='UPDATE' AND ROW(
        NEW.id,NEW.company_id,NEW.branch_id,NEW.journal_id
    ) IS DISTINCT FROM ROW(
        OLD.id,OLD.company_id,OLD.branch_id,OLD.journal_id
    ) THEN
        RAISE EXCEPTION 'Journal line identity is immutable'
            USING ERRCODE='23514';
    END IF;

    SELECT status INTO parent_status
    FROM finance.journal_entries
    WHERE company_id=NEW.company_id
      AND branch_id=NEW.branch_id
      AND id=NEW.journal_id
    FOR UPDATE;

    IF parent_status IS DISTINCT FROM 'DRAFT' THEN
        RAISE EXCEPTION 'Only draft journal lines may change'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE FUNCTION finance.protect_period()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
DECLARE
    fiscal finance.fiscal_years%ROWTYPE;
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Financial period deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='UPDATE' THEN
        IF OLD.status='CLOSED' THEN
            RAISE EXCEPTION 'Closed period is immutable'
                USING ERRCODE='23514';
        END IF;

        IF ROW(
            NEW.id,NEW.company_id,NEW.fiscal_year_id,
            NEW.starts_on,NEW.ends_on
        ) IS DISTINCT FROM ROW(
            OLD.id,OLD.company_id,OLD.fiscal_year_id,
            OLD.starts_on,OLD.ends_on
        ) THEN
            RAISE EXCEPTION 'Period identity is immutable'
                USING ERRCODE='23514';
        END IF;
    END IF;

    PERFORM pg_advisory_xact_lock(
        hashtextextended(NEW.company_id::text,5)
    );

    SELECT * INTO fiscal
    FROM finance.fiscal_years
    WHERE company_id=NEW.company_id
      AND id=NEW.fiscal_year_id
    FOR UPDATE;

    IF NOT FOUND OR fiscal.status <> 'OPEN'
       OR NEW.starts_on < fiscal.starts_on
       OR NEW.ends_on > fiscal.ends_on
    THEN
        RAISE EXCEPTION 'Invalid fiscal year'
            USING ERRCODE='23514';
    END IF;

    IF EXISTS (
        SELECT 1 FROM finance.financial_periods p
        WHERE p.company_id=NEW.company_id
          AND p.id <> NEW.id
          AND daterange(p.starts_on,p.ends_on,'[]')
              && daterange(NEW.starts_on,NEW.ends_on,'[]')
    ) THEN
        RAISE EXCEPTION 'Overlapping financial periods'
            USING ERRCODE='23514';
    END IF;

    IF NEW.status='CLOSED' THEN
        RAISE EXCEPTION 'Period closing is disabled'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE FUNCTION finance.block_unverified_financial_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
BEGIN
    RAISE EXCEPTION 'Unverified financial operation is disabled'
        USING ERRCODE='23514';
END
$fn$;

CREATE TRIGGER protect_journal
BEFORE INSERT OR UPDATE OR DELETE
ON finance.journal_entries
FOR EACH ROW EXECUTE FUNCTION finance.protect_journal();

CREATE TRIGGER protect_journal_line
BEFORE INSERT OR UPDATE OR DELETE
ON finance.journal_lines
FOR EACH ROW EXECUTE FUNCTION finance.protect_journal_line();

CREATE TRIGGER protect_period
BEFORE INSERT OR UPDATE OR DELETE
ON finance.financial_periods
FOR EACH ROW EXECUTE FUNCTION finance.protect_period();

CREATE INDEX journal_period_idx
ON finance.journal_entries(company_id,period_id,status);

CREATE INDEX journal_branch_date_idx
ON finance.journal_entries(company_id,branch_id,business_date);

CREATE INDEX journal_account_idx
ON finance.journal_lines(company_id,account_id,journal_id);

CREATE INDEX bank_statement_date_idx
ON finance.bank_statement_lines(company_id,bank_account_id,transaction_date);

CREATE INDEX report_run_queue_idx
ON reporting.report_runs(status,requested_at)
WHERE status IN ('QUEUED','RUNNING');

CREATE INDEX report_schedule_due_idx
ON reporting.report_schedules(next_run_at)
WHERE is_enabled=true;

CREATE INDEX report_export_expiry_idx
ON reporting.report_exports(expires_at);

CREATE FUNCTION finance.validate_receivable_allocation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
DECLARE
    original_amount BIGINT;
    allocated_amount NUMERIC;
BEGIN
    IF current_setting('transaction_isolation') <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE='23514';
    END IF;

    SELECT original_minor INTO original_amount
    FROM finance.receivables
    WHERE company_id=NEW.company_id
      AND branch_id=NEW.branch_id
      AND id=NEW.receivable_id
      AND currency_code=NEW.currency_code
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid allocation parent'
            USING ERRCODE='23514';
    END IF;

    SELECT coalesce(sum(amount_minor),0)
    INTO allocated_amount
    FROM finance.receivable_allocations
    WHERE company_id=NEW.company_id
      AND receivable_id=NEW.receivable_id;

    IF allocated_amount + NEW.amount_minor > original_amount THEN
        RAISE EXCEPTION 'Allocation exceeds outstanding amount'
            USING ERRCODE='23514';
    END IF;

    RAISE EXCEPTION 'Financial allocations are disabled'
        USING ERRCODE='23514';
END
$fn$;

CREATE TRIGGER validate_allocation
BEFORE INSERT ON finance.receivable_allocations
FOR EACH ROW
EXECUTE FUNCTION finance.validate_receivable_allocation();

CREATE TRIGGER protect_allocation_history
BEFORE UPDATE OR DELETE ON finance.receivable_allocations
FOR EACH ROW
EXECUTE FUNCTION finance.reject_history_mutation();

CREATE FUNCTION finance.validate_payable_allocation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
DECLARE
    original_amount BIGINT;
    allocated_amount NUMERIC;
BEGIN
    IF current_setting('transaction_isolation') <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE='23514';
    END IF;

    SELECT original_minor INTO original_amount
    FROM finance.payables
    WHERE company_id=NEW.company_id
      AND branch_id=NEW.branch_id
      AND id=NEW.payable_id
      AND currency_code=NEW.currency_code
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid allocation parent'
            USING ERRCODE='23514';
    END IF;

    SELECT coalesce(sum(amount_minor),0)
    INTO allocated_amount
    FROM finance.payable_allocations
    WHERE company_id=NEW.company_id
      AND payable_id=NEW.payable_id;

    IF allocated_amount + NEW.amount_minor > original_amount THEN
        RAISE EXCEPTION 'Allocation exceeds outstanding amount'
            USING ERRCODE='23514';
    END IF;

    RAISE EXCEPTION 'Financial allocations are disabled'
        USING ERRCODE='23514';
END
$fn$;

CREATE TRIGGER validate_allocation
BEFORE INSERT ON finance.payable_allocations
FOR EACH ROW
EXECUTE FUNCTION finance.validate_payable_allocation();

CREATE TRIGGER protect_allocation_history
BEFORE UPDATE OR DELETE ON finance.payable_allocations
FOR EACH ROW
EXECUTE FUNCTION finance.reject_history_mutation();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.posting_events
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.account_balances
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.expenses
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.receivables
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.payables
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.bank_statement_lines
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.reconciliations
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.reconciliation_matches
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

CREATE TRIGGER block_unverified_write
BEFORE INSERT OR UPDATE OR DELETE
ON finance.period_closures
FOR EACH ROW
EXECUTE FUNCTION finance.block_unverified_financial_write();

REVOKE ALL ON SCHEMA finance,analytics,reporting
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA finance,analytics,reporting
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA finance,analytics,reporting
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;


CREATE FUNCTION finance.protect_account_hierarchy()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Account deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='UPDATE' AND ROW(
        NEW.id,NEW.company_id,NEW.account_type,NEW.normal_side
    ) IS DISTINCT FROM ROW(
        OLD.id,OLD.company_id,OLD.account_type,OLD.normal_side
    ) THEN
        RAISE EXCEPTION 'Account identity is immutable'
            USING ERRCODE='23514';
    END IF;

    PERFORM pg_advisory_xact_lock(
        hashtextextended(NEW.company_id::text,23)
    );

    IF NEW.parent_id IS NOT NULL THEN
        IF EXISTS (
            WITH RECURSIVE ancestors AS (
                SELECT id,parent_id
                FROM finance.accounts
                WHERE company_id=NEW.company_id
                  AND id=NEW.parent_id

                UNION

                SELECT a.id,a.parent_id
                FROM finance.accounts a
                JOIN ancestors p ON a.id=p.parent_id
                WHERE a.company_id=NEW.company_id
            )
            SELECT 1 FROM ancestors WHERE id=NEW.id
        ) THEN
            RAISE EXCEPTION 'Account hierarchy cycle'
                USING ERRCODE='23514';
        END IF;
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER protect_account_hierarchy
BEFORE INSERT OR UPDATE OR DELETE
ON finance.accounts
FOR EACH ROW
EXECUTE FUNCTION finance.protect_account_hierarchy();

CREATE FUNCTION finance.protect_fiscal_year()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Fiscal year deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF TG_OP='UPDATE' AND ROW(
        NEW.id,NEW.company_id,NEW.starts_on,NEW.ends_on
    ) IS DISTINCT FROM ROW(
        OLD.id,OLD.company_id,OLD.starts_on,OLD.ends_on
    ) THEN
        RAISE EXCEPTION 'Fiscal year identity is immutable'
            USING ERRCODE='23514';
    END IF;

    PERFORM pg_advisory_xact_lock(
        hashtextextended(NEW.company_id::text,5)
    );

    IF EXISTS (
        SELECT 1
        FROM finance.fiscal_years y
        WHERE y.company_id=NEW.company_id
          AND y.id <> NEW.id
          AND daterange(y.starts_on,y.ends_on,'[]')
              && daterange(NEW.starts_on,NEW.ends_on,'[]')
    ) THEN
        RAISE EXCEPTION 'Overlapping fiscal years'
            USING ERRCODE='23514';
    END IF;

    IF NEW.status <> 'OPEN' THEN
        RAISE EXCEPTION 'Fiscal year closing is disabled'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER protect_fiscal_year
BEFORE INSERT OR UPDATE OR DELETE
ON finance.fiscal_years
FOR EACH ROW
EXECUTE FUNCTION finance.protect_fiscal_year();

CREATE FUNCTION finance.protect_posting_rule()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $fn$
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION 'Posting rule deletion prohibited'
            USING ERRCODE='23514';
    END IF;

    IF NEW.is_enabled THEN
        RAISE EXCEPTION 'Posting rule activation is disabled'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER protect_posting_rule
BEFORE INSERT OR UPDATE OR DELETE
ON finance.posting_rules
FOR EACH ROW
EXECUTE FUNCTION finance.protect_posting_rule();

CREATE INDEX finance_account_parent_idx
ON finance.accounts(company_id,parent_id);

CREATE INDEX finance_period_dates_idx
ON finance.financial_periods(company_id,starts_on,ends_on);

CREATE INDEX finance_fiscal_dates_idx
ON finance.fiscal_years(company_id,starts_on,ends_on);

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA finance
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('finance.accounts.read',23,'Read chart of accounts','STAFF',TRUE,FALSE),
    ('finance.journals.read',23,'Read financial journals','STAFF',TRUE,FALSE),
    ('finance.periods.read',23,'Read accounting periods','STAFF',TRUE,FALSE),
    ('analytics.metrics.read',25,'Read analytics metrics','STAFF',TRUE,FALSE),
    ('reporting.definitions.read',25,'Read report definitions','STAFF',TRUE,FALSE);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code='SUPER_ADMIN'
  AND r.identity_domain='STAFF'
  AND r.status='ACTIVE'
  AND p.code IN (
      'finance.accounts.read',
      'finance.journals.read',
      'finance.periods.read',
      'analytics.metrics.read',
      'reporting.definitions.read'
  );

GRANT USAGE ON SCHEMA finance,analytics,reporting
TO prime_press_runtime;

GRANT SELECT (
    id,company_id,parent_id,code,name,
    account_type,normal_side,is_postable,status,version
)
ON finance.accounts TO prime_press_runtime;

GRANT SELECT (
    id,company_id,name,starts_on,ends_on,status,version
)
ON finance.fiscal_years TO prime_press_runtime;

GRANT SELECT (
    id,company_id,fiscal_year_id,name,
    starts_on,ends_on,status,version
)
ON finance.financial_periods TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,period_id,journal_number,
    business_date,currency_code,description,
    status,posted_at,version
)
ON finance.journal_entries TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,journal_id,account_id,
    line_number,debit_minor,credit_minor
)
ON finance.journal_lines TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    order_count,gross_sales_minor,discount_minor,
    tax_minor,net_sales_minor,refund_minor,
    source_watermark,calculated_at,is_complete
)
ON analytics.daily_sales_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    variant_id,sold_quantity,sales_minor,cost_minor,
    source_watermark,calculated_at,is_complete
)
ON analytics.product_sales_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    payment_method_id,payment_count,confirmed_minor,refund_minor,
    source_watermark,calculated_at,is_complete
)
ON analytics.payment_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    ingredient_id,received_quantity,consumed_quantity,
    wasted_quantity,consumption_cost_minor,
    source_watermark,calculated_at,is_complete
)
ON analytics.inventory_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    user_id,served_order_count,worked_seconds,
    source_watermark,calculated_at,is_complete
)
ON analytics.staff_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    table_id,session_count,occupied_seconds,guest_count,
    source_watermark,calculated_at,is_complete
)
ON analytics.table_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    station_id,completed_ticket_count,preparation_seconds,
    source_watermark,calculated_at,is_complete
)
ON analytics.kitchen_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,business_date,currency_code,
    customer_count,returning_customer_count,
    loyalty_earned,loyalty_redeemed,
    source_watermark,calculated_at,is_complete
)
ON analytics.customer_metrics TO prime_press_runtime;

GRANT SELECT (
    id,company_id,code,name,max_date_range_days,
    is_enabled,version
)
ON reporting.report_definitions TO prime_press_runtime;

RESET ROLE;

DO $verify$
DECLARE
    r RECORD;
    role_name TEXT;
BEGIN
    IF (
        SELECT count(*)
        FROM information_schema.tables
        WHERE table_schema IN ('finance','analytics','reporting')
          AND table_type='BASE TABLE'
    ) <> 34 THEN
        RAISE EXCEPTION 'Expected 34 Phase 5 tables';
    END IF;

    FOREACH role_name IN ARRAY ARRAY[
        'prime_press_runtime',
        'prime_press_auth',
        'prime_press_worker'
    ]
    LOOP
        FOR r IN
            SELECT c.oid,n.nspname,c.relname
            FROM pg_class c
            JOIN pg_namespace n ON n.oid=c.relnamespace
            WHERE n.nspname IN ('finance','analytics','reporting')
              AND c.relkind='r'
        LOOP
            IF has_any_column_privilege(role_name,r.oid,'INSERT')
               OR has_any_column_privilege(role_name,r.oid,'UPDATE')
               OR has_table_privilege(role_name,r.oid,'DELETE')
               OR has_table_privilege(role_name,r.oid,'TRUNCATE')
            THEN
                RAISE EXCEPTION 'Unexpected write privilege: %.%',
                    r.nspname,r.relname;
            END IF;

            IF role_name <> 'prime_press_runtime'
               AND has_any_column_privilege(role_name,r.oid,'SELECT')
            THEN
                RAISE EXCEPTION 'Unexpected read privilege';
            END IF;
        END LOOP;

        FOR r IN
            SELECT p.oid
            FROM pg_proc p
            JOIN pg_namespace n ON n.oid=p.pronamespace
            WHERE n.nspname='finance'
        LOOP
            IF has_function_privilege(role_name,r.oid,'EXECUTE') THEN
                RAISE EXCEPTION 'Unexpected function execution privilege';
            END IF;
        END LOOP;
    END LOOP;

    RAISE NOTICE 'PHASE 5 TABLES AND WRITE RESTRICTIONS: PASS';
END
$verify$;

SET LOCAL ROLE prime_press_runtime;

EXPLAIN (COSTS OFF)
SELECT id,code,name,account_type
FROM finance.accounts
WHERE company_id='00000000-0000-0000-0000-000000000001'
ORDER BY code LIMIT 25;

EXPLAIN (COSTS OFF)
SELECT id,journal_number,business_date,status
FROM finance.journal_entries
WHERE company_id='00000000-0000-0000-0000-000000000001'
AND branch_id='00000000-0000-0000-0000-000000000002'
ORDER BY business_date DESC LIMIT 25;

EXPLAIN (COSTS OFF)
SELECT id,business_date,net_sales_minor,is_complete
FROM analytics.daily_sales_metrics
WHERE company_id='00000000-0000-0000-0000-000000000001'
AND branch_id='00000000-0000-0000-0000-000000000002'
AND business_date BETWEEN DATE '2026-12-01' AND DATE '2026-12-31'
ORDER BY business_date DESC LIMIT 25;

RESET ROLE;

INSERT INTO migration_control.applied_migrations (
    migration_name,checksum_sha256,applied_at,applied_by
)
VALUES (
    '033-phase-05-finance-analytics-reporting.sql',
    '22FB56EE7798FDDE507AB76E3B652999EE222220A94E54B32911B82420866057',
    now(),
    current_user
);

COMMIT;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT table_schema,count(*) AS tables
FROM information_schema.tables
WHERE table_schema IN ('finance','analytics','reporting')
  AND table_type='BASE TABLE'
GROUP BY table_schema
ORDER BY table_schema;
