export const integrationConfig = {
    "providers":  {
                      "scope":  "COMPANY",
                      "columns":  [
                                      "id",
                                      "code",
                                      "name",
                                      "category",
                                      "status",
                                      "created_at"
                                  ]
                  },
    "provider-capabilities":  {
                                  "scope":  "COMPANY",
                                  "columns":  [
                                                  "id",
                                                  "provider_id",
                                                  "operation_code",
                                                  "direction",
                                                  "status",
                                                  "created_at"
                                              ]
                              },
    "connections":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "provider_id",
                                        "connection_code",
                                        "environment",
                                        "status",
                                        "verification_status",
                                        "created_at"
                                    ]
                    },
    "connection-verifications":  {
                                     "scope":  "BRANCH",
                                     "columns":  [
                                                     "id",
                                                     "connection_id",
                                                     "environment",
                                                     "result",
                                                     "verified_at"
                                                 ]
                                 },
    "connection-status-history":  {
                                      "scope":  "BRANCH",
                                      "columns":  [
                                                      "id",
                                                      "connection_id",
                                                      "previous_status",
                                                      "new_status",
                                                      "occurred_at"
                                                  ]
                                  },
    "webhook-endpoints":  {
                              "scope":  "BRANCH",
                              "columns":  [
                                              "id",
                                              "connection_id",
                                              "signature_scheme",
                                              "replay_window_seconds",
                                              "max_payload_bytes",
                                              "status"
                                          ]
                          },
    "webhook-receipts":  {
                             "scope":  "BRANCH",
                             "columns":  [
                                             "id",
                                             "connection_id",
                                             "endpoint_id",
                                             "signature_verified",
                                             "processing_status",
                                             "received_at"
                                         ]
                         },
    "integration-requests":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "connection_id",
                                                 "provider_id",
                                                 "capability_id",
                                                 "status",
                                                 "max_attempts",
                                                 "timeout_ms",
                                                 "created_at"
                                             ]
                             },
    "integration-attempts":  {
                                 "scope":  "BRANCH",
                                 "columns":  [
                                                 "id",
                                                 "request_id",
                                                 "attempt_number",
                                                 "result",
                                                 "http_status",
                                                 "started_at",
                                                 "finished_at"
                                             ]
                             },
    "dead-letter-records":  {
                                "scope":  "BRANCH",
                                "columns":  [
                                                "id",
                                                "request_id",
                                                "status",
                                                "created_at"
                                            ]
                            },
    "fiscal-submissions":  {
                               "scope":  "BRANCH",
                               "columns":  [
                                               "id",
                                               "connection_id",
                                               "request_id",
                                               "bill_id",
                                               "status",
                                               "created_at"
                                           ]
                           },
    "accounting-exports":  {
                               "scope":  "BRANCH",
                               "columns":  [
                                               "id",
                                               "connection_id",
                                               "request_id",
                                               "export_format",
                                               "period_start",
                                               "period_end",
                                               "status"
                                           ]
                           },
    "api-clients":  {
                        "scope":  "BRANCH",
                        "columns":  [
                                        "id",
                                        "client_code",
                                        "name",
                                        "status",
                                        "created_at"
                                    ]
                    }
} as const;

export type IntegrationResource =
    keyof typeof integrationConfig;
