-- Table occupancy.

GRANT SELECT (
    id,company_id,branch_id,opened_by,
    guest_count,status,opened_at,version
) ON dining.table_sessions TO prime_press_runtime;

GRANT INSERT (
    id,company_id,branch_id,opened_by,guest_count,status
) ON dining.table_sessions TO prime_press_runtime;

GRANT UPDATE (version)
ON dining.table_sessions TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,session_id,
    table_id,joined_at,released_at
) ON dining.table_session_members TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,session_id,table_id
) ON dining.table_session_members TO prime_press_runtime;

GRANT UPDATE (released_at)
ON dining.table_session_members TO prime_press_runtime;

GRANT INSERT (
    id,company_id,branch_id,session_id,
    source_table_id,destination_table_id,
    actor_user_id,reason
) ON dining.table_transfers TO prime_press_runtime;

-- Shift opening only. No settlement or reconciliation.

GRANT SELECT (
    id,company_id,branch_id,terminal_id,cashier_id,
    currency_code,business_date,opening_cash_minor,
    status,opened_at,version
) ON pos.shifts TO prime_press_runtime;

GRANT INSERT (
    id,company_id,branch_id,terminal_id,cashier_id,
    currency_code,business_date,opening_cash_minor,status
) ON pos.shifts TO prime_press_runtime;

-- Required branch business-day configuration.

GRANT SELECT (
    timezone,business_day_cutoff,currency_code
) ON organization.branches TO prime_press_runtime;

-- Enforce restricted zero-float shift opening.

CREATE FUNCTION pos.restrict_initial_shift()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF NEW.status <> 'OPEN'
       OR NEW.opening_cash_minor <> 0
       OR NEW.closed_at IS NOT NULL THEN
        RAISE EXCEPTION 'Restricted shift opening required'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER pos_restricted_shift_opening
BEFORE INSERT ON pos.shifts
FOR EACH ROW
EXECUTE FUNCTION pos.restrict_initial_shift();

REVOKE ALL ON FUNCTION pos.restrict_initial_shift()
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;