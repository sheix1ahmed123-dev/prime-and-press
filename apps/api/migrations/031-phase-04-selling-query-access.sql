GRANT USAGE ON SCHEMA selling
TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,order_number,
    channel,order_type,status,payment_status,
    session_id,shift_id,currency_code,
    business_date,subtotal_minor,created_at,version
) ON selling.orders TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,order_id,
    variant_id,item_name,variant_name,
    quantity,unit_price_minor,subtotal_minor,
    instructions,status,version
) ON selling.order_items TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,order_id,
    station_id,dispatch_id,status,
    created_at,updated_at,version
) ON kitchen.tickets TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,ticket_id,
    order_item_id,quantity,
    preparation_snapshot,status,version
) ON kitchen.ticket_items TO prime_press_runtime;

CREATE INDEX selling_active_order_queue_idx
ON selling.orders(
    company_id,branch_id,created_at DESC,id DESC
)
WHERE status NOT IN ('COMPLETED','CANCELLED');

CREATE INDEX kitchen_active_ticket_queue_idx
ON kitchen.tickets(
    company_id,branch_id,created_at,id
)
WHERE status IN ('QUEUED','PREPARING','READY');