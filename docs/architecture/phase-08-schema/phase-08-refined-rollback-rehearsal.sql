\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET LOCAL search_path = pg_catalog, public;

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*) FROM migration_control.applied_migrations
    ) <> 35 THEN
        RAISE EXCEPTION 'Incorrect migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) THEN
        RAISE EXCEPTION 'Phase 8 schema already exists';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_extension WHERE extname = 'btree_gist'
    ) THEN
        RAISE EXCEPTION 'Required extension unavailable';
    END IF;
END;
$$;

SET LOCAL ROLE prime_press_owner;

CREATE SCHEMA crm AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA crm FROM PUBLIC;

CREATE SCHEMA marketing AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA marketing FROM PUBLIC;

CREATE SCHEMA self_ordering AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA self_ordering FROM PUBLIC;

CREATE SCHEMA delivery AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA delivery FROM PUBLIC;

CREATE SCHEMA call_center AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA call_center FROM PUBLIC;

CREATE SCHEMA reservations AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA reservations FROM PUBLIC;

CREATE TABLE crm.customers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_number varchar(80) NOT NULL,
display_name varchar(150) NOT NULL,
email varchar(254),
normalized_email varchar(254),
phone varchar(32),
status text NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','ANONYMIZED')),
UNIQUE (company_id,customer_number),
CHECK (normalized_email IS NULL OR normalized_email = lower(trim(normalized_email)))
);

CREATE INDEX crm_customers_scope_idx ON crm.customers (company_id,created_at,id);

CREATE TABLE crm.customer_addresses (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
label varchar(80) NOT NULL,
address_line varchar(500) NOT NULL,
city varchar(100) NOT NULL,
country_code varchar(2) NOT NULL,
postal_code varchar(20),
latitude numeric(9,6) CHECK (latitude BETWEEN -90 AND 90),
longitude numeric(9,6) CHECK (longitude BETWEEN -180 AND 180),
is_active boolean NOT NULL DEFAULT true,
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
UNIQUE (company_id,customer_id,id)
);

CREATE INDEX crm_customer_addresses_scope_idx ON crm.customer_addresses (company_id,created_at,id);

CREATE TABLE crm.customer_consents (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
purpose varchar(80) NOT NULL,
channel text NOT NULL CHECK (channel IN ('EMAIL','SMS','PHONE','PUSH')),
decision text NOT NULL CHECK (decision IN ('GRANTED','WITHDRAWN')),
policy_version varchar(40) NOT NULL,
source varchar(80) NOT NULL,
recorded_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id)
);

CREATE INDEX crm_customer_consents_scope_idx ON crm.customer_consents (company_id,created_at,id);

CREATE TABLE crm.customer_preferences (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
locale varchar(20) NOT NULL DEFAULT 'en',
preferred_channel text CHECK (preferred_channel IN ('EMAIL','SMS','PHONE','PUSH')),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
UNIQUE (company_id,customer_id)
);

CREATE INDEX crm_customer_preferences_scope_idx ON crm.customer_preferences (company_id,created_at,id);

CREATE TABLE crm.customer_tags (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(100) NOT NULL,
is_active boolean NOT NULL DEFAULT true,
UNIQUE (company_id,code)
);

CREATE INDEX crm_customer_tags_scope_idx ON crm.customer_tags (company_id,created_at,id);

CREATE TABLE crm.customer_tag_assignments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
tag_id uuid NOT NULL,
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,tag_id)
    REFERENCES crm.customer_tags(company_id,id),
UNIQUE (company_id,customer_id,tag_id)
);

CREATE INDEX crm_customer_tag_assignments_scope_idx ON crm.customer_tag_assignments (company_id,created_at,id);

CREATE TABLE crm.loyalty_programs (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
currency_code varchar(3) NOT NULL,
points_per_unit bigint NOT NULL CHECK (points_per_unit > 0),
earning_unit_minor bigint NOT NULL CHECK (earning_unit_minor > 0),
expiry_days integer CHECK (expiry_days > 0),
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
UNIQUE (company_id,code)
);

CREATE INDEX crm_loyalty_programs_scope_idx ON crm.loyalty_programs (company_id,created_at,id);

CREATE TABLE crm.loyalty_tiers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    program_id uuid NOT NULL,
code varchar(60) NOT NULL,
name varchar(100) NOT NULL,
minimum_points bigint NOT NULL CHECK (minimum_points >= 0),
FOREIGN KEY (company_id,program_id)
    REFERENCES crm.loyalty_programs(company_id,id),
UNIQUE (company_id,program_id,code),
UNIQUE (company_id,program_id,id)
);

CREATE INDEX crm_loyalty_tiers_scope_idx ON crm.loyalty_tiers (company_id,created_at,id);

CREATE TABLE crm.loyalty_accounts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    program_id uuid NOT NULL,
customer_id uuid NOT NULL,
tier_id uuid,
status text NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','SUSPENDED','CLOSED')),
FOREIGN KEY (company_id,program_id)
    REFERENCES crm.loyalty_programs(company_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,program_id,tier_id)
    REFERENCES crm.loyalty_tiers(company_id,program_id,id),
UNIQUE (company_id,program_id,customer_id),
UNIQUE (company_id,program_id,id)
);

CREATE INDEX crm_loyalty_accounts_scope_idx ON crm.loyalty_accounts (company_id,created_at,id);

CREATE TABLE crm.loyalty_transactions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    account_id uuid NOT NULL,
entry_type text NOT NULL
    CHECK (entry_type IN ('EARN','REDEEM','EXPIRE','REVERSAL','ADJUSTMENT')),
points_delta bigint NOT NULL CHECK (points_delta <> 0),
source_type varchar(60) NOT NULL,
source_id uuid NOT NULL,
source_event varchar(80) NOT NULL,
reversal_of uuid,
expires_at timestamptz,
FOREIGN KEY (company_id,account_id)
    REFERENCES crm.loyalty_accounts(company_id,id),
UNIQUE (company_id,account_id,id),
FOREIGN KEY (company_id,account_id,reversal_of)
    REFERENCES crm.loyalty_transactions(company_id,account_id,id),
UNIQUE (company_id,account_id,source_type,source_id,source_event),
CHECK (
    (entry_type = 'EARN' AND points_delta > 0)
    OR (entry_type IN ('REDEEM','EXPIRE') AND points_delta < 0)
    OR entry_type IN ('REVERSAL','ADJUSTMENT')
),
CHECK ((entry_type = 'REVERSAL') = (reversal_of IS NOT NULL))
);

CREATE INDEX crm_loyalty_transactions_scope_idx ON crm.loyalty_transactions (company_id,created_at,id);

CREATE TABLE crm.loyalty_rewards (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    program_id uuid NOT NULL,
code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
points_cost bigint NOT NULL CHECK (points_cost > 0),
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
FOREIGN KEY (company_id,program_id)
    REFERENCES crm.loyalty_programs(company_id,id),
UNIQUE (company_id,program_id,code),
UNIQUE (company_id,program_id,id)
);

CREATE INDEX crm_loyalty_rewards_scope_idx ON crm.loyalty_rewards (company_id,created_at,id);

CREATE TABLE crm.loyalty_redemptions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    program_id uuid NOT NULL,
account_id uuid NOT NULL,
reward_id uuid NOT NULL,
points_cost bigint NOT NULL CHECK (points_cost > 0),
idempotency_key varchar(128) NOT NULL,
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','COMPLETED','CANCELLED')),
FOREIGN KEY (company_id,program_id,account_id)
    REFERENCES crm.loyalty_accounts(company_id,program_id,id),
