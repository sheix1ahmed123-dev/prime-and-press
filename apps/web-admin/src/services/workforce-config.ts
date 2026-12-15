export const workforceResources = [
    {
        "key":  "departments",
        "label":  "Departments",
        "group":  "HR",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "code",
                        "name",
                        "status"
                    ]
    },
    {
        "key":  "designations",
        "label":  "Designations",
        "group":  "HR",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "department_id",
                        "code",
                        "name",
                        "status"
                    ]
    },
    {
        "key":  "employees",
        "label":  "Employees",
        "group":  "HR",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "employee_number",
                        "display_name",
                        "employment_status",
                        "hire_date"
                    ]
    },
    {
        "key":  "employee-assignments",
        "label":  "Employee Assignments",
        "group":  "HR",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "employee_id",
                        "department_id",
                        "designation_id",
                        "effective_from",
                        "effective_to",
                        "status"
                    ]
    },
    {
        "key":  "payroll-calendars",
        "label":  "Payroll Calendars",
        "group":  "Payroll",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "code",
                        "name",
                        "currency_code",
                        "status"
                    ]
    },
    {
        "key":  "payroll-periods",
        "label":  "Payroll Periods",
        "group":  "Payroll",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "calendar_id",
                        "code",
                        "start_date",
                        "end_date",
                        "payment_date",
                        "status"
                    ]
    },
    {
        "key":  "payroll-runs",
        "label":  "Payroll Runs",
        "group":  "Payroll",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "period_id",
                        "currency_code",
                        "status"
                    ]
    },
    {
        "key":  "shift-templates",
        "label":  "Shift Templates",
        "group":  "Attendance",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "code",
                        "name",
                        "start_local_time",
                        "end_local_time",
                        "end_day_offset",
                        "break_minutes",
                        "status"
                    ]
    },
    {
        "key":  "shift-assignments",
        "label":  "Shift Assignments",
        "group":  "Attendance",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "employee_id",
                        "business_date",
                        "starts_at",
                        "ends_at",
                        "status"
                    ]
    },
    {
        "key":  "attendance-records",
        "label":  "Attendance Records",
        "group":  "Attendance",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "employee_id",
                        "shift_assignment_id",
                        "clock_in_at",
                        "clock_out_at",
                        "worked_minutes",
                        "break_minutes",
                        "status"
                    ]
    },
    {
        "key":  "leave-types",
        "label":  "Leave Types",
        "group":  "Attendance",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "code",
                        "name",
                        "is_paid",
                        "annual_entitlement_minutes",
                        "status"
                    ]
    },
    {
        "key":  "courses",
        "label":  "Courses",
        "group":  "Training",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "code",
                        "title",
                        "status"
                    ]
    },
    {
        "key":  "course-versions",
        "label":  "Course Versions",
        "group":  "Training",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "course_id",
                        "version_number",
                        "passing_score",
                        "validity_days",
                        "status"
                    ]
    },
    {
        "key":  "training-assignments",
        "label":  "Training Assignments",
        "group":  "Training",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "employee_id",
                        "course_version_id",
                        "due_at",
                        "status"
                    ]
    },
    {
        "key":  "compliance-records",
        "label":  "Compliance Records",
        "group":  "Training",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "employee_id",
                        "requirement_id",
                        "evaluated_at",
                        "expires_at",
                        "status"
                    ]
    }
] as const;
