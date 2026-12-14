GRANT INSERT (
    company_id,branch_id,variant_id,
    currency_code,amount_minor,effective_from
) ON menu.branch_prices TO prime_press_runtime;

GRANT UPDATE (
    effective_to
) ON menu.branch_prices TO prime_press_runtime;

GRANT INSERT (
    company_id,supplier_ingredient_id,
    currency_code,unit_price,effective_from
) ON suppliers.price_history TO prime_press_runtime;

GRANT UPDATE (
    effective_to
) ON suppliers.price_history TO prime_press_runtime;

GRANT INSERT (
    company_id,from_unit_id,to_unit_id,factor
) ON inventory.unit_conversions TO prime_press_runtime;