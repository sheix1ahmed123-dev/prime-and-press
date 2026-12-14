CREATE SCHEMA dining;
CREATE SCHEMA selling;
CREATE SCHEMA kitchen;
CREATE SCHEMA billing;
CREATE SCHEMA payments;
CREATE SCHEMA pos;

-- ==========================================
-- DINING: 5 TABLES
-- ==========================================

CREATE TABLE dining.floors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    name VARCHAR(100) NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,name),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE TABLE dining.tables (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    floor_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    capacity INTEGER NOT NULL CHECK (capacity BETWEEN 1 AND 1000),
    position_x NUMERIC(10,2) NOT NULL DEFAULT 0,
    position_y NUMERIC(10,2) NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE','MAINTENANCE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,code),
    FOREIGN KEY (company_id,branch_id,floor_id)
        REFERENCES dining.floors(company_id,branch_id,id)
);

CREATE TABLE dining.table_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    opened_by UUID NOT NULL,
    guest_count INTEGER NOT NULL CHECK (guest_count > 0),
    status TEXT NOT NULL DEFAULT 'OPEN'
        CHECK (status IN ('OPEN','CLOSED','CANCELLED')),
    opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    closed_at TIMESTAMPTZ,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    CHECK ((status = 'OPEN') = (closed_at IS NULL)),
    CHECK (closed_at IS NULL OR closed_at >= opened_at),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY (company_id,opened_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE dining.table_session_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    session_id UUID NOT NULL,
    table_id UUID NOT NULL,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    released_at TIMESTAMPTZ,
    CHECK (released_at IS NULL OR released_at >= joined_at),
    FOREIGN KEY (company_id,branch_id,session_id)
        REFERENCES dining.table_sessions(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,table_id)
        REFERENCES dining.tables(company_id,branch_id,id)
);

CREATE UNIQUE INDEX dining_one_active_table_occupancy
ON dining.table_session_members(company_id,branch_id,table_id)
WHERE released_at IS NULL;

CREATE TABLE dining.table_transfers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    session_id UUID NOT NULL,
    source_table_id UUID NOT NULL,
    destination_table_id UUID NOT NULL,
    actor_user_id UUID NOT NULL,
    reason VARCHAR(500) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (source_table_id <> destination_table_id),
    FOREIGN KEY (company_id,branch_id,session_id)
        REFERENCES dining.table_sessions(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,source_table_id)
        REFERENCES dining.tables(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,destination_table_id)
        REFERENCES dining.tables(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

-- ==========================================
-- POS: TERMINALS AND SHIFTS
-- ==========================================

CREATE TABLE pos.terminals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    device_id UUID,
    status TEXT NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,code),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE TABLE pos.shifts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    terminal_id UUID NOT NULL,
    cashier_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    business_date DATE NOT NULL,
    opening_cash_minor BIGINT NOT NULL CHECK (opening_cash_minor >= 0),
    status TEXT NOT NULL DEFAULT 'OPEN'
        CHECK (status IN ('OPEN','CLOSED')),
    opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    closed_at TIMESTAMPTZ,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    CHECK ((status = 'OPEN') = (closed_at IS NULL)),
    CHECK (closed_at IS NULL OR closed_at >= opened_at),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,terminal_id)
        REFERENCES pos.terminals(company_id,branch_id,id),
    FOREIGN KEY (company_id,cashier_id)
        REFERENCES identity.users(company_id,id)
);

CREATE UNIQUE INDEX pos_one_open_terminal_shift
ON pos.shifts(company_id,branch_id,terminal_id)
WHERE status = 'OPEN';

-- ==========================================
-- SELLING: 8 TABLES
-- ==========================================

CREATE TABLE selling.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    session_id UUID,
    shift_id UUID,
    created_by UUID NOT NULL,
    assigned_waiter_id UUID,
    order_number VARCHAR(80) NOT NULL,
    channel TEXT NOT NULL CHECK (channel IN (
        'POS','WAITER','QR','KIOSK','ONLINE','CALL_CENTER','ROOM_SERVICE'
    )),
    order_type TEXT NOT NULL CHECK (order_type IN (
        'DINE_IN','TAKEAWAY','DELIVERY','ROOM_SERVICE'
    )),
    status TEXT NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN (
            'DRAFT','CONFIRMED','IN_PROGRESS',
            'READY','SERVED','COMPLETED','CANCELLED'
        )),
    payment_status TEXT NOT NULL DEFAULT 'UNPAID'
        CHECK (payment_status IN (
            'UNPAID','PARTIAL','PAID','PARTIALLY_REFUNDED','REFUNDED'
        )),
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    business_date DATE NOT NULL,
    subtotal_minor BIGINT NOT NULL DEFAULT 0 CHECK (subtotal_minor >= 0),
    discount_minor BIGINT NOT NULL DEFAULT 0 CHECK (discount_minor >= 0),
    service_charge_minor BIGINT NOT NULL DEFAULT 0 CHECK (service_charge_minor >= 0),
    tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
    rounding_minor BIGINT NOT NULL DEFAULT 0,
    total_minor BIGINT NOT NULL DEFAULT 0 CHECK (total_minor >= 0),
    notes VARCHAR(2000),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (discount_minor <= subtotal_minor),
    CHECK (order_type <> 'DINE_IN' OR session_id IS NOT NULL),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,order_number),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY (company_id,branch_id,session_id)
        REFERENCES dining.table_sessions(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,shift_id)
        REFERENCES pos.shifts(company_id,branch_id,id),
    FOREIGN KEY (company_id,created_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY (company_id,assigned_waiter_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE selling.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    variant_id UUID NOT NULL,
    recipe_version_id UUID,
    item_name VARCHAR(200) NOT NULL,
    variant_name VARCHAR(150) NOT NULL,
    quantity NUMERIC(20,6) NOT NULL CHECK (quantity > 0),
    unit_price_minor BIGINT NOT NULL CHECK (unit_price_minor >= 0),
    subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
    discount_minor BIGINT NOT NULL DEFAULT 0 CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    instructions VARCHAR(1000),
    status TEXT NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN (
            'DRAFT','SENT','PREPARING','READY','SERVED','CANCELLED'
        )),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (discount_minor <= subtotal_minor),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,order_id,id),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,variant_id)
        REFERENCES menu.item_variants(company_id,id),
    FOREIGN KEY (company_id,recipe_version_id)
        REFERENCES recipes.recipe_versions(company_id,id)
);