FOREIGN KEY (company_id,program_id,reward_id)
    REFERENCES crm.loyalty_rewards(company_id,program_id,id),
UNIQUE (company_id,account_id,idempotency_key)
);

CREATE INDEX crm_loyalty_redemptions_scope_idx ON crm.loyalty_redemptions (company_id,created_at,id);

CREATE TABLE crm.customer_order_links (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
order_id uuid NOT NULL,
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,order_id)
    REFERENCES selling.orders(company_id,branch_id,id),
UNIQUE (company_id,branch_id,order_id)
);

CREATE INDEX crm_customer_order_links_scope_idx ON crm.customer_order_links (company_id,branch_id,created_at,id);

CREATE TABLE marketing.campaigns (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
currency_code varchar(3) NOT NULL,
budget_minor bigint CHECK (budget_minor >= 0),
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','PAUSED','ENDED','CANCELLED')),
CHECK (starts_at < ends_at),
UNIQUE (company_id,code)
);

CREATE INDEX marketing_campaigns_scope_idx ON marketing.campaigns (company_id,created_at,id);

CREATE TABLE marketing.promotions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    campaign_id uuid,
code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
FOREIGN KEY (company_id,campaign_id)
    REFERENCES marketing.campaigns(company_id,id),
UNIQUE (company_id,code)
);

CREATE INDEX marketing_promotions_scope_idx ON marketing.promotions (company_id,created_at,id);

CREATE TABLE marketing.promotion_versions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_id uuid NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
currency_code varchar(3) NOT NULL,
maximum_discount_minor bigint CHECK (maximum_discount_minor >= 0),
maximum_redemptions bigint CHECK (maximum_redemptions > 0),
stackable boolean NOT NULL DEFAULT false,
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','PUBLISHED','RETIRED')),
FOREIGN KEY (company_id,promotion_id)
    REFERENCES marketing.promotions(company_id,id),
CHECK (starts_at < ends_at),
UNIQUE (company_id,promotion_id,version_number)
);

CREATE INDEX marketing_promotion_versions_scope_idx ON marketing.promotion_versions (company_id,created_at,id);

CREATE TABLE marketing.promotion_conditions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
condition_type text NOT NULL CHECK (
    condition_type IN ('MINIMUM_SPEND','MINIMUM_QUANTITY','CUSTOMER_TIER','CHANNEL','BUSINESS_TIME')
),
parameters jsonb NOT NULL CHECK (jsonb_typeof(parameters) = 'object'),
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id)
);

CREATE INDEX marketing_promotion_conditions_scope_idx ON marketing.promotion_conditions (company_id,created_at,id);

CREATE TABLE marketing.promotion_actions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
action_type text NOT NULL CHECK (
    action_type IN ('PERCENTAGE','FIXED_AMOUNT','BOGO','LOYALTY_BONUS')
),
parameters jsonb NOT NULL CHECK (jsonb_typeof(parameters) = 'object'),
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id)
);

CREATE INDEX marketing_promotion_actions_scope_idx ON marketing.promotion_actions (company_id,created_at,id);

CREATE TABLE marketing.promotion_branches (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id),
UNIQUE (company_id,branch_id,promotion_version_id)
);

CREATE INDEX marketing_promotion_branches_scope_idx ON marketing.promotion_branches (company_id,branch_id,created_at,id);

CREATE TABLE marketing.promotion_products (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
item_id uuid NOT NULL,
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id),
FOREIGN KEY (company_id,item_id)
    REFERENCES menu.items(company_id,id),
UNIQUE (company_id,promotion_version_id,item_id)
);

CREATE INDEX marketing_promotion_products_scope_idx ON marketing.promotion_products (company_id,created_at,id);

CREATE TABLE marketing.coupons (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
code_digest bytea NOT NULL CHECK (octet_length(code_digest) = 32),
maximum_uses bigint NOT NULL CHECK (maximum_uses > 0),
expires_at timestamptz NOT NULL,
status text NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','REVOKED','EXPIRED')),
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id),
UNIQUE (company_id,code_digest),
UNIQUE (company_id,promotion_version_id,id)
);

CREATE INDEX marketing_coupons_scope_idx ON marketing.coupons (company_id,created_at,id);

CREATE TABLE marketing.promotion_redemptions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    promotion_version_id uuid NOT NULL,
coupon_id uuid,
customer_id uuid,
order_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
discount_minor bigint NOT NULL CHECK (discount_minor >= 0),
idempotency_key varchar(128) NOT NULL,
FOREIGN KEY (company_id,promotion_version_id)
    REFERENCES marketing.promotion_versions(company_id,id),
FOREIGN KEY (company_id,promotion_version_id,coupon_id)
    REFERENCES marketing.coupons(company_id,promotion_version_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,order_id,currency_code)
    REFERENCES selling.orders(company_id,branch_id,id,currency_code),
UNIQUE (company_id,branch_id,idempotency_key),
UNIQUE (company_id,branch_id,order_id,promotion_version_id)
);

CREATE INDEX marketing_promotion_redemptions_scope_idx ON marketing.promotion_redemptions (company_id,branch_id,created_at,id);

