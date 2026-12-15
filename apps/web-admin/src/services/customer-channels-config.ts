export const customerChannelConfig = {
    "customers":  {
                      "scope":  "COMPANY",
                      "columns":  [
                                      "id",
                                      "customer_number",
                                      "status"
                                  ]
                  },
    "loyalty-programs":  {
                             "scope":  "COMPANY",
                             "columns":  [
                                             "id",
                                             "code",
                                             "name",
                                             "currency_code",
                                             "points_per_unit",
                                             "earning_unit_minor",
                                             "status"
                                         ]
                         },
    "loyalty-tiers":  {
                          "scope":  "COMPANY",
                          "columns":  [
                                          "id",
                                          "program_id",
                                          "code",
                                          "name",
                                          "minimum_points"
                                      ]
                      },
    "loyalty-rewards":  {
                            "scope":  "COMPANY",
                            "columns":  [
                                            "id",
                                            "program_id",
                                            "code",
                                            "name",
                                            "points_cost",
                                            "status"
                                        ]
                        },
    "campaigns":  {
                      "scope":  "COMPANY",
                      "columns":  [
                                      "id",
                                      "code",
                                      "name",
                                      "starts_at",
                                      "ends_at",
                                      "currency_code",
                                      "status"
                                  ]
                  },
    "promotions":  {
                       "scope":  "COMPANY",
                       "columns":  [
                                       "id",
                                       "campaign_id",
                                       "code",
                                       "name",
                                       "status"
                                   ]
                   },
    "promotion-versions":  {
                               "scope":  "COMPANY",
                               "columns":  [
                                               "id",
                                               "promotion_id",
                                               "version_number",
                                               "starts_at",
                                               "ends_at",
                                               "currency_code",
                                               "stackable",
                                               "status"
                                           ]
                           },
    "qr-codes":  {
                     "scope":  "BRANCH",
                     "columns":  [
                                     "id",
                                     "table_id",
                                     "expires_at",
                                     "revoked_at"
                                 ]
                 },
    "kiosk-devices":  {
                          "scope":  "BRANCH",
                          "columns":  [
                                          "id",
                                          "name",
                                          "status"
                                      ]
                      },
    "ordering-channels":  {
                              "scope":  "BRANCH",
                              "columns":  [
                                              "id",
                                              "code",
                                              "name",
                                              "channel_type",
                                              "is_enabled"
                                          ]
                          },
    "delivery-zones":  {
                           "scope":  "BRANCH",
                           "columns":  [
                                           "id",
                                           "code",
                                           "name",
                                           "status"
                                       ]
                       },
    "delivery-slots":  {
                           "scope":  "BRANCH",
                           "columns":  [
                                           "id",
                                           "zone_id",
                                           "starts_at",
                                           "ends_at",
                                           "capacity",
                                           "reserved_count"
                                       ]
                       },
    "delivery-orders":  {
                            "scope":  "BRANCH",
                            "columns":  [
                                            "id",
                                            "order_id",
                                            "zone_id",
                                            "currency_code",
                                            "fee_minor",
                                            "status"
                                        ]
                        },
    "delivery-riders":  {
                            "scope":  "BRANCH",
                            "columns":  [
                                            "id",
                                            "employee_id",
                                            "status"
                                        ]
                        },
    "call-agents":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "agent_code",
                                        "is_active"
                                    ]
                    },
    "call-interactions":  {
                              "scope":  "BRANCH",
                              "columns":  [
                                              "id",
                                              "agent_id",
                                              "direction",
                                              "started_at",
                                              "ended_at"
                                          ]
                          },
    "support-cases":  {
                          "scope":  "BRANCH",
                          "columns":  [
                                          "id",
                                          "case_number",
                                          "category",
                                          "priority",
                                          "status"
                                      ]
                      },
    "reservations":  {
                         "scope":  "BRANCH",
                         "columns":  [
                                         "id",
                                         "reservation_number",
                                         "party_size",
                                         "starts_at",
                                         "ends_at",
                                         "status"
                                     ]
                     },
    "waiting-list":  {
                         "scope":  "BRANCH",
                         "columns":  [
                                         "id",
                                         "party_size",
                                         "joined_at",
                                         "status"
                                     ]
                     },
    "banquet-spaces":  {
                           "scope":  "BRANCH",
                           "columns":  [
                                           "id",
                                           "code",
                                           "name",
                                           "capacity",
                                           "status"
                                       ]
                       },
    "banquet-packages":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "code",
                                             "name",
                                             "currency_code",
                                             "base_price_minor",
                                             "status"
                                         ]
                         },
    "banquet-bookings":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "booking_number",
                                             "space_id",
                                             "guest_count",
                                             "starts_at",
                                             "ends_at",
                                             "status"
                                         ]
                         }
} as const;
