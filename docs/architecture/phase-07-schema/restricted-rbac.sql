INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('hr.directory.read',17,'Read employee directory','STAFF',TRUE,FALSE),
    ('hr.documents.read',17,'Read private employee documents','STAFF',TRUE,FALSE),
    ('payroll.compensation.read',17,'Read employee compensation','STAFF',TRUE,FALSE),
    ('payroll.runs.read',17,'Read payroll runs','STAFF',TRUE,FALSE),
    ('workforce.shifts.read',18,'Read shift schedules','STAFF',TRUE,FALSE),
    ('workforce.attendance.read',18,'Read employee attendance','STAFF',TRUE,FALSE),
    ('workforce.leave.read',18,'Read employee leave','STAFF',TRUE,FALSE),
    ('employee.self.read',19,'Read own employee records','STAFF',TRUE,FALSE),
    ('employee.self.payslips.read',19,'Read own published payslips','STAFF',TRUE,FALSE),
    ('training.catalog.read',20,'Read training catalog','STAFF',FALSE,FALSE),
    ('training.compliance.read',20,'Read employee compliance','STAFF',TRUE,FALSE),
    ('training.assessments.manage',20,'Manage assessment content','STAFF',TRUE,TRUE);

-- Permission definitions only.
-- No automatic role assignment.
-- No runtime table grants.
-- No employee-owned access until dedicated authorization is verified.
