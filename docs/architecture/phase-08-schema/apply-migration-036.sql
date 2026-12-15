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
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 35 THEN
        RAISE EXCEPTION 'Incorrect migration baseline';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '035%'
        AND lower(checksum_sha256) =
        '0cf044f10095133b54ed54cf271e1aceb4e9a7715f8ddd3cb4e6a2254a2ecd4f'
    ) THEN
        RAISE EXCEPTION 'Migration 035 checksum mismatch';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
    ) THEN
        RAISE EXCEPTION 'Phase 8 schemas already exist';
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

GRANT USAGE ON SCHEMA crm TO prime_press_runtime;

GRANT USAGE ON SCHEMA marketing TO prime_press_runtime;

GRANT USAGE ON SCHEMA self_ordering TO prime_press_runtime;

GRANT USAGE ON SCHEMA delivery TO prime_press_runtime;

GRANT USAGE ON SCHEMA call_center TO prime_press_runtime;

GRANT USAGE ON SCHEMA reservations TO prime_press_runtime;

GRANT SELECT (company_id,customer_number,id,status) ON crm.customers TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,earning_unit_minor,id,name,points_per_unit,status) ON crm.loyalty_programs TO prime_press_runtime;

GRANT SELECT (code,company_id,id,minimum_points,name,program_id) ON crm.loyalty_tiers TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,points_cost,program_id,status) ON crm.loyalty_rewards TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,ends_at,id,name,starts_at,status) ON marketing.campaigns TO prime_press_runtime;

GRANT SELECT (campaign_id,code,company_id,id,name,status) ON marketing.promotions TO prime_press_runtime;

GRANT SELECT (company_id,currency_code,ends_at,id,promotion_id,stackable,starts_at,status,version_number) ON marketing.promotion_versions TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,expires_at,id,revoked_at,table_id) ON self_ordering.qr_codes TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,id,name,status) ON self_ordering.kiosk_devices TO prime_press_runtime;

GRANT SELECT (branch_id,channel_type,code,company_id,id,is_enabled,name) ON delivery.ordering_channels TO prime_press_runtime;

GRANT SELECT (branch_id,code,company_id,id,name,status) ON delivery.delivery_zones TO prime_press_runtime;

GRANT SELECT (branch_id,capacity,company_id,ends_at,id,reserved_count,starts_at,zone_id) ON delivery.delivery_slots TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,currency_code,fee_minor,id,order_id,status,zone_id) ON delivery.delivery_orders TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,employee_id,id,status) ON delivery.delivery_riders TO prime_press_runtime;

GRANT SELECT (agent_code,branch_id,company_id,id,is_active) ON call_center.agent_profiles TO prime_press_runtime;

GRANT SELECT (agent_id,branch_id,company_id,direction,ended_at,id,started_at) ON call_center.call_interactions TO prime_press_runtime;

GRANT SELECT (branch_id,case_number,category,company_id,id,priority,status) ON call_center.support_cases TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,ends_at,id,party_size,reservation_number,starts_at,status) ON reservations.reservations TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,id,joined_at,party_size,status) ON reservations.waiting_list TO prime_press_runtime;

GRANT SELECT (branch_id,capacity,code,company_id,id,name,status) ON reservations.banquet_spaces TO prime_press_runtime;

GRANT SELECT (base_price_minor,branch_id,code,company_id,currency_code,id,name,status) ON reservations.banquet_packages TO prime_press_runtime;

GRANT SELECT (booking_number,branch_id,company_id,ends_at,guest_count,id,space_id,starts_at,status) ON reservations.banquet_bookings TO prime_press_runtime;

INSERT INTO access.role_permissions
    (company_id,role_id,permission_id,identity_domain)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN ('call_center.operations.read','crm.directory.read','crm.loyalty.read','delivery.configuration.read','delivery.orders.read','delivery.riders.read','marketing.campaigns.read','marketing.promotions.read','reservations.banquet.read','reservations.calendar.read','self_ordering.configuration.read');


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
        RAISE EXCEPTION 'Incorrect table count';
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
        RAISE EXCEPTION 'Missing write protection';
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
                'INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
            ) OR has_any_column_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION 'Unexpected write privilege';
            END IF;

            IF role_name <> 'prime_press_runtime'
               AND has_any_column_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'SELECT'
            ) THEN
                RAISE EXCEPTION 'Unexpected private read privilege';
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
        WHERE n.nspname IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
        AND has_function_privilege(
            roles.role_name,p.oid,'EXECUTE'
        )
    ) THEN
        RAISE EXCEPTION 'Unexpected function execution privilege';
    END IF;

    RAISE NOTICE 'DATABASE WRITE AND FUNCTION SECURITY: PASS';
