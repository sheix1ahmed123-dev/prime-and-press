-- ==========================================
-- PHASE 4 FINAL RESTRICTED FOUNDATION
-- ==========================================

CREATE FUNCTION selling.protect_order_item()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    parent_state TEXT;
    settlement_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Order items cannot be deleted'
            USING ERRCODE = '23514';
    END IF;

    SELECT status,payment_status
    INTO parent_state,settlement_state
    FROM selling.orders
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.order_id
    FOR UPDATE;

    IF parent_state IS NULL
       OR parent_state IN ('COMPLETED','CANCELLED')
       OR settlement_state <> 'UNPAID' THEN
        RAISE EXCEPTION 'Order is not editable'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN
            RAISE EXCEPTION 'Item must start draft'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF (
        NEW.id,NEW.company_id,NEW.branch_id,NEW.order_id
    ) IS DISTINCT FROM (
        OLD.id,OLD.company_id,OLD.branch_id,OLD.order_id
    ) THEN
        RAISE EXCEPTION 'Item identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status <> 'DRAFT' AND (
        to_jsonb(NEW) - ARRAY['status','version']
    ) IS DISTINCT FROM (
        to_jsonb(OLD) - ARRAY['status','version']
    ) THEN
        RAISE EXCEPTION 'Sent item snapshot is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> OLD.status AND NOT (
        (OLD.status = 'DRAFT'
         AND NEW.status IN ('SENT','CANCELLED'))
        OR
        (OLD.status = 'SENT'
         AND NEW.status = 'PREPARING')
        OR
        (OLD.status = 'PREPARING'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status = 'SERVED')
    ) THEN
        RAISE EXCEPTION 'Invalid item transition'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_item_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_items
FOR EACH ROW
EXECUTE FUNCTION selling.protect_order_item();

-- Protect modifiers and taxes after kitchen dispatch.

CREATE FUNCTION selling.protect_item_children()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target RECORD;
    item_state TEXT;
    parent_state TEXT;
    settlement_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target := OLD;
    ELSE
        target := NEW;
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.company_id,NEW.branch_id,NEW.order_item_id
    ) IS DISTINCT FROM (
        OLD.company_id,OLD.branch_id,OLD.order_item_id
    ) THEN
        RAISE EXCEPTION 'Item child identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT i.status,o.status,o.payment_status
    INTO item_state,parent_state,settlement_state
    FROM selling.order_items i
    JOIN selling.orders o
      ON o.company_id = i.company_id
     AND o.branch_id = i.branch_id
     AND o.id = i.order_id
    WHERE i.company_id = target.company_id
      AND i.branch_id = target.branch_id
      AND i.id = target.order_item_id
    FOR UPDATE OF i,o;

    IF item_state IS DISTINCT FROM 'DRAFT'
       OR parent_state IN ('COMPLETED','CANCELLED')
       OR settlement_state IS DISTINCT FROM 'UNPAID' THEN
        RAISE EXCEPTION 'Item snapshot is locked'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_modifier_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_item_modifiers
FOR EACH ROW
EXECUTE FUNCTION selling.protect_item_children();

CREATE TRIGGER selling_tax_protection
BEFORE INSERT OR UPDATE OR DELETE
ON selling.order_item_taxes
FOR EACH ROW
EXECUTE FUNCTION selling.protect_item_children();

-- Prevent billing more than the ordered quantity.

CREATE FUNCTION billing.validate_line_quantity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    ordered_quantity NUMERIC;
    billed_quantity NUMERIC;
    item_state TEXT;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.id,NEW.company_id,NEW.branch_id,
        NEW.bill_id,NEW.order_id,NEW.order_item_id
    ) IS DISTINCT FROM (
        OLD.id,OLD.company_id,OLD.branch_id,
        OLD.bill_id,OLD.order_id,OLD.order_item_id
    ) THEN
        RAISE EXCEPTION 'Bill line identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT quantity,status
    INTO ordered_quantity,item_state
    FROM selling.order_items
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND order_id = NEW.order_id
      AND id = NEW.order_item_id
    FOR UPDATE;

    IF ordered_quantity IS NULL
       OR item_state IN ('DRAFT','CANCELLED') THEN
        RAISE EXCEPTION 'Order item is not billable'
            USING ERRCODE = '23514';
    END IF;

    SELECT COALESCE(SUM(l.quantity),0)
    INTO billed_quantity
    FROM billing.bill_lines l
    JOIN billing.bills b
      ON b.company_id = l.company_id
     AND b.branch_id = l.branch_id
     AND b.id = l.bill_id
    WHERE l.company_id = NEW.company_id
      AND l.branch_id = NEW.branch_id
      AND l.order_item_id = NEW.order_item_id
      AND l.id <> NEW.id
      AND b.status IN ('DRAFT','FINALIZED');

    IF billed_quantity + NEW.quantity > ordered_quantity THEN
        RAISE EXCEPTION 'Billed quantity exceeds order quantity'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_quantity_validation
