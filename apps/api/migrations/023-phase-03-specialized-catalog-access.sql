GRANT INSERT (
    company_id,branch_id,code,name,location_type
) ON inventory.stock_locations TO prime_press_runtime;

GRANT UPDATE (
    name,version,updated_at
) ON inventory.stock_locations TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,location_id,ingredient_id,
    minimum_quantity,reorder_quantity,is_enabled
) ON inventory.reorder_rules TO prime_press_runtime;

GRANT UPDATE (
    minimum_quantity,reorder_quantity,is_enabled,
    version,updated_at
) ON inventory.reorder_rules TO prime_press_runtime;

GRANT INSERT (
    company_id,supplier_id,address_type,address_line,
    city,postal_code,country_code
) ON suppliers.addresses TO prime_press_runtime;

GRANT UPDATE (
    address_line,city,postal_code,version
) ON suppliers.addresses TO prime_press_runtime;

GRANT INSERT (
    company_id,supplier_id,ingredient_id,purchase_unit_id,
    supplier_item_code,lead_time_days,minimum_order_quantity
) ON suppliers.ingredients TO prime_press_runtime;

GRANT UPDATE (
    supplier_item_code,lead_time_days,
    minimum_order_quantity,version
) ON suppliers.ingredients TO prime_press_runtime;