CREATE TABLE marketing.campaign_deliveries (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    campaign_id uuid NOT NULL,
customer_id uuid NOT NULL,
channel text NOT NULL CHECK (channel IN ('EMAIL','SMS','PUSH')),
idempotency_key varchar(128) NOT NULL,
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','SENT','FAILED','SUPPRESSED')),
provider_reference varchar(200),
FOREIGN KEY (company_id,campaign_id)
    REFERENCES marketing.campaigns(company_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
UNIQUE (company_id,idempotency_key),
CHECK (status <> 'SENT' OR provider_reference IS NOT NULL)
);

CREATE INDEX marketing_campaign_deliveries_scope_idx ON marketing.campaign_deliveries (company_id,created_at,id);

CREATE TABLE self_ordering.qr_codes (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    table_id uuid NOT NULL,
token_digest bytea NOT NULL CHECK (octet_length(token_digest) = 32),
expires_at timestamptz NOT NULL,
revoked_at timestamptz,
FOREIGN KEY (company_id,branch_id,table_id)
    REFERENCES dining.tables(company_id,branch_id,id),
UNIQUE (token_digest),
CHECK (expires_at > created_at)
);

CREATE INDEX self_ordering_qr_codes_scope_idx ON self_ordering.qr_codes (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.kiosk_devices (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    device_id uuid NOT NULL,
name varchar(150) NOT NULL,
status text NOT NULL DEFAULT 'DISABLED'
    CHECK (status IN ('DISABLED','ACTIVE','REVOKED')),
FOREIGN KEY (company_id,branch_id,device_id)
    REFERENCES identity.devices(company_id,branch_id,id),
UNIQUE (company_id,device_id)
);

CREATE INDEX self_ordering_kiosk_devices_scope_idx ON self_ordering.kiosk_devices (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.ordering_sessions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid,
qr_code_id uuid,
kiosk_id uuid,
channel text NOT NULL CHECK (channel IN ('QR','KIOSK','ONLINE')),
token_digest bytea NOT NULL CHECK (octet_length(token_digest) = 32),
expires_at timestamptz NOT NULL,
revoked_at timestamptz,
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,qr_code_id)
    REFERENCES self_ordering.qr_codes(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,kiosk_id)
    REFERENCES self_ordering.kiosk_devices(company_id,branch_id,id),
UNIQUE (token_digest),
CHECK (expires_at > created_at),
CHECK (
    (channel = 'QR' AND qr_code_id IS NOT NULL AND kiosk_id IS NULL)
    OR (channel = 'KIOSK' AND kiosk_id IS NOT NULL AND qr_code_id IS NULL)
    OR (channel = 'ONLINE' AND qr_code_id IS NULL AND kiosk_id IS NULL)
)
);

CREATE INDEX self_ordering_ordering_sessions_scope_idx ON self_ordering.ordering_sessions (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.carts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    session_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
status text NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','SUBMITTED','EXPIRED','CANCELLED')),
FOREIGN KEY (company_id,branch_id,session_id)
    REFERENCES self_ordering.ordering_sessions(company_id,branch_id,id),
UNIQUE (company_id,branch_id,session_id,id)
);

CREATE INDEX self_ordering_carts_scope_idx ON self_ordering.carts (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.cart_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    cart_id uuid NOT NULL,
variant_id uuid NOT NULL,
quantity numeric(20,6) NOT NULL CHECK (quantity > 0 AND quantity <= 100),
instructions varchar(500),
FOREIGN KEY (company_id,branch_id,cart_id)
    REFERENCES self_ordering.carts(company_id,branch_id,id),
FOREIGN KEY (company_id,variant_id)
    REFERENCES menu.item_variants(company_id,id)
);

CREATE INDEX self_ordering_cart_items_scope_idx ON self_ordering.cart_items (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.cart_item_modifiers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    cart_item_id uuid NOT NULL,
modifier_option_id uuid NOT NULL,
quantity integer NOT NULL CHECK (quantity BETWEEN 1 AND 100),
FOREIGN KEY (company_id,branch_id,cart_item_id)
    REFERENCES self_ordering.cart_items(company_id,branch_id,id),
FOREIGN KEY (company_id,modifier_option_id)
    REFERENCES menu.modifier_options(company_id,id),
UNIQUE (company_id,branch_id,cart_item_id,modifier_option_id)
);

CREATE INDEX self_ordering_cart_item_modifiers_scope_idx ON self_ordering.cart_item_modifiers (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.order_submissions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    session_id uuid NOT NULL,
cart_id uuid NOT NULL,
order_id uuid,
idempotency_key varchar(128) NOT NULL,
payload_digest bytea NOT NULL CHECK (octet_length(payload_digest) = 32),
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','ACCEPTED','REJECTED')),
FOREIGN KEY (company_id,branch_id,session_id,cart_id)
    REFERENCES self_ordering.carts(company_id,branch_id,session_id,id),
FOREIGN KEY (company_id,branch_id,order_id)
    REFERENCES selling.orders(company_id,branch_id,id),
UNIQUE (company_id,branch_id,session_id,idempotency_key),
UNIQUE (company_id,branch_id,cart_id),
UNIQUE (company_id,branch_id,order_id),
CHECK ((status = 'ACCEPTED') = (order_id IS NOT NULL))
);

CREATE INDEX self_ordering_order_submissions_scope_idx ON self_ordering.order_submissions (company_id,branch_id,created_at,id);

CREATE TABLE self_ordering.session_events (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    session_id uuid NOT NULL,
event_type varchar(80) NOT NULL,
FOREIGN KEY (company_id,branch_id,session_id)
    REFERENCES self_ordering.ordering_sessions(company_id,branch_id,id)
);

CREATE INDEX self_ordering_session_events_scope_idx ON self_ordering.session_events (company_id,branch_id,created_at,id);

CREATE TABLE delivery.ordering_channels (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
channel_type text NOT NULL CHECK (
    channel_type IN ('ONLINE','DELIVERY','TAKEAWAY','EXTERNAL')
),
is_enabled boolean NOT NULL DEFAULT false,
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX delivery_ordering_channels_scope_idx ON delivery.ordering_channels (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_zones (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
status text NOT NULL DEFAULT 'INACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX delivery_delivery_zones_scope_idx ON delivery.delivery_zones (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_zone_rules (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    zone_id uuid NOT NULL,
rule_type text NOT NULL CHECK (rule_type IN ('POSTAL_CODE','RADIUS','POLYGON')),
parameters jsonb NOT NULL CHECK (jsonb_typeof(parameters) = 'object'),
FOREIGN KEY (company_id,branch_id,zone_id)
    REFERENCES delivery.delivery_zones(company_id,branch_id,id)
);

CREATE INDEX delivery_delivery_zone_rules_scope_idx ON delivery.delivery_zone_rules (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_fee_rules (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    zone_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
fee_minor bigint NOT NULL CHECK (fee_minor >= 0),
minimum_order_minor bigint NOT NULL DEFAULT 0 CHECK (minimum_order_minor >= 0),
free_delivery_threshold_minor bigint CHECK (free_delivery_threshold_minor >= 0),
FOREIGN KEY (company_id,branch_id,zone_id)
    REFERENCES delivery.delivery_zones(company_id,branch_id,id)
);

CREATE INDEX delivery_delivery_fee_rules_scope_idx ON delivery.delivery_fee_rules (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_slots (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    zone_id uuid NOT NULL,
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
capacity integer NOT NULL CHECK (capacity > 0),
reserved_count integer NOT NULL DEFAULT 0,
FOREIGN KEY (company_id,branch_id,zone_id)
    REFERENCES delivery.delivery_zones(company_id,branch_id,id),
UNIQUE (company_id,branch_id,zone_id,id),
CHECK (starts_at < ends_at),
CHECK (reserved_count BETWEEN 0 AND capacity)
);

CREATE INDEX delivery_delivery_slots_scope_idx ON delivery.delivery_slots (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    order_id uuid NOT NULL,
zone_id uuid NOT NULL,
slot_id uuid,
customer_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
fee_minor bigint NOT NULL CHECK (fee_minor >= 0),
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','ACCEPTED','ASSIGNED','PICKED_UP','DELIVERED','FAILED','CANCELLED')),
FOREIGN KEY (company_id,branch_id,order_id,currency_code)
    REFERENCES selling.orders(company_id,branch_id,id,currency_code),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,zone_id)
    REFERENCES delivery.delivery_zones(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,zone_id,slot_id)
    REFERENCES delivery.delivery_slots(company_id,branch_id,zone_id,id),
UNIQUE (company_id,branch_id,order_id),
UNIQUE (company_id,branch_id,customer_id,id)
);

CREATE INDEX delivery_delivery_orders_scope_idx ON delivery.delivery_orders (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_address_snapshots (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    delivery_order_id uuid NOT NULL,
customer_id uuid NOT NULL,
source_address_id uuid,
recipient_name varchar(150) NOT NULL,
contact_phone varchar(32) NOT NULL,
address_line varchar(500) NOT NULL,
city varchar(100) NOT NULL,
country_code varchar(2) NOT NULL,
FOREIGN KEY (company_id,branch_id,customer_id,delivery_order_id)
    REFERENCES delivery.delivery_orders(company_id,branch_id,customer_id,id),
FOREIGN KEY (company_id,customer_id,source_address_id)
    REFERENCES crm.customer_addresses(company_id,customer_id,id),
UNIQUE (company_id,branch_id,delivery_order_id)
);

CREATE INDEX delivery_delivery_address_snapshots_scope_idx ON delivery.delivery_address_snapshots (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_riders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    employee_id uuid NOT NULL,
employee_assignment_id uuid NOT NULL,
status text NOT NULL DEFAULT 'INACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','SUSPENDED')),
FOREIGN KEY (company_id,branch_id,employee_id,employee_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,employee_id,id),
UNIQUE (company_id,branch_id,employee_id)
);

CREATE INDEX delivery_delivery_riders_scope_idx ON delivery.delivery_riders (company_id,branch_id,created_at,id);

CREATE TABLE delivery.rider_assignments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    delivery_order_id uuid NOT NULL,
rider_id uuid NOT NULL,
assigned_at timestamptz NOT NULL DEFAULT now(),
released_at timestamptz,
FOREIGN KEY (company_id,branch_id,delivery_order_id)
    REFERENCES delivery.delivery_orders(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,rider_id)
    REFERENCES delivery.delivery_riders(company_id,branch_id,id),
CHECK (released_at IS NULL OR released_at >= assigned_at)
);

CREATE INDEX delivery_rider_assignments_scope_idx ON delivery.rider_assignments (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_status_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    delivery_order_id uuid NOT NULL,
previous_status varchar(40),
new_status varchar(40) NOT NULL,
actor_user_id uuid,
FOREIGN KEY (company_id,branch_id,delivery_order_id)
    REFERENCES delivery.delivery_orders(company_id,branch_id,id),
FOREIGN KEY (company_id,actor_user_id)
    REFERENCES identity.users(company_id,id)
);

CREATE INDEX delivery_delivery_status_history_scope_idx ON delivery.delivery_status_history (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_provider_configs (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    provider_code varchar(80) NOT NULL,
secret_reference varchar(200) NOT NULL,
is_enabled boolean NOT NULL DEFAULT false,
UNIQUE (company_id,branch_id,provider_code)
);

CREATE INDEX delivery_delivery_provider_configs_scope_idx ON delivery.delivery_provider_configs (company_id,branch_id,created_at,id);

CREATE TABLE delivery.delivery_provider_events (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    provider_config_id uuid NOT NULL,
external_event_id varchar(200) NOT NULL,
event_type varchar(80) NOT NULL,
payload_digest bytea NOT NULL CHECK (octet_length(payload_digest) = 32),
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','PROCESSED','REJECTED')),
FOREIGN KEY (company_id,branch_id,provider_config_id)
    REFERENCES delivery.delivery_provider_configs(company_id,branch_id,id),
UNIQUE (company_id,branch_id,provider_config_id,external_event_id)
);

CREATE INDEX delivery_delivery_provider_events_scope_idx ON delivery.delivery_provider_events (company_id,branch_id,created_at,id);

CREATE TABLE call_center.agent_profiles (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    user_id uuid NOT NULL,
agent_code varchar(60) NOT NULL,
is_active boolean NOT NULL DEFAULT false,
FOREIGN KEY (company_id,user_id)
    REFERENCES identity.users(company_id,id),
UNIQUE (company_id,branch_id,user_id),
UNIQUE (company_id,branch_id,agent_code)
);

CREATE INDEX call_center_agent_profiles_scope_idx ON call_center.agent_profiles (company_id,branch_id,created_at,id);

CREATE TABLE call_center.call_interactions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    agent_id uuid NOT NULL,
customer_id uuid,
direction text NOT NULL CHECK (direction IN ('INBOUND','OUTBOUND')),
started_at timestamptz NOT NULL,
ended_at timestamptz,
outcome varchar(80),
FOREIGN KEY (company_id,branch_id,agent_id)
    REFERENCES call_center.agent_profiles(company_id,branch_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE INDEX call_center_call_interactions_scope_idx ON call_center.call_interactions (company_id,branch_id,created_at,id);

CREATE TABLE call_center.call_order_links (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    interaction_id uuid NOT NULL,
order_id uuid NOT NULL,
FOREIGN KEY (company_id,branch_id,interaction_id)
    REFERENCES call_center.call_interactions(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,order_id)
    REFERENCES selling.orders(company_id,branch_id,id),
UNIQUE (company_id,branch_id,interaction_id,order_id)
);

CREATE INDEX call_center_call_order_links_scope_idx ON call_center.call_order_links (company_id,branch_id,created_at,id);

CREATE TABLE call_center.support_cases (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid NOT NULL,
assigned_agent_id uuid,
case_number varchar(80) NOT NULL,
category varchar(80) NOT NULL,
subject varchar(200) NOT NULL,
priority text NOT NULL CHECK (priority IN ('LOW','NORMAL','HIGH','URGENT')),
status text NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','IN_PROGRESS','RESOLVED','CLOSED')),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,assigned_agent_id)
    REFERENCES call_center.agent_profiles(company_id,branch_id,id),
UNIQUE (company_id,branch_id,case_number)
);

CREATE INDEX call_center_support_cases_scope_idx ON call_center.support_cases (company_id,branch_id,created_at,id);

CREATE TABLE call_center.support_case_events (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    case_id uuid NOT NULL,
actor_user_id uuid NOT NULL,
event_type varchar(80) NOT NULL,
previous_status varchar(40),
new_status varchar(40),
FOREIGN KEY (company_id,branch_id,case_id)
    REFERENCES call_center.support_cases(company_id,branch_id,id),
FOREIGN KEY (company_id,actor_user_id)
    REFERENCES identity.users(company_id,id)
);

CREATE INDEX call_center_support_case_events_scope_idx ON call_center.support_case_events (company_id,branch_id,created_at,id);

CREATE TABLE call_center.follow_up_tasks (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    case_id uuid NOT NULL,
agent_id uuid NOT NULL,
due_at timestamptz NOT NULL,
status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','COMPLETED','CANCELLED')),
FOREIGN KEY (company_id,branch_id,case_id)
    REFERENCES call_center.support_cases(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,agent_id)
    REFERENCES call_center.agent_profiles(company_id,branch_id,id)
);

CREATE INDEX call_center_follow_up_tasks_scope_idx ON call_center.follow_up_tasks (company_id,branch_id,created_at,id);

CREATE TABLE reservations.reservations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid,
reservation_number varchar(80) NOT NULL,
guest_name varchar(150) NOT NULL,
party_size integer NOT NULL CHECK (party_size BETWEEN 1 AND 1000),
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
hold_expires_at timestamptz,
status text NOT NULL DEFAULT 'HOLD'
    CHECK (status IN ('HOLD','CONFIRMED','SEATED','COMPLETED','CANCELLED','NO_SHOW','EXPIRED')),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
UNIQUE (company_id,branch_id,reservation_number),
UNIQUE (company_id,branch_id,id,starts_at,ends_at),
CHECK (starts_at < ends_at),
CHECK (status <> 'HOLD' OR hold_expires_at IS NOT NULL)
);

CREATE INDEX reservations_reservations_scope_idx ON reservations.reservations (company_id,branch_id,created_at,id);

CREATE TABLE reservations.reservation_tables (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    reservation_id uuid NOT NULL,
table_id uuid NOT NULL,
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
is_blocking boolean NOT NULL DEFAULT true,
FOREIGN KEY (company_id,branch_id,reservation_id,starts_at,ends_at)
    REFERENCES reservations.reservations(company_id,branch_id,id,starts_at,ends_at),
FOREIGN KEY (company_id,branch_id,table_id)
    REFERENCES dining.tables(company_id,branch_id,id),
UNIQUE (company_id,branch_id,reservation_id,table_id),
CHECK (starts_at < ends_at),
EXCLUDE USING gist (
    company_id WITH =,
    branch_id WITH =,
    table_id WITH =,
    tstzrange(starts_at,ends_at,'[)') WITH &&
) WHERE (is_blocking)
);

CREATE INDEX reservations_reservation_tables_scope_idx ON reservations.reservation_tables (company_id,branch_id,created_at,id);

CREATE TABLE reservations.reservation_status_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    reservation_id uuid NOT NULL,
previous_status varchar(40),
new_status varchar(40) NOT NULL,
actor_user_id uuid,
FOREIGN KEY (company_id,branch_id,reservation_id)
    REFERENCES reservations.reservations(company_id,branch_id,id),
FOREIGN KEY (company_id,actor_user_id)
    REFERENCES identity.users(company_id,id)
);

CREATE INDEX reservations_reservation_status_history_scope_idx ON reservations.reservation_status_history (company_id,branch_id,created_at,id);

CREATE TABLE reservations.waiting_list (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    customer_id uuid,
guest_name varchar(150) NOT NULL,
party_size integer NOT NULL CHECK (party_size > 0),
joined_at timestamptz NOT NULL DEFAULT now(),
status text NOT NULL DEFAULT 'WAITING'
    CHECK (status IN ('WAITING','NOTIFIED','SEATED','CANCELLED','EXPIRED')),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id)
);

CREATE INDEX reservations_waiting_list_scope_idx ON reservations.waiting_list (company_id,branch_id,created_at,id);

CREATE TABLE reservations.banquet_spaces (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
capacity integer NOT NULL CHECK (capacity > 0),
status text NOT NULL DEFAULT 'INACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX reservations_banquet_spaces_scope_idx ON reservations.banquet_spaces (company_id,branch_id,created_at,id);

CREATE TABLE reservations.banquet_packages (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    code varchar(60) NOT NULL,
name varchar(150) NOT NULL,
currency_code varchar(3) NOT NULL,
base_price_minor bigint NOT NULL CHECK (base_price_minor >= 0),
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX reservations_banquet_packages_scope_idx ON reservations.banquet_packages (company_id,branch_id,created_at,id);

CREATE TABLE reservations.banquet_package_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    package_id uuid NOT NULL,
variant_id uuid NOT NULL,
quantity numeric(20,6) NOT NULL CHECK (quantity > 0),
FOREIGN KEY (company_id,branch_id,package_id)
    REFERENCES reservations.banquet_packages(company_id,branch_id,id),
FOREIGN KEY (company_id,variant_id)
    REFERENCES menu.item_variants(company_id,id),
UNIQUE (company_id,branch_id,package_id,variant_id)
);

CREATE INDEX reservations_banquet_package_items_scope_idx ON reservations.banquet_package_items (company_id,branch_id,created_at,id);

CREATE TABLE reservations.banquet_bookings (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    space_id uuid NOT NULL,
customer_id uuid NOT NULL,
package_id uuid,
booking_number varchar(80) NOT NULL,
guest_count integer NOT NULL CHECK (guest_count > 0),
starts_at timestamptz NOT NULL,
ends_at timestamptz NOT NULL,
hold_expires_at timestamptz,
status text NOT NULL DEFAULT 'HOLD'
    CHECK (status IN ('HOLD','CONFIRMED','IN_PROGRESS','COMPLETED','CANCELLED','EXPIRED')),
FOREIGN KEY (company_id,branch_id,space_id)
    REFERENCES reservations.banquet_spaces(company_id,branch_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,package_id)
    REFERENCES reservations.banquet_packages(company_id,branch_id,id),
UNIQUE (company_id,branch_id,booking_number),
CHECK (starts_at < ends_at),
CHECK (status <> 'HOLD' OR hold_expires_at IS NOT NULL),
EXCLUDE USING gist (
    company_id WITH =,
    branch_id WITH =,
    space_id WITH =,
    tstzrange(starts_at,ends_at,'[)') WITH &&
) WHERE (status IN ('HOLD','CONFIRMED','IN_PROGRESS'))
);

CREATE INDEX reservations_banquet_bookings_scope_idx ON reservations.banquet_bookings (company_id,branch_id,created_at,id);

CREATE TABLE reservations.banquet_quotations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    booking_id uuid NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
currency_code varchar(3) NOT NULL,
subtotal_minor bigint NOT NULL CHECK (subtotal_minor >= 0),
discount_minor bigint NOT NULL CHECK (discount_minor >= 0),
tax_minor bigint NOT NULL CHECK (tax_minor >= 0),
total_minor bigint NOT NULL CHECK (total_minor >= 0),
valid_until timestamptz NOT NULL,
status text NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ISSUED','ACCEPTED','SUPERSEDED','EXPIRED')),
FOREIGN KEY (company_id,branch_id,booking_id)
    REFERENCES reservations.banquet_bookings(company_id,branch_id,id),
UNIQUE (company_id,branch_id,booking_id,version_number),
CHECK (discount_minor <= subtotal_minor),
CHECK (total_minor = subtotal_minor - discount_minor + tax_minor)
);

CREATE INDEX reservations_banquet_quotations_scope_idx ON reservations.banquet_quotations (company_id,branch_id,created_at,id);

CREATE TABLE reservations.booking_deposits (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    branch_id uuid NOT NULL,
    FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,id),
    created_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    booking_id uuid NOT NULL,
payment_id uuid NOT NULL,
currency_code varchar(3) NOT NULL,
amount_minor bigint NOT NULL CHECK (amount_minor > 0),
FOREIGN KEY (company_id,branch_id,booking_id)
    REFERENCES reservations.banquet_bookings(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,payment_id,currency_code)
    REFERENCES payments.payments(company_id,branch_id,id,currency_code),
UNIQUE (company_id,branch_id,payment_id)
);