CREATE TABLE selling.order_item_modifiers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_item_id UUID NOT NULL,
    modifier_option_id UUID NOT NULL,
    name_snapshot VARCHAR(150) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price_delta_minor BIGINT NOT NULL,
    UNIQUE (company_id,branch_id,order_item_id,modifier_option_id),
    FOREIGN KEY (company_id,branch_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,id),
    FOREIGN KEY (company_id,modifier_option_id)
        REFERENCES menu.modifier_options(company_id,id)
);

CREATE TABLE selling.order_item_taxes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_item_id UUID NOT NULL,
    tax_rule_id UUID NOT NULL,
    name_snapshot VARCHAR(150) NOT NULL,
    rate NUMERIC(9,6) NOT NULL CHECK (rate BETWEEN 0 AND 100),
    is_inclusive BOOLEAN NOT NULL,
    taxable_minor BIGINT NOT NULL CHECK (taxable_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    UNIQUE (company_id,branch_id,order_item_id,tax_rule_id),
    FOREIGN KEY (company_id,branch_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,id)
);

CREATE TABLE selling.order_discounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    order_item_id UUID,
    amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
    reason VARCHAR(500) NOT NULL,
    approval_request_id UUID,
    created_by UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,order_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,order_id,id),
    FOREIGN KEY (company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    FOREIGN KEY (company_id,created_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE selling.order_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    actor_user_id UUID NOT NULL,
    reason VARCHAR(500),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE selling.order_item_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_item_id UUID NOT NULL,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    actor_user_id UUID NOT NULL,
    reason VARCHAR(500),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE selling.order_service_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    event_type TEXT NOT NULL CHECK (event_type IN (
        'WAITER_ASSIGNED','SERVICE_REQUESTED',
        'SERVICE_ACKNOWLEDGED','ITEMS_SERVED'
    )),
    actor_user_id UUID NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (jsonb_typeof(details) = 'object'),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

-- ==========================================
-- KITCHEN: 5 TABLES
-- ==========================================

CREATE TABLE kitchen.stations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,code),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE TABLE kitchen.station_routes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    station_id UUID NOT NULL,
    item_id UUID,
    category_id UUID,
    priority INTEGER NOT NULL DEFAULT 0,
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    CHECK (num_nonnulls(item_id,category_id) = 1),
    FOREIGN KEY (company_id,branch_id,station_id)
        REFERENCES kitchen.stations(company_id,branch_id,id),
    FOREIGN KEY (company_id,item_id)
        REFERENCES menu.items(company_id,id),
    FOREIGN KEY (company_id,category_id)
        REFERENCES menu.categories(company_id,id)
);

CREATE TABLE kitchen.tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    station_id UUID NOT NULL,
    dispatch_id UUID NOT NULL,
    status TEXT NOT NULL DEFAULT 'QUEUED'
        CHECK (status IN (
            'QUEUED','PREPARING','READY','SERVED','CANCELLED'
        )),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,order_id,id),
    UNIQUE (company_id,branch_id,dispatch_id,station_id),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,station_id)
        REFERENCES kitchen.stations(company_id,branch_id,id)
);

CREATE TABLE kitchen.ticket_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    ticket_id UUID NOT NULL,
    order_item_id UUID NOT NULL,
    quantity NUMERIC(20,6) NOT NULL CHECK (quantity > 0),
    preparation_snapshot JSONB NOT NULL DEFAULT '{}'::jsonb,
    status TEXT NOT NULL DEFAULT 'QUEUED'
        CHECK (status IN (
            'QUEUED','PREPARING','READY','SERVED','CANCELLED'
        )),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    CHECK (jsonb_typeof(preparation_snapshot) = 'object'),
    UNIQUE (company_id,branch_id,ticket_id,order_item_id),
    FOREIGN KEY (company_id,branch_id,order_id,ticket_id)
        REFERENCES kitchen.tickets(company_id,branch_id,order_id,id),
    FOREIGN KEY (company_id,branch_id,order_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,order_id,id)
);

CREATE TABLE kitchen.ticket_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    ticket_id UUID NOT NULL,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    actor_user_id UUID NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,ticket_id)
        REFERENCES kitchen.tickets(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

-- ==========================================
-- BILLING: 5 TABLES
-- ==========================================

CREATE TABLE billing.bills (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    bill_number VARCHAR(80) NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    business_date DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT','FINALIZED','VOIDED')),
    subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
    discount_minor BIGINT NOT NULL DEFAULT 0 CHECK (discount_minor >= 0),
    service_charge_minor BIGINT NOT NULL DEFAULT 0 CHECK (service_charge_minor >= 0),
    tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
    rounding_minor BIGINT NOT NULL DEFAULT 0,
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    created_by UUID NOT NULL,
    finalized_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    CHECK (discount_minor <= subtotal_minor),
    CHECK (status <> 'FINALIZED' OR finalized_at IS NOT NULL),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,order_id,id),
    UNIQUE (company_id,branch_id,id,currency_code),
    UNIQUE (company_id,branch_id,bill_number),
    FOREIGN KEY (company_id,branch_id,order_id)
        REFERENCES selling.orders(company_id,branch_id,id),
    FOREIGN KEY (company_id,created_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE billing.bill_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    order_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    order_item_id UUID NOT NULL,
    name_snapshot VARCHAR(200) NOT NULL,
    quantity NUMERIC(20,6) NOT NULL CHECK (quantity > 0),
    unit_price_minor BIGINT NOT NULL CHECK (unit_price_minor >= 0),
    subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
    discount_minor BIGINT NOT NULL DEFAULT 0 CHECK (discount_minor >= 0),
    tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
    total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
    CHECK (discount_minor <= subtotal_minor),
    UNIQUE (company_id,branch_id,bill_id,order_item_id),
    FOREIGN KEY (company_id,branch_id,order_id,bill_id)
        REFERENCES billing.bills(company_id,branch_id,order_id,id),
    FOREIGN KEY (company_id,branch_id,order_id,order_item_id)
        REFERENCES selling.order_items(company_id,branch_id,order_id,id)
);

CREATE TABLE billing.bill_taxes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    tax_rule_id UUID NOT NULL,
    name_snapshot VARCHAR(150) NOT NULL,
    rate NUMERIC(9,6) NOT NULL CHECK (rate BETWEEN 0 AND 100),
    is_inclusive BOOLEAN NOT NULL,
    taxable_minor BIGINT NOT NULL CHECK (taxable_minor >= 0),
    tax_minor BIGINT NOT NULL CHECK (tax_minor >= 0),
    FOREIGN KEY (company_id,branch_id,bill_id)
        REFERENCES billing.bills(company_id,branch_id,id)
);

