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