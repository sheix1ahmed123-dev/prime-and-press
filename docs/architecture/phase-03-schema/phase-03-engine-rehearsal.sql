BEGIN;

SET LOCAL statement_timeout = '60s';
SET LOCAL lock_timeout = '5s';

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press_validation' THEN
        RAISE EXCEPTION 'Incorrect validation database';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'inventory','menu','recipes','suppliers'
        )
    ) THEN
        RAISE EXCEPTION 'Phase 3 schemas already exist';
    END IF;
END
$guard$;

SET LOCAL ROLE prime_press_owner;
-- Prime & Press
-- Phase 3 combined physical schema
-- DRAFT: Do not execute before physical schema approval.

CREATE SCHEMA inventory;
CREATE SCHEMA menu;
CREATE SCHEMA recipes;
CREATE SCHEMA suppliers;

-- ==========================================
-- INVENTORY MASTER DATA
-- ==========================================

CREATE TABLE inventory.units (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    code VARCHAR(32) NOT NULL,
    name VARCHAR(100) NOT NULL,
    dimension VARCHAR(20) NOT NULL
        CHECK (dimension IN ('MASS','VOLUME','COUNT','LENGTH')),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code)
);

CREATE TABLE inventory.unit_conversions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    from_unit_id UUID NOT NULL,
    to_unit_id UUID NOT NULL,
    factor NUMERIC(20,10) NOT NULL CHECK (factor > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (from_unit_id <> to_unit_id),
    UNIQUE (company_id,from_unit_id,to_unit_id),
    FOREIGN KEY (company_id,from_unit_id)
        REFERENCES inventory.units(company_id,id),
    FOREIGN KEY (company_id,to_unit_id)
        REFERENCES inventory.units(company_id,id)
);

CREATE TABLE inventory.ingredient_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    name VARCHAR(120) NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,name)
);

CREATE TABLE inventory.ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    category_id UUID NOT NULL,
    base_unit_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    is_perishable BOOLEAN NOT NULL DEFAULT FALSE,
    shelf_life_days INTEGER CHECK (shelf_life_days > 0),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code),
    FOREIGN KEY (company_id,category_id)
        REFERENCES inventory.ingredient_categories(company_id,id),
    FOREIGN KEY (company_id,base_unit_id)
        REFERENCES inventory.units(company_id,id)
);

CREATE TABLE inventory.stock_locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(150) NOT NULL,
    location_type VARCHAR(20) NOT NULL
        CHECK (location_type IN (
            'STORE','KITCHEN','BAR','WAREHOUSE','OTHER'
        )),
    negative_stock_policy VARCHAR(10) NOT NULL DEFAULT 'BLOCK'
        CHECK (negative_stock_policy IN ('BLOCK','WARN','ALLOW')),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,branch_id,code),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

-- ==========================================
-- MENU CATALOG
-- ==========================================

CREATE TABLE menu.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    parent_id UUID,
    name VARCHAR(120) NOT NULL,
    code VARCHAR(40) NOT NULL,
    description TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code),
    CHECK (parent_id IS DISTINCT FROM id),
    FOREIGN KEY (company_id,parent_id)
        REFERENCES menu.categories(company_id,id)
);

CREATE TABLE menu.items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    category_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    preparation_minutes INTEGER NOT NULL DEFAULT 0
        CHECK (preparation_minutes >= 0),
    track_inventory BOOLEAN NOT NULL DEFAULT TRUE,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code),
    FOREIGN KEY (company_id,category_id)
        REFERENCES menu.categories(company_id,id)
);

CREATE TABLE menu.item_variants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    item_id UUID NOT NULL,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,item_id,id),
    UNIQUE (company_id,item_id,code),
    FOREIGN KEY (company_id,item_id)
        REFERENCES menu.items(company_id,id)
);

CREATE UNIQUE INDEX menu_one_default_variant
ON menu.item_variants(company_id,item_id)
WHERE is_default AND status = 'ACTIVE';

CREATE TABLE menu.modifier_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    name VARCHAR(120) NOT NULL,
    min_selections INTEGER NOT NULL DEFAULT 0
        CHECK (min_selections >= 0),
    max_selections INTEGER NOT NULL DEFAULT 1
        CHECK (max_selections >= 1),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (max_selections >= min_selections),
    UNIQUE (company_id,id)
);

CREATE TABLE menu.modifier_options (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    group_id UUID NOT NULL,
    name VARCHAR(120) NOT NULL,
    price_delta_minor BIGINT NOT NULL DEFAULT 0
        CHECK (price_delta_minor >= 0),
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,group_id,name),
    FOREIGN KEY (company_id,group_id)
        REFERENCES menu.modifier_groups(company_id,id)
);

CREATE TABLE menu.item_modifier_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    item_id UUID NOT NULL,
    group_id UUID NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    UNIQUE (company_id,item_id,group_id),
    FOREIGN KEY (company_id,item_id)
        REFERENCES menu.items(company_id,id),
    FOREIGN KEY (company_id,group_id)
        REFERENCES menu.modifier_groups(company_id,id)
);

