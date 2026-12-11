-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch A: Organization and currencies
-- Status: DRAFT - DO NOT EXECUTE
-- PostgreSQL schema review required.

CREATE SCHEMA IF NOT EXISTS organization;
CREATE SCHEMA IF NOT EXISTS identity;
CREATE SCHEMA IF NOT EXISTS access;
CREATE SCHEMA IF NOT EXISTS configuration;
CREATE SCHEMA IF NOT EXISTS audit;
CREATE SCHEMA IF NOT EXISTS platform;

-- DB-20: Currency catalog

CREATE TABLE configuration.currencies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    code VARCHAR(3) NOT NULL,
    name VARCHAR(100) NOT NULL,
    symbol VARCHAR(16) NOT NULL,

    minor_unit_digits SMALLINT NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT currencies_code_unique
        UNIQUE (code),

    CONSTRAINT currencies_code_format
        CHECK (code ~ '^[A-Z]{3}$'),

    CONSTRAINT currencies_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT currencies_minor_units_valid
        CHECK (minor_unit_digits BETWEEN 0 AND 4),

    CONSTRAINT currencies_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

-- DB-01: Companies

CREATE TABLE organization.companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name VARCHAR(150) NOT NULL,
    legal_name VARCHAR(200),
    code VARCHAR(32) NOT NULL,

    country_code VARCHAR(2) NOT NULL,
    default_currency VARCHAR(3) NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT companies_code_unique
        UNIQUE (code),

    CONSTRAINT companies_currency_fk
        FOREIGN KEY (default_currency)
        REFERENCES configuration.currencies (code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    CONSTRAINT companies_code_format
        CHECK (code ~ '^[A-Z0-9_-]{2,32}$'),

    CONSTRAINT companies_country_format
        CHECK (country_code ~ '^[A-Z]{2}$'),

    CONSTRAINT companies_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT companies_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT companies_version_valid
        CHECK (version > 0)
);

-- DB-02: Brands

CREATE TABLE organization.brands (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    name VARCHAR(150) NOT NULL,
    code VARCHAR(32) NOT NULL,

    logo_file_id UUID,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT brands_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT brands_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT brands_company_code_unique
        UNIQUE (company_id, code),

    CONSTRAINT brands_code_format
        CHECK (code ~ '^[A-Z0-9_-]{2,32}$'),

    CONSTRAINT brands_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT brands_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT brands_version_valid
        CHECK (version > 0)
);

-- DB-03: Branches / outlets

CREATE TABLE organization.branches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    brand_id UUID NOT NULL,

    code VARCHAR(32) NOT NULL,
    name VARCHAR(150) NOT NULL,

    address TEXT,
    city VARCHAR(100),
    country_code VARCHAR(2) NOT NULL,

    timezone VARCHAR(100) NOT NULL DEFAULT 'Asia/Karachi',

    currency_code VARCHAR(3) NOT NULL,

    business_day_cutoff TIME NOT NULL DEFAULT '04:00:00',

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT branches_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT branches_brand_scope_fk
        FOREIGN KEY (company_id, brand_id)
        REFERENCES organization.brands (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT branches_currency_fk
        FOREIGN KEY (currency_code)
        REFERENCES configuration.currencies (code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    CONSTRAINT branches_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT branches_company_code_unique
        UNIQUE (company_id, code),

    CONSTRAINT branches_code_format
        CHECK (code ~ '^[A-Z0-9_-]{2,32}$'),

    CONSTRAINT branches_country_format
        CHECK (country_code ~ '^[A-Z]{2}$'),

    CONSTRAINT branches_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT branches_timezone_not_blank
        CHECK (length(btrim(timezone)) > 0),

    CONSTRAINT branches_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT branches_version_valid
        CHECK (version > 0)
);

-- Query indexes

CREATE INDEX brands_company_status_idx
    ON organization.brands (company_id, status);

CREATE INDEX branches_company_status_idx
    ON organization.branches (company_id, status);

CREATE INDEX branches_company_brand_idx
    ON organization.branches (company_id, brand_id);

CREATE INDEX companies_currency_idx
    ON organization.companies (default_currency);

CREATE INDEX branches_currency_idx
    ON organization.branches (currency_code);

-- Deferred integrity requirements:
--
-- 1. Add created_by foreign keys after identity.users exists.
-- 2. Enforce company scope on applicable creator references.
-- 3. Add logo_file_id scoped foreign key after stored_files exists.
-- 4. Validate timezone against supported IANA timezone identifiers.
-- 5. Enforce ISO currency and country codes in validated services.
-- 6. Enforce active parent status in transactional services.
-- 7. Prevent historical currency changes from altering past records.
-- 8. Enforce the single-company deployment invariant.
-- 9. Maintain updated_at and version during authorized updates.
-- 10. Apply restricted runtime grants after all schemas exist.
--
-- No seed records or migrations executed in this draft.
