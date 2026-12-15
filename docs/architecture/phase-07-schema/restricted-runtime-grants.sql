GRANT USAGE ON SCHEMA hr,payroll,workforce,training TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON hr.departments TO prime_press_runtime;

GRANT SELECT (code,company_id,department_id,id,name,status) ON hr.designations TO prime_press_runtime;

GRANT SELECT (company_id,display_name,employee_number,employment_status,hire_date,id,user_id) ON hr.employees TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,department_id,designation_id,effective_from,effective_to,employee_id,id,status) ON hr.employee_assignments TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,id,name,status) ON payroll.payroll_calendars TO prime_press_runtime;

GRANT SELECT (calendar_id,code,company_id,end_date,id,payment_date,start_date,status) ON payroll.payroll_periods TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,currency_code,id,period_id,status) ON payroll.payroll_runs TO prime_press_runtime;

GRANT SELECT (branch_id,break_minutes,code,company_id,end_day_offset,end_local_time,id,name,start_local_time,status) ON workforce.shift_templates TO prime_press_runtime;

GRANT SELECT (branch_id,business_date,company_id,employee_id,ends_at,id,starts_at,status) ON workforce.shift_assignments TO prime_press_runtime;

GRANT SELECT (branch_id,break_minutes,clock_in_at,clock_out_at,company_id,employee_id,id,shift_assignment_id,status,worked_minutes) ON workforce.attendance_records TO prime_press_runtime;

GRANT SELECT (annual_entitlement_minutes,code,company_id,id,is_paid,name,status) ON workforce.leave_types TO prime_press_runtime;

GRANT SELECT (code,company_id,id,status,title) ON training.courses TO prime_press_runtime;

GRANT SELECT (company_id,course_id,id,passing_score,status,validity_days,version_number) ON training.course_versions TO prime_press_runtime;

GRANT SELECT (company_id,course_version_id,due_at,employee_id,id,status) ON training.training_assignments TO prime_press_runtime;

GRANT SELECT (company_id,employee_id,evaluated_at,expires_at,id,requirement_id,status) ON training.employee_compliance_records TO prime_press_runtime;

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.code IN (
    'hr.directory.read',
    'payroll.runs.read',
    'workforce.shifts.read',
    'workforce.attendance.read',
    'workforce.leave.read',
    'training.catalog.read',
    'training.compliance.read',
    'employee.self.read'
);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'EMPLOYEE'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.code = 'employee.self.read';

-- Bind finance journal identity to the verified company/branch key.
-- Currency validation remains mandatory before posting is enabled.

ALTER TABLE payroll.payroll_posting_events
ADD FOREIGN KEY (company_id,branch_id,journal_entry_id)
REFERENCES finance.journal_entries(company_id,branch_id,id);

-- Compensation, payslips, private documents and assessment
-- answer keys deliberately receive no runtime privileges.
