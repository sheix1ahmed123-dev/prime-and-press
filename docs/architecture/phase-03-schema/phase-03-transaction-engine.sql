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
