BEGIN READ ONLY;

DO $verify$
DECLARE
    failed uuid := 'a1600000-0000-4000-8000-000000000001';
    paid uuid := 'a1600000-0000-4000-8000-000000000002';
    failed_key text := 'a1600000-0000-4000-8000-000000000003';
    paid_key text := 'a1600000-0000-4000-8000-000000000004';
    loc uuid := 'a1300000-0000-4000-8000-000000000005';
    b_id uuid;
    a_id uuid;
    p_id uuid;
BEGIN
    IF inet_server_port() IS DISTINCT FROM 55432
       OR current_database() <> 'prime_and_press'
       OR session_user <> 'pp_validation_admin'
    THEN
        RAISE EXCEPTION 'Unsafe validation target';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM selling.orders
        WHERE id=failed
          AND status='SERVED'
          AND payment_status='UNPAID'
    ) THEN
        RAISE EXCEPTION 'Failed order changed';
    END IF;
    RAISE NOTICE '01. Failed order preserved: PASS';

    IF EXISTS (
        SELECT 1 FROM billing.bills WHERE order_id=failed
    ) THEN
        RAISE EXCEPTION 'Failed settlement bill survived';
    END IF;
    RAISE NOTICE '02. Failed bill rollback: PASS';

    IF EXISTS (
        SELECT 1 FROM payments.payment_attempts
        WHERE idempotency_key=failed_key
    ) THEN
        RAISE EXCEPTION 'Failed payment attempt survived';
    END IF;
    RAISE NOTICE '03. Payment attempt rollback: PASS';

    IF EXISTS (
        SELECT 1 FROM pos.cash_movements
        WHERE idempotency_key=failed_key
    ) THEN
        RAISE EXCEPTION 'Failed cash movement survived';
    END IF;
    RAISE NOTICE '04. Cash ledger rollback: PASS';

    IF EXISTS (
        SELECT 1 FROM inventory.stock_movements
        WHERE source_id=failed
          AND movement_type='SALE_CONSUMPTION'
    ) THEN
        RAISE EXCEPTION 'Partial inventory posting survived';
    END IF;
    RAISE NOTICE '05. Partial stock deduction rollback: PASS';

    IF NOT EXISTS (
        SELECT 1 FROM selling.orders
        WHERE id=paid
          AND status='COMPLETED'
          AND payment_status='PAID'
    ) THEN
        RAISE EXCEPTION 'Paid order state incorrect';
    END IF;
    RAISE NOTICE '06. Successful order completion: PASS';

    SELECT id INTO STRICT b_id
    FROM billing.bills
    WHERE order_id=paid;

    IF NOT EXISTS (
        SELECT 1 FROM billing.bills
        WHERE id=b_id
          AND status='FINALIZED'
          AND total_minor=170000
    ) THEN
        RAISE EXCEPTION 'Bill amount incorrect';
    END IF;
    RAISE NOTICE '07. Unique finalized bill: PASS';

    SELECT id INTO STRICT a_id
    FROM payments.payment_attempts
    WHERE bill_id=b_id;

    IF NOT EXISTS (
        SELECT 1 FROM payments.payment_attempts
        WHERE id=a_id
          AND status='CONFIRMED'
          AND amount_minor=170000
          AND idempotency_key=paid_key
    ) THEN
        RAISE EXCEPTION 'Payment attempt incorrect';
    END IF;
    RAISE NOTICE '08. Unique confirmed attempt: PASS';

    SELECT id INTO STRICT p_id
    FROM payments.payments
    WHERE attempt_id=a_id;

    IF NOT EXISTS (
        SELECT 1 FROM payments.payments
        WHERE id=p_id
          AND amount_minor=170000
          AND tendered_minor=200000
          AND change_minor=30000
    ) THEN
        RAISE EXCEPTION 'Cash reconciliation failed';
    END IF;
    RAISE NOTICE '09. Payment amount and change: PASS';

    IF (
        SELECT count(*) FROM payments.payment_allocations
        WHERE bill_id=b_id
    )<>1 OR NOT EXISTS (
        SELECT 1 FROM payments.payment_allocations
        WHERE bill_id=b_id AND payment_id=p_id
          AND amount_minor=170000
    ) THEN
        RAISE EXCEPTION 'Payment allocation incorrect';
    END IF;
    RAISE NOTICE '10. Full payment allocation: PASS';

    IF (
        SELECT count(*) FROM pos.cash_movements
        WHERE payment_id=p_id
          AND amount_minor=170000
    )<>1 THEN
        RAISE EXCEPTION 'Cash ledger amount incorrect';
    END IF;
    RAISE NOTICE '11. Unique cash movement: PASS';

    IF (
        SELECT count(*) FROM inventory.stock_movements
        WHERE source_id=paid
          AND location_id=loc
          AND movement_type='SALE_CONSUMPTION'
          AND quantity_delta=-4
    )<>2 THEN
        RAISE EXCEPTION 'Stock movements incorrect';
    END IF;
    RAISE NOTICE '12. Two ingredient deductions: PASS';

    IF NOT EXISTS (
        SELECT 1 FROM inventory.stock_balances
        WHERE location_id=loc
          AND ingredient_id='a1300000-0000-4000-8000-000000000003'
          AND quantity=16
          AND average_unit_cost=5
    ) OR NOT EXISTS (
        SELECT 1 FROM inventory.stock_balances
        WHERE location_id=loc
          AND ingredient_id='a1300000-0000-4000-8000-000000000004'
          AND quantity=6
          AND average_unit_cost=7
    ) THEN
        RAISE EXCEPTION 'Final stock balance incorrect';
    END IF;
    RAISE NOTICE '13. Inventory balance and valuation: PASS';

    IF (
        SELECT count(*) FROM inventory.stock_movements
        WHERE location_id=loc
    )<>4 OR EXISTS (
        SELECT 1
        FROM inventory.stock_balances sb
        WHERE sb.location_id=loc
          AND sb.quantity IS DISTINCT FROM (
              SELECT sum(sm.quantity_delta)
              FROM inventory.stock_movements sm
              WHERE sm.company_id=sb.company_id
                AND sm.branch_id=sb.branch_id
                AND sm.location_id=sb.location_id
                AND sm.ingredient_id=sb.ingredient_id
          )
    ) THEN
        RAISE EXCEPTION 'Stock ledger reconciliation failed';
    END IF;
    RAISE NOTICE '14. Stock ledger reconciliation: PASS';

    IF (
        SELECT count(*) FROM audit.audit_events
        WHERE resource_id=paid
          AND action='selling.payments.settle'
          AND result='SUCCESS'
    )<>1 OR EXISTS (
        SELECT 1 FROM audit.audit_events
        WHERE resource_id=failed
          AND action='selling.payments.settle'
          AND result='SUCCESS'
    ) THEN
        RAISE EXCEPTION 'Settlement audit incorrect';
    END IF;
    RAISE NOTICE '15. Settlement audit integrity: PASS';

    RAISE NOTICE 'ALL FIFTEEN RECONCILIATION CHECKS: PASS';
END;
$verify$;

ROLLBACK;