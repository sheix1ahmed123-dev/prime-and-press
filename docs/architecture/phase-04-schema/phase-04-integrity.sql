-- ==========================================
-- PHASE 4 - ADDITIONAL INTEGRITY
-- ==========================================

-- Currency consistency between orders and bills.

ALTER TABLE selling.orders
ADD CONSTRAINT selling_order_currency_identity
UNIQUE (company_id,branch_id,id,currency_code);

ALTER TABLE billing.bills
ADD CONSTRAINT billing_order_currency_fk
FOREIGN KEY (company_id,branch_id,order_id,currency_code)
REFERENCES selling.orders(company_id,branch_id,id,currency_code);

-- Prevent ambiguous kitchen routing.

CREATE UNIQUE INDEX kitchen_unique_item_route
ON kitchen.station_routes(
    company_id,branch_id,item_id,priority
)
WHERE item_id IS NOT NULL AND is_enabled;

CREATE UNIQUE INDEX kitchen_unique_category_route
ON kitchen.station_routes(
    company_id,branch_id,category_id,priority
)
WHERE category_id IS NOT NULL AND is_enabled;

-- Initial policy: dispatch each order line once.
-- Additional preparation requires a new order line.

CREATE UNIQUE INDEX kitchen_one_dispatch_per_order_item
ON kitchen.ticket_items(company_id,branch_id,order_item_id);

-- Prevent duplicate active membership.

CREATE UNIQUE INDEX dining_unique_active_membership
ON dining.table_session_members(
    company_id,branch_id,session_id,table_id
)
WHERE released_at IS NULL;

-- ==========================================
-- APPEND-ONLY HISTORY
-- ==========================================

CREATE FUNCTION selling.reject_history_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    RAISE EXCEPTION 'Historical records are immutable'
        USING ERRCODE = '23514';
END
$body$;

CREATE TRIGGER dining_transfer_history
BEFORE UPDATE OR DELETE ON dining.table_transfers
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_order_history
BEFORE UPDATE OR DELETE ON selling.order_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_item_history
BEFORE UPDATE OR DELETE ON selling.order_item_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER selling_service_history
BEFORE UPDATE OR DELETE ON selling.order_service_events
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER kitchen_ticket_history
BEFORE UPDATE OR DELETE ON kitchen.ticket_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER billing_status_history
BEFORE UPDATE OR DELETE ON billing.bill_status_history
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER confirmed_payment_history
BEFORE UPDATE OR DELETE ON payments.payments
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER payment_allocation_history
BEFORE UPDATE OR DELETE ON payments.payment_allocations
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER pos_cash_history
BEFORE UPDATE OR DELETE ON pos.cash_movements
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE TRIGGER pos_reconciliation_history
BEFORE UPDATE OR DELETE ON pos.shift_reconciliations
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- ==========================================
-- DINING OCCUPANCY PROTECTION
-- ==========================================

CREATE FUNCTION dining.validate_membership()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    session_status TEXT;
    table_status TEXT;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (
            to_jsonb(NEW) - 'released_at'
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - 'released_at'
        ) THEN
            RAISE EXCEPTION 'Membership identity is immutable'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.released_at IS NOT NULL THEN
            RAISE EXCEPTION 'Released membership is immutable'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.released_at IS NULL THEN
        SELECT status INTO session_status
        FROM dining.table_sessions
        WHERE company_id = NEW.company_id
          AND branch_id = NEW.branch_id
          AND id = NEW.session_id
        FOR UPDATE;

        IF session_status IS DISTINCT FROM 'OPEN' THEN
            RAISE EXCEPTION 'Session must be open'
                USING ERRCODE = '23514';
        END IF;

        SELECT status INTO table_status
        FROM dining.tables
        WHERE company_id = NEW.company_id
          AND branch_id = NEW.branch_id
          AND id = NEW.table_id
        FOR UPDATE;

        IF table_status IS DISTINCT FROM 'ACTIVE' THEN
            RAISE EXCEPTION 'Table must be active'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER dining_membership_validation
