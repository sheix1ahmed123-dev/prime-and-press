-- Prime & Press Phase 12 hardening.
-- Preserve restricted Phase 9 write boundaries.
-- Add statement-level TRUNCATE protection.

CREATE FUNCTION branch_network.block_phase09_truncate()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION
        'Phase 9 restricted tables cannot be truncated'
        USING ERRCODE = '55000';
END;
$$;

REVOKE ALL ON FUNCTION
    branch_network.block_phase09_truncate()
FROM PUBLIC;

DO $$
DECLARE
    r record;
    checked integer := 0;
BEGIN
    FOR r IN
        SELECT n.nspname, c.relname
        FROM pg_class c
        JOIN pg_namespace n
          ON n.oid = c.relnamespace
        WHERE c.relkind = 'r'
          AND n.nspname IN (
              'branch_network',
              'production',
              'hospitality'
          )
        ORDER BY n.nspname, c.relname
    LOOP
        IF NOT EXISTS (
            SELECT 1
            FROM pg_trigger t
            JOIN pg_class tc ON tc.oid = t.tgrelid
            JOIN pg_namespace tn
              ON tn.oid = tc.relnamespace
            WHERE tn.nspname = r.nspname
              AND tc.relname = r.relname
              AND t.tgname = 'z_phase09_write_gate'
              AND t.tgenabled IN ('O', 'A')
              AND NOT t.tgisinternal
        ) THEN
            RAISE EXCEPTION
                'Existing write protection missing: %.%',
                r.nspname, r.relname;
        END IF;

        EXECUTE format(
            'CREATE TRIGGER z_phase09_truncate_gate
             BEFORE TRUNCATE ON %I.%I
             FOR EACH STATEMENT
             EXECUTE FUNCTION
             branch_network.block_phase09_truncate()',
            r.nspname,
            r.relname
        );

        checked := checked + 1;
    END LOOP;

    IF checked <> 38 THEN
        RAISE EXCEPTION
            'Unexpected Phase 9 table count: %',
            checked;
    END IF;
END;
$$;

DO $$
DECLARE
    protected integer;
BEGIN
    SELECT count(*)
    INTO protected
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN (
        'branch_network',
        'production',
        'hospitality'
    )
    AND t.tgname = 'z_phase09_truncate_gate'
    AND t.tgenabled IN ('O', 'A')
    AND (t.tgtype::integer & 32) = 32
    AND NOT t.tgisinternal;

    IF protected <> 38 THEN
        RAISE EXCEPTION
            'Incomplete truncate protection: %',
            protected;
    END IF;
END;
$$;