CREATE TABLE menu.branch_prices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    variant_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    amount_minor BIGINT NOT NULL CHECK (amount_minor >= 0),
    effective_from TIMESTAMPTZ NOT NULL DEFAULT now(),
    effective_to TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (
        effective_to IS NULL OR effective_to > effective_from
    ),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,variant_id,effective_from),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY (company_id,variant_id)
        REFERENCES menu.item_variants(company_id,id)
);

CREATE UNIQUE INDEX menu_one_open_price
ON menu.branch_prices(company_id,branch_id,variant_id)
WHERE effective_to IS NULL;

CREATE TABLE menu.branch_availability (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    variant_id UUID NOT NULL,
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    unavailable_reason VARCHAR(500),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,variant_id),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY (company_id,variant_id)
        REFERENCES menu.item_variants(company_id,id)
);

CREATE TABLE menu.item_media (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    item_id UUID NOT NULL,
    stored_file_id UUID NOT NULL,
    alt_text VARCHAR(250),
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,item_id,stored_file_id),
    FOREIGN KEY (company_id,item_id)
        REFERENCES menu.items(company_id,id)
);

CREATE UNIQUE INDEX menu_one_primary_image
ON menu.item_media(company_id,item_id)
WHERE is_primary;

-- ==========================================
-- RECIPE MANAGEMENT
-- ==========================================

CREATE TABLE recipes.recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    variant_id UUID NOT NULL,
    name VARCHAR(150) NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,variant_id),
    FOREIGN KEY (company_id,variant_id)
        REFERENCES menu.item_variants(company_id,id)
);

CREATE TABLE recipes.recipe_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    recipe_id UUID NOT NULL,
    version_number INTEGER NOT NULL CHECK (version_number > 0),
    yield_quantity NUMERIC(20,6) NOT NULL DEFAULT 1
        CHECK (yield_quantity > 0),
    instructions TEXT,
    status VARCHAR(16) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT','PUBLISHED','RETIRED')),
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (
        (status = 'DRAFT' AND published_at IS NULL)
        OR
        (status IN ('PUBLISHED','RETIRED') AND published_at IS NOT NULL)
    ),
    UNIQUE (company_id,id),
    UNIQUE (company_id,recipe_id,version_number),
    FOREIGN KEY (company_id,recipe_id)
        REFERENCES recipes.recipes(company_id,id)
);

CREATE UNIQUE INDEX recipe_one_published_version
ON recipes.recipe_versions(company_id,recipe_id)
WHERE status = 'PUBLISHED';

CREATE TABLE recipes.recipe_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    recipe_version_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    unit_id UUID NOT NULL,
    quantity NUMERIC(20,6) NOT NULL CHECK (quantity > 0),
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity > 0),
    wastage_percent NUMERIC(9,6) NOT NULL DEFAULT 0
        CHECK (wastage_percent BETWEEN 0 AND 100),
    UNIQUE (company_id,recipe_version_id,ingredient_id),
    FOREIGN KEY (company_id,recipe_version_id)
        REFERENCES recipes.recipe_versions(company_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id),
    FOREIGN KEY (company_id,unit_id)
        REFERENCES inventory.units(company_id,id)
);

CREATE TABLE recipes.modifier_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    modifier_option_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    base_quantity NUMERIC(20,6) NOT NULL CHECK (base_quantity > 0),
    UNIQUE (company_id,modifier_option_id,ingredient_id),
    FOREIGN KEY (company_id,modifier_option_id)
        REFERENCES menu.modifier_options(company_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id)
);

-- ==========================================
-- INVENTORY OPERATIONS
-- ==========================================

CREATE TABLE inventory.stock_balances (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    location_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    quantity NUMERIC(20,6) NOT NULL DEFAULT 0,
    average_unit_cost NUMERIC(20,6) NOT NULL DEFAULT 0
        CHECK (average_unit_cost >= 0),
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,location_id,ingredient_id),
    FOREIGN KEY (company_id,branch_id,location_id)
        REFERENCES inventory.stock_locations(company_id,branch_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id)
);

CREATE TABLE inventory.stock_movements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    location_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    movement_type VARCHAR(30) NOT NULL
        CHECK (movement_type IN (
            'OPENING','PURCHASE_RECEIPT','SALE_CONSUMPTION',
            'ADJUSTMENT','WASTAGE','TRANSFER_IN','TRANSFER_OUT',
            'PRODUCTION_IN','PRODUCTION_OUT','REVERSAL'
        )),
    quantity_delta NUMERIC(20,6) NOT NULL
        CHECK (quantity_delta <> 0),
    unit_cost NUMERIC(20,6) NOT NULL CHECK (unit_cost >= 0),
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    source_type VARCHAR(40) NOT NULL,
    source_id UUID NOT NULL,
    source_line_key VARCHAR(100) NOT NULL,
    idempotency_key VARCHAR(150) NOT NULL,
    reversal_of UUID,
    reason VARCHAR(500),
    actor_user_id UUID,
    business_date DATE NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,idempotency_key),
    UNIQUE (
        company_id,branch_id,location_id,ingredient_id,
        movement_type,source_type,source_id,source_line_key
    ),
    CHECK (
        (movement_type = 'REVERSAL' AND reversal_of IS NOT NULL)
        OR
        (movement_type <> 'REVERSAL' AND reversal_of IS NULL)
    ),
    FOREIGN KEY (company_id,branch_id,location_id)
        REFERENCES inventory.stock_locations(company_id,branch_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id),
    FOREIGN KEY (company_id,reversal_of)
        REFERENCES inventory.stock_movements(company_id,id)
);

