GRANT USAGE ON SCHEMA menu,recipes,inventory,suppliers
TO prime_press_runtime;

INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('menu.catalog.read',9,'Read menu catalog','STAFF',FALSE,FALSE),
    ('recipes.catalog.read',9,'Read recipes','STAFF',TRUE,FALSE),
    ('inventory.catalog.read',13,'Read inventory catalog','STAFF',FALSE,FALSE),
    ('inventory.stock.read',13,'Read stock and valuation','STAFF',TRUE,FALSE),
    ('suppliers.catalog.read',15,'Read supplier catalog','STAFF',TRUE,FALSE);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT
    r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN (
      'menu.catalog.read',
      'recipes.catalog.read',
      'inventory.catalog.read',
      'inventory.stock.read',
      'suppliers.catalog.read'
  );
GRANT SELECT (code,company_id,description,id,name,parent_id,sort_order,status,version) ON menu.categories TO prime_press_runtime;
GRANT SELECT (category_id,code,company_id,description,id,name,preparation_minutes,status,track_inventory,version) ON menu.items TO prime_press_runtime;
GRANT SELECT (code,company_id,id,is_default,item_id,name,status,version) ON menu.item_variants TO prime_press_runtime;
GRANT SELECT (company_id,id,max_selections,min_selections,name,status,version) ON menu.modifier_groups TO prime_press_runtime;
GRANT SELECT (company_id,currency_code,group_id,id,name,price_delta_minor,status,version) ON menu.modifier_options TO prime_press_runtime;
GRANT SELECT (amount_minor,branch_id,company_id,currency_code,effective_from,effective_to,id,variant_id) ON menu.branch_prices TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,is_available,unavailable_reason,variant_id,version) ON menu.branch_availability TO prime_press_runtime;
GRANT SELECT (company_id,id,name,status,variant_id,version) ON recipes.recipes TO prime_press_runtime;
GRANT SELECT (company_id,id,instructions,published_at,recipe_id,status,version_number,yield_quantity) ON recipes.recipe_versions TO prime_press_runtime;
GRANT SELECT (base_quantity,company_id,id,ingredient_id,quantity,recipe_version_id,unit_id,wastage_percent) ON recipes.recipe_ingredients TO prime_press_runtime;
GRANT SELECT (code,company_id,dimension,id,name,status,version) ON inventory.units TO prime_press_runtime;
GRANT SELECT (company_id,factor,from_unit_id,id,to_unit_id) ON inventory.unit_conversions TO prime_press_runtime;
GRANT SELECT (company_id,id,name,status,version) ON inventory.ingredient_categories TO prime_press_runtime;
GRANT SELECT (base_unit_id,category_id,code,company_id,description,id,is_perishable,name,shelf_life_days,status,version) ON inventory.ingredients TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,location_type,name,negative_stock_policy,status,version) ON inventory.stock_locations TO prime_press_runtime;
GRANT SELECT (average_unit_cost,branch_id,company_id,currency_code,id,ingredient_id,location_id,quantity,version) ON inventory.stock_balances TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,currency_code,id,ingredient_id,location_id,movement_type,occurred_at,quantity_delta,unit_cost) ON inventory.stock_movements TO prime_press_runtime;
GRANT SELECT (adjustment_type,branch_id,company_id,id,location_id,reason,status,version) ON inventory.stock_adjustments TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,ingredient_id,is_enabled,location_id,minimum_quantity,reorder_quantity,version) ON inventory.reorder_rules TO prime_press_runtime;
GRANT SELECT (code,company_id,email,id,legal_name,name,payment_terms_days,phone,status,version) ON suppliers.suppliers TO prime_press_runtime;
GRANT SELECT (company_id,designation,email,id,is_primary,name,phone,supplier_id,version) ON suppliers.contacts TO prime_press_runtime;
GRANT SELECT (address_line,address_type,city,company_id,country_code,id,postal_code,supplier_id,version) ON suppliers.addresses TO prime_press_runtime;
GRANT SELECT (company_id,id,ingredient_id,lead_time_days,minimum_order_quantity,purchase_unit_id,status,supplier_id,supplier_item_code,version) ON suppliers.ingredients TO prime_press_runtime;
GRANT SELECT (company_id,currency_code,effective_from,effective_to,id,supplier_ingredient_id,unit_price) ON suppliers.price_history TO prime_press_runtime;
