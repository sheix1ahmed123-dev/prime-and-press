export const controlModuleConfig = {
    "survey-templates":  {
                             "scope":  "COMPANY",
                             "columns":  [
                                             "id",
                                             "code",
                                             "name",
                                             "status"
                                         ]
                         },
    "survey-versions":  {
                            "scope":  "COMPANY",
                            "columns":  [
                                            "id",
                                            "template_id",
                                            "version_number",
                                            "status",
                                            "effective_from",
                                            "effective_to"
                                        ]
                        },
    "survey-questions":  {
                             "scope":  "COMPANY",
                             "columns":  [
                                             "id",
                                             "survey_version_id",
                                             "question_code",
                                             "question_type",
                                             "rating_min",
                                             "rating_max",
                                             "display_order",
                                             "is_required"
                                         ]
                         },
    "survey-responses":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "survey_version_id",
                                             "submitted_at"
                                         ]
                         },
    "complaint-categories":  {
                                 "scope":  "COMPANY",
                                 "columns":  [
                                                 "id",
                                                 "code",
                                                 "name",
                                                 "status"
                                             ]
                             },
    "complaint-sla-policies":  {
                                   "scope":  "COMPANY",
                                   "columns":  [
                                                   "id",
                                                   "category_id",
                                                   "priority",
                                                   "policy_version",
                                                   "response_minutes",
                                                   "resolution_minutes",
                                                   "status"
                                               ]
                               },
    "complaint-tickets":  {
                              "scope":  "BRANCH",
                              "columns":  [
                                              "id",
                                              "ticket_number",
                                              "category_id",
                                              "priority",
                                              "status"
                                          ]
                          },
    "rating-snapshots":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "business_date",
                                             "response_count",
                                             "normalized_average"
                                         ]
                         },
    "checklist-templates":  {
                                "scope":  "COMPANY",
                                "columns":  [
                                                "id",
                                                "code",
                                                "name",
                                                "checklist_type",
                                                "status"
                                            ]
                            },
    "checklist-versions":  {
                               "scope":  "COMPANY",
                               "columns":  [
                                               "id",
                                               "template_id",
                                               "version_number",
                                               "status",
                                               "approved_at"
                                           ]
                           },
    "checklist-items":  {
                            "scope":  "COMPANY",
                            "columns":  [
                                            "id",
                                            "checklist_version_id",
                                            "item_code",
                                            "display_order",
                                            "is_critical"
                                        ]
                        },
    "inspection-schedules":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "checklist_version_id",
                                                 "schedule_code",
                                                 "interval_days",
                                                 "next_due_at",
                                                 "status"
                                             ]
                             },
    "inspections":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "checklist_version_id",
                                        "inspection_number",
                                        "started_at",
                                        "completed_at",
                                        "status"
                                    ]
                    },
    "temperature-limits":  {
                               "scope":  "COMPANY",
                               "columns":  [
                                               "id",
                                               "limit_code",
                                               "version_number",
                                               "measurement_unit",
                                               "minimum_value",
                                               "maximum_value",
                                               "status"
                                           ]
                           },
    "temperature-logs":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "asset_id",
                                             "measurement_unit",
                                             "measured_value",
                                             "minimum_value",
                                             "maximum_value"
                                         ]
                         },
    "safety-incidents":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "incident_number",
                                             "severity",
                                             "occurred_at",
                                             "status"
                                         ]
                         },
    "asset-categories":  {
                             "scope":  "COMPANY",
                             "columns":  [
                                             "id",
                                             "code",
                                             "name",
                                             "status"
                                         ]
                         },
    "asset-locations":  {
                            "scope":  "BRANCH",
                            "columns":  [
                                            "id",
                                            "created_at",
                                            "code",
                                            "name",
                                            "status"
                                        ]
                        },
    "assets":  {
                   "scope":  "BRANCH",
                   "columns":  [
                                   "id",
                                   "created_at",
                                   "name",
                                   "asset_code",
                                   "category_id",
                                   "location_id",
                                   "status"
                               ]
               },
    "maintenance-schedules":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "created_at",
                                                  "asset_id",
                                                  "schedule_code",
                                                  "status",
                                                  "interval_days"
                                              ]
                              },
    "maintenance-work-orders":  {
                                    "scope":  "BRANCH",
                                    "columns":  [
                                                    "id",
                                                    "created_at",
                                                    "asset_id",
                                                    "work_order_number",
                                                    "status",
                                                    "priority",
                                                    "completed_at"
                                                ]
                                },
    "maintenance-service-records":  {
                                        "scope":  "BRANCH",
                                        "columns":  [
                                                        "id",
                                                        "created_at",
                                                        "asset_id",
                                                        "work_order_id",
                                                        "completed_at"
                                                    ]
                                    },
    "asset-warranties":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "created_at",
                                             "asset_id",
                                             "starts_on",
                                             "ends_on"
                                         ]
                         },
    "maintenance-contracts":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "created_at",
                                                  "asset_id",
                                                  "status",
                                                  "starts_on",
                                                  "ends_on"
                                              ]
                              }
} as const;

export type ControlResource = keyof typeof controlModuleConfig;
