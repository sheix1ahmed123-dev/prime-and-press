BEGIN;

SET LOCAL statement_timeout = '30s';
SET LOCAL lock_timeout = '5s';

DO $guard$
BEGIN
    IF inet_server_port() IS DISTINCT FROM 55432
       OR current_database() <> 'prime_and_press'
       OR session_user <> 'pp_validation_admin'
    THEN
        RAISE EXCEPTION 'Unsafe validation target';
    END IF;
END;
$guard$;

SET LOCAL ROLE prime_press_owner;

DO $fixtures$
DECLARE
    c uuid := '34d599d6-4118-47ef-9f35-37915bbdf26a';
    b uuid := 'dba5e709-3d23-43dd-bcf8-2096a93321e0';
    a uuid := 'c3645b6f-027a-44d5-abde-ccd85e433eb0';
    u uuid := 'a1300000-0000-4000-8000-000000000001';
    cat uuid := 'a1300000-0000-4000-8000-000000000002';
    i1 uuid := 'a1300000-0000-4000-8000-000000000003';
    i2 uuid := 'a1300000-0000-4000-8000-000000000004';
    loc uuid := 'a1300000-0000-4000-8000-000000000005';
    mi uuid := 'a1300000-0000-4000-8000-000000000006';
    mv uuid := 'a1300000-0000-4000-8000-000000000007';
    rec uuid := 'a1300000-0000-4000-8000-000000000008';
    rv uuid := 'a1300000-0000-4000-8000-000000000009';
    d date;
BEGIN
    SELECT (
        (now() AT TIME ZONE timezone)
        - (business_day_cutoff - TIME '00:00')
    )::date
    INTO STRICT d
    FROM organization.branches
    WHERE company_id=c AND id=b
      AND currency_code='PKR';

    IF NOT EXISTS (
        SELECT 1 FROM pos.shifts
        WHERE id='35b27e05-baef-4bbc-822f-3ad949f12284'
          AND company_id=c AND branch_id=b
          AND cashier_id=a AND status='OPEN'
          AND business_date=d
    ) THEN
        RAISE EXCEPTION 'Current validation shift required';
    END IF;

    INSERT INTO inventory.units
        (id,company_id,code,name,dimension)
    VALUES (u,c,'VAL_AM_UNIT','Validation Unit','COUNT');

    INSERT INTO inventory.ingredient_categories
        (id,company_id,name)
    VALUES (cat,c,'Validation Ingredients AM');

    INSERT INTO inventory.ingredients
        (id,company_id,category_id,base_unit_id,code,name)
    VALUES
        (i1,c,cat,u,'VAL_AM_I1','Validation Ingredient 1'),
        (i2,c,cat,u,'VAL_AM_I2','Validation Ingredient 2');

    INSERT INTO inventory.stock_locations
        (id,company_id,branch_id,code,name,location_type)
    VALUES
        (loc,c,b,'VAL_AM_STOCK','Validation Kitchen','KITCHEN');

    INSERT INTO menu.items
        (id,company_id,category_id,code,name,track_inventory)
    VALUES (
        mi,c,
        'a1200000-0000-4000-8000-000000000001',
        'VAL_AM_ITEM','Validation Tracked Burger',TRUE
    );

    INSERT INTO menu.item_variants
        (id,company_id,item_id,code,name,is_default)
    VALUES (mv,c,mi,'REG','Regular',TRUE);

    INSERT INTO menu.branch_prices
        (company_id,branch_id,variant_id,currency_code,amount_minor)
    VALUES (c,b,mv,'PKR',85000);

    INSERT INTO menu.branch_availability
        (company_id,branch_id,variant_id,is_available)
    VALUES (c,b,mv,TRUE);

    INSERT INTO kitchen.station_routes
        (company_id,branch_id,station_id,item_id,priority)
    VALUES (
        c,b,'a1200000-0000-4000-8000-000000000004',mi,0
    );

    INSERT INTO recipes.recipes
        (id,company_id,variant_id,name)
    VALUES (rec,c,mv,'Validation Burger Recipe');

    INSERT INTO recipes.recipe_versions
        (id,company_id,recipe_id,version_number,yield_quantity)
    VALUES (rv,c,rec,1,1);

    INSERT INTO recipes.recipe_ingredients
        (company_id,recipe_version_id,ingredient_id,
         unit_id,quantity,base_quantity)
    VALUES
        (c,rv,i1,u,2,2),
        (c,rv,i2,u,2,2);

    UPDATE recipes.recipe_versions
    SET status='PUBLISHED',published_at=now()
    WHERE id=rv;

    PERFORM inventory.post_stock_movement(
        c,b,loc,i1,'PURCHASE_RECEIPT',20,5,'PKR',
        'VALIDATION_FIXTURE',
        'a1300000-0000-4000-8000-000000000010',
        '1','VAL-AM-RECEIPT-1',a,
        'Synthetic validation receipt',d
    );

    PERFORM inventory.post_stock_movement(
        c,b,loc,i2,'PURCHASE_RECEIPT',10,7,'PKR',
        'VALIDATION_FIXTURE',
        'a1300000-0000-4000-8000-000000000010',
        '2','VAL-AM-RECEIPT-2',a,
        'Synthetic validation receipt',d
    );

    RAISE NOTICE 'Synthetic recipe and stock fixtures: PASS';