BEFORE INSERT OR UPDATE ON dining.table_session_members
FOR EACH ROW
EXECUTE FUNCTION dining.validate_membership();

CREATE TRIGGER dining_membership_no_delete
BEFORE DELETE ON dining.table_session_members
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

CREATE FUNCTION dining.validate_session_close()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF OLD.status <> 'OPEN' THEN
        RAISE EXCEPTION 'Closed session is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> 'OPEN' THEN
        IF EXISTS (
            SELECT 1
            FROM dining.table_session_members
            WHERE company_id = OLD.company_id
              AND branch_id = OLD.branch_id
              AND session_id = OLD.id
              AND released_at IS NULL
        ) THEN
            RAISE EXCEPTION 'Release occupied tables first'
                USING ERRCODE = '23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM selling.orders
            WHERE company_id = OLD.company_id
              AND branch_id = OLD.branch_id
              AND session_id = OLD.id
              AND status NOT IN ('COMPLETED','CANCELLED')
        ) THEN
            RAISE EXCEPTION 'Session contains unfinished orders'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER dining_session_close_validation
BEFORE UPDATE ON dining.table_sessions
FOR EACH ROW
EXECUTE FUNCTION dining.validate_session_close();

-- ==========================================
-- ORDER LIFECYCLE
-- ==========================================

CREATE FUNCTION selling.validate_order_transition()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT'
           OR NEW.payment_status <> 'UNPAID' THEN
            RAISE EXCEPTION 'Order must start unpaid and draft'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.session_id IS NOT NULL THEN
            PERFORM 1
            FROM dining.table_sessions
            WHERE company_id = NEW.company_id
              AND branch_id = NEW.branch_id
              AND id = NEW.session_id
              AND status = 'OPEN'
            FOR UPDATE;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Dining session is not open'
                    USING ERRCODE = '23514';
            END IF;
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.company_id <> OLD.company_id
       OR NEW.branch_id <> OLD.branch_id
       OR NEW.id <> OLD.id
       OR NEW.currency_code <> OLD.currency_code
       OR NEW.order_number <> OLD.order_number THEN
        RAISE EXCEPTION 'Order identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.status IN ('COMPLETED','CANCELLED')
       AND NEW.status <> OLD.status THEN
        RAISE EXCEPTION 'Terminal order state is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status <> OLD.status AND NOT (
        (OLD.status = 'DRAFT'
         AND NEW.status IN ('CONFIRMED','CANCELLED'))
        OR
        (OLD.status = 'CONFIRMED'
         AND NEW.status IN ('IN_PROGRESS','CANCELLED'))
        OR
        (OLD.status = 'IN_PROGRESS'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status IN ('SERVED','IN_PROGRESS'))
        OR
        (OLD.status = 'SERVED'
         AND NEW.status = 'COMPLETED')
    ) THEN
        RAISE EXCEPTION 'Invalid order state transition'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.payment_status IN (
        'PAID','PARTIALLY_REFUNDED','REFUNDED'
    ) AND (
        NEW.subtotal_minor,
        NEW.discount_minor,
        NEW.service_charge_minor,
        NEW.tax_minor,
        NEW.rounding_minor,
        NEW.total_minor
    ) IS DISTINCT FROM (
        OLD.subtotal_minor,
        OLD.discount_minor,
        OLD.service_charge_minor,
        OLD.tax_minor,
        OLD.rounding_minor,
        OLD.total_minor
    ) THEN
        RAISE EXCEPTION 'Paid order amounts are immutable'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.status = 'COMPLETED'
       AND NEW.payment_status <> 'PAID' THEN
        RAISE EXCEPTION 'Order must be settled before completion'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER selling_order_transition
BEFORE INSERT OR UPDATE ON selling.orders
FOR EACH ROW
EXECUTE FUNCTION selling.validate_order_transition();

-- ==========================================
-- KITCHEN STATE TRANSITIONS
-- ==========================================