CREATE TABLE inventory.stock_adjustments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    location_id UUID NOT NULL,
    adjustment_type VARCHAR(20) NOT NULL
        CHECK (adjustment_type IN (
            'OPENING','CORRECTION','WASTAGE','STOCK_COUNT'
        )),
    reason VARCHAR(500) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN (
            'DRAFT','PENDING_APPROVAL','APPROVED',
            'REJECTED','POSTED','CANCELLED'
        )),
    approval_request_id UUID,
    created_by UUID NOT NULL,
    approved_by UUID,
    posted_at TIMESTAMPTZ,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (approved_by IS DISTINCT FROM created_by),
    CHECK (
        status NOT IN ('APPROVED','POSTED')
        OR (
            approved_by IS NOT NULL
            AND approval_request_id IS NOT NULL
        )
    ),
    CHECK (status <> 'POSTED' OR posted_at IS NOT NULL),
    UNIQUE (company_id,id),
    FOREIGN KEY (company_id,branch_id,location_id)
        REFERENCES inventory.stock_locations(company_id,branch_id,id)
);

CREATE TABLE inventory.stock_adjustment_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    adjustment_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    quantity_delta NUMERIC(20,6) NOT NULL
        CHECK (quantity_delta <> 0),
    unit_cost NUMERIC(20,6) NOT NULL CHECK (unit_cost >= 0),
    UNIQUE (company_id,adjustment_id,ingredient_id),
    FOREIGN KEY (company_id,adjustment_id)
        REFERENCES inventory.stock_adjustments(company_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id)
);

CREATE TABLE inventory.reorder_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    location_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    minimum_quantity NUMERIC(20,6) NOT NULL
        CHECK (minimum_quantity >= 0),
    reorder_quantity NUMERIC(20,6) NOT NULL
        CHECK (reorder_quantity > 0),
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,branch_id,location_id,ingredient_id),
    FOREIGN KEY (company_id,branch_id,location_id)
        REFERENCES inventory.stock_locations(company_id,branch_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id)
);

-- ==========================================
-- SUPPLIER MANAGEMENT
-- ==========================================

CREATE TABLE suppliers.suppliers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES organization.companies(id),
    code VARCHAR(40) NOT NULL,
    name VARCHAR(150) NOT NULL,
    legal_name VARCHAR(200),
    tax_registration_number VARCHAR(100),
    email VARCHAR(254),
    phone VARCHAR(32),
    payment_terms_days INTEGER NOT NULL DEFAULT 0
        CHECK (payment_terms_days >= 0),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,id),
    UNIQUE (company_id,code)
);

CREATE TABLE suppliers.contacts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    name VARCHAR(150) NOT NULL,
    designation VARCHAR(100),
    email VARCHAR(254),
    phone VARCHAR(32),
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    FOREIGN KEY (company_id,supplier_id)
        REFERENCES suppliers.suppliers(company_id,id)
);

CREATE UNIQUE INDEX supplier_one_primary_contact
ON suppliers.contacts(company_id,supplier_id)
WHERE is_primary;

CREATE TABLE suppliers.addresses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    address_type VARCHAR(20) NOT NULL
        CHECK (address_type IN (
            'REGISTERED','BILLING','WAREHOUSE','OTHER'
        )),
    address_line VARCHAR(1000) NOT NULL,
    city VARCHAR(100),
    postal_code VARCHAR(20),
    country_code VARCHAR(2) NOT NULL,
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    FOREIGN KEY (company_id,supplier_id)
        REFERENCES suppliers.suppliers(company_id,id)
);

CREATE TABLE suppliers.ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    ingredient_id UUID NOT NULL,
    purchase_unit_id UUID NOT NULL,
    supplier_item_code VARCHAR(80),
    lead_time_days INTEGER NOT NULL DEFAULT 0
        CHECK (lead_time_days >= 0),
    minimum_order_quantity NUMERIC(20,6) NOT NULL DEFAULT 1
        CHECK (minimum_order_quantity > 0),
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    version INTEGER NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (
        company_id,supplier_id,ingredient_id,purchase_unit_id
    ),
    FOREIGN KEY (company_id,supplier_id)
        REFERENCES suppliers.suppliers(company_id,id),
    FOREIGN KEY (company_id,ingredient_id)
        REFERENCES inventory.ingredients(company_id,id),
    FOREIGN KEY (company_id,purchase_unit_id)
        REFERENCES inventory.units(company_id,id)
);