CREATE INDEX reservations_booking_deposits_scope_idx ON reservations.booking_deposits (company_id,branch_id,created_at,id);

CREATE INDEX crm_customer_email_lookup_idx
ON crm.customers(company_id,normalized_email)
WHERE normalized_email IS NOT NULL;

CREATE INDEX crm_customer_phone_lookup_idx
ON crm.customers(company_id,phone)
WHERE phone IS NOT NULL;

CREATE INDEX crm_consent_lookup_idx
ON crm.customer_consents(
    company_id,customer_id,purpose,channel,recorded_at DESC,id
);

CREATE INDEX crm_loyalty_ledger_idx
ON crm.loyalty_transactions(company_id,account_id,created_at,id);

CREATE UNIQUE INDEX crm_single_loyalty_reversal_idx
ON crm.loyalty_transactions(company_id,account_id,reversal_of)
WHERE reversal_of IS NOT NULL;

CREATE INDEX crm_customer_orders_idx
ON crm.customer_order_links(company_id,customer_id,created_at,id);

CREATE INDEX marketing_redemption_usage_idx
ON marketing.promotion_redemptions(company_id,promotion_version_id,coupon_id);

CREATE UNIQUE INDEX self_ordering_one_open_cart_idx
ON self_ordering.carts(company_id,branch_id,session_id)
WHERE status = 'OPEN';

