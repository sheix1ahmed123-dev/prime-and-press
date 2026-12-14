-- Restricted order and kitchen mutation privileges.
-- Financial settlement remains disabled.

GRANT INSERT (
    id,company_id,branch_id,session_id,
    shift_id,created_by,order_number,
    channel,order_type,status,payment_status,
    currency_code,business_date,
    subtotal_minor,discount_minor,
    service_charge_minor,tax_minor,
    rounding_minor,total_minor
) ON selling.orders TO prime_press_runtime;

GRANT UPDATE (
    status,version,updated_at
) ON selling.orders TO prime_press_runtime;

GRANT INSERT (
    id,company_id,branch_id,order_id,
    variant_id,recipe_version_id,
    item_name,variant_name,quantity,
    unit_price_minor,subtotal_minor,
    discount_minor,tax_minor,total_minor,
    instructions,status
) ON selling.order_items TO prime_press_runtime;

GRANT UPDATE (
    status,version
) ON selling.order_items TO prime_press_runtime;

GRANT SELECT (
    recipe_version_id
) ON selling.order_items TO prime_press_runtime;

GRANT INSERT (
    id,company_id,branch_id,order_id,
    station_id,dispatch_id,status
) ON kitchen.tickets TO prime_press_runtime;

GRANT UPDATE (
    status,version,updated_at
) ON kitchen.tickets TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,order_id,
    ticket_id,order_item_id,quantity,
    preparation_snapshot,status
) ON kitchen.ticket_items TO prime_press_runtime;

GRANT UPDATE (
    status,version
) ON kitchen.ticket_items TO prime_press_runtime;

GRANT SELECT (
    order_id
) ON kitchen.ticket_items TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,order_id,
    previous_status,new_status,
    actor_user_id,reason
) ON selling.order_status_history TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,order_item_id,
    previous_status,new_status,
    actor_user_id,reason
) ON selling.order_item_status_history TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,ticket_id,
    previous_status,new_status,actor_user_id
) ON kitchen.ticket_status_history TO prime_press_runtime;

-- Restrict all newly inserted orders to unpaid drafts.

CREATE FUNCTION selling.restrict_initial_order()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF NEW.status <> 'DRAFT'
       OR NEW.payment_status <> 'UNPAID'
       OR NEW.discount_minor <> 0
       OR NEW.service_charge_minor <> 0
       OR NEW.tax_minor <> 0
       OR NEW.rounding_minor <> 0
       OR NEW.total_minor <> NEW.subtotal_minor
    THEN
        RAISE EXCEPTION 'Only provisional unpaid drafts are enabled'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER restrict_initial_order
BEFORE INSERT ON selling.orders
FOR EACH ROW
EXECUTE FUNCTION selling.restrict_initial_order();

REVOKE ALL ON FUNCTION selling.restrict_initial_order()
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- Restrict initial line amounts.

CREATE FUNCTION selling.restrict_initial_order_item()
RETURNS trigger
LANGUAGE plpgsql
AS $body$
BEGIN
    IF NEW.status <> 'DRAFT'
       OR NEW.discount_minor <> 0
       OR NEW.tax_minor <> 0
       OR NEW.quantity <> trunc(NEW.quantity)
       OR NEW.quantity > 1000
       OR NEW.subtotal_minor <>
          NEW.unit_price_minor::numeric * NEW.quantity
       OR NEW.total_minor <> NEW.subtotal_minor
    THEN
        RAISE EXCEPTION 'Invalid provisional order line'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END
$body$;

CREATE TRIGGER restrict_initial_order_item
BEFORE INSERT ON selling.order_items
FOR EACH ROW
EXECUTE FUNCTION selling.restrict_initial_order_item();

REVOKE ALL ON FUNCTION selling.restrict_initial_order_item()
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;