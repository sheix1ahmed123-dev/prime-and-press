INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('menu.catalog.write',9,'Manage menu catalog','STAFF',FALSE,FALSE),
    ('recipes.catalog.write',9,'Manage recipe definitions','STAFF',TRUE,FALSE),
    ('inventory.catalog.write',13,'Manage inventory catalog','STAFF',TRUE,FALSE),
    ('suppliers.catalog.write',15,'Manage supplier catalog','STAFF',TRUE,FALSE);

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
      'menu.catalog.write',
      'recipes.catalog.write',
      'inventory.catalog.write',
      'suppliers.catalog.write'
  );
GRANT INSERT (company_id,code,name,parent_id,description,sort_order) ON menu.categories TO prime_press_runtime;
GRANT UPDATE (name,parent_id,description,sort_order,version,updated_at) ON menu.categories TO prime_press_runtime;
GRANT INSERT (company_id,category_id,code,name,description,preparation_minutes,track_inventory) ON menu.items TO prime_press_runtime;
GRANT UPDATE (category_id,name,description,preparation_minutes,version,updated_at) ON menu.items TO prime_press_runtime;
GRANT INSERT (company_id,item_id,code,name,is_default) ON menu.item_variants TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON menu.item_variants TO prime_press_runtime;
GRANT INSERT (company_id,name,min_selections,max_selections) ON menu.modifier_groups TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON menu.modifier_groups TO prime_press_runtime;
GRANT INSERT (company_id,group_id,name,price_delta_minor,currency_code) ON menu.modifier_options TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON menu.modifier_options TO prime_press_runtime;
GRANT INSERT (company_id,variant_id,name) ON recipes.recipes TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON recipes.recipes TO prime_press_runtime;
GRANT INSERT (company_id,code,name,dimension) ON inventory.units TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON inventory.units TO prime_press_runtime;
GRANT INSERT (company_id,name) ON inventory.ingredient_categories TO prime_press_runtime;
GRANT UPDATE (name,version,updated_at) ON inventory.ingredient_categories TO prime_press_runtime;
GRANT INSERT (company_id,category_id,base_unit_id,code,name,description,is_perishable,shelf_life_days) ON inventory.ingredients TO prime_press_runtime;
GRANT UPDATE (name,description,version,updated_at) ON inventory.ingredients TO prime_press_runtime;
GRANT INSERT (company_id,code,name,legal_name,email,phone,payment_terms_days) ON suppliers.suppliers TO prime_press_runtime;
GRANT UPDATE (name,legal_name,email,phone,version,updated_at) ON suppliers.suppliers TO prime_press_runtime;
GRANT INSERT (company_id,supplier_id,name,designation,email,phone,is_primary) ON suppliers.contacts TO prime_press_runtime;
GRANT UPDATE (name,designation,email,phone,version) ON suppliers.contacts TO prime_press_runtime;
