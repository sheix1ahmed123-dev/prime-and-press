\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 36 THEN
        RAISE EXCEPTION 'Incorrect migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('branch_network','production','hospitality')
    ) THEN
        RAISE EXCEPTION 'Phase 9 schemas already exist';
    END IF;
END;
$$;

SET LOCAL ROLE prime_press_owner;

CREATE SCHEMA branch_network;

CREATE SCHEMA production;

CREATE SCHEMA hospitality;

CREATE TABLE branch_network.branch_groups (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    code varchar(40) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,code)
);

CREATE INDEX branch_groups_scope_idx ON branch_network.branch_groups(company_id,created_at DESC,id);

CREATE TABLE branch_network.branch_group_members (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    group_id uuid NOT NULL,
effective_from date NOT NULL,
effective_to date,
CHECK (effective_to IS NULL OR effective_to > effective_from),
UNIQUE (company_id,group_id,branch_id,effective_from),
FOREIGN KEY (company_id,group_id)
    REFERENCES branch_network.branch_groups(company_id,id)
);

CREATE INDEX branch_group_members_scope_idx ON branch_network.branch_group_members(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.branch_policy_versions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    policy_code varchar(60) NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
policy_data jsonb NOT NULL CHECK (jsonb_typeof(policy_data) = 'object'),
effective_from timestamptz NOT NULL,
effective_to timestamptz,
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','PUBLISHED','RETIRED')),
CHECK (effective_to IS NULL OR effective_to > effective_from),
UNIQUE (company_id,policy_code,version_number)
);

CREATE INDEX branch_policy_versions_scope_idx ON branch_network.branch_policy_versions(company_id,created_at DESC,id);

CREATE TABLE branch_network.branch_policy_assignments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    policy_version_id uuid NOT NULL,
effective_from timestamptz NOT NULL,
effective_to timestamptz,
CHECK (effective_to IS NULL OR effective_to > effective_from),
UNIQUE (company_id,branch_id,policy_version_id,effective_from),
FOREIGN KEY (company_id,policy_version_id)
    REFERENCES branch_network.branch_policy_versions(company_id,id)
);