END;
$fixtures$;

CREATE FUNCTION inventory.post_validation_sale_consumption(
    p_company uuid,
    p_branch uuid,
    p_order uuid,
    p_actor uuid
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $body$
DECLARE
    loc constant uuid :=
        'a1300000-0000-4000-8000-000000000005';
    expected_variant constant uuid :=
        'a1300000-0000-4000-8000-000000000007';
    expected_recipe constant uuid :=
        'a1300000-0000-4000-8000-000000000009';
    o record;
    r record;
    balance record;
    ordered_quantity numeric;
    required_quantity numeric;
    posted integer := 0;
BEGIN
    IF inet_server_port() IS DISTINCT FROM 55432
       OR current_database() <> 'prime_and_press'
       OR session_user <> 'prime_press_runtime'
       OR p_company IS DISTINCT FROM
          '34d599d6-4118-47ef-9f35-37915bbdf26a'::uuid
       OR p_branch IS DISTINCT FROM
          'dba5e709-3d23-43dd-bcf8-2096a93321e0'::uuid
       OR p_actor IS DISTINCT FROM
          'c3645b6f-027a-44d5-abde-ccd85e433eb0'::uuid
       OR p_order IS NULL
       OR p_order NOT IN (
          'a1600000-0000-4000-8000-000000000001'::uuid,
          'a1600000-0000-4000-8000-000000000002'::uuid
       )
    THEN
        RAISE EXCEPTION USING
            ERRCODE='PP002',
            MESSAGE='Invalid isolated stock scope';
    END IF;

    SELECT so.business_date,so.currency_code
    INTO o
    FROM selling.orders so
    JOIN pos.shifts s
      ON s.company_id=so.company_id
     AND s.branch_id=so.branch_id
     AND s.id=so.shift_id
    WHERE so.company_id=p_company
      AND so.branch_id=p_branch
      AND so.id=p_order
      AND so.status='COMPLETED'
      AND so.payment_status='PAID'
      AND s.cashier_id=p_actor
      AND s.status='OPEN'
    FOR UPDATE OF so;

    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            ERRCODE='PP002', MESSAGE='Invalid order state';
    END IF;

    IF EXISTS (
        SELECT 1 FROM inventory.stock_movements
        WHERE company_id=p_company
          AND source_id=p_order
          AND movement_type='SALE_CONSUMPTION'
    ) OR EXISTS (
        SELECT 1 FROM selling.order_items
        WHERE company_id=p_company
          AND branch_id=p_branch AND order_id=p_order
          AND (
              variant_id IS DISTINCT FROM expected_variant
              OR recipe_version_id IS DISTINCT FROM expected_recipe
              OR status <> 'SERVED'
          )
    ) OR EXISTS (
        SELECT 1
        FROM selling.order_item_modifiers m
        JOIN selling.order_items oi
          ON oi.company_id=m.company_id
         AND oi.branch_id=m.branch_id
         AND oi.id=m.order_item_id
        WHERE oi.company_id=p_company
          AND oi.branch_id=p_branch
          AND oi.order_id=p_order
    ) THEN
        RAISE EXCEPTION USING
            ERRCODE='PP002', MESSAGE='Unsupported stock order';
    END IF;

    SELECT sum(quantity)
    INTO ordered_quantity
    FROM selling.order_items
    WHERE company_id=p_company
      AND branch_id=p_branch AND order_id=p_order;

    IF ordered_quantity IS NULL OR ordered_quantity<=0 THEN
        RAISE EXCEPTION USING
            ERRCODE='PP002', MESSAGE='Missing order quantity';
    END IF;

    FOR r IN
        SELECT ri.ingredient_id,ri.base_quantity,
               ri.wastage_percent,rv.yield_quantity
        FROM recipes.recipe_ingredients ri
        JOIN recipes.recipe_versions rv
          ON rv.company_id=ri.company_id
         AND rv.id=ri.recipe_version_id
        JOIN recipes.recipes rec
          ON rec.company_id=rv.company_id
         AND rec.id=rv.recipe_id
        WHERE ri.company_id=p_company
          AND rv.id=expected_recipe
          AND rec.variant_id=expected_variant
          AND rv.status='PUBLISHED'
        ORDER BY ri.ingredient_id
    LOOP
        IF r.wastage_percent<>0 OR r.ingredient_id NOT IN (
            'a1300000-0000-4000-8000-000000000003'::uuid,
            'a1300000-0000-4000-8000-000000000004'::uuid
        ) THEN
            RAISE EXCEPTION USING
                ERRCODE='PP002',
                MESSAGE='Unsupported recipe configuration';
        END IF;

        required_quantity :=
            ordered_quantity*r.base_quantity/r.yield_quantity;

        IF required_quantity<=0
           OR required_quantity<>round(required_quantity,6)
        THEN
            RAISE EXCEPTION USING
                ERRCODE='PP002', MESSAGE='Invalid recipe precision';
        END IF;

        SELECT quantity,average_unit_cost,currency_code
        INTO balance
        FROM inventory.stock_balances
        WHERE company_id=p_company
          AND branch_id=p_branch
          AND location_id=loc
          AND ingredient_id=r.ingredient_id
        FOR UPDATE;

        IF NOT FOUND OR balance.quantity<required_quantity THEN
            RAISE EXCEPTION USING
                ERRCODE='PP001', MESSAGE='Insufficient stock';
        END IF;

        PERFORM inventory.post_stock_movement(
            p_company,p_branch,loc,r.ingredient_id,
            'SALE_CONSUMPTION',-required_quantity,
            balance.average_unit_cost,o.currency_code,
            'ORDER',p_order,r.ingredient_id::text,
            'VAL-SALE:'||p_order::text||':'||r.ingredient_id::text,
            p_actor,'Validation recipe consumption',
            o.business_date
        );

        posted := posted+1;
    END LOOP;

    IF posted<>2 THEN
        RAISE EXCEPTION USING
            ERRCODE='PP002', MESSAGE='Incomplete recipe posting';
    END IF;

    RETURN posted;
END;
$body$;

REVOKE ALL ON FUNCTION
    inventory.post_validation_sale_consumption(uuid,uuid,uuid,uuid)
FROM PUBLIC,prime_press_auth,prime_press_worker,prime_press_app;

GRANT EXECUTE ON FUNCTION
    inventory.post_validation_sale_consumption(uuid,uuid,uuid,uuid)
TO prime_press_runtime;

DO $verify$
BEGIN
    IF has_function_privilege(
        'prime_press_runtime',
        'inventory.post_stock_movement(uuid,uuid,uuid,uuid,text,numeric,numeric,text,text,uuid,text,text,uuid,text,date,uuid)',
        'EXECUTE'
    ) THEN
        RAISE EXCEPTION 'Unexpected unrestricted inventory access';
    END IF;

    RAISE NOTICE 'Restricted inventory execution: PASS';
END;
$verify$;

COMMIT;