CREATE INDEX self_ordering_cart_items_idx
ON self_ordering.cart_items(company_id,branch_id,cart_id);

CREATE INDEX self_ordering_cart_modifiers_idx
ON self_ordering.cart_item_modifiers(company_id,branch_id,cart_item_id);

CREATE UNIQUE INDEX delivery_one_active_rider_idx
ON delivery.rider_assignments(company_id,branch_id,delivery_order_id)
WHERE released_at IS NULL;

CREATE INDEX delivery_status_queue_idx
ON delivery.delivery_orders(company_id,branch_id,status,created_at,id);

CREATE INDEX call_center_follow_up_queue_idx
ON call_center.follow_up_tasks(company_id,branch_id,status,due_at,id);

CREATE INDEX reservations_calendar_idx
ON reservations.reservations(company_id,branch_id,starts_at,ends_at);

CREATE INDEX reservations_waiting_queue_idx
ON reservations.waiting_list(company_id,branch_id,status,joined_at,id);

CREATE UNIQUE INDEX banquet_one_accepted_quote_idx
ON reservations.banquet_quotations(company_id,branch_id,booking_id)
WHERE status = 'ACCEPTED';

CREATE FUNCTION crm.reject_history_change()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Historical record is immutable'
        USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION crm.phase08_write_gate()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Phase 8 operational writes are disabled'
        USING ERRCODE = '55000';
