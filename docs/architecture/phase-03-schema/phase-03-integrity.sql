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
