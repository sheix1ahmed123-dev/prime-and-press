export const enterpriseResources = {
    "branch-groups":  {
                          "table":  "branch_network.branch_groups",
                          "permission":  "branch_network.groups.read",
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
    "branch-group-members":  {
                                 "table":  "branch_network.branch_group_members",
                                 "permission":  "branch_network.groups.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id,group_id,effective_from,effective_to",
                                 "columns":  [
                                                 "branch_id",
                                                 "company_id",
                                                 "effective_from",
                                                 "effective_to",
                                                 "group_id",
                                                 "id"
                                             ]
                             },
    "branch-policy-versions":  {
                                   "table":  "branch_network.branch_policy_versions",
                                   "permission":  "branch_network.policies.read",
                                   "scope":  "COMPANY",
                                   "fields":  "id,policy_code,version_number,effective_from,effective_to,status",
                                   "columns":  [
                                                   "company_id",
                                                   "effective_from",
                                                   "effective_to",
                                                   "id",
                                                   "policy_code",
                                                   "status",
                                                   "version_number"
                                               ]
                               },
    "branch-policy-assignments":  {
                                      "table":  "branch_network.branch_policy_assignments",
                                      "permission":  "branch_network.policies.read",
                                      "scope":  "BRANCH",
                                      "fields":  "id,policy_version_id,effective_from,effective_to",
                                      "columns":  [
                                                      "branch_id",
                                                      "company_id",
                                                      "effective_from",
                                                      "effective_to",
                                                      "id",
                                                      "policy_version_id"
                                                  ]
                                  },
    "franchise-partners":  {
                               "table":  "branch_network.franchise_partners",
                               "permission":  "branch_network.franchise.read",
                               "scope":  "COMPANY",
                               "fields":  "id,partner_code,status",
                               "columns":  [
                                               "company_id",
                                               "id",
                                               "partner_code",
                                               "status"
                                           ]
                           },
    "franchise-agreements":  {
                                 "table":  "branch_network.franchise_agreements",
                                 "permission":  "branch_network.franchise.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id,partner_id,agreement_number,starts_on,ends_on,currency_code,status",
                                 "columns":  [
                                                 "agreement_number",
                                                 "branch_id",
                                                 "company_id",
                                                 "currency_code",
                                                 "ends_on",
                                                 "id",
                                                 "partner_id",
                                                 "starts_on",
                                                 "status"
                                             ]
                             },
    "franchise-fee-rules":  {
                                "table":  "branch_network.franchise_fee_rules",
                                "permission":  "branch_network.franchise.read",
                                "scope":  "BRANCH",
                                "fields":  "id,agreement_id,currency_code,fee_type,effective_from,effective_to",
                                "columns":  [
                                                "agreement_id",
                                                "branch_id",
                                                "company_id",
                                                "currency_code",
                                                "effective_from",
                                                "effective_to",
                                                "fee_type",
                                                "id"
                                            ]
                            },
    "branch-performance":  {
                               "table":  "branch_network.branch_performance_snapshots",
                               "permission":  "branch_network.performance.read",
                               "scope":  "BRANCH",
                               "fields":  "id,business_date,currency_code,sales_minor::text AS sales_minor,refund_minor::text AS refund_minor,order_count::text AS order_count",
                               "columns":  [
                                               "branch_id",
                                               "business_date",
                                               "company_id",
                                               "currency_code",
                                               "id",
                                               "order_count",
                                               "refund_minor",
                                               "sales_minor"
                                           ]
                           },
    "production-facilities":  {
                                  "table":  "production.production_facilities",
                                  "permission":  "production.configuration.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,code,name,status",
                                  "columns":  [
                                                  "branch_id",
                                                  "code",
                                                  "company_id",
                                                  "id",
                                                  "name",
                                                  "status"
                                              ]
                              },
    "production-lines":  {
                             "table":  "production.production_lines",
                             "permission":  "production.configuration.read",
                             "scope":  "BRANCH",
                             "fields":  "id,facility_id,code,name,status",
                             "columns":  [
                                             "branch_id",
                                             "code",
                                             "company_id",
                                             "facility_id",
                                             "id",
                                             "name",
                                             "status"
                                         ]
                         },
    "production-plans":  {
                             "table":  "production.production_plans",
                             "permission":  "production.plans.read",
                             "scope":  "BRANCH",
                             "fields":  "id,facility_id,plan_number,business_date,status",
                             "columns":  [
                                             "branch_id",
                                             "business_date",
                                             "company_id",
                                             "facility_id",
                                             "id",
                                             "plan_number",
                                             "status"
                                         ]
                         },
    "production-plan-items":  {
                                  "table":  "production.production_plan_items",
                                  "permission":  "production.plans.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,plan_id,recipe_version_id,planned_quantity::text AS planned_quantity,unit_id",
                                  "columns":  [
                                                  "branch_id",
                                                  "company_id",
                                                  "id",
                                                  "plan_id",
                                                  "planned_quantity",
                                                  "recipe_version_id",
                                                  "unit_id"
                                              ]
                              },
    "production-batches":  {
                               "table":  "production.production_batches",
                               "permission":  "production.batches.read",
                               "scope":  "BRANCH",
                               "fields":  "id,facility_id,line_id,plan_id,batch_number,recipe_version_id,planned_quantity::text AS planned_quantity,actual_quantity::text AS actual_quantity,starts_at,completed_at,expires_at,status",
                               "columns":  [
                                               "actual_quantity",
                                               "batch_number",
                                               "branch_id",
                                               "company_id",
                                               "completed_at",
                                               "expires_at",
                                               "facility_id",
                                               "id",
                                               "line_id",
                                               "plan_id",
                                               "planned_quantity",
                                               "recipe_version_id",
                                               "starts_at",
                                               "status"
                                           ]
                           },
    "batch-ingredients":  {
                              "table":  "production.batch_ingredients",
                              "permission":  "production.batches.read",
                              "scope":  "BRANCH",
                              "fields":  "id,batch_id,ingredient_id,unit_id,planned_quantity::text AS planned_quantity,consumed_quantity::text AS consumed_quantity",
                              "columns":  [
                                              "batch_id",
                                              "branch_id",
                                              "company_id",
                                              "consumed_quantity",
                                              "id",
                                              "ingredient_id",
                                              "planned_quantity",
                                              "unit_id"
                                          ]
                          },
    "batch-outputs":  {
                          "table":  "production.batch_outputs",
                          "permission":  "production.batches.read",
                          "scope":  "BRANCH",
                          "fields":  "id,batch_id,ingredient_id,unit_id,quantity::text AS quantity,lot_number,expires_at",
                          "columns":  [
                                          "batch_id",
                                          "branch_id",
                                          "company_id",
                                          "expires_at",
                                          "id",
                                          "ingredient_id",
                                          "lot_number",
                                          "quantity",
                                          "unit_id"
                                      ]
                      },
    "batch-quality-checks":  {
                                 "table":  "production.batch_quality_checks",
                                 "permission":  "production.batches.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id,batch_id,check_code,result,checked_at",
                                 "columns":  [
                                                 "batch_id",
                                                 "branch_id",
                                                 "check_code",
                                                 "checked_at",
                                                 "company_id",
                                                 "id",
                                                 "result"
                                             ]
                             },
    "distribution-requests":  {
                                  "table":  "production.distribution_requests",
                                  "permission":  "production.distribution.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,request_number,required_on,status",
                                  "columns":  [
                                                  "branch_id",
                                                  "company_id",
                                                  "id",
                                                  "request_number",
                                                  "required_on",
                                                  "status"
                                              ]
                              },
    "distribution-request-lines":  {
                                       "table":  "production.distribution_request_lines",
                                       "permission":  "production.distribution.read",
                                       "scope":  "BRANCH",
                                       "fields":  "id,request_id,batch_output_id,requested_quantity::text AS requested_quantity,dispatched_quantity::text AS dispatched_quantity,received_quantity::text AS received_quantity",
                                       "columns":  [
                                                       "batch_output_id",
                                                       "branch_id",
                                                       "company_id",
                                                       "dispatched_quantity",
                                                       "id",
                                                       "received_quantity",
                                                       "request_id",
                                                       "requested_quantity"
                                                   ]
                                   },
    "hotel-properties":  {
                             "table":  "hospitality.hotel_properties",
                             "permission":  "hospitality.properties.read",
                             "scope":  "BRANCH",
                             "fields":  "id,code,name,timezone,status",
                             "columns":  [
                                             "branch_id",
                                             "code",
                                             "company_id",
                                             "id",
                                             "name",
                                             "status",
                                             "timezone"
                                         ]
                         },
    "room-types":  {
                       "table":  "hospitality.room_types",
                       "permission":  "hospitality.rooms.read",
                       "scope":  "BRANCH",
                       "fields":  "id,property_id,code,name,capacity",
                       "columns":  [
                                       "branch_id",
                                       "capacity",
                                       "code",
                                       "company_id",
                                       "id",
                                       "name",
                                       "property_id"
                                   ]
                   },
    "hotel-rooms":  {
                        "table":  "hospitality.hotel_rooms",
                        "permission":  "hospitality.rooms.read",
                        "scope":  "BRANCH",
                        "fields":  "id,property_id,room_type_id,room_number,status",
                        "columns":  [
                                        "branch_id",
                                        "company_id",
                                        "id",
                                        "property_id",
                                        "room_number",
                                        "room_type_id",
                                        "status"
                                    ]
                    },
    "guest-stays":  {
                        "table":  "hospitality.guest_stays",
                        "permission":  "hospitality.stays.read",
                        "scope":  "BRANCH",
                        "fields":  "id,property_id,room_id,check_in_at,check_out_at,guest_count,status",
                        "columns":  [
                                        "branch_id",
                                        "check_in_at",
                                        "check_out_at",
                                        "company_id",
                                        "guest_count",
                                        "id",
                                        "property_id",
                                        "room_id",
                                        "status"
                                    ]
                    },
    "meal-plans":  {
                       "table":  "hospitality.meal_plans",
                       "permission":  "hospitality.stays.read",
                       "scope":  "BRANCH",
                       "fields":  "id,property_id,code,name,status",
                       "columns":  [
                                       "branch_id",
                                       "code",
                                       "company_id",
                                       "id",
                                       "name",
                                       "property_id",
                                       "status"
                                   ]
                   },
    "meal-plan-entitlements":  {
                                   "table":  "hospitality.meal_plan_entitlements",
                                   "permission":  "hospitality.stays.read",
                                   "scope":  "BRANCH",
                                   "fields":  "id,meal_plan_id,meal_type,daily_quantity",
                                   "columns":  [
                                                   "branch_id",
                                                   "company_id",
                                                   "daily_quantity",
                                                   "id",
                                                   "meal_plan_id",
                                                   "meal_type"
                                               ]
                               },
    "stay-meal-plans":  {
                            "table":  "hospitality.stay_meal_plans",
                            "permission":  "hospitality.stays.read",
                            "scope":  "BRANCH",
                            "fields":  "id,property_id,stay_id,meal_plan_id,starts_on,ends_on",
                            "columns":  [
                                            "branch_id",
                                            "company_id",
                                            "ends_on",
                                            "id",
                                            "meal_plan_id",
                                            "property_id",
                                            "starts_on",
                                            "stay_id"
                                        ]
                        },
    "room-service-orders":  {
                                "table":  "hospitality.room_service_orders",
                                "permission":  "hospitality.room_service.read",
                                "scope":  "BRANCH",
                                "fields":  "id,property_id,stay_id,order_id,status",
                                "columns":  [
                                                "branch_id",
                                                "company_id",
                                                "id",
                                                "order_id",
                                                "property_id",
                                                "status",
                                                "stay_id"
                                            ]
                            },
    "folio-reconciliations":  {
                                  "table":  "hospitality.folio_reconciliations",
                                  "permission":  "hospitality.reconciliation.read",
                                  "scope":  "BRANCH",
                                  "fields":  "id,posting_request_id,currency_code,local_minor::text AS local_minor,provider_minor::text AS provider_minor,difference_minor::text AS difference_minor,status",
                                  "columns":  [
                                                  "branch_id",
                                                  "company_id",
                                                  "currency_code",
                                                  "difference_minor",
                                                  "id",
                                                  "local_minor",
                                                  "posting_request_id",
                                                  "provider_minor",
                                                  "status"
                                              ]
                              }
} as const;
