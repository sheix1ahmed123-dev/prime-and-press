GRANT USAGE ON SCHEMA crm TO prime_press_runtime;

GRANT USAGE ON SCHEMA marketing TO prime_press_runtime;

GRANT USAGE ON SCHEMA self_ordering TO prime_press_runtime;

GRANT USAGE ON SCHEMA delivery TO prime_press_runtime;

GRANT USAGE ON SCHEMA call_center TO prime_press_runtime;

GRANT USAGE ON SCHEMA reservations TO prime_press_runtime;

GRANT SELECT (company_id,customer_number,id,status) ON crm.customers TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,earning_unit_minor,id,name,points_per_unit,status) ON crm.loyalty_programs TO prime_press_runtime;

GRANT SELECT (code,company_id,id,minimum_points,name,program_id) ON crm.loyalty_tiers TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,points_cost,program_id,status) ON crm.loyalty_rewards TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,ends_at,id,name,starts_at,status) ON marketing.campaigns TO prime_press_runtime;

GRANT SELECT (campaign_id,code,company_id,id,name,status) ON marketing.promotions TO prime_press_runtime;

GRANT SELECT (company_id,currency_code,ends_at,id,promotion_id,stackable,starts_at,status,version_number) ON marketing.promotion_versions TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,expires_at,id,revoked_at,table_id) ON self_ordering.qr_codes TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,id,name,status) ON self_ordering.kiosk_devices TO prime_press_runtime;

GRANT SELECT (branch_id,channel_type,code,company_id,id,is_enabled,name) ON delivery.ordering_channels TO prime_press_runtime;

GRANT SELECT (branch_id,code,company_id,id,name,status) ON delivery.delivery_zones TO prime_press_runtime;

GRANT SELECT (branch_id,capacity,company_id,ends_at,id,reserved_count,starts_at,zone_id) ON delivery.delivery_slots TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,currency_code,fee_minor,id,order_id,status,zone_id) ON delivery.delivery_orders TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,employee_id,id,status) ON delivery.delivery_riders TO prime_press_runtime;

GRANT SELECT (agent_code,branch_id,company_id,id,is_active) ON call_center.agent_profiles TO prime_press_runtime;

GRANT SELECT (agent_id,branch_id,company_id,direction,ended_at,id,started_at) ON call_center.call_interactions TO prime_press_runtime;

GRANT SELECT (branch_id,case_number,category,company_id,id,priority,status) ON call_center.support_cases TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,ends_at,id,party_size,reservation_number,starts_at,status) ON reservations.reservations TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,id,joined_at,party_size,status) ON reservations.waiting_list TO prime_press_runtime;

GRANT SELECT (branch_id,capacity,code,company_id,id,name,status) ON reservations.banquet_spaces TO prime_press_runtime;

GRANT SELECT (base_price_minor,branch_id,code,company_id,currency_code,id,name,status) ON reservations.banquet_packages TO prime_press_runtime;

GRANT SELECT (booking_number,branch_id,company_id,ends_at,guest_count,id,space_id,starts_at,status) ON reservations.banquet_bookings TO prime_press_runtime;

INSERT INTO access.role_permissions
    (company_id,role_id,permission_id,identity_domain)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN ('call_center.operations.read','crm.directory.read','crm.loyalty.read','delivery.configuration.read','delivery.orders.read','delivery.riders.read','marketing.campaigns.read','marketing.promotions.read','reservations.banquet.read','reservations.calendar.read','self_ordering.configuration.read');
