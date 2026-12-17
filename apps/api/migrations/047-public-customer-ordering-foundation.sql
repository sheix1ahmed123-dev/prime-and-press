BEGIN;

-- ============================================================
-- Prime & Press
-- Migration 047
-- Secure Public Customer Ordering Intake
--
-- SECURITY MODEL
-- ------------------------------------------------------------
-- * Existing Phase-8 self_ordering tables remain untouched.
-- * Existing Phase-8 write gates remain untouched.
-- * selling.orders provenance remains untouched.
-- * Public intake has its own isolated schema.
-- * Runtime receives NO direct table INSERT/UPDATE/DELETE.
-- * Runtime can submit only through SECURITY DEFINER function.
-- * Branch-level idempotency is enforced by a UNIQUE constraint.
-- ============================================================

CREATE SCHEMA public_ordering
    AUTHORIZATION prime_press_owner;

REVOKE ALL
ON SCHEMA public_ordering
FROM PUBLIC;

GRANT USAGE
ON SCHEMA public_ordering
TO prime_press_runtime;

-- ============================================================
-- ORDER INTAKE
-- ============================================================

CREATE TABLE public_ordering.order_intake (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id uuid NOT NULL
        REFERENCES organization.companies(id),

    branch_id uuid NOT NULL,

    currency_code varchar(3) NOT NULL,

    order_type varchar(20) NOT NULL
        CHECK (order_type IN ('TAKEAWAY')),

    customer_name varchar(120) NOT NULL
        CHECK (length(btrim(customer_name)) > 0),

    customer_phone varchar(40) NOT NULL
        CHECK (length(btrim(customer_phone)) >= 5),

    notes varchar(500),

    idempotency_key varchar(128) NOT NULL
        CHECK (
            length(idempotency_key) >= 16
            AND length(idempotency_key) <= 128
        ),

    request_digest bytea NOT NULL
        CHECK (octet_length(request_digest) = 32),

    subtotal_minor bigint NOT NULL
        CHECK (subtotal_minor >= 0),

    status varchar(20) NOT NULL DEFAULT 'PENDING'
        CHECK (
            status IN (
                'PENDING',
                'ACCEPTED',
                'REJECTED',
                'CANCELLED'
            )
        ),

    selling_order_id uuid,

    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),

    FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches(company_id, id),

    FOREIGN KEY (
        company_id,
        branch_id,
        selling_order_id
    )
        REFERENCES selling.orders(
            company_id,
            branch_id,
            id
        ),

    UNIQUE (
        company_id,
        branch_id,
        idempotency_key
    ),

    UNIQUE (
        company_id,
        branch_id,
        id
    )
);

CREATE INDEX public_ordering_order_intake_pending_idx
ON public_ordering.order_intake (
    company_id,
    branch_id,
    created_at,
    id
)
WHERE status = 'PENDING';

CREATE INDEX public_ordering_order_intake_status_idx
ON public_ordering.order_intake (
    company_id,
    branch_id,
    status,
    created_at
);

-- ============================================================
-- ORDER ITEMS
-- ============================================================

CREATE TABLE public_ordering.order_intake_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id uuid NOT NULL,

    branch_id uuid NOT NULL,

    intake_id uuid NOT NULL,

    item_id uuid NOT NULL,

    variant_id uuid NOT NULL,

    item_name varchar(160) NOT NULL,

    variant_name varchar(160) NOT NULL,

    quantity integer NOT NULL
        CHECK (quantity >= 1 AND quantity <= 100),

    unit_price_minor bigint NOT NULL
        CHECK (unit_price_minor >= 0),

    line_subtotal_minor bigint NOT NULL
        CHECK (line_subtotal_minor >= 0),

    instructions varchar(500),

    created_at timestamptz NOT NULL DEFAULT now(),

    FOREIGN KEY (
        company_id,
        branch_id,
        intake_id
    )
        REFERENCES public_ordering.order_intake(
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    FOREIGN KEY (company_id, item_id)
        REFERENCES menu.items(company_id, id),

    FOREIGN KEY (company_id, variant_id)
        REFERENCES menu.item_variants(company_id, id),

    UNIQUE (
        company_id,
        branch_id,
        intake_id,
        variant_id
    )
);

CREATE INDEX public_ordering_order_items_intake_idx
ON public_ordering.order_intake_items (
    company_id,
    branch_id,
    intake_id
);

