export const controlResources = {
    "survey-templates":  {
                             "table":  "feedback.survey_templates",
                             "permission":  "feedback.surveys.read",
                             "scope":  "COMPANY",
                             "fields":  "id,code,name,status",
                             "columns":  [
                                             "code",
                                             "company_id",
                                             "id",
                                             "name",
                                             "status"
                                         ]
                         },
    "survey-versions":  {
                            "table":  "feedback.survey_versions",
                            "permission":  "feedback.surveys.read",
                            "scope":  "COMPANY",
                            "fields":  "id,template_id,version_number,status,effective_from,effective_to",
                            "columns":  [
                                            "company_id",
                                            "effective_from",
                                            "effective_to",
                                            "id",
                                            "status",
                                            "template_id",
                                            "version_number"
                                        ]
                        },
    "survey-questions":  {
                             "table":  "feedback.survey_questions",
                             "permission":  "feedback.surveys.read",
                             "scope":  "COMPANY",
                             "fields":  "id,survey_version_id,question_code,question_type,rating_min,rating_max,display_order,is_required",
                             "columns":  [
                                             "company_id",
                                             "display_order",
                                             "id",
                                             "is_required",
                                             "question_code",
                                             "question_type",
                                             "rating_max",
                                             "rating_min",
                                             "survey_version_id"
                                         ]
                         },
    "survey-responses":  {
                             "table":  "feedback.survey_responses",
                             "permission":  "feedback.responses.read",
                             "scope":  "BRANCH",
                             "fields":  "id,survey_version_id,submitted_at",
                             "columns":  [
                                             "branch_id",
                                             "company_id",
                                             "id",
                                             "submitted_at",
                                             "survey_version_id"
                                         ]
                         },
    "complaint-categories":  {
                                 "table":  "feedback.complaint_categories",
                                 "permission":  "feedback.complaints.read",
                                 "scope":  "COMPANY",
                                 "fields":  "id,code,name,status",
                                 "columns":  [
                                                 "code",
                                                 "company_id",
                                                 "id",
                                                 "name",
                                                 "status"
                                             ]
                             },
    "complaint-sla-policies":  {
                                   "table":  "feedback.complaint_sla_policies",
                                   "permission":  "feedback.complaints.read",
                                   "scope":  "COMPANY",
                                   "fields":  "id,category_id,priority,policy_version,response_minutes,resolution_minutes,status",
                                   "columns":  [
                                                   "category_id",
                                                   "company_id",
                                                   "id",
                                                   "policy_version",
                                                   "priority",
                                                   "resolution_minutes",
                                                   "response_minutes",
                                                   "status"
                                               ]
                               },
    "complaint-tickets":  {
                              "table":  "feedback.complaint_tickets",
                              "permission":  "feedback.complaints.read",
                              "scope":  "BRANCH",
                              "fields":  "id,ticket_number,category_id,priority,status",
                              "columns":  [
                                              "branch_id",
                                              "category_id",
                                              "company_id",
                                              "id",
                                              "priority",
                                              "status",
                                              "ticket_number"
                                          ]
                          },
    "rating-snapshots":  {
                             "table":  "feedback.rating_snapshots",
                             "permission":  "feedback.analytics.read",
                             "scope":  "BRANCH",
                             "fields":  "id,business_date,response_count::text AS response_count,normalized_average::text AS normalized_average",
                             "columns":  [
                                             "branch_id",
                                             "business_date",
                                             "company_id",
                                             "id",
                                             "normalized_average",
                                             "response_count"
                                         ]
                         },
    "checklist-templates":  {
                                "table":  "quality.checklist_templates",
                                "permission":  "quality.checklists.read",
                                "scope":  "COMPANY",
                                "fields":  "id,code,name,checklist_type,status",
                                "columns":  [
                                                "checklist_type",
                                                "code",
                                                "company_id",
                                                "id",
                                                "name",
                                                "status"
                                            ]
                            },
    "checklist-versions":  {
                               "table":  "quality.checklist_versions",
                               "permission":  "quality.checklists.read",
                               "scope":  "COMPANY",
                               "fields":  "id,template_id,version_number,status,approved_at",
                               "columns":  [
                                               "approved_at",
                                               "company_id",
                                               "id",
                                               "status",
                                               "template_id",
                                               "version_number"
                                           ]
                           },
    "checklist-items":  {
                            "table":  "quality.checklist_items",
                            "permission":  "quality.checklists.read",
                            "scope":  "COMPANY",
                            "fields":  "id,checklist_version_id,item_code,display_order,is_critical",
                            "columns":  [
                                            "checklist_version_id",
                                            "company_id",
                                            "display_order",
                                            "id",
                                            "is_critical",
                                            "item_code"
                                        ]
                        },
    "inspection-schedules":  {
                                 "table":  "quality.inspection_schedules",
                                 "permission":  "quality.inspections.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id,checklist_version_id,schedule_code,interval_days,next_due_at,status",
                                 "columns":  [
                                                 "branch_id",
                                                 "checklist_version_id",
                                                 "company_id",
                                                 "id",
                                                 "interval_days",
                                                 "next_due_at",
                                                 "schedule_code",
                                                 "status"
                                             ]
                             },
    "inspections":  {
                        "table":  "quality.inspections",
                        "permission":  "quality.inspections.read",
                        "scope":  "BRANCH",
                        "fields":  "id,checklist_version_id,inspection_number,started_at,completed_at,status",
                        "columns":  [
                                        "branch_id",
                                        "checklist_version_id",
                                        "company_id",
                                        "completed_at",
                                        "id",
                                        "inspection_number",
                                        "started_at",
                                        "status"
                                    ]
                    },
    "temperature-limits":  {
                               "table":  "quality.temperature_limit_versions",
                               "permission":  "quality.temperatures.read",
                               "scope":  "COMPANY",
                               "fields":  "id,limit_code,version_number,measurement_unit,minimum_value::text AS minimum_value,maximum_value::text AS maximum_value,status",
                               "columns":  [
                                               "company_id",
                                               "id",
                                               "limit_code",
                                               "maximum_value",
                                               "measurement_unit",
                                               "minimum_value",
                                               "status",
                                               "version_number"
                                           ]
                           },
    "temperature-logs":  {
                             "table":  "quality.temperature_logs",
                             "permission":  "quality.temperatures.read",
                             "scope":  "BRANCH",
                             "fields":  "id,asset_id,measurement_unit,measured_value::text AS measured_value,minimum_value::text AS minimum_value,maximum_value::text AS maximum_value",
                             "columns":  [
                                             "asset_id",
                                             "branch_id",
                                             "company_id",
                                             "id",
                                             "maximum_value",
                                             "measured_value",
                                             "measurement_unit",
                                             "minimum_value"
                                         ]
                         },
    "safety-incidents":  {
                             "table":  "quality.safety_incidents",
                             "permission":  "quality.incidents.read",
                             "scope":  "BRANCH",
                             "fields":  "id,incident_number,severity,occurred_at,status",
                             "columns":  [
                                             "branch_id",
                                             "company_id",
                                             "id",
                                             "incident_number",
                                             "occurred_at",
                                             "severity",
                                             "status"
                                         ]
                         },
    "asset-categories":  {
                             "table":  "maintenance.asset_categories",
                             "permission":  "maintenance.assets.read",
                             "scope":  "COMPANY",
                             "fields":  "id,code,name,status",
                             "columns":  [
                                             "code",
                                             "company_id",
                                             "id",
                                             "name",
                                             "status"
                                         ]
                         },
    "asset-locations":  {
                            "table":  "maintenance.asset_locations",
                            "permission":  "maintenance.assets.read",
                            "scope":  "BRANCH",
                            "fields":  "id,created_at,code,name,status",
                            "columns":  [
                                            "branch_id",
                                            "code",
                                            "company_id",
                                            "created_at",
                                            "id",
                                            "name",
                                            "status"
                                        ]
                        },
    "assets":  {
                   "table":  "maintenance.assets",
                   "permission":  "maintenance.assets.read",
                   "scope":  "BRANCH",
                   "fields":  "id,created_at,name,asset_code,category_id,location_id,status",
                   "columns":  [
                                   "asset_code",
                                   "branch_id",
                                   "category_id",
                                   "company_id",
                                   "created_at",
                                   "id",
                                   "location_id",
                                   "name",
                                   "status"
                               ]
               },
    "maintenance-schedules":  {
                                  "table":  "maintenance.maintenance_schedules",
                                  "permission":  "maintenance.schedules.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,created_at,asset_id,schedule_code,status,interval_days",
                                  "columns":  [
                                                  "asset_id",
                                                  "branch_id",
                                                  "company_id",
                                                  "created_at",
                                                  "id",
                                                  "interval_days",
                                                  "schedule_code",
                                                  "status"
                                              ]
                              },
    "maintenance-work-orders":  {
                                    "table":  "maintenance.maintenance_work_orders",
                                    "permission":  "maintenance.work_orders.read",
                                    "scope":  "BRANCH",
                                    "fields":  "id,created_at,asset_id,work_order_number,status,priority,completed_at",
                                    "columns":  [
                                                    "asset_id",
                                                    "branch_id",
                                                    "company_id",
                                                    "completed_at",
                                                    "created_at",
                                                    "id",
                                                    "priority",
                                                    "status",
                                                    "work_order_number"
                                                ]
                                },
    "maintenance-service-records":  {
                                        "table":  "maintenance.maintenance_service_records",
                                        "permission":  "maintenance.work_orders.read",
                                        "scope":  "BRANCH",
                                        "fields":  "id,created_at,asset_id,work_order_id,completed_at",
                                        "columns":  [
                                                        "asset_id",
                                                        "branch_id",
                                                        "company_id",
                                                        "completed_at",
                                                        "created_at",
                                                        "id",
                                                        "work_order_id"
                                                    ]
                                    },
    "asset-warranties":  {
                             "table":  "maintenance.asset_warranties",
                             "permission":  "maintenance.contracts.read",
                             "scope":  "BRANCH",
                             "fields":  "id,created_at,asset_id,starts_on,ends_on",
                             "columns":  [
                                             "asset_id",
                                             "branch_id",
                                             "company_id",
                                             "created_at",
                                             "ends_on",
                                             "id",
                                             "starts_on"
                                         ]
                         },
    "maintenance-contracts":  {
                                  "table":  "maintenance.maintenance_contracts",
                                  "permission":  "maintenance.contracts.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,created_at,asset_id,status,starts_on,ends_on",
                                  "columns":  [
                                                  "asset_id",
                                                  "branch_id",
                                                  "company_id",
                                                  "created_at",
                                                  "ends_on",
                                                  "id",
                                                  "starts_on",
                                                  "status"
                                              ]
                              }
} as const;
