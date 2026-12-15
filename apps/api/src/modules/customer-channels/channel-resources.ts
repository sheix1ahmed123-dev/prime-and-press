export const channelResources = {
    "customers":  {
                      "table":  "crm.customers",
                      "permission":  "crm.directory.read",
                      "scope":  "COMPANY",
                      "fields":  "id,customer_number,status"
                  },
    "loyalty-programs":  {
                             "table":  "crm.loyalty_programs",
                             "permission":  "crm.loyalty.read",
                             "scope":  "COMPANY",
                             "fields":  "id,code,name,currency_code,points_per_unit::text AS points_per_unit,earning_unit_minor::text AS earning_unit_minor,status"
                         },
    "loyalty-tiers":  {
                          "table":  "crm.loyalty_tiers",
                          "permission":  "crm.loyalty.read",
                          "scope":  "COMPANY",
                          "fields":  "id,program_id,code,name,minimum_points::text AS minimum_points"
                      },
    "loyalty-rewards":  {
                            "table":  "crm.loyalty_rewards",
                            "permission":  "crm.loyalty.read",
                            "scope":  "COMPANY",
                            "fields":  "id,program_id,code,name,points_cost::text AS points_cost,status"
                        },
    "campaigns":  {
                      "table":  "marketing.campaigns",
                      "permission":  "marketing.campaigns.read",
                      "scope":  "COMPANY",
                      "fields":  "id,code,name,starts_at,ends_at,currency_code,status"
                  },
    "promotions":  {
                       "table":  "marketing.promotions",
                       "permission":  "marketing.promotions.read",
                       "scope":  "COMPANY",
                       "fields":  "id,campaign_id,code,name,status"
                   },
    "promotion-versions":  {
                               "table":  "marketing.promotion_versions",
                               "permission":  "marketing.promotions.read",
                               "scope":  "COMPANY",
                               "fields":  "id,promotion_id,version_number,starts_at,ends_at,currency_code,stackable,status"
                           },
    "qr-codes":  {
                     "table":  "self_ordering.qr_codes",
                     "permission":  "self_ordering.configuration.read",
                     "scope":  "BRANCH",
                     "fields":  "id,table_id,expires_at,revoked_at"
                 },
    "kiosk-devices":  {
                          "table":  "self_ordering.kiosk_devices",
                          "permission":  "self_ordering.configuration.read",
                          "scope":  "BRANCH",
                          "fields":  "id,name,status"
                      },
    "ordering-channels":  {
                              "table":  "delivery.ordering_channels",
                              "permission":  "delivery.configuration.read",
                              "scope":  "BRANCH",
                              "fields":  "id,code,name,channel_type,is_enabled"
                          },
    "delivery-zones":  {
                           "table":  "delivery.delivery_zones",
                           "permission":  "delivery.configuration.read",
                           "scope":  "BRANCH",
                           "fields":  "id,code,name,status"
                       },
    "delivery-slots":  {
                           "table":  "delivery.delivery_slots",
                           "permission":  "delivery.configuration.read",
                           "scope":  "BRANCH",
                           "fields":  "id,zone_id,starts_at,ends_at,capacity,reserved_count"
                       },
    "delivery-orders":  {
                            "table":  "delivery.delivery_orders",
                            "permission":  "delivery.orders.read",
                            "scope":  "BRANCH",
                            "fields":  "id,order_id,zone_id,currency_code,fee_minor::text AS fee_minor,status"
                        },
    "delivery-riders":  {
                            "table":  "delivery.delivery_riders",
                            "permission":  "delivery.riders.read",
                            "scope":  "BRANCH",
                            "fields":  "id,employee_id,status"
                        },
    "call-agents":  {
                        "table":  "call_center.agent_profiles",
                        "permission":  "call_center.operations.read",
                        "scope":  "BRANCH",
                        "fields":  "id,agent_code,is_active"
                    },
    "call-interactions":  {
                              "table":  "call_center.call_interactions",
                              "permission":  "call_center.operations.read",
                              "scope":  "BRANCH",
                              "fields":  "id,agent_id,direction,started_at,ended_at"
                          },
    "support-cases":  {
                          "table":  "call_center.support_cases",
                          "permission":  "call_center.operations.read",
                          "scope":  "BRANCH",
                          "fields":  "id,case_number,category,priority,status"
                      },
    "reservations":  {
                         "table":  "reservations.reservations",
                         "permission":  "reservations.calendar.read",
                         "scope":  "BRANCH",
                         "fields":  "id,reservation_number,party_size,starts_at,ends_at,status"
                     },
    "waiting-list":  {
                         "table":  "reservations.waiting_list",
                         "permission":  "reservations.calendar.read",
                         "scope":  "BRANCH",
                         "fields":  "id,party_size,joined_at,status"
                     },
    "banquet-spaces":  {
                           "table":  "reservations.banquet_spaces",
                           "permission":  "reservations.banquet.read",
                           "scope":  "BRANCH",
                           "fields":  "id,code,name,capacity,status"
                       },
    "banquet-packages":  {
                             "table":  "reservations.banquet_packages",
                             "permission":  "reservations.banquet.read",
                             "scope":  "BRANCH",
                             "fields":  "id,code,name,currency_code,base_price_minor::text AS base_price_minor,status"
                         },
    "banquet-bookings":  {
                             "table":  "reservations.banquet_bookings",
                             "permission":  "reservations.banquet.read",
                             "scope":  "BRANCH",
                             "fields":  "id,booking_number,space_id,guest_count,starts_at,ends_at,status"
                         }
} as const;