CREATE TABLE billing.bill_adjustments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    adjustment_type TEXT NOT NULL CHECK (adjustment_type IN (
        'DISCOUNT','SERVICE_CHARGE','ROUNDING'
    )),
    amount_minor BIGINT NOT NULL CHECK (amount_minor <> 0),
    reason VARCHAR(500) NOT NULL,
    approval_request_id UUID,
    created_by UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,bill_id)
        REFERENCES billing.bills(company_id,branch_id,id),
    FOREIGN KEY (company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    FOREIGN KEY (company_id,created_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE billing.bill_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    actor_user_id UUID NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (company_id,branch_id,bill_id)
        REFERENCES billing.bills(company_id,branch_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

-- ==========================================
-- PAYMENTS: 5 TABLES
-- ==========================================

CREATE TABLE payments.payment_methods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL
        REFERENCES organization.companies(id),
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    method_type TEXT NOT NULL CHECK (method_type IN (
        'CASH','CARD','BANK_TRANSFER','WALLET','OTHER'
    )),
    requires_external_confirmation BOOLEAN NOT NULL DEFAULT TRUE,
    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    CHECK (method_type = 'CASH' OR requires_external_confirmation),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code)
);

CREATE TABLE payments.payment_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    method_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
    idempotency_key VARCHAR(128) NOT NULL,
    provider_reference VARCHAR(200),
    status TEXT NOT NULL DEFAULT 'PENDING'
        CHECK (status IN (
            'PENDING','CONFIRMED','FAILED','UNKNOWN','CANCELLED'
        )),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,id,method_id,currency_code),
    UNIQUE (company_id,branch_id,idempotency_key),
    FOREIGN KEY (company_id,branch_id,bill_id,currency_code)
        REFERENCES billing.bills(company_id,branch_id,id,currency_code),
    FOREIGN KEY (company_id,method_id)
        REFERENCES payments.payment_methods(company_id,id)
);

CREATE TABLE payments.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    attempt_id UUID NOT NULL,
    method_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
    tendered_minor BIGINT,
    change_minor BIGINT NOT NULL DEFAULT 0 CHECK (change_minor >= 0),
    confirmation_reference VARCHAR(200) NOT NULL,
    confirmed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    confirmed_by UUID NOT NULL,
    CHECK (
        (tendered_minor IS NULL AND change_minor = 0)
        OR
        (tendered_minor >= amount_minor
         AND tendered_minor - amount_minor = change_minor)
    ),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,id,currency_code),
    UNIQUE (company_id,branch_id,attempt_id),
    UNIQUE (company_id,method_id,confirmation_reference),
    FOREIGN KEY (
        company_id,branch_id,attempt_id,method_id,currency_code
    ) REFERENCES payments.payment_attempts(
        company_id,branch_id,id,method_id,currency_code
    ),
    FOREIGN KEY (company_id,confirmed_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE payments.payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    payment_id UUID NOT NULL,
    bill_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,payment_id,bill_id),
    FOREIGN KEY (company_id,branch_id,payment_id,currency_code)
        REFERENCES payments.payments(company_id,branch_id,id,currency_code),
    FOREIGN KEY (company_id,branch_id,bill_id,currency_code)
        REFERENCES billing.bills(company_id,branch_id,id,currency_code)
);

CREATE TABLE payments.refunds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    payment_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
    reason VARCHAR(500) NOT NULL,
    approval_request_id UUID NOT NULL,
    requested_by UUID NOT NULL,
    approved_by UUID NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL,
    status TEXT NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING','CONFIRMED','FAILED','UNKNOWN')),
    provider_reference VARCHAR(200),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    confirmed_at TIMESTAMPTZ,
    CHECK (requested_by <> approved_by),
    CHECK (status <> 'CONFIRMED' OR confirmed_at IS NOT NULL),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,idempotency_key),
    FOREIGN KEY (company_id,branch_id,payment_id,currency_code)
        REFERENCES payments.payments(company_id,branch_id,id,currency_code),
    FOREIGN KEY (company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    FOREIGN KEY (company_id,requested_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY (company_id,approved_by)
        REFERENCES identity.users(company_id,id)
);

-- ==========================================
-- POS: CASH LEDGER AND RECONCILIATION
-- ==========================================

CREATE TABLE pos.cash_movements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    shift_id UUID NOT NULL,
    movement_type TEXT NOT NULL CHECK (movement_type IN (
        'SALE','REFUND','CASH_IN','CASH_OUT'
    )),
    amount_minor BIGINT NOT NULL CHECK (amount_minor <> 0),
    payment_id UUID,
    refund_id UUID,
    approval_request_id UUID,
    actor_user_id UUID NOT NULL,
    reason VARCHAR(500),
    idempotency_key VARCHAR(128) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (
        (movement_type IN ('SALE','CASH_IN') AND amount_minor > 0)
        OR
        (movement_type IN ('REFUND','CASH_OUT') AND amount_minor < 0)
    ),
    CHECK ((movement_type = 'SALE') = (payment_id IS NOT NULL)),
    CHECK ((movement_type = 'REFUND') = (refund_id IS NOT NULL)),
    CHECK (
        movement_type NOT IN ('CASH_IN','CASH_OUT')
        OR approval_request_id IS NOT NULL
    ),
    UNIQUE (company_id,branch_id,idempotency_key),
    FOREIGN KEY (company_id,branch_id,shift_id)
        REFERENCES pos.shifts(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,payment_id)
        REFERENCES payments.payments(company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id,refund_id)
        REFERENCES payments.refunds(company_id,branch_id,id),
    FOREIGN KEY (company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id),
    FOREIGN KEY (company_id,actor_user_id)
        REFERENCES identity.users(company_id,id)
);