END;
$$;

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON crm.customer_consents FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON crm.loyalty_transactions FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON crm.customer_order_links FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON marketing.promotion_redemptions FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON self_ordering.session_events FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON delivery.delivery_address_snapshots FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON delivery.delivery_status_history FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON call_center.support_case_events FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON reservations.reservation_status_history FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER a_phase08_immutable BEFORE UPDATE OR DELETE ON reservations.booking_deposits FOR EACH ROW EXECUTE FUNCTION crm.reject_history_change();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customers FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_addresses FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_consents FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_preferences FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_tags FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_tag_assignments FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_programs FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_tiers FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_accounts FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_transactions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_rewards FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.loyalty_redemptions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON crm.customer_order_links FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.campaigns FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_versions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_conditions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_actions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_branches FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_products FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.coupons FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.promotion_redemptions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON marketing.campaign_deliveries FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.qr_codes FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.kiosk_devices FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.ordering_sessions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.carts FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.cart_items FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.cart_item_modifiers FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.order_submissions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON self_ordering.session_events FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.ordering_channels FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_zones FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_zone_rules FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_fee_rules FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_slots FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_orders FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_address_snapshots FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_riders FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.rider_assignments FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_status_history FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_provider_configs FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON delivery.delivery_provider_events FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.agent_profiles FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.call_interactions FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.call_order_links FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.support_cases FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.support_case_events FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON call_center.follow_up_tasks FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.reservations FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.reservation_tables FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.reservation_status_history FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.waiting_list FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.banquet_spaces FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.banquet_packages FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.banquet_package_items FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.banquet_bookings FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.banquet_quotations FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

CREATE TRIGGER z_phase08_write_gate BEFORE INSERT OR UPDATE OR DELETE ON reservations.booking_deposits FOR EACH ROW EXECUTE FUNCTION crm.phase08_write_gate();

INSERT INTO access.permissions
    (code,module_code,name,identity_domain,is_sensitive,requires_approval)
VALUES
    ('crm.directory.read',21,'Read customer directory','STAFF',true,false),
    ('crm.loyalty.read',21,'Read loyalty configuration','STAFF',true,false),
    ('crm.private.read',21,'Read private customer information','STAFF',true,false),
    ('crm.loyalty.adjust',21,'Adjust loyalty points','STAFF',true,true),
    ('marketing.campaigns.read',28,'Read marketing campaigns','STAFF',true,false),
    ('marketing.promotions.read',28,'Read promotion configuration','STAFF',true,false),
    ('marketing.promotions.publish',28,'Publish promotions','STAFF',true,true),
    ('self_ordering.configuration.read',7,'Read ordering configuration','STAFF',true,false),
    ('self_ordering.sessions.read',7,'Read ordering session metadata','STAFF',true,false),
    ('delivery.configuration.read',11,'Read delivery configuration','STAFF',true,false),
    ('delivery.orders.read',11,'Read delivery order metadata','STAFF',true,false),
    ('delivery.riders.read',11,'Read rider directory','STAFF',true,false),
    ('call_center.operations.read',12,'Read call center operations','STAFF',true,false),
    ('call_center.private.read',12,'Read private support information','STAFF',true,false),
    ('reservations.calendar.read',5,'Read reservation calendar','STAFF',true,false),
    ('reservations.banquet.read',5,'Read banquet configuration','STAFF',true,false),
    ('reservations.deposits.manage',5,'Manage booking deposits','STAFF',true,true);

REVOKE ALL ON SCHEMA crm FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA crm FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA crm FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA marketing FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA marketing FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA marketing FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA self_ordering FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA self_ordering FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA self_ordering FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA delivery FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA delivery FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA delivery FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA call_center FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA call_center FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA call_center FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA reservations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA reservations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA reservations FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- Customer identity and order ownership

ALTER TABLE crm.customers
ADD CONSTRAINT crm_customer_email_normalization
CHECK (
    (email IS NULL AND normalized_email IS NULL)
    OR (
        email IS NOT NULL
        AND normalized_email IS NOT NULL
        AND normalized_email = lower(trim(email))
    )
);

ALTER TABLE crm.customer_order_links
ADD UNIQUE (company_id,branch_id,customer_id,order_id);

ALTER TABLE delivery.delivery_orders
ADD CONSTRAINT delivery_customer_order_binding
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
REFERENCES crm.customer_order_links(
    company_id,branch_id,customer_id,order_id
);

-- Currency-bound promotions

ALTER TABLE marketing.campaigns
ADD UNIQUE (company_id,id,currency_code);

ALTER TABLE marketing.promotion_versions
ADD UNIQUE (company_id,id,currency_code);

ALTER TABLE marketing.promotion_redemptions
ADD CONSTRAINT promotion_redemption_currency_binding
FOREIGN KEY (company_id,promotion_version_id,currency_code)
REFERENCES marketing.promotion_versions(
    company_id,id,currency_code
);

ALTER TABLE marketing.promotion_redemptions
ADD CONSTRAINT promotion_customer_order_binding
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
REFERENCES crm.customer_order_links(
    company_id,branch_id,customer_id,order_id
);

-- Loyalty history and expiration integrity

ALTER TABLE crm.loyalty_transactions
ADD CONSTRAINT loyalty_expiry_integrity
CHECK (
    expires_at IS NULL
    OR (
        entry_type = 'EARN'
        AND expires_at > created_at
    )
);

ALTER TABLE crm.loyalty_transactions
ADD CONSTRAINT loyalty_no_self_reversal
CHECK (reversal_of IS NULL OR reversal_of <> id);

-- Ordering currency and session integrity

ALTER TABLE self_ordering.carts
ADD UNIQUE (
    company_id,branch_id,session_id,id,currency_code
);

ALTER TABLE self_ordering.order_submissions
ADD COLUMN currency_code varchar(3) NOT NULL;

ALTER TABLE self_ordering.order_submissions
ADD CONSTRAINT submission_cart_currency_binding
FOREIGN KEY (
    company_id,branch_id,session_id,cart_id,currency_code
)
REFERENCES self_ordering.carts(
    company_id,branch_id,session_id,id,currency_code
);

ALTER TABLE self_ordering.order_submissions
ADD CONSTRAINT submission_order_currency_binding
FOREIGN KEY (
    company_id,branch_id,order_id,currency_code
)
REFERENCES selling.orders(
    company_id,branch_id,id,currency_code
);

ALTER TABLE self_ordering.qr_codes
ADD CONSTRAINT qr_revocation_time
CHECK (revoked_at IS NULL OR revoked_at >= created_at);

ALTER TABLE self_ordering.ordering_sessions
ADD CONSTRAINT ordering_session_revocation_time
CHECK (revoked_at IS NULL OR revoked_at >= created_at);

-- Delivery integrity

ALTER TABLE delivery.delivery_fee_rules
ADD CONSTRAINT delivery_fee_threshold_integrity
CHECK (
    free_delivery_threshold_minor IS NULL
    OR free_delivery_threshold_minor >= minimum_order_minor
);

-- Reservation hold integrity