CREATE FUNCTION kitchen.validate_preparation_transition()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'QUEUED' THEN
            RAISE EXCEPTION 'Kitchen work must start queued'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (
        (OLD.status = 'QUEUED'
         AND NEW.status IN ('PREPARING','CANCELLED'))
        OR
        (OLD.status = 'PREPARING'
         AND NEW.status = 'READY')
        OR
        (OLD.status = 'READY'
         AND NEW.status = 'SERVED')
    ) THEN
        RAISE EXCEPTION 'Invalid kitchen state transition'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER kitchen_ticket_transition
BEFORE INSERT OR UPDATE ON kitchen.tickets
FOR EACH ROW
EXECUTE FUNCTION kitchen.validate_preparation_transition();

CREATE TRIGGER kitchen_ticket_item_transition
BEFORE INSERT OR UPDATE ON kitchen.ticket_items
FOR EACH ROW
EXECUTE FUNCTION kitchen.validate_preparation_transition();

-- ==========================================
-- FINALIZED BILL PROTECTION
-- ==========================================

CREATE FUNCTION billing.protect_bill()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' THEN
            RAISE EXCEPTION 'Bill must start as draft'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    IF OLD.status IN ('FINALIZED','VOIDED') THEN
        RAISE EXCEPTION 'Finalized bill is immutable'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    IF NEW.status = 'FINALIZED' THEN
        IF NOT EXISTS (
            SELECT 1 FROM billing.bill_lines
            WHERE company_id = NEW.company_id
              AND branch_id = NEW.branch_id
              AND bill_id = NEW.id
        ) THEN
            RAISE EXCEPTION 'Cannot finalize empty bill'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_bill_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bills
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill();

CREATE FUNCTION billing.protect_bill_children()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    target_company UUID;
    target_branch UUID;
    target_bill UUID;
    bill_state TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target_company := OLD.company_id;
        target_branch := OLD.branch_id;
        target_bill := OLD.bill_id;
    ELSE
        target_company := NEW.company_id;
        target_branch := NEW.branch_id;
        target_bill := NEW.bill_id;
    END IF;

    IF TG_OP = 'UPDATE' AND (
        NEW.company_id,NEW.branch_id,NEW.bill_id
    ) IS DISTINCT FROM (
        OLD.company_id,OLD.branch_id,OLD.bill_id
    ) THEN
        RAISE EXCEPTION 'Bill child identity is immutable'
            USING ERRCODE = '23514';
    END IF;

    SELECT status INTO bill_state
    FROM billing.bills
    WHERE company_id = target_company
      AND branch_id = target_branch
      AND id = target_bill
    FOR UPDATE;

    IF bill_state IS DISTINCT FROM 'DRAFT' THEN
        RAISE EXCEPTION 'Only draft bills may be edited'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER billing_line_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_lines
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

CREATE TRIGGER billing_tax_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_taxes
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

CREATE TRIGGER billing_adjustment_protection
BEFORE INSERT OR UPDATE OR DELETE ON billing.bill_adjustments
FOR EACH ROW
EXECUTE FUNCTION billing.protect_bill_children();

-- ==========================================
-- PAYMENT AND REFUND LIMITS
-- ==========================================

CREATE FUNCTION payments.validate_confirmation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    attempt_state TEXT;
    attempt_amount BIGINT;
    bill_state TEXT;
BEGIN
    SELECT a.status,a.amount_minor,b.status
    INTO attempt_state,attempt_amount,bill_state
    FROM payments.payment_attempts a
    JOIN billing.bills b
      ON b.company_id = a.company_id
     AND b.branch_id = a.branch_id
     AND b.id = a.bill_id
    WHERE a.company_id = NEW.company_id
      AND a.branch_id = NEW.branch_id
      AND a.id = NEW.attempt_id
    FOR UPDATE OF a,b;

    IF attempt_state IS DISTINCT FROM 'CONFIRMED'
       OR attempt_amount IS DISTINCT FROM NEW.amount_minor
       OR bill_state IS DISTINCT FROM 'FINALIZED' THEN
        RAISE EXCEPTION 'Invalid payment confirmation'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_confirmation_validation