CREATE UNIQUE INDEX pos_one_cash_payment_movement
ON pos.cash_movements(company_id,branch_id,payment_id)
WHERE payment_id IS NOT NULL;

CREATE UNIQUE INDEX pos_one_cash_refund_movement
ON pos.cash_movements(company_id,branch_id,refund_id)
WHERE refund_id IS NOT NULL;

CREATE TABLE pos.shift_reconciliations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    shift_id UUID NOT NULL,
    expected_cash_minor BIGINT NOT NULL CHECK (expected_cash_minor >= 0),
    counted_cash_minor BIGINT NOT NULL CHECK (counted_cash_minor >= 0),
    variance_minor BIGINT GENERATED ALWAYS AS (
        counted_cash_minor - expected_cash_minor
    ) STORED,
    reconciled_by UUID NOT NULL,
    approval_request_id UUID,
    notes VARCHAR(1000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,shift_id),
    FOREIGN KEY (company_id,branch_id,shift_id)
        REFERENCES pos.shifts(company_id,branch_id,id),
    FOREIGN KEY (company_id,reconciled_by)
        REFERENCES identity.users(company_id,id),
    FOREIGN KEY (company_id,approval_request_id)
        REFERENCES audit.approval_requests(company_id,id)
);

-- ==========================================
-- INITIAL PERFORMANCE INDEXES
-- ==========================================

CREATE INDEX dining_floor_tables_idx
ON dining.tables(company_id,branch_id,floor_id);

CREATE INDEX dining_session_members_idx
ON dining.table_session_members(company_id,branch_id,session_id);

CREATE INDEX dining_open_sessions_idx
ON dining.table_sessions(company_id,branch_id,opened_at)
WHERE status = 'OPEN';

CREATE INDEX dining_transfers_idx
ON dining.table_transfers(company_id,branch_id,session_id,occurred_at);

CREATE INDEX selling_orders_business_date_idx
ON selling.orders(company_id,branch_id,business_date,created_at);

CREATE INDEX selling_orders_status_idx
ON selling.orders(company_id,branch_id,status,created_at);

CREATE INDEX selling_orders_session_idx
ON selling.orders(company_id,branch_id,session_id);

CREATE INDEX selling_items_order_idx
ON selling.order_items(company_id,branch_id,order_id);

CREATE INDEX selling_discounts_order_idx
ON selling.order_discounts(company_id,branch_id,order_id);

CREATE INDEX selling_order_history_idx
ON selling.order_status_history(company_id,branch_id,order_id,occurred_at);

CREATE INDEX selling_item_history_idx
ON selling.order_item_status_history(company_id,branch_id,order_item_id,occurred_at);

CREATE INDEX selling_service_events_idx
ON selling.order_service_events(company_id,branch_id,order_id,occurred_at);

CREATE INDEX kitchen_active_queue_idx
ON kitchen.tickets(company_id,branch_id,station_id,created_at)
WHERE status IN ('QUEUED','PREPARING','READY');

CREATE INDEX kitchen_routes_item_idx
ON kitchen.station_routes(company_id,branch_id,item_id,priority)
WHERE is_enabled;

CREATE INDEX kitchen_routes_category_idx
ON kitchen.station_routes(company_id,branch_id,category_id,priority)
WHERE is_enabled;

CREATE INDEX kitchen_ticket_history_idx
ON kitchen.ticket_status_history(company_id,branch_id,ticket_id,occurred_at);

CREATE INDEX billing_order_bills_idx
ON billing.bills(company_id,branch_id,order_id);

CREATE INDEX billing_business_date_idx
ON billing.bills(company_id,branch_id,business_date);

CREATE INDEX billing_lines_item_idx
ON billing.bill_lines(company_id,branch_id,order_item_id);

CREATE INDEX billing_taxes_bill_idx
ON billing.bill_taxes(company_id,branch_id,bill_id);

CREATE INDEX billing_adjustments_bill_idx
ON billing.bill_adjustments(company_id,branch_id,bill_id);

CREATE INDEX billing_history_idx
ON billing.bill_status_history(company_id,branch_id,bill_id,occurred_at);

CREATE INDEX payment_attempt_bill_idx
ON payments.payment_attempts(company_id,branch_id,bill_id,status);

CREATE INDEX payment_allocations_bill_idx
ON payments.payment_allocations(company_id,branch_id,bill_id);

CREATE INDEX payment_refunds_payment_idx
ON payments.refunds(company_id,branch_id,payment_id,status);

CREATE INDEX pos_cash_shift_idx
ON pos.cash_movements(company_id,branch_id,shift_id,occurred_at);

-- ==========================================
-- INITIAL SECURITY BASELINE
-- ==========================================

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- ==========================================
-- PHASE 4 - ADDITIONAL INTEGRITY
-- ==========================================

-- Currency consistency between orders and bills.

