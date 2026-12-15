-- Phase 10 restricted read access.
-- Requires Migration 040.
-- No operational writes or automatic role assignments.

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'feedback','quality','maintenance'
        )
        AND t.tgname IN (
            'z_phase10_write_gate',
            'z_phase10_truncate_gate'
        )
        AND t.tgenabled = 'O'
    ) <> 66 THEN
        RAISE EXCEPTION 'Phase 10 security gates missing';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA feedback TO prime_press_runtime;
GRANT USAGE ON SCHEMA quality TO prime_press_runtime;
GRANT USAGE ON SCHEMA maintenance TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON feedback.survey_templates TO prime_press_runtime;
GRANT SELECT (company_id,effective_from,effective_to,id,status,template_id,version_number) ON feedback.survey_versions TO prime_press_runtime;
GRANT SELECT (company_id,display_order,id,is_required,question_code,question_type,rating_max,rating_min,survey_version_id) ON feedback.survey_questions TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,submitted_at,survey_version_id) ON feedback.survey_responses TO prime_press_runtime;
GRANT SELECT (code,company_id,id,name,status) ON feedback.complaint_categories TO prime_press_runtime;
GRANT SELECT (category_id,company_id,id,policy_version,priority,resolution_minutes,response_minutes,status) ON feedback.complaint_sla_policies TO prime_press_runtime;
GRANT SELECT (branch_id,category_id,company_id,id,priority,status,ticket_number) ON feedback.complaint_tickets TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,id,normalized_average,response_count) ON feedback.rating_snapshots TO prime_press_runtime;
GRANT SELECT (checklist_type,code,company_id,id,name,status) ON quality.checklist_templates TO prime_press_runtime;
GRANT SELECT (approved_at,company_id,id,status,template_id,version_number) ON quality.checklist_versions TO prime_press_runtime;
GRANT SELECT (checklist_version_id,company_id,display_order,id,is_critical,item_code) ON quality.checklist_items TO prime_press_runtime;
GRANT SELECT (branch_id,checklist_version_id,company_id,id,interval_days,next_due_at,schedule_code,status) ON quality.inspection_schedules TO prime_press_runtime;
GRANT SELECT (branch_id,checklist_version_id,company_id,completed_at,id,inspection_number,started_at,status) ON quality.inspections TO prime_press_runtime;
GRANT SELECT (company_id,id,limit_code,maximum_value,measurement_unit,minimum_value,status,version_number) ON quality.temperature_limit_versions TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,id,maximum_value,measured_value,measurement_unit,minimum_value) ON quality.temperature_logs TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,incident_number,occurred_at,severity,status) ON quality.safety_incidents TO prime_press_runtime;
GRANT SELECT (code,company_id,id,name,status) ON maintenance.asset_categories TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,created_at,id,name,status) ON maintenance.asset_locations TO prime_press_runtime;
GRANT SELECT (asset_code,branch_id,category_id,company_id,created_at,id,location_id,name,status) ON maintenance.assets TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,id,interval_days,schedule_code,status) ON maintenance.maintenance_schedules TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,completed_at,created_at,id,priority,status,work_order_number) ON maintenance.maintenance_work_orders TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,completed_at,created_at,id,work_order_id) ON maintenance.maintenance_service_records TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,ends_on,id,starts_on) ON maintenance.asset_warranties TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,ends_on,id,starts_on,status) ON maintenance.maintenance_contracts TO prime_press_runtime;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN ('feedback.analytics.read','feedback.complaints.read','feedback.responses.read','feedback.surveys.read','maintenance.assets.read','maintenance.contracts.read','maintenance.schedules.read','maintenance.work_orders.read','quality.checklists.read','quality.incidents.read','quality.inspections.read','quality.temperatures.read')
        AND identity_domain = 'STAFF'
        AND requires_approval = FALSE
        AND status = 'ACTIVE'
    ) <> 12 THEN
        RAISE EXCEPTION 'Restricted read permissions missing';
    END IF;
END;
$$;

-- Operational writes remain disabled.

-- No role permissions assigned automatically.
