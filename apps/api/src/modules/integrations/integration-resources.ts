export const integrationResources = {
    "providers":  {
                      "table":  "integrations.providers",
                      "permission":  "integrations.providers.read",
                      "scope":  "COMPANY",
                      "fields":  "id, code, name, category, status, created_at",
                      "columns":  [
                                      "category",
                                      "code",
                                      "company_id",
                                      "created_at",
                                      "id",
                                      "name",
                                      "status"
                                  ]
                  },
    "provider-capabilities":  {
                                  "table":  "integrations.provider_capabilities",
                                  "permission":  "integrations.providers.read",
                                  "scope":  "COMPANY",
                                  "fields":  "id, provider_id, operation_code, direction, status, created_at",
                                  "columns":  [
                                                  "company_id",
                                                  "created_at",
                                                  "direction",
                                                  "id",
                                                  "operation_code",
                                                  "provider_id",
                                                  "status"
                                              ]
                              },
    "connections":  {
                        "table":  "integrations.connections",
                        "permission":  "integrations.connections.read",
                        "scope":  "BRANCH",
                        "fields":  "id, provider_id, connection_code, environment, status, verification_status, created_at",
                        "columns":  [
                                        "branch_id",
                                        "company_id",
                                        "connection_code",
                                        "created_at",
                                        "environment",
                                        "id",
                                        "provider_id",
                                        "status",
                                        "verification_status"
                                    ]
                    },
    "connection-verifications":  {
                                     "table":  "integrations.connection_verifications",
                                     "permission":  "integrations.verifications.read",
                                     "scope":  "BRANCH",
                                     "fields":  "id, connection_id, environment, result, verified_at",
                                     "columns":  [
                                                     "branch_id",
                                                     "company_id",
                                                     "connection_id",
                                                     "environment",
                                                     "id",
                                                     "result",
                                                     "verified_at"
                                                 ]
                                 },
    "connection-status-history":  {
                                      "table":  "integrations.connection_status_history",
                                      "permission":  "integrations.connections.read",
                                      "scope":  "BRANCH",
                                      "fields":  "id, connection_id, previous_status, new_status, occurred_at",
                                      "columns":  [
                                                      "branch_id",
                                                      "company_id",
                                                      "connection_id",
                                                      "id",
                                                      "new_status",
                                                      "occurred_at",
                                                      "previous_status"
                                                  ]
                                  },
    "webhook-endpoints":  {
                              "table":  "integrations.webhook_endpoints",
                              "permission":  "integrations.webhooks.read",
                              "scope":  "BRANCH",
                              "fields":  "id, connection_id, signature_scheme, replay_window_seconds, max_payload_bytes, status",
                              "columns":  [
                                              "branch_id",
                                              "company_id",
                                              "connection_id",
                                              "id",
                                              "max_payload_bytes",
                                              "replay_window_seconds",
                                              "signature_scheme",
                                              "status"
                                          ]
                          },
    "webhook-receipts":  {
                             "table":  "integrations.webhook_receipts",
                             "permission":  "integrations.webhooks.read",
                             "scope":  "BRANCH",
                             "fields":  "id, connection_id, endpoint_id, signature_verified, processing_status, received_at",
                             "columns":  [
                                             "branch_id",
                                             "company_id",
                                             "connection_id",
                                             "endpoint_id",
                                             "id",
                                             "processing_status",
                                             "received_at",
                                             "signature_verified"
                                         ]
                         },
    "integration-requests":  {
                                 "table":  "integrations.integration_requests",
                                 "permission":  "integrations.requests.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id, connection_id, provider_id, capability_id, status, max_attempts, timeout_ms, created_at",
                                 "columns":  [
                                                 "branch_id",
                                                 "capability_id",
                                                 "company_id",
                                                 "connection_id",
                                                 "created_at",
                                                 "id",
                                                 "max_attempts",
                                                 "provider_id",
                                                 "status",
                                                 "timeout_ms"
                                             ]
                             },
    "integration-attempts":  {
                                 "table":  "integrations.integration_attempts",
                                 "permission":  "integrations.requests.read",
                                 "scope":  "BRANCH",
                                 "fields":  "id, request_id, attempt_number, result, http_status, started_at, finished_at",
                                 "columns":  [
                                                 "attempt_number",
                                                 "branch_id",
                                                 "company_id",
                                                 "finished_at",
                                                 "http_status",
                                                 "id",
                                                 "request_id",
                                                 "result",
                                                 "started_at"
                                             ]
                             },
    "dead-letter-records":  {
                                "table":  "integrations.dead_letter_records",
                                "permission":  "integrations.requests.read",
                                "scope":  "BRANCH",
                                "fields":  "id, request_id, status, created_at",
                                "columns":  [
                                                "branch_id",
                                                "company_id",
                                                "created_at",
                                                "id",
                                                "request_id",
                                                "status"
                                            ]
                            },
    "fiscal-submissions":  {
                               "table":  "integrations.fiscal_submissions",
                               "permission":  "integrations.fiscal.read",
                               "scope":  "BRANCH",
                               "fields":  "id, connection_id, request_id, bill_id, status, created_at",
                               "columns":  [
                                               "bill_id",
                                               "branch_id",
                                               "company_id",
                                               "connection_id",
                                               "created_at",
                                               "id",
                                               "request_id",
                                               "status"
                                           ]
                           },
    "accounting-exports":  {
                               "table":  "integrations.accounting_exports",
                               "permission":  "integrations.exports.read",
                               "scope":  "BRANCH",
                               "fields":  "id, connection_id, request_id, export_format, period_start, period_end, status",
                               "columns":  [
                                               "branch_id",
                                               "company_id",
                                               "connection_id",
                                               "export_format",
                                               "id",
                                               "period_end",
                                               "period_start",
                                               "request_id",
                                               "status"
                                           ]
                           },
    "api-clients":  {
                        "table":  "integrations.api_clients",
                        "permission":  "integrations.clients.read",
                        "scope":  "BRANCH",
                        "fields":  "id, client_code, name, status, created_at",
                        "columns":  [
                                        "branch_id",
                                        "client_code",
                                        "company_id",
                                        "created_at",
                                        "id",
                                        "name",
                                        "status"
                                    ]
                    }
} as const;

export type IntegrationResource =
    keyof typeof integrationResources;