ALTER TABLE selling.orders
ADD CONSTRAINT selling_order_currency_identity
UNIQUE (company_id,branch_id,id,currency_code);

ALTER TABLE billing.bills
ADD CONSTRAINT billing_order_currency_fk
FOREIGN KEY (company_id,branch_id,order_id,currency_code)
REFERENCES selling.orders(company_id,branch_id,id,currency_code);

-- Prevent ambiguous kitchen routing.

CREATE UNIQUE INDEX kitchen_unique_item_route
ON kitchen.station_routes(
    company_id,branch_id,item_id,priority
)
WHERE item_id IS NOT NULL AND is_enabled;

CREATE UNIQUE INDEX kitchen_unique_category_route
ON kitchen.station_routes(
    company_id,branch_id,category_id,priority
)
WHERE category_id IS NOT NULL AND is_enabled;

-- Initial policy: dispatch each order line once.
-- Additional preparation requires a new order line.

CREATE UNIQUE INDEX kitchen_one_dispatch_per_order_item
ON kitchen.ticket_items(company_id,branch_id,order_item_id);

-- Prevent duplicate active membership.

CREATE UNIQUE INDEX dining_unique_active_membership
ON dining.table_session_members(
    company_id,branch_id,session_id,table_id
)
WHERE released_at IS NULL;

-- ==========================================
-- APPEND-ONLY HISTORY
-- ==========================================

CREATE FUNCTION selling.reject_history_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    RAISE EXCEPTION 'Historical records are immutable'
        USING ERRCODE = '23514';
END
$body$;

CREATE TRIGGER dining_transfer_history
BEFORE UPDATE OR DELETE ON dining.table_transfers
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_order_history
BEFORE UPDATE OR DELETE ON selling.order_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_item_history
BEFORE UPDATE OR DELETE ON selling.order_item_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_service_history
BEFORE UPDATE OR DELETE ON selling.order_service_events
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER kitchen_ticket_history
BEFORE UPDATE OR DELETE ON kitchen.ticket_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER billing_status_history
BEFORE UPDATE OR DELETE ON billing.bill_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER confirmed_payment_history
BEFORE UPDATE OR DELETE ON payments.payments
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER payment_allocation_history
BEFORE UPDATE OR DELETE ON payments.payment_allocations
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER pos_cash_history
BEFORE UPDATE OR DELETE ON pos.cash_movements
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER pos_reconciliation_history
BEFORE UPDATE OR DELETE ON pos.shift_reconciliations
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- ==========================================
-- DINING OCCUPANCY PROTECTION
-- ==========================================

CREATE FUNCTION dining.validate_membership()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    session_status TEXT;
    table_status TEXT;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (
            to_jsonb(NEW) - 'released_at'
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - 'released_at'
        ) THEN
            RAISE EXCEPTION 'Membership identity is immutable'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.released_at IS NOT NULL THEN
            RAISE EXCEPTION 'Released membership is immutable'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.released_at IS NULL THEN
        SELECT status INTO session_status
        FROM dining.table_sessions
        WHERE company_id = NEW.company_id
          AND branch_id = NEW.branch_id
          AND id = NEW.session_id
        FOR UPDATE;

        IF session_status IS DISTINCT FROM 'OPEN' THEN
            RAISE EXCEPTION 'Session must be open'
                USING ERRCODE = '23514';
        END IF;

        SELECT status INTO table_status
        FROM dining.tables
        WHERE company_id = NEW.company_id
          AND branch_id = NEW.branch_id
          AND id = NEW.table_id
        FOR UPDATE;

        IF table_status IS DISTINCT FROM 'ACTIVE' THEN
            RAISE EXCEPTION 'Table must be active'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER dining_membership_validation
BEFORE INSERT OR UPDATE ON dining.table_session_members
FOR EACH ROW
EXECUTE FUNCTION dining.validate_membership();

CREATE TRIGGER dining_membership_no_delete
BEFORE DELETE ON dining.table_session_members
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE FUNCTION dining.validate_session_close()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF OLD.status <> 'OPEN' THEN
        RAISE EXCEPTION 'Closed session is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> 'OPEN' THEN
        IF EXISTS (
            SELECT 1
            FROM dining.table_session_members
            WHERE company_id = OLD.company_id
              AND branch_id = OLD.branch_id
              AND session_id = OLD.id
              AND released_at IS NULL
        ) THEN
            RAISE EXCEPTION 'Release occupied tables first'
                USING ERRCODE = '23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM selling.orders
            WHERE company_id = OLD.company_id
              AND branch_id = OLD.branch_id
              AND session_id = OLD.id
              AND status NOT IN ('COMPLETED','CANCELLED')
        ) THEN
            RAISE EXCEPTION 'Session contains unfinished orders'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER dining_session_close_validation
BEFORE UPDATE ON dining.table_sessions
FOR EACH ROW
EXECUTE FUNCTION dining.validate_session_close();

-- ==========================================
-- ORDER LIFECYCLE
-- ==========================================