END;
$$;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns c
        WHERE c.table_schema IN (
            'crm','marketing','self_ordering',
            'delivery','call_center','reservations'
        )
        AND has_column_privilege(
            'prime_press_runtime',
            format('%I.%I',c.table_schema,c.table_name),
            c.column_name,
            'SELECT'
        )
        AND NOT EXISTS (
            SELECT 1
            FROM (VALUES
                ('crm.customers','company_id'),
('crm.customers','customer_number'),
('crm.customers','id'),
('crm.customers','status'),
('crm.loyalty_programs','code'),
('crm.loyalty_programs','company_id'),
('crm.loyalty_programs','currency_code'),
('crm.loyalty_programs','earning_unit_minor'),
('crm.loyalty_programs','id'),
('crm.loyalty_programs','name'),
('crm.loyalty_programs','points_per_unit'),
('crm.loyalty_programs','status'),
('crm.loyalty_tiers','code'),
('crm.loyalty_tiers','company_id'),
('crm.loyalty_tiers','id'),
('crm.loyalty_tiers','minimum_points'),
('crm.loyalty_tiers','name'),
('crm.loyalty_tiers','program_id'),
('crm.loyalty_rewards','code'),
('crm.loyalty_rewards','company_id'),
('crm.loyalty_rewards','id'),
('crm.loyalty_rewards','name'),
('crm.loyalty_rewards','points_cost'),
('crm.loyalty_rewards','program_id'),
('crm.loyalty_rewards','status'),
('marketing.campaigns','code'),
('marketing.campaigns','company_id'),
('marketing.campaigns','currency_code'),
('marketing.campaigns','ends_at'),
('marketing.campaigns','id'),
('marketing.campaigns','name'),
('marketing.campaigns','starts_at'),
('marketing.campaigns','status'),
('marketing.promotions','campaign_id'),
('marketing.promotions','code'),
('marketing.promotions','company_id'),
('marketing.promotions','id'),
('marketing.promotions','name'),
('marketing.promotions','status'),
('marketing.promotion_versions','company_id'),
('marketing.promotion_versions','currency_code'),
('marketing.promotion_versions','ends_at'),
('marketing.promotion_versions','id'),
('marketing.promotion_versions','promotion_id'),
('marketing.promotion_versions','stackable'),
('marketing.promotion_versions','starts_at'),
('marketing.promotion_versions','status'),
('marketing.promotion_versions','version_number'),
('self_ordering.qr_codes','branch_id'),
('self_ordering.qr_codes','company_id'),
('self_ordering.qr_codes','expires_at'),
('self_ordering.qr_codes','id'),
('self_ordering.qr_codes','revoked_at'),
('self_ordering.qr_codes','table_id'),
('self_ordering.kiosk_devices','branch_id'),
('self_ordering.kiosk_devices','company_id'),
('self_ordering.kiosk_devices','id'),
('self_ordering.kiosk_devices','name'),
('self_ordering.kiosk_devices','status'),
('delivery.ordering_channels','branch_id'),
('delivery.ordering_channels','channel_type'),
('delivery.ordering_channels','code'),
('delivery.ordering_channels','company_id'),
('delivery.ordering_channels','id'),
('delivery.ordering_channels','is_enabled'),
('delivery.ordering_channels','name'),
('delivery.delivery_zones','branch_id'),
('delivery.delivery_zones','code'),
('delivery.delivery_zones','company_id'),
('delivery.delivery_zones','id'),
('delivery.delivery_zones','name'),
('delivery.delivery_zones','status'),
('delivery.delivery_slots','branch_id'),
('delivery.delivery_slots','capacity'),
('delivery.delivery_slots','company_id'),
('delivery.delivery_slots','ends_at'),
('delivery.delivery_slots','id'),
('delivery.delivery_slots','reserved_count'),
('delivery.delivery_slots','starts_at'),
('delivery.delivery_slots','zone_id'),
('delivery.delivery_orders','branch_id'),
('delivery.delivery_orders','company_id'),
('delivery.delivery_orders','currency_code'),
('delivery.delivery_orders','fee_minor'),
('delivery.delivery_orders','id'),
('delivery.delivery_orders','order_id'),
('delivery.delivery_orders','status'),
('delivery.delivery_orders','zone_id'),
('delivery.delivery_riders','branch_id'),
('delivery.delivery_riders','company_id'),
('delivery.delivery_riders','employee_id'),
('delivery.delivery_riders','id'),
('delivery.delivery_riders','status'),
('call_center.agent_profiles','agent_code'),
('call_center.agent_profiles','branch_id'),
('call_center.agent_profiles','company_id'),
('call_center.agent_profiles','id'),
('call_center.agent_profiles','is_active'),
('call_center.call_interactions','agent_id'),
('call_center.call_interactions','branch_id'),
('call_center.call_interactions','company_id'),
('call_center.call_interactions','direction'),
('call_center.call_interactions','ended_at'),
('call_center.call_interactions','id'),
('call_center.call_interactions','started_at'),
('call_center.support_cases','branch_id'),
('call_center.support_cases','case_number'),
('call_center.support_cases','category'),
('call_center.support_cases','company_id'),
('call_center.support_cases','id'),
('call_center.support_cases','priority'),
('call_center.support_cases','status'),
('reservations.reservations','branch_id'),
('reservations.reservations','company_id'),
('reservations.reservations','ends_at'),
('reservations.reservations','id'),
('reservations.reservations','party_size'),
('reservations.reservations','reservation_number'),
('reservations.reservations','starts_at'),
('reservations.reservations','status'),
('reservations.waiting_list','branch_id'),
('reservations.waiting_list','company_id'),
('reservations.waiting_list','id'),
('reservations.waiting_list','joined_at'),
('reservations.waiting_list','party_size'),
('reservations.waiting_list','status'),
('reservations.banquet_spaces','branch_id'),
('reservations.banquet_spaces','capacity'),
('reservations.banquet_spaces','code'),
('reservations.banquet_spaces','company_id'),
('reservations.banquet_spaces','id'),
('reservations.banquet_spaces','name'),
('reservations.banquet_spaces','status'),
('reservations.banquet_packages','base_price_minor'),
('reservations.banquet_packages','branch_id'),
('reservations.banquet_packages','code'),
('reservations.banquet_packages','company_id'),
('reservations.banquet_packages','currency_code'),
('reservations.banquet_packages','id'),
('reservations.banquet_packages','name'),
('reservations.banquet_packages','status'),
('reservations.banquet_bookings','booking_number'),
('reservations.banquet_bookings','branch_id'),
('reservations.banquet_bookings','company_id'),
('reservations.banquet_bookings','ends_at'),
('reservations.banquet_bookings','guest_count'),
('reservations.banquet_bookings','id'),
('reservations.banquet_bookings','space_id'),
('reservations.banquet_bookings','starts_at'),
('reservations.banquet_bookings','status')
            ) AS allowed(table_name,column_name)
            WHERE allowed.table_name =
                c.table_schema || '.' || c.table_name
              AND allowed.column_name = c.column_name
        )
    ) THEN
        RAISE EXCEPTION 'Unexpected runtime column access';
    END IF;

    RAISE NOTICE 'RUNTIME COLUMN ALLOWLIST: PASS';
