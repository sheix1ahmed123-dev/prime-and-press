export interface WorkforceResource {
    table: string;
    permission: string;
    scope: "COMPANY" | "BRANCH";
    columns: readonly string[];
}

export const workforceResources:
    Readonly<Record<string, WorkforceResource>> =
{
    "departments":  {
                        "table":  "hr.departments",
                        "permission":  "hr.directory.read",
                        "scope":  "COMPANY",
                        "columns":  [
                                        "id",
                                        "code",
                                        "name",
                                        "status"
                                    ]
                    },
    "designations":  {
                         "table":  "hr.designations",
                         "permission":  "hr.directory.read",
                         "scope":  "COMPANY",
                         "columns":  [
                                         "id",
                                         "department_id",
                                         "code",
                                         "name",
                                         "status"
                                     ]
                     },
    "employees":  {
                      "table":  "hr.employees",
                      "permission":  "hr.directory.read",
                      "scope":  "COMPANY",
                      "columns":  [
                                      "id",
                                      "employee_number",
                                      "display_name",
                                      "employment_status",
                                      "hire_date"
                                  ]
                  },
    "employee-assignments":  {
                                 "table":  "hr.employee_assignments",
                                 "permission":  "hr.directory.read",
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
    "payroll-calendars":  {
                              "table":  "payroll.payroll_calendars",
                              "permission":  "payroll.runs.read",
                              "scope":  "COMPANY",
                              "columns":  [
                                              "id",
                                              "code",
                                              "name",
                                              "currency_code",
                                              "status"
                                          ]
                          },
    "payroll-periods":  {
                            "table":  "payroll.payroll_periods",
                            "permission":  "payroll.runs.read",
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
    "payroll-runs":  {
                         "table":  "payroll.payroll_runs",
                         "permission":  "payroll.runs.read",
                         "scope":  "BRANCH",
                         "columns":  [
                                         "id",
                                         "period_id",
                                         "currency_code",
                                         "status"
                                     ]
                     },
    "shift-templates":  {
                            "table":  "workforce.shift_templates",
                            "permission":  "workforce.shifts.read",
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
    "shift-assignments":  {
                              "table":  "workforce.shift_assignments",
                              "permission":  "workforce.shifts.read",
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
    "attendance-records":  {
                               "table":  "workforce.attendance_records",
                               "permission":  "workforce.attendance.read",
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
    "leave-types":  {
                        "table":  "workforce.leave_types",
                        "permission":  "workforce.leave.read",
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
    "courses":  {
                    "table":  "training.courses",
                    "permission":  "training.catalog.read",
                    "scope":  "COMPANY",
                    "columns":  [
                                    "id",
                                    "code",
                                    "title",
                                    "status"
                                ]
                },
    "course-versions":  {
                            "table":  "training.course_versions",
                            "permission":  "training.catalog.read",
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
    "training-assignments":  {
                                 "table":  "training.training_assignments",
                                 "permission":  "training.compliance.read",
                                 "scope":  "COMPANY",
                                 "columns":  [
                                                 "id",
                                                 "employee_id",
                                                 "course_version_id",
                                                 "due_at",
                                                 "status"
                                             ]
                             },
    "compliance-records":  {
                               "table":  "training.employee_compliance_records",
                               "permission":  "training.compliance.read",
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
};