ALTER TABLE reservations.reservations
ADD CONSTRAINT reservation_hold_expiry_integrity
CHECK (
    hold_expires_at IS NULL
    OR (
        hold_expires_at > created_at
        AND hold_expires_at <= starts_at
    )
);

ALTER TABLE reservations.banquet_bookings
ADD CONSTRAINT banquet_hold_expiry_integrity
CHECK (
    hold_expires_at IS NULL
    OR (
        hold_expires_at > created_at
        AND hold_expires_at <= starts_at
    )
);

-- Published promotion protection

CREATE FUNCTION marketing.protect_published_version()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    IF OLD.status IN ('PUBLISHED','RETIRED') THEN
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'Published promotion cannot be deleted'
                USING ERRCODE = '55000';
        END IF;

        IF (
            to_jsonb(NEW) - ARRAY['status','version']
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - ARRAY['status','version']
        ) THEN
            RAISE EXCEPTION 'Published promotion rules are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF OLD.status = 'RETIRED'
           OR NEW.status NOT IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Invalid published promotion transition'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_published_version
BEFORE UPDATE OR DELETE
ON marketing.promotion_versions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_version();

-- Protect published rule children

CREATE FUNCTION marketing.protect_published_rule()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    parent_status text;
BEGIN
    IF TG_OP <> 'INSERT' THEN
        SELECT status INTO parent_status
        FROM marketing.promotion_versions
        WHERE company_id = OLD.company_id
          AND id = OLD.promotion_version_id
        FOR UPDATE;

        IF parent_status IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Published promotion children are immutable'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP <> 'DELETE' THEN
        SELECT status INTO parent_status
        FROM marketing.promotion_versions
        WHERE company_id = NEW.company_id
          AND id = NEW.promotion_version_id
        FOR UPDATE;

        IF parent_status IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Published promotion children are immutable'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_conditions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_actions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_branches
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_products
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

-- Accepted quotation protection

CREATE FUNCTION reservations.protect_accepted_quote()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    IF OLD.status = 'ACCEPTED' THEN
        RAISE EXCEPTION 'Accepted quotation is immutable'
            USING ERRCODE = '55000';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_accepted_quote
BEFORE UPDATE OR DELETE
ON reservations.banquet_quotations
FOR EACH ROW
EXECUTE FUNCTION reservations.protect_accepted_quote();

-- Scoped operational indexes

CREATE INDEX phase08_loyalty_expiry_idx
ON crm.loyalty_transactions(
    company_id,account_id,expires_at
)
WHERE expires_at IS NOT NULL;

CREATE INDEX phase08_campaign_dispatch_idx
ON marketing.campaign_deliveries(
    company_id,status,created_at,id
);

CREATE INDEX phase08_session_expiry_idx
ON self_ordering.ordering_sessions(
    company_id,branch_id,expires_at
)
WHERE revoked_at IS NULL;

CREATE INDEX phase08_reservation_hold_idx
ON reservations.reservations(
    company_id,branch_id,hold_expires_at
)
WHERE status = 'HOLD';

CREATE INDEX phase08_banquet_hold_idx
ON reservations.banquet_bookings(
    company_id,branch_id,hold_expires_at
)
WHERE status = 'HOLD';

-- New functions remain inaccessible to runtime roles.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA marketing
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA reservations
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;


DO $$
DECLARE
    item record;
    role_name text;
BEGIN
    IF (
        SELECT count(*) FROM pg_tables
        WHERE schemaname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) <> 59 THEN
        RAISE EXCEPTION 'Incorrect physical table count';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_constraint c
        JOIN pg_namespace n ON n.oid = c.connamespace
        WHERE c.contype = 'x'
        AND n.nspname = 'reservations'
    ) <> 2 THEN
        RAISE EXCEPTION 'Missing booking exclusion constraints';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE t.tgname = 'z_phase08_write_gate'
        AND t.tgenabled = 'O'
        AND n.nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) <> 59 THEN
        RAISE EXCEPTION 'Missing operational write gates';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE t.tgname = 'a_phase08_immutable'
        AND t.tgenabled = 'O'
        AND n.nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) <> 10 THEN
        RAISE EXCEPTION 'Missing immutable history protections';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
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
                RAISE EXCEPTION 'Unexpected privilege: % %.%',
                    role_name,item.schemaname,item.tablename;
            END IF;

            IF has_schema_privilege(
                role_name,item.schemaname,'USAGE,CREATE'
            ) THEN
                RAISE EXCEPTION 'Unexpected schema privilege';
            END IF;
        END LOOP;
    END LOOP;

    RAISE NOTICE 'TABLE COUNT: PASS';
    RAISE NOTICE 'BOOKING EXCLUSION CONSTRAINTS: PASS';
    RAISE NOTICE 'WRITE GATES: 59/59 PRESENT';
    RAISE NOTICE 'IMMUTABLE HISTORY: 10/10 PRESENT';
    RAISE NOTICE 'RESTRICTED DATABASE PRIVILEGES: PASS';
END;
$$;

SELECT schemaname,count(*) AS tables
FROM pg_tables
WHERE schemaname IN (
    'crm','marketing','self_ordering',
    'delivery','call_center','reservations'
)
GROUP BY schemaname
ORDER BY schemaname;

SELECT count(*) AS physical_constraints
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN (
    'crm','marketing','self_ordering',
    'delivery','call_center','reservations'
);

SELECT count(*) AS physical_indexes
FROM pg_indexes
WHERE schemaname IN (
    'crm','marketing','self_ordering',
    'delivery','call_center','reservations'
);

SELECT count(*) AS foreign_keys
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE c.contype = 'f'
AND n.nspname IN (
    'crm','marketing','self_ordering',
    'delivery','call_center','reservations'
);

DO $$
DECLARE
    cid uuid;
    bid uuid;
    customer uuid := gen_random_uuid();
    space uuid := gen_random_uuid();
    campaign uuid := gen_random_uuid();
    promo uuid := gen_random_uuid();
    pv uuid := gen_random_uuid();
    booking uuid := gen_random_uuid();
    quote uuid := gen_random_uuid();
    blocked boolean;
    start_time timestamptz := now() + interval '2 days';