CREATE TABLE suppliers.price_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_ingredient_id UUID NOT NULL,
    currency_code VARCHAR(3) NOT NULL
        REFERENCES configuration.currencies(code),
    unit_price NUMERIC(20,6) NOT NULL CHECK (unit_price >= 0),
    effective_from TIMESTAMPTZ NOT NULL DEFAULT now(),
    effective_to TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (
        effective_to IS NULL OR effective_to > effective_from
    ),
    UNIQUE (
        company_id,supplier_ingredient_id,
        currency_code,effective_from
    ),
    FOREIGN KEY (company_id,supplier_ingredient_id)
        REFERENCES suppliers.ingredients(company_id,id)
);

CREATE UNIQUE INDEX supplier_one_open_price
ON suppliers.price_history(
    company_id,supplier_ingredient_id,currency_code
)
WHERE effective_to IS NULL;

CREATE TABLE suppliers.branch_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','INACTIVE')),
    UNIQUE (company_id,supplier_id,branch_id),
    FOREIGN KEY (company_id,supplier_id)
        REFERENCES suppliers.suppliers(company_id,id),
    FOREIGN KEY (company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE TABLE suppliers.documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL,
    supplier_id UUID NOT NULL,
    stored_file_id UUID NOT NULL,
    document_type VARCHAR(50) NOT NULL,
    expiry_date DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (company_id,supplier_id,stored_file_id),
    FOREIGN KEY (company_id,supplier_id)
        REFERENCES suppliers.suppliers(company_id,id)
);

-- ==========================================
-- PERFORMANCE INDEXES
-- ==========================================

CREATE INDEX menu_items_category_idx
ON menu.items(company_id,category_id,status,name,id);

CREATE INDEX menu_items_directory_idx
ON menu.items(company_id,status,name,id);

CREATE INDEX menu_variants_item_idx
ON menu.item_variants(company_id,item_id,status);

CREATE INDEX menu_branch_prices_lookup_idx
ON menu.branch_prices(
    company_id,branch_id,variant_id,effective_from DESC
);

CREATE INDEX menu_availability_lookup_idx
ON menu.branch_availability(
    company_id,branch_id,is_available,variant_id
);

CREATE INDEX ingredient_directory_idx
ON inventory.ingredients(company_id,status,name,id);

CREATE INDEX ingredient_category_idx
ON inventory.ingredients(company_id,category_id,status);

CREATE INDEX stock_location_directory_idx
ON inventory.stock_locations(company_id,branch_id,status);

CREATE INDEX stock_movement_history_idx
ON inventory.stock_movements(
    company_id,branch_id,ingredient_id,occurred_at DESC,id
);

CREATE INDEX stock_movement_location_idx
ON inventory.stock_movements(
    company_id,branch_id,location_id,occurred_at DESC
);

CREATE INDEX stock_movement_source_idx
ON inventory.stock_movements(company_id,source_type,source_id);

CREATE INDEX stock_adjustment_queue_idx
ON inventory.stock_adjustments(
    company_id,branch_id,status,created_at DESC
);

CREATE INDEX supplier_directory_idx
ON suppliers.suppliers(company_id,status,name,id);

CREATE INDEX supplier_ingredient_lookup_idx
ON suppliers.ingredients(company_id,ingredient_id,status);

CREATE INDEX supplier_branch_lookup_idx
ON suppliers.branch_assignments(
    company_id,branch_id,status,supplier_id
);

CREATE INDEX supplier_price_lookup_idx
ON suppliers.price_history(
    company_id,supplier_ingredient_id,effective_from DESC
);

-- ==========================================
-- HISTORY PROTECTION
-- ==========================================

CREATE FUNCTION inventory.reject_stock_history_change()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    RAISE EXCEPTION 'Stock movements are immutable'
        USING ERRCODE = '23514';
END
$body$;

CREATE TRIGGER stock_movements_immutable
BEFORE UPDATE OR DELETE ON inventory.stock_movements
FOR EACH ROW
EXECUTE FUNCTION inventory.reject_stock_history_change();

CREATE FUNCTION recipes.protect_recipe_version()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF OLD.status IN ('PUBLISHED','RETIRED') THEN
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'Published recipe cannot be deleted';
        END IF;

        IF OLD.status = 'PUBLISHED'
           AND NEW.status = 'RETIRED'
           AND (to_jsonb(NEW) - 'status')
               = (to_jsonb(OLD) - 'status') THEN
            RETURN NEW;
        END IF;

        RAISE EXCEPTION 'Published recipe history is immutable';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER recipe_version_history
BEFORE UPDATE OR DELETE ON recipes.recipe_versions
FOR EACH ROW
EXECUTE FUNCTION recipes.protect_recipe_version();

CREATE FUNCTION recipes.protect_recipe_ingredients()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target_company UUID;
    target_version UUID;
    recipe_status VARCHAR(16);
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.company_id IS DISTINCT FROM OLD.company_id
           OR NEW.recipe_version_id
              IS DISTINCT FROM OLD.recipe_version_id THEN
            RAISE EXCEPTION 'Recipe ingredient identity is immutable';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        target_company := OLD.company_id;
        target_version := OLD.recipe_version_id;
    ELSE
        target_company := NEW.company_id;
        target_version := NEW.recipe_version_id;
    END IF;

    SELECT status INTO recipe_status
    FROM recipes.recipe_versions
    WHERE company_id = target_company
      AND id = target_version
    FOR UPDATE;

    IF recipe_status IS DISTINCT FROM 'DRAFT' THEN
        RAISE EXCEPTION 'Only draft recipes may be edited';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER recipe_ingredient_history
