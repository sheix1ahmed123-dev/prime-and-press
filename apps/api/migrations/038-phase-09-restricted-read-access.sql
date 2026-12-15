-- Phase 9 restricted read access.
-- Requires verified Migration 037.
-- Execute only through controlled migration registration.
-- No operational writes or external integrations enabled.

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'branch_network','production','hospitality'
        )
        AND t.tgname = 'z_phase09_write_gate'
        AND t.tgenabled = 'O'
    ) <> 38 THEN
        RAISE EXCEPTION 'Phase 9 write gates are not intact';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA branch_network TO prime_press_runtime;
GRANT USAGE ON SCHEMA production TO prime_press_runtime;
GRANT USAGE ON SCHEMA hospitality TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON branch_network.branch_groups TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,effective_from,effective_to,group_id,id) ON branch_network.branch_group_members TO prime_press_runtime;
GRANT SELECT (company_id,effective_from,effective_to,id,policy_code,status,version_number) ON branch_network.branch_policy_versions TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,effective_from,effective_to,id,policy_version_id) ON branch_network.branch_policy_assignments TO prime_press_runtime;
GRANT SELECT (company_id,id,partner_code,status) ON branch_network.franchise_partners TO prime_press_runtime;
GRANT SELECT (agreement_number,branch_id,company_id,currency_code,ends_on,id,partner_id,starts_on,status) ON branch_network.franchise_agreements TO prime_press_runtime;
GRANT SELECT (agreement_id,branch_id,company_id,currency_code,effective_from,effective_to,fee_type,id) ON branch_network.franchise_fee_rules TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,currency_code,id,order_count,refund_minor,sales_minor) ON branch_network.branch_performance_snapshots TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,status) ON production.production_facilities TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,facility_id,id,name,status) ON production.production_lines TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,facility_id,id,plan_number,status) ON production.production_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,plan_id,planned_quantity,recipe_version_id,unit_id) ON production.production_plan_items TO prime_press_runtime;
GRANT SELECT (actual_quantity,batch_number,branch_id,company_id,completed_at,expires_at,facility_id,id,line_id,plan_id,planned_quantity,recipe_version_id,starts_at,status) ON production.production_batches TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,company_id,consumed_quantity,id,ingredient_id,planned_quantity,unit_id) ON production.batch_ingredients TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,company_id,expires_at,id,ingredient_id,lot_number,quantity,unit_id) ON production.batch_outputs TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,check_code,checked_at,company_id,id,result) ON production.batch_quality_checks TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,request_number,required_on,status) ON production.distribution_requests TO prime_press_runtime;
GRANT SELECT (batch_output_id,branch_id,company_id,dispatched_quantity,id,received_quantity,request_id,requested_quantity) ON production.distribution_request_lines TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,status,timezone) ON hospitality.hotel_properties TO prime_press_runtime;
GRANT SELECT (branch_id,capacity,code,company_id,id,name,property_id) ON hospitality.room_types TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,property_id,room_number,room_type_id,status) ON hospitality.hotel_rooms TO prime_press_runtime;
GRANT SELECT (branch_id,check_in_at,check_out_at,company_id,guest_count,id,property_id,room_id,status) ON hospitality.guest_stays TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,property_id,status) ON hospitality.meal_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,daily_quantity,id,meal_plan_id,meal_type) ON hospitality.meal_plan_entitlements TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,ends_on,id,meal_plan_id,property_id,starts_on,stay_id) ON hospitality.stay_meal_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,order_id,property_id,status,stay_id) ON hospitality.room_service_orders TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,currency_code,difference_minor,id,local_minor,posting_request_id,provider_minor,status) ON hospitality.folio_reconciliations TO prime_press_runtime;

-- No write permissions granted.
-- No approval-required permissions assigned.
-- No role permissions assigned automatically.
