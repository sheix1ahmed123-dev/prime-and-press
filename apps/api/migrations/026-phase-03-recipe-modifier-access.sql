GRANT INSERT (
    company_id,recipe_id,version_number,
    yield_quantity,instructions
) ON recipes.recipe_versions TO prime_press_runtime;

GRANT UPDATE (
    status,published_at
) ON recipes.recipe_versions TO prime_press_runtime;

GRANT INSERT (
    company_id,recipe_version_id,ingredient_id,
    unit_id,quantity,base_quantity,wastage_percent
) ON recipes.recipe_ingredients TO prime_press_runtime;

GRANT SELECT (
    id,company_id,item_id,group_id,sort_order
) ON menu.item_modifier_groups TO prime_press_runtime;

GRANT INSERT (
    company_id,item_id,group_id,sort_order
) ON menu.item_modifier_groups TO prime_press_runtime;