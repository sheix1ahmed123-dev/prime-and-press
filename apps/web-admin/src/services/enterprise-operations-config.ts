export const enterpriseOperationsConfig = {
    "branch-groups":  {
                          "scope":  "COMPANY",
                          "columns":  [
                                          "id",
                                          "code",
                                          "name",
                                          "status"
                                      ]
                      },
    "branch-group-members":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "group_id",
                                                 "effective_from",
                                                 "effective_to"
                                             ]
                             },
    "branch-policy-versions":  {
                                   "scope":  "COMPANY",
                                   "columns":  [
                                                   "id",
                                                   "policy_code",
                                                   "version_number",
                                                   "effective_from",
                                                   "effective_to",
                                                   "status"
                                               ]
                               },
    "branch-policy-assignments":  {
                                      "scope":  "BRANCH",
                                      "columns":  [
                                                      "id",
                                                      "policy_version_id",
                                                      "effective_from",
                                                      "effective_to"
                                                  ]
                                  },
    "franchise-partners":  {
                               "scope":  "COMPANY",
                               "columns":  [
                                               "id",
                                               "partner_code",
                                               "status"
                                           ]
                           },
    "franchise-agreements":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "partner_id",
                                                 "agreement_number",
                                                 "starts_on",
                                                 "ends_on",
                                                 "currency_code",
                                                 "status"
                                             ]
                             },
    "franchise-fee-rules":  {
                                "scope":  "BRANCH",
                                "columns":  [
                                                "id",
                                                "agreement_id",
                                                "currency_code",
                                                "fee_type",
                                                "effective_from",
                                                "effective_to"
                                            ]
                            },
    "branch-performance":  {
                               "scope":  "BRANCH",
                               "columns":  [
                                               "id",
                                               "business_date",
                                               "currency_code",
                                               "sales_minor",
                                               "refund_minor",
                                               "order_count"
                                           ]
                           },
    "production-facilities":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "code",
                                                  "name",
                                                  "status"
                                              ]
                              },
    "production-lines":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "facility_id",
                                             "code",
                                             "name",
                                             "status"
                                         ]
                         },
    "production-plans":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "facility_id",
                                             "plan_number",
                                             "business_date",
                                             "status"
                                         ]
                         },
    "production-plan-items":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "plan_id",
                                                  "recipe_version_id",
                                                  "planned_quantity",
                                                  "unit_id"
                                              ]
                              },
    "production-batches":  {
                               "scope":  "BRANCH",
                               "columns":  [
                                               "id",
                                               "facility_id",
                                               "line_id",
                                               "plan_id",
                                               "batch_number",
                                               "recipe_version_id",
                                               "planned_quantity",
                                               "actual_quantity",
                                               "starts_at",
                                               "completed_at",
                                               "expires_at",
                                               "status"
                                           ]
                           },
    "batch-ingredients":  {
                              "scope":  "BRANCH",
                              "columns":  [
                                              "id",
                                              "batch_id",
                                              "ingredient_id",
                                              "unit_id",
                                              "planned_quantity",
                                              "consumed_quantity"
                                          ]
                          },
    "batch-outputs":  {
                          "scope":  "BRANCH",
                          "columns":  [
                                          "id",
                                          "batch_id",
                                          "ingredient_id",
                                          "unit_id",
                                          "quantity",
                                          "lot_number",
                                          "expires_at"
                                      ]
                      },
    "batch-quality-checks":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "batch_id",
                                                 "check_code",
                                                 "result",
                                                 "checked_at"
                                             ]
                             },
    "distribution-requests":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "request_number",
                                                  "required_on",
                                                  "status"
                                              ]
                              },
    "distribution-request-lines":  {
                                       "scope":  "BRANCH",
                                       "columns":  [
                                                       "id",
                                                       "request_id",
                                                       "batch_output_id",
                                                       "requested_quantity",
                                                       "dispatched_quantity",
                                                       "received_quantity"
                                                   ]
                                   },
    "hotel-properties":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "code",
                                             "name",
                                             "timezone",
                                             "status"
                                         ]
                         },
    "room-types":  {
                       "scope":  "BRANCH",
                       "columns":  [
                                       "id",
                                       "property_id",
                                       "code",
                                       "name",
                                       "capacity"
                                   ]
                   },
    "hotel-rooms":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "property_id",
                                        "room_type_id",
                                        "room_number",
                                        "status"
                                    ]
                    },
    "guest-stays":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "property_id",
                                        "room_id",
                                        "check_in_at",
                                        "check_out_at",
                                        "guest_count",
                                        "status"
                                    ]
                    },
    "meal-plans":  {
                       "scope":  "BRANCH",
                       "columns":  [
                                       "id",
                                       "property_id",
                                       "code",
                                       "name",
                                       "status"
                                   ]
                   },
    "meal-plan-entitlements":  {
                                   "scope":  "BRANCH",
                                   "columns":  [
                                                   "id",
                                                   "meal_plan_id",
                                                   "meal_type",
                                                   "daily_quantity"
                                               ]
                               },
    "stay-meal-plans":  {
                            "scope":  "BRANCH",
                            "columns":  [
                                            "id",
                                            "property_id",
                                            "stay_id",
                                            "meal_plan_id",
                                            "starts_on",
                                            "ends_on"
                                        ]
                        },
    "room-service-orders":  {
                                "scope":  "BRANCH",
                                "columns":  [
                                                "id",
                                                "property_id",
                                                "stay_id",
                                                "order_id",
                                                "status"
                                            ]
                            },
    "folio-reconciliations":  {
                                  "scope":  "BRANCH",
                                  "columns":  [
                                                  "id",
                                                  "posting_request_id",
                                                  "currency_code",
                                                  "local_minor",
                                                  "provider_minor",
                                                  "difference_minor",
                                                  "status"
                                              ]
                              }
} as const;