BEFORE INSERT ON payments.payments
FOR EACH ROW
EXECUTE FUNCTION payments.validate_confirmation();

CREATE FUNCTION payments.validate_allocation()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    payment_amount BIGINT;
    bill_amount BIGINT;
    bill_state TEXT;
    payment_allocated NUMERIC;
    bill_allocated NUMERIC;
    intended_bill UUID;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    SELECT p.amount_minor,a.bill_id
    INTO payment_amount,intended_bill
    FROM payments.payments p
    JOIN payments.payment_attempts a
      ON a.company_id = p.company_id
     AND a.branch_id = p.branch_id
     AND a.id = p.attempt_id
    WHERE p.company_id = NEW.company_id
      AND p.branch_id = NEW.branch_id
      AND p.id = NEW.payment_id
    FOR UPDATE OF p;

    SELECT total_minor,status
    INTO bill_amount,bill_state
    FROM billing.bills
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.bill_id
    FOR UPDATE;

    IF bill_state IS DISTINCT FROM 'FINALIZED'
       OR intended_bill IS DISTINCT FROM NEW.bill_id
       OR payment_amount IS NULL THEN
        RAISE EXCEPTION 'Invalid allocation target'
            USING ERRCODE = '23514';
    END IF;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO payment_allocated
    FROM payments.payment_allocations
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND payment_id = NEW.payment_id;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO bill_allocated
    FROM payments.payment_allocations
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND bill_id = NEW.bill_id;

    IF payment_allocated + NEW.amount_minor > payment_amount
       OR bill_allocated + NEW.amount_minor > bill_amount THEN
        RAISE EXCEPTION 'Payment allocation exceeds allowed amount'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_allocation_validation
BEFORE INSERT ON payments.payment_allocations
FOR EACH ROW
EXECUTE FUNCTION payments.validate_allocation();

CREATE FUNCTION payments.validate_refund_limit()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
DECLARE
    original_amount BIGINT;
    reserved_amount NUMERIC;
BEGIN
    IF current_setting('transaction_isolation')
       <> 'serializable' THEN
        RAISE EXCEPTION 'Serializable transaction required'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' AND NEW.status <> 'PENDING' THEN
        RAISE EXCEPTION 'Refund must start pending'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status IN ('CONFIRMED','FAILED') THEN
            RAISE EXCEPTION 'Terminal refund is immutable'
                USING ERRCODE = '23514';
        END IF;

        IF (
            to_jsonb(NEW)
            - ARRAY['status','provider_reference','confirmed_at']
        ) IS DISTINCT FROM (
            to_jsonb(OLD)
            - ARRAY['status','provider_reference','confirmed_at']
        ) THEN
            RAISE EXCEPTION 'Refund identity is immutable'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    SELECT amount_minor INTO original_amount
    FROM payments.payments
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND id = NEW.payment_id
    FOR UPDATE;

    SELECT COALESCE(SUM(amount_minor),0)
    INTO reserved_amount
    FROM payments.refunds
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND payment_id = NEW.payment_id
      AND id <> NEW.id
      AND status IN ('PENDING','UNKNOWN','CONFIRMED');

    IF original_amount IS NULL OR (
        NEW.status IN ('PENDING','UNKNOWN','CONFIRMED')
        AND reserved_amount + NEW.amount_minor > original_amount
    ) THEN
        RAISE EXCEPTION 'Refund exceeds eligible payment amount'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER payment_refund_limit
BEFORE INSERT OR UPDATE ON payments.refunds
FOR EACH ROW
EXECUTE FUNCTION payments.validate_refund_limit();

CREATE TRIGGER payment_refund_no_delete
BEFORE DELETE ON payments.refunds
FOR EACH ROW
EXECUTE FUNCTION selling.reject_history_mutation();

-- ==========================================
-- DENY RUNTIME ACCESS UNTIL API REVIEW
-- ==========================================

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA
    dining,selling,kitchen,billing,payments,pos
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;