CREATE FUNCTION selling.validate_order_transition()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT'
           OR NEW.payment_status <> 'UNPAID' THEN
            RAISE EXCEPTION 'Order must start unpaid and draft'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.session_id IS NOT NULL THEN
            PERFORM 1
            FROM dining.table_sessions
            WHERE company_id = NEW.company_id
              AND branch_id = NEW.branch_id
              AND id = NEW.session_id
              AND status = 'OPEN'
            FOR UPDATE;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Dining session is not open'
                    USING ERRCODE = '23514';
            END IF;
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.company_id <> OLD.company_id
       OR NEW.branch_id <> OLD.branch_id
       OR NEW.id <> OLD.id
       OR NEW.currency_code <> OLD.currency_code
       OR NEW.order_number <> OLD.order_number THEN
        RAISE EXCEPTION 'Order identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status IN ('COMPLETED','CANCELLED')
       AND NEW.status <> OLD.status THEN
        RAISE EXCEPTION 'Terminal order state is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> OLD.status AND NOT (
        (OLD.status = 'DRAFT'
         AND NEW.status IN ('CONFIRMED','CANCELLED'))
        OR
        (OLD.status = 'CONFIRMED'
         AND NEW.status IN ('IN_PROGRESS','CANCELLED'))
        OR
        (OLD.status = 'IN_PROGRESS'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status IN ('SERVED','IN_PROGRESS'))
        OR
        (OLD.status = 'SERVED'
         AND NEW.status = 'COMPLETED')
    ) THEN
        RAISE EXCEPTION 'Invalid order state transition'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.payment_status IN (
        'PAID','PARTIALLY_REFUNDED','REFUNDED'
    ) AND (
        NEW.subtotal_minor,
        NEW.discount_minor,
        NEW.service_charge_minor,
        NEW.tax_minor,
        NEW.rounding_minor,
        NEW.total_minor
    ) IS DISTINCT FROM (
        OLD.subtotal_minor,
        OLD.discount_minor,
        OLD.service_charge_minor,
        OLD.tax_minor,
        OLD.rounding_minor,
        OLD.total_minor
    ) THEN
        RAISE EXCEPTION 'Paid order amounts are immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status = 'COMPLETED'
       AND NEW.payment_status <> 'PAID' THEN
        RAISE EXCEPTION 'Order must be settled before completion'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_order_transition
BEFORE INSERT OR UPDATE ON selling.orders
FOR EACH ROW
EXECUTE FUNCTION selling.validate_order_transition();

-- ==========================================
-- KITCHEN STATE TRANSITIONS
-- ==========================================

CREATE FUNCTION kitchen.validate_preparation_transition()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'QUEUED' THEN
            RAISE EXCEPTION 'Kitchen work must start queued'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'QUEUED'
         AND NEW.status IN ('PREPARING','CANCELLED'))
        OR
        (OLD.status = 'PREPARING'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status = 'SERVED')
    ) THEN
        RAISE EXCEPTION 'Invalid kitchen state transition'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER kitchen_ticket_transition
BEFORE INSERT OR UPDATE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION kitchen.validate_preparation_transition();

CREATE TRIGGER kitchen_ticket_item_transition
BEFORE INSERT OR UPDATE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION kitchen.validate_preparation_transition();

-- ==========================================
-- FINALIZED BILL PROTECTION
-- ==========================================

CREATE FUNCTION billing.protect_bill()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN
            RAISE EXCEPTION 'Bill must start as draft'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF OLD.status IN ('FINALIZED','VOIDED') THEN
        RAISE EXCEPTION 'Finalized bill is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    IF NEW.status = 'FINALIZED' THEN
        IF NOT EXISTS (
            SELECT 1 FROM billing.bill_lines
            WHERE company_id = NEW.company_id
              AND branch_id = NEW.branch_id
              AND bill_id = NEW.id
        ) THEN
            RAISE EXCEPTION 'Cannot finalize empty bill'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_bill_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bills
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill();

CREATE FUNCTION billing.protect_bill_children()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target_company UUID;
    target_branch UUID;
    target_bill UUID;
    bill_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target_company := OLD.company_id;
        target_branch := OLD.branch_id;
        target_bill := OLD.bill_id;
    ELSE
        target_company := NEW.company_id;
        target_branch := NEW.branch_id;
        target_bill := NEW.bill_id;
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.company_id,NEW.branch_id,NEW.bill_id
    ) IS DISTINCT FROM (
        OLD.company_id,OLD.branch_id,OLD.bill_id
    ) THEN
        RAISE EXCEPTION 'Bill child identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT status INTO bill_state
    FROM billing.bills
    WHERE company_id = target_company
      AND branch_id = target_branch
      AND id = target_bill
    FOR UPDATE;

    IF bill_state IS DISTINCT FROM 'DRAFT' THEN
        RAISE EXCEPTION 'Only draft bills may be edited'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_line_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_lines
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

CREATE TRIGGER billing_tax_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_taxes
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

CREATE TRIGGER billing_adjustment_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_adjustments
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

-- ==========================================
-- PAYMENT AND REFUND LIMITS
-- ==========================================

CREATE FUNCTION payments.validate_confirmation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    attempt_state TEXT;
    attempt_amount BIGINT;
    bill_state TEXT;
BEGIN
    SELECT a.status,a.amount_minor,b.status
    INTO attempt_state,attempt_amount,bill_state
    FROM payments.payment_attempts a
    JOIN billing.bills b
      ON b.company_id = a.company_id
     AND b.branch_id = a.branch_id
     AND b.id = a.bill_id
    WHERE a.company_id = NEW.company_id
      AND a.branch_id = NEW.branch_id
      AND a.id = NEW.attempt_id
    FOR UPDATE OF a,b;

    IF attempt_state IS DISTINCT FROM 'CONFIRMED'
       OR attempt_amount IS DISTINCT FROM NEW.amount_minor
       OR bill_state IS DISTINCT FROM 'FINALIZED' THEN
        RAISE EXCEPTION 'Invalid payment confirmation'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_confirmation_validation
BEFORE INSERT ON payments.payments
FOR EACH ROW
EXECUTE FUNCTION payments.validate_confirmation();

