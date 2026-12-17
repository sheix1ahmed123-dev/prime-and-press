BEGIN;

-- ============================================================
-- PRIME & PRESS
-- Migration 048
-- Public Dine-In + Secure Table QR Ordering
--
-- SECURITY:
-- * Phase-8 self_ordering tables/gates are untouched.
-- * Public clients never submit trusted table UUIDs.
-- * QR token is resolved inside SECURITY DEFINER functions.
-- * Runtime receives no direct INSERT/UPDATE/DELETE on QR table.
-- * Existing selling.orders.created_by provenance is untouched.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Extend public intake for DINE_IN
-- ------------------------------------------------------------

ALTER TABLE public_ordering.order_intake
    DROP CONSTRAINT IF EXISTS order_intake_order_type_check;

ALTER TABLE public_ordering.order_intake
    ADD CONSTRAINT order_intake_order_type_check
    CHECK (order_type IN ('TAKEAWAY', 'DINE_IN'));

ALTER TABLE public_ordering.order_intake
    ADD COLUMN table_id uuid NULL;

ALTER TABLE public_ordering.order_intake
    ADD CONSTRAINT order_intake_table_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        table_id
    )
    REFERENCES dining.tables (
        company_id,
        branch_id,
        id
    );

ALTER TABLE public_ordering.order_intake
    ADD CONSTRAINT order_intake_table_mode_check
    CHECK (
        (
            order_type = 'TAKEAWAY'
            AND table_id IS NULL
        )
        OR
        (
            order_type = 'DINE_IN'
            AND table_id IS NOT NULL
        )
    );

CREATE INDEX public_ordering_order_intake_table_idx
ON public_ordering.order_intake (
    company_id,
    branch_id,
    table_id,
    created_at DESC
)
WHERE table_id IS NOT NULL;


-- ------------------------------------------------------------
-- 2. Dedicated public QR registry
--    Does NOT modify self_ordering.qr_codes.
-- ------------------------------------------------------------

CREATE TABLE public_ordering.table_qr_codes (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id uuid NOT NULL,

    branch_id uuid NOT NULL,

    table_id uuid NOT NULL,

    token_digest bytea NOT NULL
        CHECK (octet_length(token_digest) = 32),

    status varchar(20) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE', 'REVOKED')),

    expires_at timestamptz,

    created_at timestamptz NOT NULL DEFAULT now(),

    revoked_at timestamptz,

    FOREIGN KEY (
        company_id,
        branch_id,
        table_id
    )
        REFERENCES dining.tables(
            company_id,
            branch_id,
            id
        ),

    UNIQUE (token_digest),

    UNIQUE (
        company_id,
        branch_id,
        table_id
    )
);

CREATE INDEX public_ordering_table_qr_active_idx
ON public_ordering.table_qr_codes (
    company_id,
    branch_id,
    table_id
)
WHERE status = 'ACTIVE';


-- ------------------------------------------------------------
-- 3. Runtime table permissions
-- ------------------------------------------------------------

REVOKE ALL
ON public_ordering.table_qr_codes
FROM PUBLIC;

REVOKE ALL
ON public_ordering.table_qr_codes
FROM prime_press_runtime;


-- ------------------------------------------------------------
-- 4. Secure QR resolver
--
-- Public caller supplies opaque token only.
-- DB hashes it and returns only public-safe table context.
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public_ordering.resolve_table_qr(
    p_token_digest bytea
)
RETURNS TABLE (
    branch_id uuid,
    branch_name varchar,
    currency_code varchar,
    table_id uuid,
    table_code varchar,
    table_name varchar
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
BEGIN
    IF p_token_digest IS NULL
       OR octet_length(p_token_digest) <> 32
    THEN
        RAISE EXCEPTION 'INVALID_QR_TOKEN_DIGEST'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT
        b.id,
        b.name,
        b.currency_code,
        t.id,
        t.code,
        t.name
    FROM public_ordering.table_qr_codes q
    JOIN dining.tables t
      ON t.company_id = q.company_id
     AND t.branch_id = q.branch_id
     AND t.id = q.table_id
    JOIN organization.branches b
      ON b.company_id = q.company_id
     AND b.id = q.branch_id
    WHERE q.token_digest = p_token_digest
      AND q.status = 'ACTIVE'
      AND q.revoked_at IS NULL
      AND (
          q.expires_at IS NULL
          OR q.expires_at > now()
      )
      AND b.status = 'ACTIVE'
      AND t.status = 'ACTIVE'
    LIMIT 1;
END;
$$;

ALTER FUNCTION public_ordering.resolve_table_qr(bytea)
OWNER TO prime_press_owner;

REVOKE ALL
ON FUNCTION public_ordering.resolve_table_qr(bytea)
FROM PUBLIC;

GRANT EXECUTE
ON FUNCTION public_ordering.resolve_table_qr(bytea)
TO prime_press_runtime;


-- ------------------------------------------------------------
-- 5. Secure QR -> table helper used by order submission
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public_ordering.resolve_table_id(
    p_branch_id uuid,
    p_token_digest bytea
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
    v_table_id uuid;
BEGIN
    IF p_token_digest IS NULL
       OR octet_length(p_token_digest) <> 32
    THEN
        RAISE EXCEPTION 'INVALID_QR_TOKEN_DIGEST'
            USING ERRCODE = '22023';
    END IF;

    SELECT q.table_id
      INTO v_table_id
    FROM public_ordering.table_qr_codes q
    JOIN dining.tables t
      ON t.company_id = q.company_id
     AND t.branch_id = q.branch_id
     AND t.id = q.table_id
    WHERE q.branch_id = p_branch_id
      AND q.token_digest = p_token_digest
      AND q.status = 'ACTIVE'
      AND q.revoked_at IS NULL
      AND (
          q.expires_at IS NULL
          OR q.expires_at > now()
      )
      AND t.status = 'ACTIVE'
    LIMIT 1;

    IF v_table_id IS NULL THEN
        RAISE EXCEPTION 'QR_TABLE_UNAVAILABLE'
            USING ERRCODE = '22023';
    END IF;

    RETURN v_table_id;
END;
$$;

ALTER FUNCTION public_ordering.resolve_table_id(uuid,bytea)
OWNER TO prime_press_owner;

REVOKE ALL
ON FUNCTION public_ordering.resolve_table_id(uuid,bytea)
FROM PUBLIC;

GRANT EXECUTE
ON FUNCTION public_ordering.resolve_table_id(uuid,bytea)
TO prime_press_runtime;


-- ------------------------------------------------------------
-- 6. Staff reception may read table context.
--    No public direct DML added.
-- ------------------------------------------------------------

GRANT SELECT
ON public_ordering.table_qr_codes
TO prime_press_owner;

GRANT SELECT (table_id)
ON public_ordering.order_intake
TO prime_press_runtime;


-- ------------------------------------------------------------
-- 7. Preserve Phase-8 security explicitly.
--    No self_ordering trigger/function/table modified here.
-- ------------------------------------------------------------

COMMIT;