BEFORE INSERT OR UPDATE OR DELETE
ON recipes.recipe_ingredients
FOR EACH ROW
EXECUTE FUNCTION recipes.protect_recipe_ingredients();

-- ==========================================
-- INITIAL SECURITY BASELINE
-- ==========================================

REVOKE ALL ON SCHEMA
    inventory,menu,recipes,suppliers
FROM PUBLIC;

REVOKE ALL ON ALL TABLES IN SCHEMA
    inventory,menu,recipes,suppliers
FROM PUBLIC;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    inventory,menu,recipes,suppliers
FROM PUBLIC;

-- Runtime grants must be added after API permission
-- mapping and transactional write-path review.
-- No unrestricted stock or recipe write grants.


-- Phase 3 additional integrity constraints

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Prevent overlapping historical prices.

ALTER TABLE menu.branch_prices
ADD CONSTRAINT menu_price_period_no_overlap
EXCLUDE USING gist (
    company_id WITH =,
    branch_id WITH =,
    variant_id WITH =,
    tstzrange(effective_from,effective_to,'[)') WITH &&
);

ALTER TABLE suppliers.price_history
ADD CONSTRAINT supplier_price_period_no_overlap
EXCLUDE USING gist (
    company_id WITH =,
    supplier_ingredient_id WITH =,
    currency_code WITH =,
    tstzrange(effective_from,effective_to,'[)') WITH &&
);

-- Company-scoped file references.

ALTER TABLE menu.item_media
ADD CONSTRAINT menu_media_file_fk
FOREIGN KEY (company_id,stored_file_id)
REFERENCES platform.stored_files(company_id,id);

ALTER TABLE suppliers.documents
ADD CONSTRAINT supplier_document_file_fk
FOREIGN KEY (company_id,stored_file_id)
REFERENCES platform.stored_files(company_id,id);

-- Staff and approval references.

ALTER TABLE inventory.stock_movements
ADD CONSTRAINT stock_movement_actor_fk
FOREIGN KEY (company_id,actor_user_id)
REFERENCES identity.users(company_id,id);

ALTER TABLE inventory.stock_adjustments
ADD CONSTRAINT stock_adjustment_creator_fk
FOREIGN KEY (company_id,created_by)
REFERENCES identity.users(company_id,id);

ALTER TABLE inventory.stock_adjustments
ADD CONSTRAINT stock_adjustment_approver_fk
FOREIGN KEY (company_id,approved_by)
REFERENCES identity.users(company_id,id);

ALTER TABLE inventory.stock_adjustments
ADD CONSTRAINT stock_adjustment_approval_fk
FOREIGN KEY (company_id,approval_request_id)
REFERENCES audit.approval_requests(company_id,id);

-- Movement direction integrity.

ALTER TABLE inventory.stock_movements
ADD CONSTRAINT stock_movement_direction_check
CHECK (
    (
        movement_type IN (
            'OPENING',
            'PURCHASE_RECEIPT',
            'TRANSFER_IN',
            'PRODUCTION_IN'
        )
        AND quantity_delta > 0
    )
    OR
    (
        movement_type IN (
            'SALE_CONSUMPTION',
            'WASTAGE',
            'TRANSFER_OUT',
            'PRODUCTION_OUT'
        )
        AND quantity_delta < 0
    )
    OR movement_type IN ('ADJUSTMENT','REVERSAL')
);

CREATE UNIQUE INDEX stock_single_full_reversal
ON inventory.stock_movements(company_id,reversal_of)
WHERE reversal_of IS NOT NULL;

-- Compatible measurement dimensions.

CREATE FUNCTION inventory.validate_unit_conversion()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    source_dimension TEXT;
    target_dimension TEXT;
BEGIN
    SELECT dimension INTO source_dimension
    FROM inventory.units
    WHERE company_id = NEW.company_id
      AND id = NEW.from_unit_id;

    SELECT dimension INTO target_dimension
    FROM inventory.units
    WHERE company_id = NEW.company_id
      AND id = NEW.to_unit_id;

    IF source_dimension IS NULL
       OR target_dimension IS NULL
       OR source_dimension <> target_dimension THEN
        RAISE EXCEPTION 'Incompatible unit dimensions';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER unit_conversion_dimension_guard
BEFORE INSERT OR UPDATE
ON inventory.unit_conversions
FOR EACH ROW
EXECUTE FUNCTION inventory.validate_unit_conversion();

-- Prevent category hierarchy cycles.

CREATE FUNCTION menu.validate_category_hierarchy()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    PERFORM pg_advisory_xact_lock(
        hashtextextended(
            'menu-category:' || NEW.company_id::text,
            0
        )
    );

    IF NEW.parent_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        WITH RECURSIVE ancestors AS (
            SELECT id,parent_id
            FROM menu.categories
            WHERE company_id = NEW.company_id
              AND id = NEW.parent_id

            UNION

            SELECT c.id,c.parent_id
            FROM menu.categories c
            JOIN ancestors a ON c.id = a.parent_id
            WHERE c.company_id = NEW.company_id
        )
        SELECT 1 FROM ancestors WHERE id = NEW.id
    ) THEN
        RAISE EXCEPTION 'Menu category hierarchy cycle';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER menu_category_hierarchy_guard
