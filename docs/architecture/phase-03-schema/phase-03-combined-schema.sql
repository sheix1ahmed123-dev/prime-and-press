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
        REFERENCES organization.currencies(code),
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
        REFERENCES organization.currencies(code),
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
        REFERENCES organization.currencies(code),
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
        REFERENCES organization.currencies(code),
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
        REFERENCES organization.currencies(code),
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

