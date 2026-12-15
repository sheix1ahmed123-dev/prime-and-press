BEGIN;

SET LOCAL statement_timeout='120s';
SET LOCAL lock_timeout='5s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $guard$
BEGIN
    IF current_database()<>'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    )<>33 THEN
        RAISE EXCEPTION 'Expected migration baseline 33';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name='033-phase-05-finance-analytics-reporting.sql'
          AND upper(checksum_sha256)=
              '22FB56EE7798FDDE507AB76E3B652999EE222220A94E54B32911B82420866057'
    ) THEN
        RAISE EXCEPTION 'Migration checksum mismatch';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('procurement','warehouse')
    ) THEN
        RAISE EXCEPTION 'Phase 6 schemas already exist';
    END IF;
END
$guard$;

SET LOCAL ROLE prime_press_owner;

ALTER TABLE inventory.stock_movements
ADD CONSTRAINT stock_movements_company_branch_id_unique
UNIQUE (company_id,branch_id,id);

CREATE SCHEMA procurement AUTHORIZATION prime_press_owner;

CREATE SCHEMA warehouse AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA procurement,warehouse FROM PUBLIC;

CREATE TABLE procurement.purchase_requisitions (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    requisition_number VARCHAR(255) NOT NULL CHECK (length(trim(requisition_number)) > 0),
    requested_by UUID NOT NULL,
    required_on DATE NOT NULL,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    reason VARCHAR(2000) NOT NULL,
    approval_request_id UUID,
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.purchase_requisition_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    requisition_id UUID,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    requested_quantity NUMERIC(20,6) NOT NULL CHECK (requested_quantity > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    notes VARCHAR(2000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.rfqs (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    rfq_number VARCHAR(255) NOT NULL CHECK (length(trim(rfq_number)) > 0),
    requisition_id UUID,
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    submission_deadline TIMESTAMPTZ NOT NULL,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    created_by UUID NOT NULL,
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.rfq_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    rfq_id UUID NOT NULL,
    requisition_line_id UUID,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    requested_quantity NUMERIC(20,6) NOT NULL CHECK (requested_quantity > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.rfq_suppliers (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    rfq_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    invited_at TIMESTAMPTZ NOT NULL,
    response_status VARCHAR(32) NOT NULL CHECK (response_status ~ '^[A-Z][A-Z0-9_]*$'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.supplier_quotations (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    rfq_supplier_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    quotation_number VARCHAR(255) NOT NULL CHECK (length(trim(quotation_number)) > 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    valid_until DATE NOT NULL,
    delivery_days INTEGER NOT NULL CHECK (delivery_days >= 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.supplier_quotation_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    quotation_id UUID,
    rfq_line_id UUID NOT NULL,
    offered_quantity NUMERIC(20,6) NOT NULL CHECK (offered_quantity > 0),
    unit_price NUMERIC(20,6) NOT NULL CHECK (unit_price >= 0),
    discount_minor BIGINT NOT NULL CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.purchase_orders (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    quotation_id UUID,
    order_number VARCHAR(255) NOT NULL CHECK (length(trim(order_number)) > 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    ordered_on DATE NOT NULL,
    expected_on DATE NOT NULL,
    subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
    discount_minor BIGINT NOT NULL CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    created_by UUID NOT NULL,
    approval_request_id UUID,
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE procurement.purchase_order_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    purchase_order_id UUID NOT NULL,
    quotation_line_id UUID,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    ordered_quantity NUMERIC(20,6) NOT NULL CHECK (ordered_quantity > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    unit_price NUMERIC(20,6) NOT NULL CHECK (unit_price >= 0),
    discount_minor BIGINT NOT NULL CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.goods_receipts (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    purchase_order_id UUID NOT NULL,
    warehouse_id UUID NOT NULL,
    receipt_number VARCHAR(255) NOT NULL CHECK (length(trim(receipt_number)) > 0),
    delivery_reference VARCHAR(255) CHECK (length(trim(delivery_reference)) > 0),
    received_by UUID NOT NULL,
    received_at TIMESTAMPTZ NOT NULL,
    business_date DATE NOT NULL,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE procurement.goods_receipt_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    receipt_id UUID,
    purchase_order_line_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    received_quantity NUMERIC(20,6) NOT NULL CHECK (received_quantity >= 0),
    accepted_quantity NUMERIC(20,6) NOT NULL CHECK (accepted_quantity >= 0),
    rejected_quantity NUMERIC(20,6) NOT NULL CHECK (rejected_quantity >= 0),
    base_accepted_quantity NUMERIC(20,6) NOT NULL CHECK (base_accepted_quantity >= 0),
    batch_id UUID,
    stock_movement_id UUID,
    quality_notes VARCHAR(2000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.purchase_returns (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    goods_receipt_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    return_number VARCHAR(255) NOT NULL CHECK (length(trim(return_number)) > 0),
    reason VARCHAR(2000) NOT NULL,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    requested_by UUID NOT NULL,
    approval_request_id UUID,
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE procurement.purchase_return_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    purchase_return_id UUID NOT NULL,
    goods_receipt_line_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    batch_id UUID,
    returned_quantity NUMERIC(20,6) NOT NULL CHECK (returned_quantity > 0),
    base_returned_quantity NUMERIC(20,6) NOT NULL CHECK (base_returned_quantity > 0),
    stock_movement_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.invoice_matches (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    purchase_order_id UUID NOT NULL,
    supplier_invoice_number VARCHAR(255) NOT NULL CHECK (length(trim(supplier_invoice_number)) > 0),
    supplier_invoice_normalized VARCHAR(255) NOT NULL CHECK (length(trim(supplier_invoice_normalized)) > 0),
    invoice_date DATE NOT NULL,
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    invoice_total_minor BIGINT NOT NULL CHECK (invoice_total_minor >= 0),
    matched_total_minor BIGINT NOT NULL CHECK (matched_total_minor >= 0),
    difference_minor BIGINT NOT NULL,
    match_details JSONB NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(match_details)='object'),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    payable_id UUID,
    approval_request_id UUID,
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE procurement.supplier_invoice_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    invoice_match_id UUID NOT NULL,
    purchase_order_line_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    line_number INTEGER NOT NULL CHECK (line_number BETWEEN 1 AND 100),
    invoiced_quantity NUMERIC(20,6) NOT NULL CHECK (invoiced_quantity > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    unit_price NUMERIC(20,6) NOT NULL CHECK (unit_price >= 0),
    discount_minor BIGINT NOT NULL CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE procurement.invoice_receipt_allocations (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    supplier_invoice_line_id UUID NOT NULL,
    goods_receipt_line_id UUID NOT NULL,
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    allocated_minor BIGINT NOT NULL CHECK (allocated_minor >= 0),
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE suppliers.supplier_categories (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    code VARCHAR(255) NOT NULL CHECK (length(trim(code)) > 0),
    name VARCHAR(255) NOT NULL CHECK (length(trim(name)) > 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_category_assignments (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    category_id UUID NOT NULL,
    assigned_by UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_contracts (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    contract_number VARCHAR(255) NOT NULL CHECK (length(trim(contract_number)) > 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    stored_file_id UUID,
    approval_request_id UUID,
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_contract_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    contract_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    unit_price NUMERIC(20,6) NOT NULL CHECK (unit_price >= 0),
    minimum_quantity NUMERIC(20,6) NOT NULL CHECK (minimum_quantity >= 0),
    maximum_quantity NUMERIC(20,6) CHECK (maximum_quantity >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_payment_terms (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    effective_from DATE NOT NULL,
    effective_until DATE,
    credit_days INTEGER NOT NULL CHECK (credit_days >= 0),
    credit_limit_minor BIGINT NOT NULL CHECK (credit_limit_minor >= 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_evaluations (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    evaluated_by UUID NOT NULL,
    score NUMERIC(7,4) CHECK (score BETWEEN 0 AND 100),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    notes VARCHAR(2000),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_evaluation_metrics (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    evaluation_id UUID NOT NULL,
    metric_code VARCHAR(255) NOT NULL CHECK (length(trim(metric_code)) > 0),
    numerator NUMERIC(20,6) NOT NULL CHECK (numerator >= 0),
    denominator NUMERIC(20,6) NOT NULL CHECK (denominator >= 0),
    weight NUMERIC(9,6) NOT NULL CHECK (weight BETWEEN 0 AND 1),
    metric_score NUMERIC(7,4) CHECK (metric_score BETWEEN 0 AND 100),
    source_watermark BIGINT CHECK (source_watermark >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE suppliers.supplier_status_history (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    previous_status VARCHAR(255) NOT NULL CHECK (length(trim(previous_status)) > 0),
    new_status VARCHAR(255) NOT NULL CHECK (length(trim(new_status)) > 0),
    changed_by UUID NOT NULL,
    reason VARCHAR(2000) NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL,
    approval_request_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE warehouse.warehouses (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    stock_location_id UUID NOT NULL,
    code VARCHAR(255) NOT NULL CHECK (length(trim(code)) > 0),
    name VARCHAR(255) NOT NULL CHECK (length(trim(name)) > 0),
    warehouse_type VARCHAR(255) NOT NULL CHECK (length(trim(warehouse_type)) > 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE warehouse.warehouse_zones (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    warehouse_id UUID NOT NULL,
    code VARCHAR(255) NOT NULL CHECK (length(trim(code)) > 0),
    name VARCHAR(255) NOT NULL CHECK (length(trim(name)) > 0),
    storage_type VARCHAR(255) NOT NULL CHECK (length(trim(storage_type)) > 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE warehouse.warehouse_bins (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    zone_id UUID NOT NULL,
    code VARCHAR(255) NOT NULL CHECK (length(trim(code)) > 0),
    name VARCHAR(255) NOT NULL CHECK (length(trim(name)) > 0),
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE warehouse.stock_batches (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    batch_number VARCHAR(255) NOT NULL CHECK (length(trim(batch_number)) > 0),
    manufactured_on DATE,
    expires_on DATE,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE warehouse.stock_batch_movements (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    batch_id UUID,
    stock_movement_id UUID,
    warehouse_bin_id UUID,
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

CREATE TABLE warehouse.stock_transfers (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    source_branch_id UUID NOT NULL,
    destination_branch_id UUID NOT NULL,
    source_warehouse_id UUID NOT NULL,
    destination_warehouse_id UUID NOT NULL,
    transfer_number VARCHAR(255) NOT NULL CHECK (length(trim(transfer_number)) > 0),
    requested_by UUID NOT NULL,
    approval_request_id UUID,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE warehouse.stock_transfer_lines (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    batch_id UUID,
    requested_quantity NUMERIC(20,6) NOT NULL CHECK (requested_quantity > 0),
    base_requested_quantity NUMERIC(20,6) NOT NULL CHECK (base_requested_quantity > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE warehouse.transfer_dispatches (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    transfer_line_id UUID NOT NULL,
    source_branch_id UUID NOT NULL,
    dispatch_reference VARCHAR(255) NOT NULL CHECK (length(trim(dispatch_reference)) > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    dispatched_by UUID NOT NULL,
    dispatched_at TIMESTAMPTZ NOT NULL,
    stock_movement_id UUID,
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE warehouse.transfer_receipts (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    dispatch_id UUID NOT NULL,
    destination_branch_id UUID NOT NULL,
    receipt_reference VARCHAR(255) NOT NULL CHECK (length(trim(receipt_reference)) > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    received_by UUID NOT NULL,
    received_at TIMESTAMPTZ NOT NULL,
    stock_movement_id UUID,
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE warehouse.transfer_discrepancies (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    dispatch_id UUID NOT NULL,
    receipt_id UUID,
    discrepancy_type VARCHAR(255) NOT NULL CHECK (length(trim(discrepancy_type)) > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    reason VARCHAR(2000) NOT NULL,
    reported_by UUID NOT NULL,
    approval_request_id UUID,
    status VARCHAR(32) NOT NULL CHECK (status ~ '^[A-Z][A-Z0-9_]*$'),
    resolution_reference VARCHAR(255) CHECK (length(trim(resolution_reference)) > 0),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

CREATE TABLE warehouse.in_transit_movements (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    transfer_line_id UUID NOT NULL,
    dispatch_id UUID NOT NULL,
    receipt_id UUID,
    ingredient_id UUID NOT NULL,
    batch_id UUID,
    movement_type VARCHAR(255) NOT NULL CHECK (length(trim(movement_type)) > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    unit_cost NUMERIC(20,6) NOT NULL CHECK (unit_cost >= 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    idempotency_key VARCHAR(128) NOT NULL CHECK (length(trim(idempotency_key)) >= 16),
    occurred_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    payload_digest BYTEA NOT NULL CHECK (octet_length(payload_digest)=32),
    PRIMARY KEY (id),
    UNIQUE (company_id,id),
    UNIQUE (company_id,idempotency_key)
);

CREATE TABLE warehouse.in_transit_balances (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    transfer_id UUID NOT NULL,
    dispatch_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    batch_id UUID,
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity >= 0),
    unit_cost NUMERIC(20,6) NOT NULL CHECK (unit_cost >= 0),
    currency_code VARCHAR(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (id),
    UNIQUE (company_id,id)
);

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,branch_id,stock_movement_id) REFERENCES inventory.stock_movements(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipt_lines(company_id,stock_movement_id);

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipt_lines(company_id,ingredient_id);

CREATE INDEX ON procurement.goods_receipt_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_payment_terms ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_payment_terms ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_payment_terms(company_id,supplier_id);

ALTER TABLE suppliers.supplier_payment_terms ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_payment_terms(company_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_category_assignments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_category_assignments ADD FOREIGN KEY (company_id,assigned_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_category_assignments(company_id,assigned_by);

ALTER TABLE suppliers.supplier_category_assignments ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_category_assignments(company_id,supplier_id);

CREATE INDEX ON suppliers.supplier_category_assignments(company_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_status_history ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_status_history ADD FOREIGN KEY (company_id,changed_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_status_history(company_id,changed_by);

ALTER TABLE suppliers.supplier_status_history ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_status_history(company_id,supplier_id);

ALTER TABLE suppliers.supplier_status_history ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_status_history(company_id,approval_request_id);

CREATE INDEX ON suppliers.supplier_status_history(company_id,created_at DESC,id);

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id,destination_branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id,received_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_receipts(company_id,received_by);

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id,destination_branch_id,stock_movement_id) REFERENCES inventory.stock_movements(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_receipts(company_id,stock_movement_id);

CREATE INDEX ON warehouse.transfer_receipts(company_id,created_at DESC,id);

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_matches(company_id,supplier_id);

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_matches(company_id,approval_request_id);

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id,branch_id,payable_id,currency_code) REFERENCES finance.payables(company_id,branch_id,id,currency_code) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_matches(company_id,payable_id);

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_matches(company_id,branch_id,created_at DESC,id);

ALTER TABLE warehouse.stock_transfer_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_transfer_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfer_lines(company_id,ingredient_id);

ALTER TABLE warehouse.stock_transfer_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfer_lines(company_id,unit_id);

CREATE INDEX ON warehouse.stock_transfer_lines(company_id,created_at DESC,id);

ALTER TABLE procurement.rfqs ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfqs ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfqs ADD FOREIGN KEY (company_id,created_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfqs(company_id,created_by);

ALTER TABLE procurement.rfqs ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfqs(company_id,branch_id,created_at DESC,id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,ingredient_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,created_at DESC,id);

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_order_lines(company_id,ingredient_id);

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_order_lines(company_id,unit_id);

CREATE INDEX ON procurement.purchase_order_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_invoice_lines(company_id,ingredient_id);

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_invoice_lines(company_id,unit_id);

CREATE INDEX ON procurement.supplier_invoice_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id,created_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_orders(company_id,created_by);

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_orders(company_id,supplier_id);

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_orders(company_id,approval_request_id);

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_orders(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.invoice_receipt_allocations ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.invoice_receipt_allocations ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_receipt_allocations(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,branch_id,stock_movement_id) REFERENCES inventory.stock_movements(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_return_lines(company_id,stock_movement_id);

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_return_lines(company_id,ingredient_id);

CREATE INDEX ON procurement.purchase_return_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.supplier_quotations ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.supplier_quotations ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.supplier_quotations ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotations(company_id,supplier_id);

ALTER TABLE procurement.supplier_quotations ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotations(company_id,branch_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_contract_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_contract_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contract_lines(company_id,ingredient_id);

ALTER TABLE suppliers.supplier_contract_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contract_lines(company_id,unit_id);

CREATE INDEX ON suppliers.supplier_contract_lines(company_id,created_at DESC,id);

ALTER TABLE warehouse.warehouse_zones ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.warehouse_zones ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.warehouse_zones(company_id,branch_id,created_at DESC,id);

ALTER TABLE warehouse.warehouse_bins ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.warehouse_bins ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.warehouse_bins(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_requisitions ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_requisitions ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_requisitions ADD FOREIGN KEY (company_id,requested_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_requisitions(company_id,requested_by);

ALTER TABLE procurement.purchase_requisitions ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_requisitions(company_id,approval_request_id);

CREATE INDEX ON procurement.purchase_requisitions(company_id,branch_id,created_at DESC,id);

ALTER TABLE warehouse.warehouses ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.warehouses ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.warehouses ADD FOREIGN KEY (company_id,branch_id,stock_location_id) REFERENCES inventory.stock_locations(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.warehouses(company_id,stock_location_id);

CREATE INDEX ON warehouse.warehouses(company_id,branch_id,created_at DESC,id);

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,source_branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,destination_branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,requested_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfers(company_id,requested_by);

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfers(company_id,approval_request_id);

CREATE INDEX ON warehouse.stock_transfers(company_id,created_at DESC,id);

ALTER TABLE procurement.rfq_suppliers ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfq_suppliers ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfq_suppliers ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_suppliers(company_id,supplier_id);

CREATE INDEX ON procurement.rfq_suppliers(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id,requested_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_returns(company_id,requested_by);

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_returns(company_id,supplier_id);

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_returns(company_id,approval_request_id);

CREATE INDEX ON procurement.purchase_returns(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_lines(company_id,ingredient_id);

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_lines(company_id,unit_id);

CREATE INDEX ON procurement.rfq_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_requisition_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_requisition_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.purchase_requisition_lines ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_requisition_lines(company_id,ingredient_id);

ALTER TABLE procurement.purchase_requisition_lines ADD FOREIGN KEY (company_id,unit_id) REFERENCES inventory.units(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_requisition_lines(company_id,unit_id);

CREATE INDEX ON procurement.purchase_requisition_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.supplier_quotation_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.supplier_quotation_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotation_lines(company_id,branch_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_evaluations ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_evaluations ADD FOREIGN KEY (company_id,evaluated_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_evaluations(company_id,evaluated_by);

ALTER TABLE suppliers.supplier_evaluations ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_evaluations(company_id,supplier_id);

CREATE INDEX ON suppliers.supplier_evaluations(company_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_contracts ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE suppliers.supplier_contracts ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contracts(company_id,stored_file_id);

ALTER TABLE suppliers.supplier_contracts ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contracts(company_id,supplier_id);

ALTER TABLE suppliers.supplier_contracts ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contracts(company_id,approval_request_id);

ALTER TABLE suppliers.supplier_contracts ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contracts(company_id,created_at DESC,id);

ALTER TABLE warehouse.stock_batch_movements ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_batch_movements ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_batch_movements ADD FOREIGN KEY (company_id,branch_id,stock_movement_id) REFERENCES inventory.stock_movements(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_batch_movements(company_id,stock_movement_id);

CREATE INDEX ON warehouse.stock_batch_movements(company_id,branch_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_evaluation_metrics ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_evaluation_metrics(company_id,created_at DESC,id);

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_balances(company_id,ingredient_id);

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (currency_code) REFERENCES configuration.currencies(code) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_balances(company_id,created_at DESC,id);

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id,reported_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,reported_by);

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,approval_request_id);

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,created_at DESC,id);

ALTER TABLE suppliers.supplier_categories ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_categories(company_id,created_at DESC,id);

ALTER TABLE warehouse.stock_batches ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.stock_batches ADD FOREIGN KEY (company_id,supplier_id) REFERENCES suppliers.suppliers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_batches(company_id,supplier_id);

ALTER TABLE warehouse.stock_batches ADD FOREIGN KEY (company_id,ingredient_id) REFERENCES inventory.ingredients(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_batches(company_id,ingredient_id);

CREATE INDEX ON warehouse.stock_batches(company_id,created_at DESC,id);

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id,source_branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id,dispatched_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_dispatches(company_id,dispatched_by);

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id,source_branch_id,stock_movement_id) REFERENCES inventory.stock_movements(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_dispatches(company_id,stock_movement_id);

CREATE INDEX ON warehouse.transfer_dispatches(company_id,created_at DESC,id);

ALTER TABLE procurement.goods_receipts ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id) ON DELETE RESTRICT;

ALTER TABLE procurement.goods_receipts ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id) ON DELETE RESTRICT;

ALTER TABLE procurement.goods_receipts ADD FOREIGN KEY (company_id,received_by) REFERENCES identity.users(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipts(company_id,received_by);

CREATE INDEX ON procurement.goods_receipts(company_id,branch_id,created_at DESC,id);

ALTER TABLE procurement.purchase_requisition_lines ADD FOREIGN KEY (company_id,branch_id,requisition_id) REFERENCES procurement.purchase_requisitions(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_requisition_lines(company_id,requisition_id);

ALTER TABLE procurement.rfqs ADD FOREIGN KEY (company_id,branch_id,requisition_id) REFERENCES procurement.purchase_requisitions(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfqs(company_id,requisition_id);

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id,branch_id,rfq_id) REFERENCES procurement.rfqs(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_lines(company_id,rfq_id);

ALTER TABLE procurement.rfq_lines ADD FOREIGN KEY (company_id,branch_id,requisition_line_id) REFERENCES procurement.purchase_requisition_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_lines(company_id,requisition_line_id);

ALTER TABLE procurement.rfq_suppliers ADD FOREIGN KEY (company_id,branch_id,rfq_id) REFERENCES procurement.rfqs(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.rfq_suppliers(company_id,rfq_id);

ALTER TABLE procurement.supplier_quotations ADD FOREIGN KEY (company_id,branch_id,rfq_supplier_id) REFERENCES procurement.rfq_suppliers(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotations(company_id,rfq_supplier_id);

ALTER TABLE procurement.supplier_quotation_lines ADD FOREIGN KEY (company_id,branch_id,quotation_id) REFERENCES procurement.supplier_quotations(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotation_lines(company_id,quotation_id);

ALTER TABLE procurement.supplier_quotation_lines ADD FOREIGN KEY (company_id,branch_id,rfq_line_id) REFERENCES procurement.rfq_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_quotation_lines(company_id,rfq_line_id);

ALTER TABLE procurement.purchase_orders ADD FOREIGN KEY (company_id,branch_id,quotation_id) REFERENCES procurement.supplier_quotations(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_orders(company_id,quotation_id);

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id,branch_id,purchase_order_id) REFERENCES procurement.purchase_orders(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_order_lines(company_id,purchase_order_id);

ALTER TABLE procurement.purchase_order_lines ADD FOREIGN KEY (company_id,branch_id,quotation_line_id) REFERENCES procurement.supplier_quotation_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_order_lines(company_id,quotation_line_id);

ALTER TABLE procurement.goods_receipts ADD FOREIGN KEY (company_id,branch_id,purchase_order_id) REFERENCES procurement.purchase_orders(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipts(company_id,purchase_order_id);

ALTER TABLE procurement.goods_receipts ADD FOREIGN KEY (company_id,branch_id,warehouse_id) REFERENCES warehouse.warehouses(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipts(company_id,warehouse_id);

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,branch_id,receipt_id) REFERENCES procurement.goods_receipts(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipt_lines(company_id,receipt_id);

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,branch_id,purchase_order_line_id) REFERENCES procurement.purchase_order_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipt_lines(company_id,purchase_order_line_id);

ALTER TABLE procurement.goods_receipt_lines ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.goods_receipt_lines(company_id,batch_id);

ALTER TABLE procurement.purchase_returns ADD FOREIGN KEY (company_id,branch_id,goods_receipt_id) REFERENCES procurement.goods_receipts(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_returns(company_id,goods_receipt_id);

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,branch_id,purchase_return_id) REFERENCES procurement.purchase_returns(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_return_lines(company_id,purchase_return_id);

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,branch_id,goods_receipt_line_id) REFERENCES procurement.goods_receipt_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_return_lines(company_id,goods_receipt_line_id);

ALTER TABLE procurement.purchase_return_lines ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.purchase_return_lines(company_id,batch_id);

ALTER TABLE procurement.invoice_matches ADD FOREIGN KEY (company_id,branch_id,purchase_order_id) REFERENCES procurement.purchase_orders(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_matches(company_id,purchase_order_id);

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id,branch_id,invoice_match_id) REFERENCES procurement.invoice_matches(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_invoice_lines(company_id,invoice_match_id);

ALTER TABLE procurement.supplier_invoice_lines ADD FOREIGN KEY (company_id,branch_id,purchase_order_line_id) REFERENCES procurement.purchase_order_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.supplier_invoice_lines(company_id,purchase_order_line_id);

ALTER TABLE procurement.invoice_receipt_allocations ADD FOREIGN KEY (company_id,branch_id,supplier_invoice_line_id) REFERENCES procurement.supplier_invoice_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_receipt_allocations(company_id,supplier_invoice_line_id);

ALTER TABLE procurement.invoice_receipt_allocations ADD FOREIGN KEY (company_id,branch_id,goods_receipt_line_id) REFERENCES procurement.goods_receipt_lines(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON procurement.invoice_receipt_allocations(company_id,goods_receipt_line_id);

ALTER TABLE suppliers.supplier_category_assignments ADD FOREIGN KEY (company_id,category_id) REFERENCES suppliers.supplier_categories(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_category_assignments(company_id,category_id);

ALTER TABLE suppliers.supplier_contract_lines ADD FOREIGN KEY (company_id,contract_id) REFERENCES suppliers.supplier_contracts(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_contract_lines(company_id,contract_id);

ALTER TABLE suppliers.supplier_evaluation_metrics ADD FOREIGN KEY (company_id,evaluation_id) REFERENCES suppliers.supplier_evaluations(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON suppliers.supplier_evaluation_metrics(company_id,evaluation_id);

ALTER TABLE warehouse.warehouse_zones ADD FOREIGN KEY (company_id,branch_id,warehouse_id) REFERENCES warehouse.warehouses(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.warehouse_zones(company_id,warehouse_id);

ALTER TABLE warehouse.warehouse_bins ADD FOREIGN KEY (company_id,branch_id,zone_id) REFERENCES warehouse.warehouse_zones(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.warehouse_bins(company_id,zone_id);

ALTER TABLE warehouse.stock_batch_movements ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_batch_movements(company_id,batch_id);

ALTER TABLE warehouse.stock_batch_movements ADD FOREIGN KEY (company_id,branch_id,warehouse_bin_id) REFERENCES warehouse.warehouse_bins(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_batch_movements(company_id,warehouse_bin_id);

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,source_branch_id,source_warehouse_id) REFERENCES warehouse.warehouses(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfers(company_id,source_warehouse_id);

ALTER TABLE warehouse.stock_transfers ADD FOREIGN KEY (company_id,destination_branch_id,destination_warehouse_id) REFERENCES warehouse.warehouses(company_id,branch_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfers(company_id,destination_warehouse_id);

ALTER TABLE warehouse.stock_transfer_lines ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfer_lines(company_id,transfer_id);

ALTER TABLE warehouse.stock_transfer_lines ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.stock_transfer_lines(company_id,batch_id);

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_dispatches(company_id,transfer_id);

ALTER TABLE warehouse.transfer_dispatches ADD FOREIGN KEY (company_id,transfer_line_id) REFERENCES warehouse.stock_transfer_lines(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_dispatches(company_id,transfer_line_id);

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_receipts(company_id,transfer_id);

ALTER TABLE warehouse.transfer_receipts ADD FOREIGN KEY (company_id,dispatch_id) REFERENCES warehouse.transfer_dispatches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_receipts(company_id,dispatch_id);

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,transfer_id);

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id,dispatch_id) REFERENCES warehouse.transfer_dispatches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,dispatch_id);

ALTER TABLE warehouse.transfer_discrepancies ADD FOREIGN KEY (company_id,receipt_id) REFERENCES warehouse.transfer_receipts(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.transfer_discrepancies(company_id,receipt_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,transfer_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,transfer_line_id) REFERENCES warehouse.stock_transfer_lines(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,transfer_line_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,dispatch_id) REFERENCES warehouse.transfer_dispatches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,dispatch_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,receipt_id) REFERENCES warehouse.transfer_receipts(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,receipt_id);

ALTER TABLE warehouse.in_transit_movements ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_movements(company_id,batch_id);

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (company_id,transfer_id) REFERENCES warehouse.stock_transfers(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_balances(company_id,transfer_id);

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (company_id,dispatch_id) REFERENCES warehouse.transfer_dispatches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_balances(company_id,dispatch_id);

ALTER TABLE warehouse.in_transit_balances ADD FOREIGN KEY (company_id,batch_id) REFERENCES warehouse.stock_batches(company_id,id) ON DELETE RESTRICT;

CREATE INDEX ON warehouse.in_transit_balances(company_id,batch_id);

ALTER TABLE procurement.purchase_requisitions
ADD UNIQUE(company_id,branch_id,requisition_number);

ALTER TABLE procurement.rfqs
ADD UNIQUE(company_id,branch_id,rfq_number);

ALTER TABLE procurement.rfq_suppliers
ADD UNIQUE(company_id,rfq_id,supplier_id);

ALTER TABLE procurement.supplier_quotation_lines
ADD UNIQUE(company_id,quotation_id,rfq_line_id);

ALTER TABLE procurement.purchase_orders
ADD UNIQUE(company_id,branch_id,order_number),
ADD CHECK(expected_on >= ordered_on),
ADD CHECK(discount_minor <= subtotal_minor),
ADD CHECK(total_minor::numeric =
    subtotal_minor::numeric-discount_minor+tax_minor);

ALTER TABLE procurement.goods_receipts
ADD UNIQUE(company_id,branch_id,receipt_number);

ALTER TABLE procurement.goods_receipt_lines
ADD CHECK(received_quantity > 0),
ADD CHECK(accepted_quantity+rejected_quantity=received_quantity),
ADD CHECK(
    (accepted_quantity=0 AND base_accepted_quantity=0)
    OR
    (accepted_quantity>0 AND base_accepted_quantity>0)
),
ADD UNIQUE(company_id,stock_movement_id);

ALTER TABLE procurement.purchase_returns
ADD UNIQUE(company_id,branch_id,return_number);

ALTER TABLE procurement.purchase_return_lines
ADD UNIQUE(company_id,stock_movement_id);

ALTER TABLE procurement.invoice_matches
ADD UNIQUE(company_id,supplier_id,supplier_invoice_normalized),
ADD UNIQUE(company_id,payable_id),
ADD CHECK(supplier_invoice_normalized =
    lower(btrim(supplier_invoice_number))),
ADD CHECK(difference_minor::numeric =
    invoice_total_minor::numeric-matched_total_minor);

ALTER TABLE procurement.supplier_invoice_lines
ADD UNIQUE(company_id,invoice_match_id,line_number),
ADD CHECK(base_quantity > 0);

ALTER TABLE procurement.invoice_receipt_allocations
ADD UNIQUE(company_id,supplier_invoice_line_id,goods_receipt_line_id),
ADD CHECK(base_quantity > 0);

ALTER TABLE suppliers.supplier_categories
ADD UNIQUE(company_id,code);

ALTER TABLE suppliers.supplier_category_assignments
ADD UNIQUE(company_id,supplier_id,category_id);

ALTER TABLE suppliers.supplier_contracts
ADD UNIQUE(company_id,contract_number),
ADD CHECK(ends_on >= starts_on);

ALTER TABLE suppliers.supplier_contract_lines
ADD CHECK(maximum_quantity IS NULL OR
    maximum_quantity >= minimum_quantity);

ALTER TABLE suppliers.supplier_payment_terms
ADD CHECK(effective_until IS NULL OR
    effective_until >= effective_from);

ALTER TABLE suppliers.supplier_evaluations
ADD CHECK(period_end >= period_start);

ALTER TABLE suppliers.supplier_evaluation_metrics
ADD UNIQUE(company_id,evaluation_id,metric_code),
ADD CHECK(metric_score IS NULL OR denominator > 0);

ALTER TABLE suppliers.supplier_status_history
ADD CHECK(previous_status <> new_status);

ALTER TABLE warehouse.warehouses
ADD UNIQUE(company_id,branch_id,code),
ADD UNIQUE(company_id,stock_location_id);

ALTER TABLE warehouse.warehouse_zones
ADD UNIQUE(company_id,warehouse_id,code);

ALTER TABLE warehouse.warehouse_bins
ADD UNIQUE(company_id,zone_id,code);

ALTER TABLE warehouse.stock_batches
ADD CHECK(expires_on IS NULL OR manufactured_on IS NULL
    OR expires_on >= manufactured_on);

ALTER TABLE warehouse.stock_batch_movements
ADD CHECK(base_quantity > 0);

ALTER TABLE warehouse.stock_transfers
ADD UNIQUE(company_id,transfer_number),
ADD CHECK(source_warehouse_id <> destination_warehouse_id);

ALTER TABLE warehouse.transfer_dispatches
ADD CHECK(base_quantity > 0),
ADD UNIQUE(company_id,stock_movement_id);

ALTER TABLE warehouse.transfer_receipts
ADD CHECK(base_quantity > 0),
ADD UNIQUE(company_id,stock_movement_id);

ALTER TABLE warehouse.transfer_discrepancies
ADD CHECK(base_quantity > 0),
ADD CHECK(discrepancy_type IN ('MISSING','DAMAGED','EXCESS'));

ALTER TABLE warehouse.in_transit_movements
ADD CHECK(base_quantity > 0),
ADD CHECK(movement_type IN ('DISPATCH','RECEIPT','REVERSAL')),
ADD CHECK(movement_type <> 'RECEIPT' OR receipt_id IS NOT NULL);

ALTER TABLE warehouse.in_transit_balances
ADD UNIQUE(company_id,dispatch_id);

CREATE INDEX ON warehouse.stock_batches
(company_id,ingredient_id,expires_on,status);

CREATE INDEX ON warehouse.stock_transfers
(company_id,source_branch_id,status,created_at DESC);

CREATE INDEX ON warehouse.stock_transfers
(company_id,destination_branch_id,status,created_at DESC);

CREATE INDEX ON suppliers.supplier_payment_terms
(company_id,supplier_id,currency_code,effective_from);

CREATE INDEX ON suppliers.supplier_contracts
(company_id,supplier_id,starts_on,ends_on);

CREATE INDEX ON procurement.purchase_orders
(company_id,branch_id,status,ordered_on DESC);

ALTER TABLE procurement.rfq_suppliers
ADD UNIQUE(company_id,branch_id,id,supplier_id);

ALTER TABLE procurement.supplier_quotations
ADD FOREIGN KEY(company_id,branch_id,rfq_supplier_id,supplier_id)
REFERENCES procurement.rfq_suppliers(company_id,branch_id,id,supplier_id);

ALTER TABLE procurement.purchase_orders
ADD UNIQUE(company_id,branch_id,id,supplier_id);

ALTER TABLE procurement.invoice_matches
ADD FOREIGN KEY(company_id,branch_id,purchase_order_id,supplier_id)
REFERENCES procurement.purchase_orders(company_id,branch_id,id,supplier_id);

ALTER TABLE procurement.purchase_order_lines
ADD UNIQUE(company_id,branch_id,id,ingredient_id);

ALTER TABLE procurement.goods_receipt_lines
ADD FOREIGN KEY(company_id,branch_id,purchase_order_line_id,ingredient_id)
REFERENCES procurement.purchase_order_lines(company_id,branch_id,id,ingredient_id);

ALTER TABLE procurement.supplier_invoice_lines
ADD FOREIGN KEY(company_id,branch_id,purchase_order_line_id,ingredient_id)
REFERENCES procurement.purchase_order_lines(company_id,branch_id,id,ingredient_id);

ALTER TABLE procurement.goods_receipt_lines
ADD UNIQUE(company_id,branch_id,id,ingredient_id);

ALTER TABLE procurement.purchase_return_lines
ADD FOREIGN KEY(company_id,branch_id,goods_receipt_line_id,ingredient_id)
REFERENCES procurement.goods_receipt_lines(company_id,branch_id,id,ingredient_id);

ALTER TABLE warehouse.stock_batches
ADD UNIQUE(company_id,id,ingredient_id);

ALTER TABLE procurement.goods_receipt_lines
ADD FOREIGN KEY(company_id,batch_id,ingredient_id)
REFERENCES warehouse.stock_batches(company_id,id,ingredient_id);

ALTER TABLE procurement.purchase_return_lines
ADD FOREIGN KEY(company_id,batch_id,ingredient_id)
REFERENCES warehouse.stock_batches(company_id,id,ingredient_id);

ALTER TABLE warehouse.stock_transfer_lines
ADD FOREIGN KEY(company_id,batch_id,ingredient_id)
REFERENCES warehouse.stock_batches(company_id,id,ingredient_id);

ALTER TABLE warehouse.stock_transfers
ADD UNIQUE(company_id,id,source_branch_id),
ADD UNIQUE(company_id,id,destination_branch_id);

ALTER TABLE warehouse.stock_transfer_lines
ADD UNIQUE(company_id,transfer_id,id);

ALTER TABLE warehouse.transfer_dispatches
ADD FOREIGN KEY(company_id,transfer_id,source_branch_id)
REFERENCES warehouse.stock_transfers(company_id,id,source_branch_id),
ADD FOREIGN KEY(company_id,transfer_id,transfer_line_id)
REFERENCES warehouse.stock_transfer_lines(company_id,transfer_id,id),
ADD UNIQUE(company_id,transfer_id,id),
ADD UNIQUE(company_id,transfer_id,id,transfer_line_id);

ALTER TABLE warehouse.transfer_receipts
ADD FOREIGN KEY(company_id,transfer_id,destination_branch_id)
REFERENCES warehouse.stock_transfers(company_id,id,destination_branch_id),
ADD FOREIGN KEY(company_id,transfer_id,dispatch_id)
REFERENCES warehouse.transfer_dispatches(company_id,transfer_id,id),
ADD UNIQUE(company_id,transfer_id,id,dispatch_id);

ALTER TABLE warehouse.transfer_discrepancies
ADD FOREIGN KEY(company_id,transfer_id,dispatch_id)
REFERENCES warehouse.transfer_dispatches(company_id,transfer_id,id);

ALTER TABLE warehouse.in_transit_movements
ADD FOREIGN KEY(company_id,transfer_id,dispatch_id,transfer_line_id)
REFERENCES warehouse.transfer_dispatches(company_id,transfer_id,id,transfer_line_id),
ADD FOREIGN KEY(company_id,transfer_id,receipt_id,dispatch_id)
REFERENCES warehouse.transfer_receipts(company_id,transfer_id,id,dispatch_id),
ADD FOREIGN KEY(company_id,batch_id,ingredient_id)
REFERENCES warehouse.stock_batches(company_id,id,ingredient_id);

ALTER TABLE warehouse.in_transit_balances
ADD FOREIGN KEY(company_id,transfer_id,dispatch_id)
REFERENCES warehouse.transfer_dispatches(company_id,transfer_id,id),
ADD FOREIGN KEY(company_id,batch_id,ingredient_id)
REFERENCES warehouse.stock_batches(company_id,id,ingredient_id);

CREATE FUNCTION procurement.block_unverified_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path=pg_catalog
AS $fn$
BEGIN
    RAISE EXCEPTION 'Supply chain write workflow is not enabled'
        USING ERRCODE='23514';
END
$fn$;

CREATE FUNCTION procurement.reject_history_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path=pg_catalog
AS $fn$
BEGIN
    RAISE EXCEPTION 'Historical records are immutable'
        USING ERRCODE='23514';
END
$fn$;

CREATE FUNCTION suppliers.validate_payment_term_overlap()
RETURNS trigger
LANGUAGE plpgsql
SET search_path=pg_catalog
AS $fn$
BEGIN
    PERFORM pg_advisory_xact_lock(
        hashtextextended(
            NEW.company_id::text || ':' ||
            NEW.supplier_id::text || ':' ||
            NEW.currency_code,
            1506
        )
    );

    IF EXISTS (
        SELECT 1
        FROM suppliers.supplier_payment_terms t
        WHERE t.company_id=NEW.company_id
          AND t.supplier_id=NEW.supplier_id
          AND t.currency_code=NEW.currency_code
          AND t.id<>NEW.id
          AND daterange(t.effective_from,t.effective_until,'[]')
              && daterange(NEW.effective_from,NEW.effective_until,'[]')
    ) THEN
        RAISE EXCEPTION 'Overlapping supplier payment terms'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER a_validate_payment_term_overlap
BEFORE INSERT OR UPDATE ON suppliers.supplier_payment_terms
FOR EACH ROW
EXECUTE FUNCTION suppliers.validate_payment_term_overlap();

CREATE FUNCTION warehouse.validate_dispatch_quantity()
RETURNS trigger
LANGUAGE plpgsql
SET search_path=pg_catalog
AS $fn$
DECLARE
    approved_quantity NUMERIC;
    existing_quantity NUMERIC;
BEGIN
    SELECT base_requested_quantity INTO STRICT approved_quantity
    FROM warehouse.stock_transfer_lines
    WHERE company_id=NEW.company_id
      AND transfer_id=NEW.transfer_id
      AND id=NEW.transfer_line_id
    FOR UPDATE;

    SELECT coalesce(sum(base_quantity),0) INTO existing_quantity
    FROM warehouse.transfer_dispatches
    WHERE company_id=NEW.company_id
      AND transfer_line_id=NEW.transfer_line_id;

    IF existing_quantity+NEW.base_quantity > approved_quantity THEN
        RAISE EXCEPTION 'Dispatch exceeds approved transfer quantity'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER a_validate_dispatch_quantity
BEFORE INSERT ON warehouse.transfer_dispatches
FOR EACH ROW
EXECUTE FUNCTION warehouse.validate_dispatch_quantity();

CREATE FUNCTION warehouse.validate_transfer_receipt_quantity()
RETURNS trigger
LANGUAGE plpgsql
SET search_path=pg_catalog
AS $fn$
DECLARE
    dispatched_quantity NUMERIC;
    existing_quantity NUMERIC;
BEGIN
    SELECT base_quantity INTO STRICT dispatched_quantity
    FROM warehouse.transfer_dispatches
    WHERE company_id=NEW.company_id
      AND transfer_id=NEW.transfer_id
      AND id=NEW.dispatch_id
    FOR UPDATE;

    SELECT coalesce(sum(base_quantity),0) INTO existing_quantity
    FROM warehouse.transfer_receipts
    WHERE company_id=NEW.company_id
      AND dispatch_id=NEW.dispatch_id;

    IF existing_quantity+NEW.base_quantity > dispatched_quantity THEN
        RAISE EXCEPTION 'Receiving exceeds dispatched quantity'
            USING ERRCODE='23514';
    END IF;

    RETURN NEW;
END
$fn$;

CREATE TRIGGER a_validate_transfer_receipt_quantity
BEFORE INSERT ON warehouse.transfer_receipts
FOR EACH ROW
EXECUTE FUNCTION warehouse.validate_transfer_receipt_quantity();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.goods_receipt_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_payment_terms FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_category_assignments FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_status_history FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.transfer_receipts FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.invoice_matches FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.stock_transfer_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.rfqs FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.in_transit_movements FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_order_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.supplier_invoice_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_orders FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.invoice_receipt_allocations FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_return_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.supplier_quotations FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_contract_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.warehouse_zones FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.warehouse_bins FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_requisitions FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.warehouses FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.stock_transfers FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.rfq_suppliers FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_returns FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.rfq_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.purchase_requisition_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.supplier_quotation_lines FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_evaluations FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_contracts FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.stock_batch_movements FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_evaluation_metrics FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.in_transit_balances FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.transfer_discrepancies FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON suppliers.supplier_categories FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.stock_batches FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON warehouse.transfer_dispatches FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER z_block_unverified_write BEFORE INSERT OR UPDATE OR DELETE ON procurement.goods_receipts FOR EACH ROW EXECUTE FUNCTION procurement.block_unverified_write();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON suppliers.supplier_status_history FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON warehouse.stock_batch_movements FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON warehouse.transfer_dispatches FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON warehouse.transfer_receipts FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON warehouse.in_transit_movements FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

CREATE TRIGGER a_reject_history_mutation BEFORE UPDATE OR DELETE ON procurement.invoice_receipt_allocations FOR EACH ROW EXECUTE FUNCTION procurement.reject_history_mutation();

REVOKE ALL ON TABLE procurement.goods_receipt_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_payment_terms FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_category_assignments FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_status_history FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.transfer_receipts FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.invoice_matches FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.stock_transfer_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.rfqs FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.in_transit_movements FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_order_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.supplier_invoice_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_orders FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.invoice_receipt_allocations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_return_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.supplier_quotations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_contract_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.warehouse_zones FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.warehouse_bins FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_requisitions FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.warehouses FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.stock_transfers FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.rfq_suppliers FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_returns FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.rfq_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.purchase_requisition_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.supplier_quotation_lines FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_evaluations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_contracts FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.stock_batch_movements FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_evaluation_metrics FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.in_transit_balances FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.transfer_discrepancies FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE suppliers.supplier_categories FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.stock_batches FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE warehouse.transfer_dispatches FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON TABLE procurement.goods_receipts FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA procurement,warehouse FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA procurement,warehouse FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON FUNCTION suppliers.validate_payment_term_overlap() FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('supply.procurement.read',14,'Read procurement records','STAFF',TRUE,FALSE),
    ('supply.suppliers.read',15,'Read supplier extension records','STAFF',TRUE,FALSE),
    ('supply.warehouse.read',16,'Read warehouse records','STAFF',TRUE,FALSE);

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
      'supply.procurement.read',
      'supply.suppliers.read',
      'supply.warehouse.read'
  );

GRANT USAGE ON SCHEMA procurement,warehouse TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,requisition_number,requested_by,required_on,status,version,created_at,updated_at) ON TABLE procurement.purchase_requisitions TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,requisition_id,ingredient_id,unit_id,requested_quantity,base_quantity,created_at) ON TABLE procurement.purchase_requisition_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,rfq_number,requisition_id,currency_code,submission_deadline,status,created_by,version,created_at,updated_at) ON TABLE procurement.rfqs TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,rfq_id,requisition_line_id,ingredient_id,unit_id,requested_quantity,base_quantity,created_at) ON TABLE procurement.rfq_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,rfq_id,supplier_id,invited_at,response_status,created_at) ON TABLE procurement.rfq_suppliers TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,rfq_supplier_id,supplier_id,quotation_number,currency_code,valid_until,delivery_days,status,version,created_at,updated_at) ON TABLE procurement.supplier_quotations TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,quotation_id,rfq_line_id,offered_quantity,unit_price,discount_minor,tax_minor,total_minor,created_at) ON TABLE procurement.supplier_quotation_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,supplier_id,quotation_id,order_number,currency_code,ordered_on,expected_on,subtotal_minor,discount_minor,tax_minor,total_minor,status,created_by,version,created_at,updated_at) ON TABLE procurement.purchase_orders TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,purchase_order_id,quotation_line_id,ingredient_id,unit_id,ordered_quantity,base_quantity,unit_price,discount_minor,tax_minor,total_minor,created_at) ON TABLE procurement.purchase_order_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,purchase_order_id,warehouse_id,receipt_number,delivery_reference,received_by,received_at,business_date,status,version,created_at,updated_at) ON TABLE procurement.goods_receipts TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,receipt_id,purchase_order_line_id,ingredient_id,received_quantity,accepted_quantity,rejected_quantity,base_accepted_quantity,batch_id,stock_movement_id,created_at) ON TABLE procurement.goods_receipt_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,goods_receipt_id,supplier_id,return_number,status,requested_by,version,created_at,updated_at) ON TABLE procurement.purchase_returns TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,purchase_return_id,goods_receipt_line_id,ingredient_id,batch_id,returned_quantity,base_returned_quantity,stock_movement_id,created_at) ON TABLE procurement.purchase_return_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,supplier_id,purchase_order_id,supplier_invoice_number,supplier_invoice_normalized,invoice_date,currency_code,invoice_total_minor,matched_total_minor,difference_minor,status,payable_id,version,created_at,updated_at) ON TABLE procurement.invoice_matches TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,invoice_match_id,purchase_order_line_id,ingredient_id,unit_id,line_number,invoiced_quantity,base_quantity,unit_price,discount_minor,tax_minor,total_minor,created_at) ON TABLE procurement.supplier_invoice_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,supplier_invoice_line_id,goods_receipt_line_id,base_quantity,allocated_minor,created_at) ON TABLE procurement.invoice_receipt_allocations TO prime_press_runtime;
GRANT SELECT (id,company_id,code,name,status,version,created_at,updated_at) ON TABLE suppliers.supplier_categories TO prime_press_runtime;
GRANT SELECT (id,company_id,supplier_id,category_id,assigned_by,created_at) ON TABLE suppliers.supplier_category_assignments TO prime_press_runtime;
GRANT SELECT (id,company_id,supplier_id,contract_number,currency_code,starts_on,ends_on,status,version,created_at,updated_at) ON TABLE suppliers.supplier_contracts TO prime_press_runtime;
GRANT SELECT (id,company_id,contract_id,ingredient_id,unit_id,unit_price,minimum_quantity,maximum_quantity,created_at) ON TABLE suppliers.supplier_contract_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,supplier_id,effective_from,effective_until,credit_days,credit_limit_minor,currency_code,status,version,created_at,updated_at) ON TABLE suppliers.supplier_payment_terms TO prime_press_runtime;
GRANT SELECT (id,company_id,supplier_id,period_start,period_end,evaluated_by,score,status,version,created_at,updated_at) ON TABLE suppliers.supplier_evaluations TO prime_press_runtime;
GRANT SELECT (id,company_id,evaluation_id,metric_code,numerator,denominator,weight,metric_score,source_watermark,created_at) ON TABLE suppliers.supplier_evaluation_metrics TO prime_press_runtime;
GRANT SELECT (id,company_id,supplier_id,previous_status,new_status,changed_by,changed_at,created_at) ON TABLE suppliers.supplier_status_history TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,stock_location_id,code,name,warehouse_type,status,version,created_at,updated_at) ON TABLE warehouse.warehouses TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,warehouse_id,code,name,storage_type,status,version,created_at,updated_at) ON TABLE warehouse.warehouse_zones TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,zone_id,code,name,status,version,created_at,updated_at) ON TABLE warehouse.warehouse_bins TO prime_press_runtime;
GRANT SELECT (id,company_id,ingredient_id,supplier_id,batch_number,manufactured_on,expires_on,status,version,created_at,updated_at) ON TABLE warehouse.stock_batches TO prime_press_runtime;
GRANT SELECT (id,company_id,branch_id,batch_id,stock_movement_id,warehouse_bin_id,base_quantity,created_at) ON TABLE warehouse.stock_batch_movements TO prime_press_runtime;
GRANT SELECT (id,company_id,source_branch_id,destination_branch_id,source_warehouse_id,destination_warehouse_id,transfer_number,requested_by,status,version,created_at,updated_at) ON TABLE warehouse.stock_transfers TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,ingredient_id,unit_id,batch_id,requested_quantity,base_requested_quantity,created_at) ON TABLE warehouse.stock_transfer_lines TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,transfer_line_id,source_branch_id,dispatch_reference,base_quantity,dispatched_by,dispatched_at,stock_movement_id,created_at) ON TABLE warehouse.transfer_dispatches TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,dispatch_id,destination_branch_id,receipt_reference,base_quantity,received_by,received_at,stock_movement_id,created_at) ON TABLE warehouse.transfer_receipts TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,dispatch_id,receipt_id,discrepancy_type,base_quantity,reported_by,status,version,created_at,updated_at) ON TABLE warehouse.transfer_discrepancies TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,transfer_line_id,dispatch_id,receipt_id,ingredient_id,batch_id,movement_type,base_quantity,unit_cost,currency_code,occurred_at,created_at) ON TABLE warehouse.in_transit_movements TO prime_press_runtime;
GRANT SELECT (id,company_id,transfer_id,dispatch_id,ingredient_id,batch_id,base_quantity,unit_cost,currency_code,version,created_at,updated_at) ON TABLE warehouse.in_transit_balances TO prime_press_runtime;

DO $verify$
DECLARE
    t TEXT;
    o OID;
    r TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['procurement.purchase_requisitions','procurement.purchase_requisition_lines','procurement.rfqs','procurement.rfq_lines','procurement.rfq_suppliers','procurement.supplier_quotations','procurement.supplier_quotation_lines','procurement.purchase_orders','procurement.purchase_order_lines','procurement.goods_receipts','procurement.goods_receipt_lines','procurement.purchase_returns','procurement.purchase_return_lines','procurement.invoice_matches','procurement.supplier_invoice_lines','procurement.invoice_receipt_allocations','suppliers.supplier_categories','suppliers.supplier_category_assignments','suppliers.supplier_contracts','suppliers.supplier_contract_lines','suppliers.supplier_payment_terms','suppliers.supplier_evaluations','suppliers.supplier_evaluation_metrics','suppliers.supplier_status_history','warehouse.warehouses','warehouse.warehouse_zones','warehouse.warehouse_bins','warehouse.stock_batches','warehouse.stock_batch_movements','warehouse.stock_transfers','warehouse.stock_transfer_lines','warehouse.transfer_dispatches','warehouse.transfer_receipts','warehouse.transfer_discrepancies','warehouse.in_transit_movements','warehouse.in_transit_balances']
    LOOP
        o:=to_regclass(t);

        IF o IS NULL THEN
            RAISE EXCEPTION 'Missing table %',t;
        END IF;

        IF NOT has_any_column_privilege(
            'prime_press_runtime',o,'SELECT'
        ) THEN
            RAISE EXCEPTION 'Missing read access %',t;
        END IF;

        FOREACH r IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            IF has_any_column_privilege(r,o,'INSERT')
               OR has_any_column_privilege(r,o,'UPDATE')
               OR has_table_privilege(r,o,'DELETE')
               OR has_table_privilege(r,o,'TRUNCATE')
            THEN
                RAISE EXCEPTION 'Unexpected write access % on %',r,t;
            END IF;

            IF r<>'prime_press_runtime'
               AND has_any_column_privilege(r,o,'SELECT')
            THEN
                RAISE EXCEPTION 'Unexpected read access % on %',r,t;
            END IF;
        END LOOP;

        IF NOT EXISTS (
            SELECT 1 FROM pg_trigger
            WHERE tgrelid=o
              AND tgname='z_block_unverified_write'
              AND tgenabled='O'
        ) THEN
            RAISE EXCEPTION 'Missing write gate %',t;
        END IF;
    END LOOP;

    IF (
        SELECT count(*) FROM access.permissions
        WHERE code IN (
            'supply.procurement.read',
            'supply.suppliers.read',
            'supply.warehouse.read'
        )
          AND identity_domain='STAFF'
          AND is_sensitive
          AND NOT requires_approval
    )<>3 THEN
        RAISE EXCEPTION 'Permission verification failed';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.permissions p ON p.id=rp.permission_id
        JOIN access.roles r
          ON r.company_id=rp.company_id
         AND r.id=rp.role_id
        WHERE p.code IN (
            'supply.procurement.read',
            'supply.suppliers.read',
            'supply.warehouse.read'
        )
        AND r.code<>'SUPER_ADMIN'
    ) THEN
        RAISE EXCEPTION 'Unexpected role assignment';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.roles r
        CROSS JOIN access.permissions p
        WHERE r.code='SUPER_ADMIN'
          AND r.identity_domain='STAFF'
          AND r.status='ACTIVE'
          AND p.code IN (
              'supply.procurement.read',
              'supply.suppliers.read',
              'supply.warehouse.read'
          )
          AND NOT EXISTS (
              SELECT 1 FROM access.role_permissions rp
              WHERE rp.company_id=r.company_id
                AND rp.role_id=r.id
                AND rp.permission_id=p.id
          )
    ) THEN
        RAISE EXCEPTION 'Missing SUPER_ADMIN assignment';
    END IF;

    RAISE NOTICE '36 TABLES, RESTRICTED ACCESS AND RBAC: PASS';
END
$verify$;

RESET ROLE;

SET LOCAL ROLE prime_press_runtime;
SELECT id,company_id,branch_id,requisition_number,requested_by,required_on,status,version::text AS version,created_at,updated_at FROM procurement.purchase_requisitions WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,requisition_id,ingredient_id,unit_id,requested_quantity::text AS requested_quantity,base_quantity::text AS base_quantity,created_at FROM procurement.purchase_requisition_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,rfq_number,requisition_id,currency_code,submission_deadline,status,created_by,version::text AS version,created_at,updated_at FROM procurement.rfqs WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,rfq_id,requisition_line_id,ingredient_id,unit_id,requested_quantity::text AS requested_quantity,base_quantity::text AS base_quantity,created_at FROM procurement.rfq_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,rfq_id,supplier_id,invited_at,response_status,created_at FROM procurement.rfq_suppliers WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,rfq_supplier_id,supplier_id,quotation_number,currency_code,valid_until,delivery_days,status,version::text AS version,created_at,updated_at FROM procurement.supplier_quotations WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,quotation_id,rfq_line_id,offered_quantity::text AS offered_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at FROM procurement.supplier_quotation_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,supplier_id,quotation_id,order_number,currency_code,ordered_on,expected_on,subtotal_minor::text AS subtotal_minor,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,status,created_by,version::text AS version,created_at,updated_at FROM procurement.purchase_orders WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,purchase_order_id,quotation_line_id,ingredient_id,unit_id,ordered_quantity::text AS ordered_quantity,base_quantity::text AS base_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at FROM procurement.purchase_order_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,purchase_order_id,warehouse_id,receipt_number,delivery_reference,received_by,received_at,business_date,status,version::text AS version,created_at,updated_at FROM procurement.goods_receipts WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,receipt_id,purchase_order_line_id,ingredient_id,received_quantity::text AS received_quantity,accepted_quantity::text AS accepted_quantity,rejected_quantity::text AS rejected_quantity,base_accepted_quantity::text AS base_accepted_quantity,batch_id,stock_movement_id,created_at FROM procurement.goods_receipt_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,goods_receipt_id,supplier_id,return_number,status,requested_by,version::text AS version,created_at,updated_at FROM procurement.purchase_returns WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,purchase_return_id,goods_receipt_line_id,ingredient_id,batch_id,returned_quantity::text AS returned_quantity,base_returned_quantity::text AS base_returned_quantity,stock_movement_id,created_at FROM procurement.purchase_return_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,supplier_id,purchase_order_id,supplier_invoice_number,supplier_invoice_normalized,invoice_date,currency_code,invoice_total_minor::text AS invoice_total_minor,matched_total_minor::text AS matched_total_minor,difference_minor::text AS difference_minor,status,payable_id,version::text AS version,created_at,updated_at FROM procurement.invoice_matches WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,invoice_match_id,purchase_order_line_id,ingredient_id,unit_id,line_number,invoiced_quantity::text AS invoiced_quantity,base_quantity::text AS base_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at FROM procurement.supplier_invoice_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,supplier_invoice_line_id,goods_receipt_line_id,base_quantity::text AS base_quantity,allocated_minor::text AS allocated_minor,created_at FROM procurement.invoice_receipt_allocations WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,code,name,status,version::text AS version,created_at,updated_at FROM suppliers.supplier_categories WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,supplier_id,category_id,assigned_by,created_at FROM suppliers.supplier_category_assignments WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,supplier_id,contract_number,currency_code,starts_on,ends_on,status,version::text AS version,created_at,updated_at FROM suppliers.supplier_contracts WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,contract_id,ingredient_id,unit_id,unit_price::text AS unit_price,minimum_quantity::text AS minimum_quantity,maximum_quantity::text AS maximum_quantity,created_at FROM suppliers.supplier_contract_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,supplier_id,effective_from,effective_until,credit_days,credit_limit_minor::text AS credit_limit_minor,currency_code,status,version::text AS version,created_at,updated_at FROM suppliers.supplier_payment_terms WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,supplier_id,period_start,period_end,evaluated_by,score::text AS score,status,version::text AS version,created_at,updated_at FROM suppliers.supplier_evaluations WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,evaluation_id,metric_code,numerator::text AS numerator,denominator::text AS denominator,weight::text AS weight,metric_score::text AS metric_score,source_watermark::text AS source_watermark,created_at FROM suppliers.supplier_evaluation_metrics WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,supplier_id,previous_status,new_status,changed_by,changed_at,created_at FROM suppliers.supplier_status_history WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,stock_location_id,code,name,warehouse_type,status,version::text AS version,created_at,updated_at FROM warehouse.warehouses WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,warehouse_id,code,name,storage_type,status,version::text AS version,created_at,updated_at FROM warehouse.warehouse_zones WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,zone_id,code,name,status,version::text AS version,created_at,updated_at FROM warehouse.warehouse_bins WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,ingredient_id,supplier_id,batch_number,manufactured_on,expires_on,status,version::text AS version,created_at,updated_at FROM warehouse.stock_batches WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,branch_id,batch_id,stock_movement_id,warehouse_bin_id,base_quantity::text AS base_quantity,created_at FROM warehouse.stock_batch_movements WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,source_branch_id,destination_branch_id,source_warehouse_id,destination_warehouse_id,transfer_number,requested_by,status,version::text AS version,created_at,updated_at FROM warehouse.stock_transfers WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,ingredient_id,unit_id,batch_id,requested_quantity::text AS requested_quantity,base_requested_quantity::text AS base_requested_quantity,created_at FROM warehouse.stock_transfer_lines WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,transfer_line_id,source_branch_id,dispatch_reference,base_quantity::text AS base_quantity,dispatched_by,dispatched_at,stock_movement_id,created_at FROM warehouse.transfer_dispatches WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,dispatch_id,destination_branch_id,receipt_reference,base_quantity::text AS base_quantity,received_by,received_at,stock_movement_id,created_at FROM warehouse.transfer_receipts WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,dispatch_id,receipt_id,discrepancy_type,base_quantity::text AS base_quantity,reported_by,status,version::text AS version,created_at,updated_at FROM warehouse.transfer_discrepancies WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,transfer_line_id,dispatch_id,receipt_id,ingredient_id,batch_id,movement_type,base_quantity::text AS base_quantity,unit_cost::text AS unit_cost,currency_code,occurred_at,created_at FROM warehouse.in_transit_movements WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
SELECT id,company_id,transfer_id,dispatch_id,ingredient_id,batch_id,base_quantity::text AS base_quantity,unit_cost::text AS unit_cost,currency_code,version::text AS version,created_at,updated_at FROM warehouse.in_transit_balances WHERE company_id='00000000-0000-0000-0000-000000000000'::uuid ORDER BY id LIMIT 1;
RESET ROLE;

INSERT INTO migration_control.applied_migrations
(migration_name,checksum_sha256,applied_at,applied_by)
VALUES (
    '034-phase-06-supply-chain.sql',
    'E47789D422EF614ED630AA24ED90FC485BB95B224E57816E9DDE3993BA5B7872',
    now(),
    current_user
);

COMMIT;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT migration_name,checksum_sha256
FROM migration_control.applied_migrations
WHERE migration_name='034-phase-06-supply-chain.sql';