BEFORE INSERT OR UPDATE OF parent_id
ON menu.categories
FOR EACH ROW
EXECUTE FUNCTION menu.validate_category_hierarchy();

-- Protect posted adjustment history.

CREATE FUNCTION inventory.protect_posted_adjustment()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF OLD.status = 'POSTED' THEN
        RAISE EXCEPTION 'Posted adjustment is immutable';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER posted_adjustment_guard
BEFORE UPDATE OR DELETE
ON inventory.stock_adjustments
FOR EACH ROW
EXECUTE FUNCTION inventory.protect_posted_adjustment();

CREATE FUNCTION inventory.protect_adjustment_lines()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target_company UUID;
    target_adjustment UUID;
    current_status TEXT;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.company_id IS DISTINCT FROM OLD.company_id
           OR NEW.adjustment_id
              IS DISTINCT FROM OLD.adjustment_id THEN
            RAISE EXCEPTION 'Adjustment identity is immutable';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        target_company := OLD.company_id;
        target_adjustment := OLD.adjustment_id;
    ELSE
        target_company := NEW.company_id;
        target_adjustment := NEW.adjustment_id;
    END IF;

    SELECT status INTO current_status
    FROM inventory.stock_adjustments
    WHERE company_id = target_company
      AND id = target_adjustment
    FOR UPDATE;

    IF current_status IS DISTINCT FROM 'DRAFT' THEN
        RAISE EXCEPTION 'Only draft adjustments may be edited';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER stock_adjustment_line_guard
BEFORE INSERT OR UPDATE OR DELETE
ON inventory.stock_adjustment_lines
FOR EACH ROW
EXECUTE FUNCTION inventory.protect_adjustment_lines();

-- Historical prices can only be closed once.

CREATE FUNCTION menu.protect_price_history()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Historical prices cannot be deleted';
    END IF;

    IF OLD.effective_to IS NULL
       AND NEW.effective_to IS NOT NULL
       AND (to_jsonb(NEW) - 'effective_to')
           = (to_jsonb(OLD) - 'effective_to') THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION 'Historical price is immutable';
END
$body$;

CREATE TRIGGER menu_price_history_guard
BEFORE UPDATE OR DELETE ON menu.branch_prices
FOR EACH ROW
EXECUTE FUNCTION menu.protect_price_history();

CREATE TRIGGER supplier_price_history_guard
BEFORE UPDATE OR DELETE ON suppliers.price_history
FOR EACH ROW
EXECUTE FUNCTION menu.protect_price_history();

-- Additional lookup indexes.

CREATE INDEX recipe_ingredient_lookup_idx
ON recipes.recipe_ingredients(company_id,ingredient_id);

CREATE INDEX modifier_ingredient_lookup_idx
ON recipes.modifier_ingredients(company_id,ingredient_id);

CREATE INDEX stock_balance_branch_idx
ON inventory.stock_balances(
    company_id,branch_id,ingredient_id
);

CREATE INDEX stock_adjustment_ingredient_idx
ON inventory.stock_adjustment_lines(
    company_id,ingredient_id
);

CREATE INDEX supplier_contact_lookup_idx
ON suppliers.contacts(company_id,supplier_id);

CREATE INDEX supplier_address_lookup_idx
ON suppliers.addresses(company_id,supplier_id);

CREATE INDEX supplier_document_lookup_idx
ON suppliers.documents(company_id,supplier_id);

CREATE INDEX menu_media_lookup_idx
ON menu.item_media(company_id,item_id,sort_order);

CREATE INDEX menu_modifier_group_lookup_idx
ON menu.item_modifier_groups(company_id,group_id);

CREATE INDEX menu_category_parent_idx
ON menu.categories(company_id,parent_id);

-- Preserve default-deny security.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    inventory,menu,recipes,suppliers
FROM PUBLIC;


-- Inventory transaction foundation.
-- No runtime execution grants until authorization integration.

CREATE FUNCTION inventory.validate_stock_movement()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $body$
DECLARE
    original inventory.stock_movements%ROWTYPE;
    branch_currency TEXT;
BEGIN
    SELECT currency_code INTO branch_currency
    FROM organization.branches
    WHERE company_id = NEW.company_id
      AND id = NEW.branch_id
      AND status = 'ACTIVE';

    IF branch_currency IS DISTINCT FROM NEW.currency_code THEN
        RAISE EXCEPTION 'Invalid branch currency';
    END IF;

    IF NEW.reversal_of IS NOT NULL THEN
        SELECT * INTO original
        FROM inventory.stock_movements
        WHERE company_id = NEW.company_id
          AND id = NEW.reversal_of;

        IF NOT FOUND
           OR original.movement_type = 'REVERSAL'
           OR original.branch_id <> NEW.branch_id
           OR original.location_id <> NEW.location_id
           OR original.ingredient_id <> NEW.ingredient_id
           OR original.currency_code <> NEW.currency_code
           OR original.quantity_delta <> -NEW.quantity_delta
           OR original.unit_cost <> NEW.unit_cost THEN
            RAISE EXCEPTION 'Invalid full stock reversal';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER stock_movement_validation