CREATE FUNCTION payments.validate_allocation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    payment_amount BIGINT;
    bill_amount BIGINT;
    bill_state TEXT;
    payment_allocated NUMERIC;
    bill_allocated NUMERIC;
    intended_bill UUID;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    SELECT p.amount_minor,a.bill_id
    INTO payment_amount,intended_bill
    FROM payments.payments p
    JOIN payments.payment_attempts a
      ON a.company_id = p.company_id
     AND a.branch_id = p.branch_id
     AND a.id = p.attempt_id
    WHERE p.company_id = NEW.company_id
      AND p.branch_id = NEW.branch_id
      AND p.id = NEW.payment_id
    FOR UPDATE OF p;

    SELECT total_minor,status
    INTO bill_amount,bill_state
    FROM billing.bills
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.bill_id
    FOR UPDATE;

    IF bill_state IS DISTINCT FROM 'FINALIZED'
       OR intended_bill IS DISTINCT FROM NEW.bill_id
       OR payment_amount IS NULL THEN
        RAISE EXCEPTION 'Invalid allocation target'
            USING ERRCODE = '23514';
    END IF;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO payment_allocated
    FROM payments.payment_allocations
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND payment_id = NEW.payment_id;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO bill_allocated
    FROM payments.payment_allocations
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND bill_id = NEW.bill_id;

    IF payment_allocated + NEW.amount_minor > payment_amount
       OR bill_allocated + NEW.amount_minor > bill_amount THEN
        RAISE EXCEPTION 'Payment allocation exceeds allowed amount'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_allocation_validation
BEFORE INSERT ON payments.payment_allocations
FOR EACH ROW
EXECUTE FUNCTION payments.validate_allocation();

CREATE FUNCTION payments.validate_refund_limit()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    original_amount BIGINT;
    reserved_amount NUMERIC;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' AND NEW.status <> 'PENDING' THEN
        RAISE EXCEPTION 'Refund must start pending'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status IN ('CONFIRMED','FAILED') THEN
            RAISE EXCEPTION 'Terminal refund is immutable'
                USING ERRCODE = '23514';
        END IF;

        IF (
            to_jsonb(NEW)
            - ARRAY['status','provider_reference','confirmed_at']
        ) IS DISTINCT FROM (
            to_jsonb(OLD)
            - ARRAY['status','provider_reference','confirmed_at']
        ) THEN
            RAISE EXCEPTION 'Refund identity is immutable'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    SELECT amount_minor INTO original_amount
    FROM payments.payments
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.payment_id
    FOR UPDATE;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO reserved_amount
    FROM payments.refunds
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND payment_id = NEW.payment_id
      AND id <> NEW.id
      AND status IN ('PENDING','UNKNOWN','CONFIRMED');

    IF original_amount IS NULL OR (
        NEW.status IN ('PENDING','UNKNOWN','CONFIRMED')
        AND reserved_amount + NEW.amount_minor > original_amount
    ) THEN
        RAISE EXCEPTION 'Refund exceeds eligible payment amount'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_refund_limit
BEFORE INSERT OR UPDATE ON payments.refunds
FOR EACH ROW
EXECUTE FUNCTION payments.validate_refund_limit();

CREATE TRIGGER payment_refund_no_delete
BEFORE DELETE ON payments.refunds
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- ==========================================
-- DENY RUNTIME ACCESS UNTIL API REVIEW
-- ==========================================

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- ==========================================
-- PHASE 4 FINAL RESTRICTED FOUNDATION
-- ==========================================

CREATE FUNCTION selling.protect_order_item()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    parent_state TEXT;
    settlement_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Order items cannot be deleted'
            USING ERRCODE = '23514';
    END IF;

    SELECT status,payment_status
    INTO parent_state,settlement_state
    FROM selling.orders
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.order_id
    FOR UPDATE;

    IF parent_state IS NULL
       OR parent_state IN ('COMPLETED','CANCELLED')
       OR settlement_state <> 'UNPAID' THEN
        RAISE EXCEPTION 'Order is not editable'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN
            RAISE EXCEPTION 'Item must start draft'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF (
        NEW.id,NEW.company_id,NEW.branch_id,NEW.order_id
    ) IS DISTINCT FROM (
        OLD.id,OLD.company_id,OLD.branch_id,OLD.order_id
    ) THEN
        RAISE EXCEPTION 'Item identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status <> 'DRAFT' AND (
        to_jsonb(NEW) - ARRAY['status','version']
    ) IS DISTINCT FROM (
        to_jsonb(OLD) - ARRAY['status','version']
    ) THEN
        RAISE EXCEPTION 'Sent item snapshot is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> OLD.status AND NOT (
        (OLD.status = 'DRAFT'
         AND NEW.status IN ('SENT','CANCELLED'))
        OR
        (OLD.status = 'SENT'
         AND NEW.status = 'PREPARING')
        OR
        (OLD.status = 'PREPARING'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status = 'SERVED')
    ) THEN
        RAISE EXCEPTION 'Invalid item transition'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_item_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_items
FOR EACH ROW
EXECUTE FUNCTION selling.protect_order_item();

-- Protect modifiers and taxes after kitchen dispatch.

CREATE FUNCTION selling.protect_item_children()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target RECORD;
    item_state TEXT;
    parent_state TEXT;
    settlement_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target := OLD;
    ELSE
        target := NEW;
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.company_id,NEW.branch_id,NEW.order_item_id
    ) IS DISTINCT FROM (
        OLD.company_id,OLD.branch_id,OLD.order_item_id
    ) THEN
        RAISE EXCEPTION 'Item child identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT i.status,o.status,o.payment_status
    INTO item_state,parent_state,settlement_state
    FROM selling.order_items i
    JOIN selling.orders o
      ON o.company_id = i.company_id
     AND o.branch_id = i.branch_id
     AND o.id = i.order_id
    WHERE i.company_id = target.company_id
      AND i.branch_id = target.branch_id
      AND i.id = target.order_item_id
    FOR UPDATE OF i,o;

    IF item_state IS DISTINCT FROM 'DRAFT'
       OR parent_state IN ('COMPLETED','CANCELLED')
       OR settlement_state IS DISTINCT FROM 'UNPAID' THEN
        RAISE EXCEPTION 'Item snapshot is locked'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_modifier_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_item_modifiers
FOR EACH ROW
EXECUTE FUNCTION selling.protect_item_children();

CREATE TRIGGER selling_tax_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_item_taxes
FOR EACH ROW
EXECUTE FUNCTION selling.protect_item_children();