BEGIN
    SELECT company_id,id INTO STRICT cid,bid
    FROM organization.branches
    ORDER BY id
    LIMIT 1;

    -- Verify fail-closed gate before temporarily
    -- disabling selected gates inside this rollback.

    blocked := false;

    BEGIN
        INSERT INTO crm.customers(
            company_id,customer_number,display_name
        )
        VALUES (cid,'P8-TEST','Synthetic customer');
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Write gate failed';
    END IF;

    RAISE NOTICE 'OPERATIONAL WRITE GATE: PASS';

    ALTER TABLE crm.customers
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.campaigns
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_versions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_conditions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_spaces
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_bookings
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_quotations
        DISABLE TRIGGER z_phase08_write_gate;

    -- Synthetic records exist only inside rehearsal.

    INSERT INTO crm.customers(
        id,company_id,customer_number,display_name
    )
    VALUES (
        customer,cid,'P8-TEST','Synthetic customer'
    );

    blocked := false;

    BEGIN
        UPDATE crm.customers
        SET email = 'synthetic@example.invalid',
            normalized_email = NULL
        WHERE id = customer;
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Email normalization failed';
    END IF;

    RAISE NOTICE 'CUSTOMER NORMALIZATION: PASS';

    INSERT INTO marketing.campaigns(
        id,company_id,code,name,
        starts_at,ends_at,currency_code
    )
    VALUES (
        campaign,cid,'P8-CAMP','Synthetic campaign',
        now(),now()+interval '7 days','PKR'
    );

    INSERT INTO marketing.promotions(
        id,company_id,campaign_id,code,name
    )
    VALUES (
        promo,cid,campaign,'P8-PROMO','Synthetic promotion'
    );

    INSERT INTO marketing.promotion_versions(
        id,company_id,promotion_id,version_number,
        starts_at,ends_at,currency_code,status
    )
    VALUES (
        pv,cid,promo,1,now(),
        now()+interval '7 days','PKR','DRAFT'
    );

    INSERT INTO marketing.promotion_conditions(
        company_id,promotion_version_id,
        condition_type,parameters
    )
    VALUES (
        cid,pv,'MINIMUM_SPEND','{"amount_minor":1000}'::jsonb
    );

    UPDATE marketing.promotion_versions
    SET status = 'PUBLISHED'
    WHERE id = pv;

    blocked := false;

    BEGIN
        UPDATE marketing.promotion_versions
        SET maximum_discount_minor = 500
        WHERE id = pv;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Published version protection failed';
    END IF;

    RAISE NOTICE 'PUBLISHED PROMOTION IMMUTABILITY: PASS';

    blocked := false;

    BEGIN
        UPDATE marketing.promotion_conditions
        SET parameters = '{"amount_minor":1}'::jsonb
        WHERE promotion_version_id = pv;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Published rule protection failed';
    END IF;

    RAISE NOTICE 'PUBLISHED RULE IMMUTABILITY: PASS';

    INSERT INTO reservations.banquet_spaces(
        id,company_id,branch_id,code,name,capacity
    )
    VALUES (
        space,cid,bid,'P8-SPACE','Synthetic hall',100
    );

    INSERT INTO reservations.banquet_bookings(
        id,company_id,branch_id,space_id,customer_id,
        booking_number,guest_count,starts_at,ends_at,status
    )
    VALUES (
        booking,cid,bid,space,customer,'P8-B001',50,
        start_time,start_time+interval '2 hours','CONFIRMED'
    );

    blocked := false;

    BEGIN
        INSERT INTO reservations.banquet_bookings(
            company_id,branch_id,space_id,customer_id,
            booking_number,guest_count,starts_at,ends_at,status
        )
        VALUES (
            cid,bid,space,customer,'P8-B002',40,
            start_time+interval '1 hour',
            start_time+interval '3 hours','CONFIRMED'
        );
    EXCEPTION WHEN exclusion_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Overlapping booking accepted';
    END IF;

    RAISE NOTICE 'BANQUET OVERLAP REJECTION: PASS';

    INSERT INTO reservations.banquet_bookings(
        company_id,branch_id,space_id,customer_id,
        booking_number,guest_count,starts_at,ends_at,status
    )
    VALUES (
        cid,bid,space,customer,'P8-B003',40,
        start_time+interval '2 hours',
        start_time+interval '4 hours','CONFIRMED'
    );

    RAISE NOTICE 'ADJACENT BOOKING ACCEPTANCE: PASS';

    blocked := false;

    BEGIN
        INSERT INTO reservations.banquet_bookings(
            company_id,branch_id,space_id,customer_id,
            booking_number,guest_count,starts_at,ends_at,
            hold_expires_at,status
        )
        VALUES (
            cid,bid,space,customer,'P8-B004',40,
            start_time+interval '1 day',
            start_time+interval '1 day 2 hours',
            now()-interval '1 hour','HOLD'
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid booking hold accepted';
    END IF;

    RAISE NOTICE 'INVALID HOLD REJECTION: PASS';

    INSERT INTO reservations.banquet_quotations(
        id,company_id,branch_id,booking_id,
        version_number,currency_code,subtotal_minor,
        discount_minor,tax_minor,total_minor,
        valid_until,status
    )
    VALUES (
        quote,cid,bid,booking,1,'PKR',
        10000,1000,500,9500,
        now()+interval '1 day','ACCEPTED'
    );

    blocked := false;

    BEGIN
        UPDATE reservations.banquet_quotations
        SET total_minor = 100
        WHERE id = quote;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Accepted quotation protection failed';
    END IF;

    RAISE NOTICE 'ACCEPTED QUOTATION IMMUTABILITY: PASS';

    -- Restore all temporarily disabled write gates.

    ALTER TABLE crm.customers
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.campaigns
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_versions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_conditions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_spaces
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_bookings
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_quotations
        ENABLE TRIGGER z_phase08_write_gate;

    RAISE NOTICE 'BEHAVIORAL CHECKS: 8/8 PASS';
END;
$$;

SELECT company_id,customer_number,id,status FROM crm.customers LIMIT 0;
SELECT code,company_id,currency_code,earning_unit_minor,id,name,points_per_unit,status FROM crm.loyalty_programs LIMIT 0;
SELECT code,company_id,id,minimum_points,name,program_id FROM crm.loyalty_tiers LIMIT 0;
SELECT code,company_id,id,name,points_cost,program_id,status FROM crm.loyalty_rewards LIMIT 0;
SELECT code,company_id,currency_code,ends_at,id,name,starts_at,status FROM marketing.campaigns LIMIT 0;
SELECT campaign_id,code,company_id,id,name,status FROM marketing.promotions LIMIT 0;
SELECT company_id,currency_code,ends_at,id,promotion_id,stackable,starts_at,status,version_number FROM marketing.promotion_versions LIMIT 0;
SELECT branch_id,company_id,expires_at,id,revoked_at,table_id FROM self_ordering.qr_codes LIMIT 0;
SELECT branch_id,company_id,id,name,status FROM self_ordering.kiosk_devices LIMIT 0;
SELECT branch_id,channel_type,code,company_id,id,is_enabled,name FROM delivery.ordering_channels LIMIT 0;
SELECT branch_id,code,company_id,id,name,status FROM delivery.delivery_zones LIMIT 0;
SELECT branch_id,capacity,company_id,ends_at,id,reserved_count,starts_at,zone_id FROM delivery.delivery_slots LIMIT 0;
SELECT branch_id,company_id,currency_code,fee_minor,id,order_id,status,zone_id FROM delivery.delivery_orders LIMIT 0;
SELECT branch_id,company_id,employee_id,id,status FROM delivery.delivery_riders LIMIT 0;
SELECT agent_code,branch_id,company_id,id,is_active FROM call_center.agent_profiles LIMIT 0;
SELECT agent_id,branch_id,company_id,direction,ended_at,id,started_at FROM call_center.call_interactions LIMIT 0;
SELECT branch_id,case_number,category,company_id,id,priority,status FROM call_center.support_cases LIMIT 0;
SELECT branch_id,company_id,ends_at,id,party_size,reservation_number,starts_at,status FROM reservations.reservations LIMIT 0;
SELECT branch_id,company_id,id,joined_at,party_size,status FROM reservations.waiting_list LIMIT 0;
SELECT branch_id,capacity,code,company_id,id,name,status FROM reservations.banquet_spaces LIMIT 0;
SELECT base_price_minor,branch_id,code,company_id,currency_code,id,name,status FROM reservations.banquet_packages LIMIT 0;
SELECT booking_number,branch_id,company_id,ends_at,guest_count,id,space_id,starts_at,status FROM reservations.banquet_bookings LIMIT 0;

RESET ROLE;

ROLLBACK;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) THEN
        RAISE EXCEPTION 'Rollback failed';
    END IF;

    IF (
        SELECT count(*) FROM migration_control.applied_migrations
    ) <> 35 THEN
        RAISE EXCEPTION 'Migration ledger changed';
    END IF;

    RAISE NOTICE 'ROLLBACK VERIFIED: PASS';
END;
$$;
