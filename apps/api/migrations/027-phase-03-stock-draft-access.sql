GRANT INSERT (
    company_id,branch_id,location_id,
    adjustment_type,reason,created_by
) ON inventory.stock_adjustments TO prime_press_runtime;

GRANT SELECT (
    id,company_id,adjustment_id,
    ingredient_id,quantity_delta,unit_cost
) ON inventory.stock_adjustment_lines TO prime_press_runtime;

GRANT INSERT (
    company_id,adjustment_id,ingredient_id,
    quantity_delta,unit_cost
) ON inventory.stock_adjustment_lines TO prime_press_runtime;

GRANT SELECT (
    id,company_id,branch_id,location_id,
    adjustment_type,reason,status,version
) ON inventory.stock_adjustments TO prime_press_runtime;

GRANT SELECT (
    company_id,branch_id,location_id,
    ingredient_id,average_unit_cost
) ON inventory.stock_balances TO prime_press_runtime;