END;
$$;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.permissions p ON p.id = rp.permission_id
        JOIN access.roles r ON r.id = rp.role_id
        WHERE p.module_code IN (21,28,7,11,12,5)
        AND p.code IN ('call_center.operations.read','crm.directory.read','crm.loyalty.read','delivery.configuration.read','delivery.orders.read','delivery.riders.read','marketing.campaigns.read','marketing.promotions.read','reservations.banquet.read','reservations.calendar.read','self_ordering.configuration.read')
        AND r.code <> 'SUPER_ADMIN'
    ) THEN
        RAISE EXCEPTION 'Unexpected Phase 8 role assignment';
    END IF;
END;
$$;

RESET ROLE;
SET LOCAL ROLE prime_press_runtime;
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

INSERT INTO migration_control.applied_migrations
    (migration_name,checksum_sha256,applied_at,applied_by)
VALUES (
    '036-phase-08-customers-channels.sql',
    'c1ee043ca4d1c27d44c417622a86e1ac19bbefdebd39cf61e6f17f80a52017ee',
    now(),
    current_user
);

COMMIT;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT schemaname,count(*) AS tables
FROM pg_tables
WHERE schemaname IN (
    'crm','marketing','self_ordering',
    'delivery','call_center','reservations'
)
GROUP BY schemaname
ORDER BY schemaname;