BEFORE INSERT OR UPDATE ON billing.bill_lines
FOR EACH ROW
EXECUTE FUNCTION billing.validate_line_quantity();

-- Payment attempt lifecycle and immutable identity.

CREATE FUNCTION payments.protect_attempt()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'PENDING' THEN
            RAISE EXCEPTION 'Payment attempt must start pending'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF OLD.status IN ('CONFIRMED','FAILED','CANCELLED') THEN
        RAISE EXCEPTION 'Terminal payment attempt is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF (
        to_jsonb(NEW)
        - ARRAY['status','provider_reference','updated_at']
    ) IS DISTINCT FROM (
        to_jsonb(OLD)
        - ARRAY['status','provider_reference','updated_at']
    ) THEN
        RAISE EXCEPTION 'Payment attempt identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status = 'UNKNOWN'
       AND NEW.status NOT IN ('UNKNOWN','CONFIRMED','FAILED') THEN
        RAISE EXCEPTION 'Unknown payment requires reconciliation'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_attempt_protection
BEFORE INSERT OR UPDATE ON payments.payment_attempts
FOR EACH ROW
EXECUTE FUNCTION payments.protect_attempt();

CREATE TRIGGER payment_attempt_no_delete
BEFORE DELETE ON payments.payment_attempts
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- Protect dispatched kitchen snapshots.

CREATE FUNCTION kitchen.protect_dispatch_identity()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF (
        to_jsonb(NEW) - ARRAY['status','version','updated_at']
    ) IS DISTINCT FROM (
        to_jsonb(OLD) - ARRAY['status','version','updated_at']
    ) THEN
        RAISE EXCEPTION 'Kitchen dispatch identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER kitchen_ticket_identity
BEFORE UPDATE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION kitchen.protect_dispatch_identity();

CREATE TRIGGER kitchen_ticket_item_identity
BEFORE UPDATE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION kitchen.protect_dispatch_identity();

CREATE TRIGGER kitchen_ticket_no_delete
BEFORE DELETE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER kitchen_ticket_item_no_delete
BEFORE DELETE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- Branch currency validation.

CREATE FUNCTION selling.validate_branch_currency()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    branch_currency TEXT;
BEGIN
    SELECT currency_code INTO branch_currency
    FROM organization.branches
    WHERE company_id = NEW.company_id
      AND id = NEW.branch_id;

    IF branch_currency IS DISTINCT FROM NEW.currency_code THEN
        RAISE EXCEPTION 'Branch currency mismatch'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_branch_currency
BEFORE INSERT ON selling.orders
FOR EACH ROW
EXECUTE FUNCTION selling.validate_branch_currency();

CREATE TRIGGER pos_branch_currency
BEFORE INSERT ON pos.shifts
FOR EACH ROW
EXECUTE FUNCTION selling.validate_branch_currency();

-- Prevent multiple active memberships during transfers.
-- Full transfer engine will be implemented in the API batch.

CREATE INDEX dining_members_active_session_idx
ON dining.table_session_members(
    company_id,branch_id,session_id
)
WHERE released_at IS NULL;

CREATE INDEX selling_order_items_status_idx
ON selling.order_items(
    company_id,branch_id,order_id,status
);

CREATE INDEX payments_attempt_status_idx
ON payments.payment_attempts(
    company_id,branch_id,status,created_at
);

-- Runtime access remains disabled.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;