-- Prevent billing more than the ordered quantity.

CREATE FUNCTION billing.validate_line_quantity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    ordered_quantity NUMERIC;
    billed_quantity NUMERIC;
    item_state TEXT;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.id,NEW.company_id,NEW.branch_id,
        NEW.bill_id,NEW.order_id,NEW.order_item_id
    ) IS DISTINCT FROM (
        OLD.id,OLD.company_id,OLD.branch_id,
        OLD.bill_id,OLD.order_id,OLD.order_item_id
    ) THEN
        RAISE EXCEPTION 'Bill line identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT quantity,status
    INTO ordered_quantity,item_state
    FROM selling.order_items
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND order_id = NEW.order_id
      AND id = NEW.order_item_id
    FOR UPDATE;

    IF ordered_quantity IS NULL
       OR item_state IN ('DRAFT','CANCELLED') THEN
        RAISE EXCEPTION 'Order item is not billable'
            USING ERRCODE = '23514';
    END IF;

    SELECT COALESCE(SUM(l.quantity),0)
    INTO billed_quantity
    FROM billing.bill_lines l
    JOIN billing.bills b
      ON b.company_id = l.company_id
     AND b.branch_id = l.branch_id
     AND b.id = l.bill_id
    WHERE l.company_id = NEW.company_id
      AND l.branch_id = NEW.branch_id
      AND l.order_item_id = NEW.order_item_id
      AND l.id <> NEW.id
      AND b.status IN ('DRAFT','FINALIZED');

    IF billed_quantity + NEW.quantity > ordered_quantity THEN
        RAISE EXCEPTION 'Billed quantity exceeds order quantity'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_quantity_validation
BEFORE INSERT OR UPDATE ON billing.bill_lines
FOR EACH ROW
EXECUTE FUNCTION billing.validate_line_quantity();

-- Payment attempt lifecycle and immutable identity.

CREATE FUNCTION payments.protect_attempt()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'PENDING' THEN
            RAISE EXCEPTION 'Payment attempt must start pending'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF OLD.status IN ('CONFIRMED','FAILED','CANCELLED') THEN
        RAISE EXCEPTION 'Terminal payment attempt is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF (
        to_jsonb(NEW)
        - ARRAY['status','provider_reference','updated_at']
    ) IS DISTINCT FROM (
        to_jsonb(OLD)
        - ARRAY['status','provider_reference','updated_at']
    ) THEN
        RAISE EXCEPTION 'Payment attempt identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status = 'UNKNOWN'
       AND NEW.status NOT IN ('UNKNOWN','CONFIRMED','FAILED') THEN
        RAISE EXCEPTION 'Unknown payment requires reconciliation'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_attempt_protection
BEFORE INSERT OR UPDATE ON payments.payment_attempts
FOR EACH ROW
EXECUTE FUNCTION payments.protect_attempt();

CREATE TRIGGER payment_attempt_no_delete
BEFORE DELETE ON payments.payment_attempts
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- Protect dispatched kitchen snapshots.

CREATE FUNCTION kitchen.protect_dispatch_identity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF (
        to_jsonb(NEW) - ARRAY['status','version','updated_at']
    ) IS DISTINCT FROM (
        to_jsonb(OLD) - ARRAY['status','version','updated_at']
    ) THEN
        RAISE EXCEPTION 'Kitchen dispatch identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER kitchen_ticket_identity
BEFORE UPDATE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION kitchen.protect_dispatch_identity();

CREATE TRIGGER kitchen_ticket_item_identity
BEFORE UPDATE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION kitchen.protect_dispatch_identity();

CREATE TRIGGER kitchen_ticket_no_delete
BEFORE DELETE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER kitchen_ticket_item_no_delete
BEFORE DELETE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- Branch currency validation.

CREATE FUNCTION selling.validate_branch_currency()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    branch_currency TEXT;
BEGIN
    SELECT currency_code INTO branch_currency
    FROM organization.branches
    WHERE company_id = NEW.company_id
      AND id = NEW.branch_id;

    IF branch_currency IS DISTINCT FROM NEW.currency_code THEN
        RAISE EXCEPTION 'Branch currency mismatch'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_branch_currency
BEFORE INSERT ON selling.orders
FOR EACH ROW
EXECUTE FUNCTION selling.validate_branch_currency();

CREATE TRIGGER pos_branch_currency
BEFORE INSERT ON pos.shifts
FOR EACH ROW
EXECUTE FUNCTION selling.validate_branch_currency();

-- Prevent multiple active memberships during transfers.
-- Full transfer engine will be implemented in the API batch.

CREATE INDEX dining_members_active_session_idx
ON dining.table_session_members(
    company_id,branch_id,session_id
)
WHERE released_at IS NULL;

CREATE INDEX selling_order_items_status_idx
ON selling.order_items(
    company_id,branch_id,order_id,status
);

CREATE INDEX payments_attempt_status_idx
ON payments.payment_attempts(
    company_id,branch_id,status,created_at
);

-- Runtime access remains disabled.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

ALTER TABLE selling.order_item_taxes
ADD CONSTRAINT selling_item_tax_rule_fk
FOREIGN KEY (company_id,tax_rule_id)
REFERENCES configuration.tax_rules(company_id,id);

ALTER TABLE billing.bill_taxes
ADD CONSTRAINT billing_tax_rule_fk
FOREIGN KEY (company_id,tax_rule_id)
REFERENCES configuration.tax_rules(company_id,id);

ALTER TABLE pos.terminals
ADD CONSTRAINT pos_terminal_device_fk
FOREIGN KEY (company_id,branch_id,device_id)
REFERENCES identity.devices(company_id,branch_id,id);

CREATE UNIQUE INDEX pos_unique_registered_device
ON pos.terminals(company_id,branch_id,device_id)
WHERE device_id IS NOT NULL;

-- Keep the restricted foundation inaccessible
-- until individual API permissions are reviewed.

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;