CREATE INDEX branch_policy_assignments_scope_idx ON branch_network.branch_policy_assignments(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.franchise_partners (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    partner_code varchar(40) NOT NULL,
legal_name varchar(200) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','SUSPENDED')),
UNIQUE (company_id,partner_code)
);

CREATE INDEX franchise_partners_scope_idx ON branch_network.franchise_partners(company_id,created_at DESC,id);

CREATE TABLE branch_network.franchise_agreements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    partner_id uuid NOT NULL,
agreement_number varchar(60) NOT NULL,
starts_on date NOT NULL,
ends_on date NOT NULL,
currency_code varchar(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','EXPIRED','TERMINATED')),
CHECK (ends_on > starts_on),
UNIQUE (company_id,agreement_number),
UNIQUE (company_id,branch_id,id,currency_code),
FOREIGN KEY (company_id,partner_id)
    REFERENCES branch_network.franchise_partners(company_id,id)
);

CREATE INDEX franchise_agreements_scope_idx ON branch_network.franchise_agreements(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.franchise_fee_rules (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    agreement_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
fee_type varchar(20) NOT NULL CHECK (fee_type IN ('FIXED','PERCENTAGE')),
fixed_minor bigint,
rate_bps integer,
effective_from date NOT NULL,
effective_to date,
CHECK (effective_to IS NULL OR effective_to > effective_from),
CHECK (
    (fee_type = 'FIXED' AND fixed_minor IS NOT NULL
     AND fixed_minor >= 0 AND rate_bps IS NULL)
    OR
    (fee_type = 'PERCENTAGE' AND rate_bps IS NOT NULL
     AND rate_bps BETWEEN 0 AND 10000 AND fixed_minor IS NULL)
),
FOREIGN KEY (company_id,branch_id,agreement_id,currency_code)
    REFERENCES branch_network.franchise_agreements(company_id,branch_id,id,currency_code)
);

CREATE INDEX franchise_fee_rules_scope_idx ON branch_network.franchise_fee_rules(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.franchise_statements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    agreement_id uuid NOT NULL,
period_start date NOT NULL,
period_end date NOT NULL,
currency_code varchar(3) NOT NULL,
sales_minor bigint NOT NULL CHECK (sales_minor >= 0),
fee_minor bigint NOT NULL CHECK (fee_minor >= 0),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','POSTED','REVERSED')),
CHECK (period_end > period_start),
UNIQUE (company_id,branch_id,agreement_id,period_start,period_end),
FOREIGN KEY (company_id,branch_id,agreement_id,currency_code)
    REFERENCES branch_network.franchise_agreements(company_id,branch_id,id,currency_code)
);

CREATE INDEX franchise_statements_scope_idx ON branch_network.franchise_statements(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.branch_performance_snapshots (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    business_date date NOT NULL,
currency_code varchar(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
sales_minor bigint NOT NULL CHECK (sales_minor >= 0),
refund_minor bigint NOT NULL CHECK (refund_minor >= 0),
order_count bigint NOT NULL CHECK (order_count >= 0),
source_version bigint NOT NULL CHECK (source_version > 0),
UNIQUE (company_id,branch_id,business_date,currency_code,source_version)
);

CREATE INDEX branch_performance_snapshots_scope_idx ON branch_network.branch_performance_snapshots(company_id,branch_id,created_at DESC,id);

CREATE TABLE branch_network.branch_configuration_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    event_id uuid NOT NULL,
configuration_key varchar(100) NOT NULL,
previous_value jsonb,
new_value jsonb,
reason varchar(500) NOT NULL,
UNIQUE (company_id,event_id)
);

CREATE INDEX branch_configuration_history_scope_idx ON branch_network.branch_configuration_history(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_facilities (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    code varchar(40) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX production_facilities_scope_idx ON production.production_facilities(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    facility_id uuid NOT NULL,
code varchar(40) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','MAINTENANCE')),
UNIQUE (company_id,branch_id,facility_id,code),
UNIQUE (company_id,branch_id,facility_id,id),
FOREIGN KEY (company_id,branch_id,facility_id)
    REFERENCES production.production_facilities(company_id,branch_id,id)
);

CREATE INDEX production_lines_scope_idx ON production.production_lines(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_plans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    facility_id uuid NOT NULL,
plan_number varchar(60) NOT NULL,
business_date date NOT NULL,
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','IN_PROGRESS','COMPLETED','CANCELLED')),
UNIQUE (company_id,branch_id,plan_number),
UNIQUE (company_id,branch_id,facility_id,id),
FOREIGN KEY (company_id,branch_id,facility_id)
    REFERENCES production.production_facilities(company_id,branch_id,id)
);

CREATE INDEX production_plans_scope_idx ON production.production_plans(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_plan_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    plan_id uuid NOT NULL,
recipe_version_id uuid NOT NULL,
planned_quantity numeric(20,6) NOT NULL CHECK (planned_quantity > 0),
unit_id uuid NOT NULL,
FOREIGN KEY (company_id,branch_id,plan_id)
    REFERENCES production.production_plans(company_id,branch_id,id)
);

CREATE INDEX production_plan_items_scope_idx ON production.production_plan_items(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_batches (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    facility_id uuid NOT NULL,
line_id uuid NOT NULL,
plan_id uuid NOT NULL,
batch_number varchar(60) NOT NULL,
recipe_version_id uuid NOT NULL,
planned_quantity numeric(20,6) NOT NULL CHECK (planned_quantity > 0),
actual_quantity numeric(20,6) CHECK (actual_quantity >= 0),
starts_at timestamptz,
completed_at timestamptz,
expires_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','IN_PROGRESS','QUARANTINED','COMPLETED','CANCELLED')),
CHECK (completed_at IS NULL OR (starts_at IS NOT NULL AND completed_at >= starts_at)),
CHECK (expires_at IS NULL OR (completed_at IS NOT NULL AND expires_at > completed_at)),
UNIQUE (company_id,branch_id,batch_number),
FOREIGN KEY (company_id,branch_id,facility_id,line_id)
    REFERENCES production.production_lines(company_id,branch_id,facility_id,id),
FOREIGN KEY (company_id,branch_id,facility_id,plan_id)
    REFERENCES production.production_plans(company_id,branch_id,facility_id,id)
);

CREATE INDEX production_batches_scope_idx ON production.production_batches(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.batch_ingredients (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
ingredient_id uuid NOT NULL,
unit_id uuid NOT NULL,
planned_quantity numeric(20,6) NOT NULL CHECK (planned_quantity > 0),
consumed_quantity numeric(20,6) NOT NULL DEFAULT 0 CHECK (consumed_quantity >= 0),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX batch_ingredients_scope_idx ON production.batch_ingredients(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.batch_outputs (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
ingredient_id uuid NOT NULL,
unit_id uuid NOT NULL,
quantity numeric(20,6) NOT NULL CHECK (quantity > 0),
lot_number varchar(80) NOT NULL,
expires_at timestamptz,
UNIQUE (company_id,branch_id,ingredient_id,lot_number),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX batch_outputs_scope_idx ON production.batch_outputs(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.batch_wastage (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
ingredient_id uuid NOT NULL,
unit_id uuid NOT NULL,
quantity numeric(20,6) NOT NULL CHECK (quantity > 0),
reason varchar(500) NOT NULL,
event_id uuid NOT NULL,
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX batch_wastage_scope_idx ON production.batch_wastage(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.batch_quality_checks (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
check_code varchar(60) NOT NULL,
result varchar(20) NOT NULL CHECK (result IN ('PASS','FAIL','PENDING')),
checked_at timestamptz,
notes varchar(1000),
CHECK (result = 'PENDING' OR checked_at IS NOT NULL),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX batch_quality_checks_scope_idx ON production.batch_quality_checks(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.batch_status_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
previous_status varchar(20),
new_status varchar(20) NOT NULL,
event_id uuid NOT NULL,
reason varchar(500),
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX batch_status_history_scope_idx ON production.batch_status_history(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_stock_events (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
event_id uuid NOT NULL,
movement_id uuid,
event_type varchar(20) NOT NULL
    CHECK (event_type IN ('CONSUMPTION','OUTPUT','WASTAGE','REVERSAL')),
status varchar(20) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','POSTED','FAILED')),
CHECK (status <> 'POSTED' OR movement_id IS NOT NULL),
UNIQUE (company_id,event_id),
UNIQUE (company_id,movement_id),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX production_stock_events_scope_idx ON production.production_stock_events(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.distribution_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    destination_branch_id uuid NOT NULL,
request_number varchar(60) NOT NULL,
required_on date NOT NULL,
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','DISPATCHED','RECEIVED','CANCELLED')),
CHECK (destination_branch_id <> branch_id),
UNIQUE (company_id,branch_id,request_number),
FOREIGN KEY (company_id,destination_branch_id)
    REFERENCES organization.branches(company_id,id)
);

CREATE INDEX distribution_requests_scope_idx ON production.distribution_requests(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.distribution_request_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    request_id uuid NOT NULL,
batch_output_id uuid NOT NULL,
requested_quantity numeric(20,6) NOT NULL CHECK (requested_quantity > 0),
dispatched_quantity numeric(20,6) NOT NULL DEFAULT 0,
received_quantity numeric(20,6) NOT NULL DEFAULT 0,
CHECK (dispatched_quantity BETWEEN 0 AND requested_quantity),
CHECK (received_quantity BETWEEN 0 AND dispatched_quantity),
UNIQUE (company_id,branch_id,request_id,batch_output_id),
FOREIGN KEY (company_id,branch_id,request_id)
    REFERENCES production.distribution_requests(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,batch_output_id)
    REFERENCES production.batch_outputs(company_id,branch_id,id)
);

CREATE INDEX distribution_request_lines_scope_idx ON production.distribution_request_lines(company_id,branch_id,created_at DESC,id);

CREATE TABLE production.production_cost_snapshots (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    batch_id uuid NOT NULL,
currency_code varchar(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
material_minor bigint NOT NULL CHECK (material_minor >= 0),
labor_minor bigint NOT NULL CHECK (labor_minor >= 0),
overhead_minor bigint NOT NULL CHECK (overhead_minor >= 0),
total_minor bigint NOT NULL CHECK (total_minor >= 0),
CHECK (total_minor = material_minor + labor_minor + overhead_minor),
UNIQUE (company_id,branch_id,batch_id),
FOREIGN KEY (company_id,branch_id,batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id)
);

CREATE INDEX production_cost_snapshots_scope_idx ON production.production_cost_snapshots(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.hotel_properties (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    code varchar(40) NOT NULL,
name varchar(160) NOT NULL,
timezone varchar(80) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX hotel_properties_scope_idx ON hospitality.hotel_properties(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.room_types (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
code varchar(40) NOT NULL,
name varchar(100) NOT NULL,
capacity integer NOT NULL CHECK (capacity > 0),
UNIQUE (company_id,branch_id,property_id,code),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id)
    REFERENCES hospitality.hotel_properties(company_id,branch_id,id)
);

CREATE INDEX room_types_scope_idx ON hospitality.room_types(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.hotel_rooms (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
room_type_id uuid NOT NULL,
room_number varchar(30) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','MAINTENANCE')),
UNIQUE (company_id,branch_id,property_id,room_number),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,room_type_id)
    REFERENCES hospitality.room_types(company_id,branch_id,property_id,id)
);

CREATE INDEX hotel_rooms_scope_idx ON hospitality.hotel_rooms(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.pms_connections (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
provider_code varchar(60) NOT NULL,
connection_name varchar(120) NOT NULL,
secret_reference varchar(200),
status varchar(20) NOT NULL DEFAULT 'DISABLED'
    CHECK (status IN ('DISABLED','UNVERIFIED','VERIFIED','SUSPENDED')),
UNIQUE (company_id,branch_id,property_id,connection_name),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id)
    REFERENCES hospitality.hotel_properties(company_id,branch_id,id)
);

CREATE INDEX pms_connections_scope_idx ON hospitality.pms_connections(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.guest_stays (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
room_id uuid NOT NULL,
connection_id uuid,
external_stay_reference varchar(200),
customer_id uuid,
check_in_at timestamptz NOT NULL,
check_out_at timestamptz NOT NULL,
guest_count integer NOT NULL CHECK (guest_count > 0),
status varchar(20) NOT NULL DEFAULT 'EXPECTED'
    CHECK (status IN ('EXPECTED','CHECKED_IN','CHECKED_OUT','CANCELLED')),
CHECK (check_out_at > check_in_at),
CHECK ((connection_id IS NULL) = (external_stay_reference IS NULL)),
UNIQUE (company_id,branch_id,connection_id,external_stay_reference),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,room_id)
    REFERENCES hospitality.hotel_rooms(company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,connection_id)
    REFERENCES hospitality.pms_connections(company_id,branch_id,property_id,id)
);

CREATE INDEX guest_stays_scope_idx ON hospitality.guest_stays(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.guest_stay_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    stay_id uuid NOT NULL,
event_id uuid NOT NULL,
event_type varchar(60) NOT NULL,
occurred_at timestamptz NOT NULL,
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,stay_id)
    REFERENCES hospitality.guest_stays(company_id,branch_id,id)
);

CREATE INDEX guest_stay_history_scope_idx ON hospitality.guest_stay_history(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.meal_plans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
code varchar(40) NOT NULL,
name varchar(120) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,property_id,code),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id)
    REFERENCES hospitality.hotel_properties(company_id,branch_id,id)
);

CREATE INDEX meal_plans_scope_idx ON hospitality.meal_plans(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.meal_plan_entitlements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    meal_plan_id uuid NOT NULL,
meal_type varchar(20) NOT NULL
    CHECK (meal_type IN ('BREAKFAST','LUNCH','DINNER','SNACK')),
daily_quantity integer NOT NULL CHECK (daily_quantity > 0),
UNIQUE (company_id,branch_id,meal_plan_id,meal_type),
FOREIGN KEY (company_id,branch_id,meal_plan_id)
    REFERENCES hospitality.meal_plans(company_id,branch_id,id)
);

CREATE INDEX meal_plan_entitlements_scope_idx ON hospitality.meal_plan_entitlements(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.stay_meal_plans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
stay_id uuid NOT NULL,
meal_plan_id uuid NOT NULL,
starts_on date NOT NULL,
ends_on date NOT NULL,
CHECK (ends_on > starts_on),
UNIQUE (company_id,branch_id,stay_id,meal_plan_id,starts_on),
FOREIGN KEY (company_id,branch_id,property_id,stay_id)
    REFERENCES hospitality.guest_stays(company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,meal_plan_id)
    REFERENCES hospitality.meal_plans(company_id,branch_id,property_id,id)
);

CREATE INDEX stay_meal_plans_scope_idx ON hospitality.stay_meal_plans(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.room_service_orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
stay_id uuid NOT NULL,
order_id uuid NOT NULL,
request_id uuid NOT NULL,
status varchar(20) NOT NULL DEFAULT 'REQUESTED'
    CHECK (status IN ('REQUESTED','ACCEPTED','PREPARING','DELIVERED','CANCELLED')),
UNIQUE (company_id,request_id),
UNIQUE (company_id,branch_id,order_id),
UNIQUE (company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,stay_id)
    REFERENCES hospitality.guest_stays(company_id,branch_id,property_id,id)
);

CREATE INDEX room_service_orders_scope_idx ON hospitality.room_service_orders(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.folio_posting_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    property_id uuid NOT NULL,
room_service_order_id uuid NOT NULL,
connection_id uuid NOT NULL,
bill_id uuid NOT NULL,
idempotency_key uuid NOT NULL,
currency_code varchar(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
amount_minor bigint NOT NULL CHECK (amount_minor > 0),
external_folio_reference varchar(200),
provider_confirmation_reference varchar(200),
confirmed_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','PROCESSING','CONFIRMED','FAILED','UNKNOWN','REVERSED')),
CHECK (
    status <> 'CONFIRMED'
    OR (
        provider_confirmation_reference IS NOT NULL
        AND confirmed_at IS NOT NULL
        AND external_folio_reference IS NOT NULL
    )
),
UNIQUE (company_id,idempotency_key),
UNIQUE (company_id,branch_id,connection_id,provider_confirmation_reference),
FOREIGN KEY (company_id,branch_id,property_id,room_service_order_id)
    REFERENCES hospitality.room_service_orders(company_id,branch_id,property_id,id),
FOREIGN KEY (company_id,branch_id,property_id,connection_id)
    REFERENCES hospitality.pms_connections(company_id,branch_id,property_id,id)
);

CREATE INDEX folio_posting_requests_scope_idx ON hospitality.folio_posting_requests(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.folio_posting_attempts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    posting_request_id uuid NOT NULL,
attempt_number integer NOT NULL CHECK (attempt_number > 0),
outcome varchar(20) NOT NULL
    CHECK (outcome IN ('CONFIRMED','REJECTED','TIMEOUT','UNKNOWN')),
provider_status_code varchar(60),
occurred_at timestamptz NOT NULL,
UNIQUE (company_id,branch_id,posting_request_id,attempt_number),
FOREIGN KEY (company_id,branch_id,posting_request_id)
    REFERENCES hospitality.folio_posting_requests(company_id,branch_id,id)
);

CREATE INDEX folio_posting_attempts_scope_idx ON hospitality.folio_posting_attempts(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.folio_reconciliations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    posting_request_id uuid NOT NULL,
currency_code varchar(3) NOT NULL CHECK (currency_code ~ '^[A-Z]{3}$'),
local_minor bigint NOT NULL CHECK (local_minor >= 0),
provider_minor bigint NOT NULL CHECK (provider_minor >= 0),
difference_minor bigint NOT NULL,
status varchar(20) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','MATCHED','MISMATCH','REVIEWED')),
CHECK (difference_minor = local_minor - provider_minor),
CHECK (status <> 'MATCHED' OR difference_minor = 0),
FOREIGN KEY (company_id,branch_id,posting_request_id)
    REFERENCES hospitality.folio_posting_requests(company_id,branch_id,id)
);

CREATE INDEX folio_reconciliations_scope_idx ON hospitality.folio_reconciliations(company_id,branch_id,created_at DESC,id);

CREATE TABLE hospitality.pms_sync_checkpoints (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    connection_id uuid NOT NULL,
stream_code varchar(60) NOT NULL,
cursor_value varchar(500),
last_success_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'DISABLED'
    CHECK (status IN ('DISABLED','READY','FAILED')),
UNIQUE (company_id,branch_id,connection_id,stream_code),
FOREIGN KEY (company_id,branch_id,connection_id)
    REFERENCES hospitality.pms_connections(company_id,branch_id,id)
);

CREATE INDEX pms_sync_checkpoints_scope_idx ON hospitality.pms_sync_checkpoints(company_id,branch_id,created_at DESC,id);

-- Resolve external foreign keys against actual
-- database metadata. Fail closed on incompatible keys.

DO $$
DECLARE
    item record;
    target regclass;
    source regclass;
    target_columns text[];
BEGIN
    FOR item IN
        SELECT * FROM (VALUES
            ('production.production_plan_items','recipe_version_id','recipes.recipe_versions',false),
            ('production.production_plan_items','unit_id','inventory.units',false),
            ('production.production_batches','recipe_version_id','recipes.recipe_versions',false),
            ('production.batch_ingredients','ingredient_id','inventory.ingredients',false),
            ('production.batch_ingredients','unit_id','inventory.units',false),
            ('production.batch_outputs','ingredient_id','inventory.ingredients',false),
            ('production.batch_outputs','unit_id','inventory.units',false),
            ('production.batch_wastage','ingredient_id','inventory.ingredients',false),
            ('production.batch_wastage','unit_id','inventory.units',false),
            ('production.production_stock_events','movement_id','inventory.stock_movements',true),
            ('hospitality.guest_stays','customer_id','crm.customers',false),
            ('hospitality.room_service_orders','order_id','selling.orders',true),
            ('hospitality.folio_posting_requests','bill_id','billing.bills',true)
        ) AS refs(source_name,source_column,target_name,branch_scoped)
    LOOP
        source := to_regclass(item.source_name);
        target := to_regclass(item.target_name);

        IF target IS NULL OR source IS NULL THEN
            RAISE EXCEPTION 'Missing dependency: %',item.target_name;
        END IF;

        target_columns := CASE
            WHEN item.branch_scoped
            THEN ARRAY['company_id','branch_id','id']
            ELSE ARRAY['company_id','id']
        END;

        IF NOT EXISTS (
            SELECT 1
            FROM pg_constraint c
            WHERE c.conrelid = target
              AND c.contype IN ('p','u')
              AND (
                SELECT array_agg(a.attname::text ORDER BY k.ordinality)
                FROM unnest(c.conkey) WITH ORDINALITY k(attnum,ordinality)
                JOIN pg_attribute a
                  ON a.attrelid = target AND a.attnum = k.attnum
              ) = target_columns
        ) THEN
            RAISE EXCEPTION 'Scoped dependency key missing: % (%)',
                item.target_name,target_columns;
        END IF;

        IF item.branch_scoped THEN
            EXECUTE format(
                'ALTER TABLE %s ADD FOREIGN KEY (company_id,branch_id,%I) REFERENCES %s(company_id,branch_id,id)',
                source,item.source_column,target
            );
        ELSE
            EXECUTE format(
                'ALTER TABLE %s ADD FOREIGN KEY (company_id,%I) REFERENCES %s(company_id,id)',
                source,item.source_column,target
            );
        END IF;
    END LOOP;

    RAISE NOTICE 'CROSS-MODULE FOREIGN KEYS: 13/13 PASS';
END;
$$;

CREATE FUNCTION branch_network.block_unverified_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Phase 9 operational writes are disabled'
        USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION branch_network.protect_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Immutable history cannot be modified'
        USING ERRCODE = '55000';
END;
$$;

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_groups FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_group_members FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_policy_versions FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_policy_assignments FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.franchise_partners FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.franchise_agreements FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.franchise_fee_rules FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.franchise_statements FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_performance_snapshots FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON branch_network.branch_configuration_history FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_facilities FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_lines FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_plans FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_plan_items FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_batches FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.batch_ingredients FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.batch_outputs FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.batch_wastage FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.batch_quality_checks FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.batch_status_history FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_stock_events FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.distribution_requests FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.distribution_request_lines FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON production.production_cost_snapshots FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.hotel_properties FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.room_types FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.hotel_rooms FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.pms_connections FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.guest_stays FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.guest_stay_history FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.meal_plans FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.meal_plan_entitlements FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.stay_meal_plans FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.room_service_orders FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.folio_posting_requests FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.folio_posting_attempts FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.folio_reconciliations FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER z_phase09_write_gate BEFORE INSERT OR UPDATE OR DELETE ON hospitality.pms_sync_checkpoints FOR EACH ROW EXECUTE FUNCTION branch_network.block_unverified_write();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON branch_network.branch_configuration_history FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON branch_network.branch_performance_snapshots FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON production.batch_status_history FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON production.batch_wastage FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON production.production_cost_snapshots FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON hospitality.guest_stay_history FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

CREATE TRIGGER a_phase09_immutable_history BEFORE UPDATE OR DELETE ON hospitality.folio_posting_attempts FOR EACH ROW EXECUTE FUNCTION branch_network.protect_history();

REVOKE ALL ON SCHEMA branch_network FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA branch_network FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA branch_network FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA production FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA production FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA production FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA hospitality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA hospitality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA hospitality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

INSERT INTO access.permissions (code,module_code,name,identity_domain,is_sensitive,requires_approval) VALUES
('branch_network.groups.read',2,'Read branch groups','STAFF',TRUE,FALSE),
('branch_network.policies.read',2,'Read branch policies','STAFF',TRUE,FALSE),
('branch_network.franchise.read',2,'Read franchise configuration','STAFF',TRUE,FALSE),
('branch_network.performance.read',2,'Read branch performance','STAFF',TRUE,FALSE),
('branch_network.policies.manage',2,'Manage branch policies','STAFF',TRUE,TRUE),
('production.configuration.read',10,'Read production configuration','STAFF',TRUE,FALSE),
('production.plans.read',10,'Read production plans','STAFF',TRUE,FALSE),
('production.batches.read',10,'Read production batches','STAFF',TRUE,FALSE),
('production.distribution.read',10,'Read production distribution','STAFF',TRUE,FALSE),
('production.batches.finalize',10,'Finalize production batches','STAFF',TRUE,TRUE),
('hospitality.properties.read',29,'Read hotel properties','STAFF',TRUE,FALSE),
('hospitality.rooms.read',29,'Read hotel rooms','STAFF',TRUE,FALSE),
('hospitality.stays.read',29,'Read restricted stay records','STAFF',TRUE,FALSE),
('hospitality.room_service.read',29,'Read room service records','STAFF',TRUE,FALSE),
('hospitality.reconciliation.read',29,'Read folio reconciliation','STAFF',TRUE,FALSE),
('hospitality.folio.post',29,'Post external folio charges','STAFF',TRUE,TRUE);


DO $$
DECLARE
    item record;
    role_name text;
    actual_tables integer;
BEGIN
    SELECT count(*) INTO actual_tables
    FROM pg_tables
    WHERE schemaname IN ('branch_network','production','hospitality');

    IF actual_tables <> 38 THEN
        RAISE EXCEPTION 'Expected 38 tables, got %',actual_tables;
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN ('branch_network','production','hospitality')
          AND t.tgname = 'z_phase09_write_gate'
          AND t.tgenabled = 'O'
    ) <> 38 THEN
        RAISE EXCEPTION 'Missing write gates';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN ('branch_network','production','hospitality')
          AND t.tgname = 'a_phase09_immutable_history'
          AND t.tgenabled = 'O'
    ) <> 7 THEN
        RAISE EXCEPTION 'Missing immutable history protections';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN ('branch_network','production','hospitality')
    LOOP
        FOREACH role_name IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            IF has_table_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
            ) OR has_any_column_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'SELECT,INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION 'Unexpected runtime privilege';
            END IF;
        END LOOP;
    END LOOP;

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        CROSS JOIN unnest(ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]) AS roles(role_name)
        WHERE n.nspname IN ('branch_network','production','hospitality')
        AND has_function_privilege(roles.role_name,p.oid,'EXECUTE')
    ) THEN
        RAISE EXCEPTION 'Unexpected function privilege';
    END IF;

    RAISE NOTICE 'TABLE COUNT: 38/38 PASS';
    RAISE NOTICE 'WRITE GATES: 38/38 PASS';
    RAISE NOTICE 'IMMUTABLE HISTORY: 7/7 PASS';
    RAISE NOTICE 'DATABASE PRIVILEGES: PASS';
END;
$$;

-- Targeted behavioral tests using synthetic records.
DO $$
DECLARE
    cid uuid;
    bid uuid;
    facility uuid := gen_random_uuid();
    property uuid := gen_random_uuid();
    room_type uuid := gen_random_uuid();
    room uuid := gen_random_uuid();
    blocked boolean;
BEGIN
    SELECT company_id,id INTO STRICT cid,bid
    FROM organization.branches
    ORDER BY id LIMIT 1;

    blocked := false;

    BEGIN
        INSERT INTO branch_network.branch_groups(company_id,code,name)
        VALUES (cid,'P9-TEST','Synthetic group');
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Write gate failed';
    END IF;

    RAISE NOTICE 'BEHAVIOR 1 - WRITE GATE: PASS';

    ALTER TABLE production.production_facilities
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE production.production_lines
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_properties
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.room_types
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_rooms
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.guest_stays
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE branch_network.branch_configuration_history
        DISABLE TRIGGER z_phase09_write_gate;

    INSERT INTO production.production_facilities(
        id,company_id,branch_id,code,name
    ) VALUES (facility,cid,bid,'P9-FAC','Synthetic kitchen');

    INSERT INTO production.production_lines(
        company_id,branch_id,facility_id,code,name
    ) VALUES (cid,bid,facility,'P9-LINE','Synthetic line');

    blocked := false;

    BEGIN
        INSERT INTO production.production_lines(
            company_id,branch_id,facility_id,code,name
        ) VALUES (
            cid,bid,gen_random_uuid(),'P9-INVALID','Invalid line'
        );
    EXCEPTION WHEN foreign_key_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid facility accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 2 - FACILITY BINDING: PASS';

    INSERT INTO hospitality.hotel_properties(
        id,company_id,branch_id,code,name,timezone
    ) VALUES (
        property,cid,bid,'P9-HOTEL','Synthetic hotel','Asia/Karachi'
    );

    blocked := false;

    BEGIN
        INSERT INTO hospitality.room_types(
            company_id,branch_id,property_id,code,name,capacity
        ) VALUES (
            cid,bid,property,'P9-INVALID','Invalid capacity',0
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid room capacity accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 3 - POSITIVE CAPACITY: PASS';

    INSERT INTO hospitality.room_types(
        id,company_id,branch_id,property_id,code,name,capacity
    ) VALUES (
        room_type,cid,bid,property,'P9-ROOM','Synthetic type',2
    );

    INSERT INTO hospitality.hotel_rooms(
        id,company_id,branch_id,property_id,room_type_id,room_number
    ) VALUES (room,cid,bid,property,room_type,'P9-101');

    blocked := false;

    BEGIN
        INSERT INTO hospitality.hotel_rooms(
            company_id,branch_id,property_id,room_type_id,room_number
        ) VALUES (cid,bid,property,room_type,'P9-101');
    EXCEPTION WHEN unique_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Duplicate room accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 4 - ROOM UNIQUENESS: PASS';

    blocked := false;

    BEGIN
        INSERT INTO hospitality.guest_stays(
            company_id,branch_id,property_id,room_id,
            check_in_at,check_out_at,guest_count
        ) VALUES (
            cid,bid,property,room,
            now(),now()-interval '1 day',1
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid stay dates accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 5 - STAY DATE INTEGRITY: PASS';

    INSERT INTO branch_network.branch_configuration_history(
        company_id,branch_id,event_id,configuration_key,reason
    ) VALUES (
        cid,bid,gen_random_uuid(),'synthetic.test','Rehearsal'
    );

    blocked := false;

    BEGIN
        UPDATE branch_network.branch_configuration_history
        SET reason = 'Modified'
        WHERE company_id = cid
          AND configuration_key = 'synthetic.test';
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'History modification accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 6 - IMMUTABLE HISTORY: PASS';

    ALTER TABLE production.production_facilities
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE production.production_lines
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_properties
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.room_types
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_rooms
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.guest_stays
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE branch_network.branch_configuration_history
        ENABLE TRIGGER z_phase09_write_gate;

    RAISE NOTICE 'ESSENTIAL BEHAVIORAL CHECKS: 6/6 PASS';
END;
$$;

SELECT schemaname,count(*) AS tables
FROM pg_tables
WHERE schemaname IN ('branch_network','production','hospitality')
GROUP BY schemaname ORDER BY schemaname;

SELECT count(*) AS physical_constraints
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('branch_network','production','hospitality');

SELECT count(*) AS physical_indexes
FROM pg_indexes
WHERE schemaname IN ('branch_network','production','hospitality');

SELECT count(*) AS foreign_keys
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('branch_network','production','hospitality')
AND c.contype = 'f';

RESET ROLE;

ROLLBACK;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('branch_network','production','hospitality')
    ) THEN
        RAISE EXCEPTION 'Rollback verification failed';
    END IF;

    IF (
        SELECT count(*) FROM migration_control.applied_migrations
    ) <> 36 THEN
        RAISE EXCEPTION 'Migration ledger changed';
    END IF;

    RAISE NOTICE 'ROLLBACK VERIFIED: PASS';
END;
$$;