BEFORE INSERT ON inventory.stock_movements
FOR EACH ROW
EXECUTE FUNCTION inventory.validate_stock_movement();

CREATE FUNCTION inventory.post_stock_movement(
    p_company UUID,
    p_branch UUID,
    p_location UUID,
    p_ingredient UUID,
    p_type TEXT,
    p_quantity NUMERIC,
    p_cost NUMERIC,
    p_currency TEXT,
    p_source_type TEXT,
    p_source UUID,
    p_source_line TEXT,
    p_idempotency TEXT,
    p_actor UUID,
    p_reason TEXT,
    p_business_date DATE,
    p_reversal UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $body$
DECLARE
    existing inventory.stock_movements%ROWTYPE;
    balance inventory.stock_balances%ROWTYPE;
    original inventory.stock_movements%ROWTYPE;
    location_policy TEXT;
    new_quantity NUMERIC(20,6);
    new_average NUMERIC(20,6);
    movement_cost NUMERIC(20,6);
    movement_id UUID;
BEGIN
    IF p_quantity IS NULL OR p_quantity = 0
       OR p_cost IS NULL OR p_cost < 0
       OR p_quantity <> round(p_quantity,6)
       OR p_cost <> round(p_cost,6)
       OR p_idempotency IS NULL
       OR length(trim(p_idempotency)) = 0
       OR p_source IS NULL
       OR p_actor IS NULL
       OR p_business_date IS NULL THEN
        RAISE EXCEPTION 'Invalid stock movement input';
    END IF;

    -- Sensitive adjustment operations remain blocked
    -- until independent approval integration is complete.

    IF p_type IS NULL OR p_type NOT IN (
        'PURCHASE_RECEIPT',
        'SALE_CONSUMPTION',
        'TRANSFER_IN',
        'TRANSFER_OUT',
        'PRODUCTION_IN',
        'PRODUCTION_OUT',
        'REVERSAL'
    ) THEN
        RAISE EXCEPTION 'Unsupported or approval-dependent movement';
    END IF;

    PERFORM pg_advisory_xact_lock(
        hashtextextended(
            p_company::text || ':' || p_idempotency,
            0
        )
    );

    SELECT * INTO existing
    FROM inventory.stock_movements
    WHERE company_id = p_company
      AND idempotency_key = p_idempotency;

    IF FOUND THEN
        IF existing.branch_id IS DISTINCT FROM p_branch
           OR existing.location_id IS DISTINCT FROM p_location
           OR existing.ingredient_id IS DISTINCT FROM p_ingredient
           OR existing.movement_type IS DISTINCT FROM p_type
           OR existing.quantity_delta IS DISTINCT FROM p_quantity
           OR existing.unit_cost IS DISTINCT FROM p_cost
           OR existing.currency_code IS DISTINCT FROM p_currency
           OR existing.source_type IS DISTINCT FROM p_source_type
           OR existing.source_id IS DISTINCT FROM p_source
           OR existing.source_line_key IS DISTINCT FROM p_source_line
           OR existing.actor_user_id IS DISTINCT FROM p_actor
           OR existing.reason IS DISTINCT FROM p_reason
           OR existing.business_date IS DISTINCT FROM p_business_date
           OR existing.reversal_of IS DISTINCT FROM p_reversal THEN
            RAISE EXCEPTION 'Idempotency payload mismatch';
        END IF;

        RETURN existing.id;
    END IF;

    SELECT negative_stock_policy INTO location_policy
    FROM inventory.stock_locations
    WHERE company_id = p_company
      AND branch_id = p_branch
      AND id = p_location
      AND status = 'ACTIVE'
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid stock location';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM inventory.ingredients
        WHERE company_id = p_company
          AND id = p_ingredient
          AND status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Invalid ingredient';
    END IF;

    INSERT INTO inventory.stock_balances (
        company_id,branch_id,location_id,
        ingredient_id,currency_code
    )
    VALUES (
        p_company,p_branch,p_location,
        p_ingredient,p_currency
    )
    ON CONFLICT (
        company_id,branch_id,location_id,ingredient_id
    ) DO NOTHING;

    SELECT * INTO STRICT balance
    FROM inventory.stock_balances
    WHERE company_id = p_company
      AND branch_id = p_branch
      AND location_id = p_location
      AND ingredient_id = p_ingredient
    FOR UPDATE;

    IF balance.currency_code <> p_currency THEN
        RAISE EXCEPTION 'Stock balance currency mismatch';
    END IF;

    new_quantity := balance.quantity + p_quantity;
    new_average := balance.average_unit_cost;
    movement_cost := p_cost;

    -- Conservative default: negative balances are blocked
    -- until WARN and ALLOW costing policies are finalized.

    IF new_quantity < 0 OR balance.quantity < 0 THEN
        RAISE EXCEPTION 'Negative stock requires reviewed policy';
    END IF;

    IF p_type = 'REVERSAL' THEN
        SELECT * INTO STRICT original
        FROM inventory.stock_movements
        WHERE company_id = p_company
          AND id = p_reversal;

        -- Incoming-stock reversals require additional
        -- valuation and accounting reconciliation.
        IF original.quantity_delta > 0 THEN
            RAISE EXCEPTION
                'Receipt reversal requires valuation review';
        END IF;

        IF p_cost <> original.unit_cost THEN
            RAISE EXCEPTION 'Reversal cost mismatch';
        END IF;
    END IF;

    IF p_quantity > 0 THEN
        new_average := round(
            (
                balance.quantity * balance.average_unit_cost
                + p_quantity * movement_cost
            ) / new_quantity,
            6
        );
    ELSE
        movement_cost := balance.average_unit_cost;

        IF p_cost <> movement_cost THEN
            RAISE EXCEPTION 'Outgoing stock cost changed';
        END IF;
    END IF;

    IF new_quantity = 0 THEN
        new_average := 0;
    END IF;

    INSERT INTO inventory.stock_movements (
        company_id,branch_id,location_id,
        ingredient_id,movement_type,quantity_delta,
        unit_cost,currency_code,source_type,
        source_id,source_line_key,idempotency_key,
        reversal_of,reason,actor_user_id,business_date
    )
    VALUES (
        p_company,p_branch,p_location,
        p_ingredient,p_type,p_quantity,
        movement_cost,p_currency,p_source_type,
        p_source,p_source_line,p_idempotency,
        p_reversal,p_reason,p_actor,p_business_date
    )
    RETURNING id INTO movement_id;

    UPDATE inventory.stock_balances
    SET quantity = new_quantity,
        average_unit_cost = new_average,
        version = version + 1,
        updated_at = now()
    WHERE id = balance.id;

    RETURN movement_id;
END
$body$;

-- No direct runtime or worker access at this stage.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA inventory
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- Preserve ingredient measurement identity.

CREATE FUNCTION inventory.protect_ingredient_identity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF NEW.company_id IS DISTINCT FROM OLD.company_id
       OR NEW.id IS DISTINCT FROM OLD.id
       OR NEW.base_unit_id IS DISTINCT FROM OLD.base_unit_id THEN
        RAISE EXCEPTION 'Ingredient measurement identity is immutable';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER ingredient_identity_guard
BEFORE UPDATE ON inventory.ingredients
FOR EACH ROW
EXECUTE FUNCTION inventory.protect_ingredient_identity();

CREATE FUNCTION inventory.protect_unit_identity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF NEW.company_id IS DISTINCT FROM OLD.company_id
       OR NEW.id IS DISTINCT FROM OLD.id
       OR NEW.dimension IS DISTINCT FROM OLD.dimension THEN
        RAISE EXCEPTION 'Measurement dimension is immutable';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER unit_identity_guard
BEFORE UPDATE ON inventory.units
FOR EACH ROW
EXECUTE FUNCTION inventory.protect_unit_identity();

-- Require at least one ingredient before recipe publication.

CREATE FUNCTION recipes.validate_recipe_publication()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN
            RAISE EXCEPTION 'Recipe must start as draft';
        END IF;

        RETURN NEW;
    END IF;

    IF OLD.status = 'DRAFT' AND NEW.status = 'PUBLISHED' THEN
        IF NOT EXISTS (
            SELECT 1
            FROM recipes.recipe_ingredients
            WHERE company_id = NEW.company_id
              AND recipe_version_id = NEW.id
        ) THEN
            RAISE EXCEPTION 'Recipe requires ingredients';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM recipes.recipe_ingredients ri
            JOIN inventory.ingredients i
              ON i.company_id = ri.company_id
             AND i.id = ri.ingredient_id
            WHERE ri.company_id = NEW.company_id
              AND ri.recipe_version_id = NEW.id
              AND i.status <> 'ACTIVE'
        ) THEN
            RAISE EXCEPTION 'Recipe contains inactive ingredients';
        END IF;
    ELSIF OLD.status = 'DRAFT' AND NEW.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Invalid recipe state transition';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER recipe_publication_guard
BEFORE INSERT OR UPDATE ON recipes.recipe_versions
FOR EACH ROW
EXECUTE FUNCTION recipes.validate_recipe_publication();

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA inventory,recipes
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

SELECT
    n.nspname AS schema_name,
    p.proname AS function_name
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('inventory','recipes','menu')
ORDER BY n.nspname,p.proname;

DO $verify$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'inventory'
          AND p.proname = 'post_stock_movement'
          AND (
              has_function_privilege(
                  'prime_press_runtime',p.oid,'EXECUTE'
              )
              OR has_function_privilege(
                  'prime_press_worker',p.oid,'EXECUTE'
              )
          )
    ) THEN
        RAISE EXCEPTION 'Unexpected stock engine privilege';
    END IF;
END
$verify$;

ROLLBACK;

DO $rollback_check$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'inventory','menu','recipes','suppliers'
        )
    ) THEN
        RAISE EXCEPTION 'Rollback failed';
    END IF;
END
$rollback_check$;