-- ============================================================
-- IMMUTABILITY / DIRECT DML SECURITY
-- ============================================================

REVOKE ALL
ON ALL TABLES IN SCHEMA public_ordering
FROM PUBLIC;

REVOKE ALL
ON ALL TABLES IN SCHEMA public_ordering
FROM prime_press_runtime,
     prime_press_auth,
     prime_press_worker,
     prime_press_app;

-- ============================================================
-- SECURE SUBMISSION FUNCTION
--
-- Only this function may write public intake.
-- Server validates menu/prices before invoking this function.
-- This function independently revalidates authoritative DB prices.
-- ============================================================

CREATE FUNCTION public_ordering.submit_order(
    p_branch_id uuid,
    p_customer_name varchar(120),
    p_customer_phone varchar(40),
    p_notes varchar(500),
    p_idempotency_key varchar(128),
    p_request_digest bytea,
    p_items jsonb
)
RETURNS TABLE (
    intake_id uuid,
    intake_status varchar(20),
    duplicate boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $function$
DECLARE
    v_existing public_ordering.order_intake%ROWTYPE;
    v_intake_id uuid;
    v_item jsonb;
    v_company_id uuid;
    v_currency_code varchar(3);
    v_calculated_subtotal bigint := 0;
    v_item_count integer := 0;
BEGIN
    IF p_branch_id IS NULL THEN
        RAISE EXCEPTION 'Branch is required'
            USING ERRCODE = '22023';
    END IF;

    /*
     * SECURITY:
     * Branch is the sole organization/currency authority.
     * Caller cannot choose company or currency.
     */
    SELECT
        b.company_id,
        b.currency_code
    INTO
        v_company_id,
        v_currency_code
    FROM organization.branches b
    WHERE b.id = p_branch_id
      AND b.status = 'ACTIVE';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Active branch not found'
            USING ERRCODE = '23503';
    END IF;

    IF v_company_id IS NULL
       OR v_currency_code IS NULL
       OR length(v_currency_code) <> 3 THEN
        RAISE EXCEPTION 'Branch configuration is invalid'
            USING ERRCODE = '23514';
    END IF;

    IF p_customer_name IS NULL
       OR length(btrim(p_customer_name)) = 0
       OR length(p_customer_name) > 120 THEN
        RAISE EXCEPTION 'Valid customer name is required'
            USING ERRCODE = '22023';
    END IF;

    IF p_customer_phone IS NULL
       OR length(btrim(p_customer_phone)) < 5
       OR length(p_customer_phone) > 40 THEN
        RAISE EXCEPTION 'Valid customer phone is required'
            USING ERRCODE = '22023';
    END IF;

    IF p_notes IS NOT NULL
       AND length(p_notes) > 500 THEN
        RAISE EXCEPTION 'Notes are too long'
            USING ERRCODE = '22023';
    END IF;

    IF p_idempotency_key IS NULL
       OR length(p_idempotency_key) < 16
       OR length(p_idempotency_key) > 128 THEN
        RAISE EXCEPTION 'Invalid idempotency key'
            USING ERRCODE = '22023';
    END IF;

    IF p_request_digest IS NULL
       OR octet_length(p_request_digest) <> 32 THEN
        RAISE EXCEPTION 'Invalid request digest'
            USING ERRCODE = '22023';
    END IF;

    IF p_items IS NULL
       OR jsonb_typeof(p_items) <> 'array'
       OR jsonb_array_length(p_items) < 1
       OR jsonb_array_length(p_items) > 100 THEN
        RAISE EXCEPTION 'Order requires 1 to 100 items'
            USING ERRCODE = '22023';
    END IF;

    -- Fast idempotency path using DB-derived company.
    SELECT *
    INTO v_existing
    FROM public_ordering.order_intake
    WHERE company_id = v_company_id
      AND branch_id = p_branch_id
      AND idempotency_key = p_idempotency_key;

    IF FOUND THEN
        IF v_existing.request_digest <> p_request_digest THEN
            RAISE EXCEPTION
                'Idempotency key already used with different request'
                USING ERRCODE = '23505';
        END IF;

        RETURN QUERY
        SELECT
            v_existing.id,
            v_existing.status,
            true;

        RETURN;
    END IF;

    /*
     * Resolve every item again inside DB.
     * Caller supplied names/prices are ignored.
     */
    FOR v_item IN
        SELECT value
        FROM jsonb_array_elements(p_items)
    LOOP
        DECLARE
            v_authoritative record;
            v_price_count integer;
            v_quantity integer;
        BEGIN
            v_item_count := v_item_count + 1;

            IF NOT (v_item ? 'variantId')
               OR NOT (v_item ? 'quantity') THEN
                RAISE EXCEPTION 'Malformed order item'
                    USING ERRCODE = '22023';
            END IF;

            BEGIN
                v_quantity := (v_item->>'quantity')::integer;
            EXCEPTION
                WHEN invalid_text_representation
                  OR numeric_value_out_of_range THEN
                    RAISE EXCEPTION 'Invalid item quantity'
                        USING ERRCODE = '22023';
            END;

            IF v_quantity < 1 OR v_quantity > 100 THEN
                RAISE EXCEPTION 'Invalid item quantity'
                    USING ERRCODE = '22023';
            END IF;

            SELECT count(*)
            INTO v_price_count
            FROM menu.item_variants v
            JOIN menu.items i
              ON i.company_id = v.company_id
             AND i.id = v.item_id
            JOIN menu.categories c
              ON c.company_id = i.company_id
             AND c.id = i.category_id
            JOIN menu.branch_prices bp
              ON bp.company_id = v.company_id
             AND bp.variant_id = v.id
             AND bp.branch_id = p_branch_id
             AND bp.currency_code = v_currency_code
            JOIN menu.branch_availability ba
              ON ba.company_id = v.company_id
             AND ba.variant_id = v.id
             AND ba.branch_id = p_branch_id
            WHERE v.company_id = v_company_id
              AND v.id = (v_item->>'variantId')::uuid
              AND v.status = 'ACTIVE'
              AND i.status = 'ACTIVE'
              AND c.status = 'ACTIVE'
              AND ba.is_available = true
              AND bp.effective_from <= transaction_timestamp()
              AND (
                    bp.effective_to IS NULL
                    OR bp.effective_to > transaction_timestamp()
                  );

            IF v_price_count = 0 THEN
                RAISE EXCEPTION 'Order item unavailable'
                    USING ERRCODE = '23503';
            END IF;

            IF v_price_count > 1 THEN
                RAISE EXCEPTION 'Multiple effective prices found'
                    USING ERRCODE = '23505';
            END IF;

            SELECT
                i.id AS item_id,
                i.name AS item_name,
                v.id AS variant_id,
                v.name AS variant_name,
                bp.amount_minor
            INTO STRICT v_authoritative
            FROM menu.item_variants v
            JOIN menu.items i
              ON i.company_id = v.company_id
             AND i.id = v.item_id
            JOIN menu.categories c
              ON c.company_id = i.company_id
             AND c.id = i.category_id
            JOIN menu.branch_prices bp
              ON bp.company_id = v.company_id
             AND bp.variant_id = v.id
             AND bp.branch_id = p_branch_id
             AND bp.currency_code = v_currency_code
            JOIN menu.branch_availability ba
              ON ba.company_id = v.company_id
             AND ba.variant_id = v.id
             AND ba.branch_id = p_branch_id
            WHERE v.company_id = v_company_id
              AND v.id = (v_item->>'variantId')::uuid
              AND v.status = 'ACTIVE'
              AND i.status = 'ACTIVE'
              AND c.status = 'ACTIVE'
              AND ba.is_available = true
              AND bp.effective_from <= transaction_timestamp()
              AND (
                    bp.effective_to IS NULL
                    OR bp.effective_to > transaction_timestamp()
                  );

            v_calculated_subtotal :=
                v_calculated_subtotal
                + (
                    v_authoritative.amount_minor::bigint
                    * v_quantity
                  );

            /*
             * Replace caller snapshot with DB-authoritative snapshot.
             */
            v_item :=
                jsonb_build_object(
                    'itemId', v_authoritative.item_id,
                    'variantId', v_authoritative.variant_id,
                    'itemName', v_authoritative.item_name,
                    'variantName', v_authoritative.variant_name,
                    'quantity', v_quantity,
                    'unitPriceMinor',
                        v_authoritative.amount_minor::bigint,
                    'instructions',
                        nullif(
                            left(
                                coalesce(
                                    v_item->>'instructions',
                                    ''
                                ),
                                500
                            ),
                            ''
                        )
                );

            p_items :=
                jsonb_set(
                    p_items,
                    ARRAY[(v_item_count - 1)::text],
                    v_item,
                    false
                );
        END;
    END LOOP;

    IF v_item_count < 1 THEN
        RAISE EXCEPTION 'Order requires items'
            USING ERRCODE = '22023';
    END IF;

    /*
     * SECURITY:
     * subtotal is exclusively DB-calculated.
     * Caller cannot provide or override it.
     */
    v_intake_id := gen_random_uuid();

    INSERT INTO public_ordering.order_intake (
        id,
        company_id,
        branch_id,
        currency_code,
        order_type,
        customer_name,
        customer_phone,
        notes,
        idempotency_key,
        request_digest,
        subtotal_minor,
        status
    )
    VALUES (
        v_intake_id,
        v_company_id,
        p_branch_id,
        v_currency_code,
        'TAKEAWAY',
        btrim(p_customer_name),
        btrim(p_customer_phone),
        nullif(btrim(p_notes), ''),
        p_idempotency_key,
        p_request_digest,
        v_calculated_subtotal,
        'PENDING'
    )
    ON CONFLICT (
        company_id,
        branch_id,
        idempotency_key
    )
    DO NOTHING;

    IF NOT FOUND THEN
        SELECT *
        INTO v_existing
        FROM public_ordering.order_intake
        WHERE company_id = v_company_id
          AND branch_id = p_branch_id
          AND idempotency_key = p_idempotency_key;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Idempotency resolution failed';
        END IF;

        IF v_existing.request_digest <> p_request_digest THEN
            RAISE EXCEPTION
                'Idempotency key already used with different request'
                USING ERRCODE = '23505';
        END IF;

        RETURN QUERY
        SELECT
            v_existing.id,
            v_existing.status,
            true;

        RETURN;
    END IF;

    FOR v_item IN
        SELECT value
        FROM jsonb_array_elements(p_items)
    LOOP
        INSERT INTO public_ordering.order_intake_items (
            company_id,
            branch_id,
            intake_id,
            item_id,
            variant_id,
            item_name,
            variant_name,
            quantity,
            unit_price_minor,
            line_subtotal_minor,
            instructions
        )
        VALUES (
            v_company_id,
            p_branch_id,
            v_intake_id,
            (v_item->>'itemId')::uuid,
            (v_item->>'variantId')::uuid,
            left(v_item->>'itemName', 160),
            left(v_item->>'variantName', 160),
            (v_item->>'quantity')::integer,
            (v_item->>'unitPriceMinor')::bigint,
            (
                (v_item->>'quantity')::bigint
                *
                (v_item->>'unitPriceMinor')::bigint
            ),
            nullif(
                left(
                    coalesce(v_item->>'instructions', ''),
                    500
                ),
                ''
            )
        );
    END LOOP;

    RETURN QUERY
    SELECT
        v_intake_id,
        'PENDING'::varchar(20),
        false;
END;
$function$;

ALTER FUNCTION public_ordering.submit_order(
    uuid,
    varchar,
    varchar,
    varchar,
    varchar,
    bytea,
    jsonb
)
OWNER TO prime_press_owner;

REVOKE ALL
ON FUNCTION public_ordering.submit_order(
    uuid,
    varchar,
    varchar,
    varchar,
    varchar,
    bytea,
    jsonb
)
FROM PUBLIC;

GRANT EXECUTE
ON FUNCTION public_ordering.submit_order(
    uuid,
    varchar,
    varchar,
    varchar,
    varchar,
    bytea,
    jsonb
)
TO prime_press_runtime;

-- ============================================================
-- STATUS LOOKUP
-- Does not expose customer PII.
-- ============================================================

CREATE FUNCTION public_ordering.order_status(
    p_intake_id uuid,
    p_idempotency_key varchar(128)
)
RETURNS TABLE (
    intake_id uuid,
    status varchar(20),
    selling_order_id uuid,
    created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $function$
    SELECT
        oi.id,
        oi.status,
        oi.selling_order_id,
        oi.created_at
    FROM public_ordering.order_intake oi
    WHERE oi.id = p_intake_id
      AND oi.idempotency_key = p_idempotency_key;
$function$;

ALTER FUNCTION public_ordering.order_status(
    uuid,
    varchar
)
OWNER TO prime_press_owner;

REVOKE ALL
ON FUNCTION public_ordering.order_status(
    uuid,
    varchar
)
FROM PUBLIC;

GRANT EXECUTE
ON FUNCTION public_ordering.order_status(
    uuid,
    varchar
)
TO prime_press_runtime;

COMMIT;
