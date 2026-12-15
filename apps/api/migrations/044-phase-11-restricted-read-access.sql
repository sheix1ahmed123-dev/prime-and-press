DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'integrations'
          AND t.tgname IN (
              'z_phase11_write_gate',
              'z_phase11_truncate_gate'
          )
          AND t.tgenabled = 'O'
    ) <> 30 THEN
        RAISE EXCEPTION 'Integration protection missing';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA integrations
TO prime_press_runtime;

GRANT SELECT (category, code, company_id, created_at, id, name, status) ON TABLE integrations.providers TO prime_press_runtime;

GRANT SELECT (company_id, created_at, direction, id, operation_code, provider_id, status) ON TABLE integrations.provider_capabilities TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_code, created_at, environment, id, provider_id, status, verification_status) ON TABLE integrations.connections TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, environment, id, result, verified_at) ON TABLE integrations.connection_verifications TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, id, new_status, occurred_at, previous_status) ON TABLE integrations.connection_status_history TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, id, max_payload_bytes, replay_window_seconds, signature_scheme, status) ON TABLE integrations.webhook_endpoints TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, endpoint_id, id, processing_status, received_at, signature_verified) ON TABLE integrations.webhook_receipts TO prime_press_runtime;

GRANT SELECT (branch_id, capability_id, company_id, connection_id, created_at, id, max_attempts, provider_id, status, timeout_ms) ON TABLE integrations.integration_requests TO prime_press_runtime;

GRANT SELECT (attempt_number, branch_id, company_id, finished_at, http_status, id, request_id, result, started_at) ON TABLE integrations.integration_attempts TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, created_at, id, request_id, status) ON TABLE integrations.dead_letter_records TO prime_press_runtime;

GRANT SELECT (bill_id, branch_id, company_id, connection_id, created_at, id, request_id, status) ON TABLE integrations.fiscal_submissions TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, export_format, id, period_end, period_start, request_id, status) ON TABLE integrations.accounting_exports TO prime_press_runtime;

GRANT SELECT (branch_id, client_code, company_id, created_at, id, name, status) ON TABLE integrations.api_clients TO prime_press_runtime;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
          AND module_code = 30
          AND identity_domain = 'STAFF'
          AND status = 'ACTIVE'
          AND requires_approval = false
    ) <> 8 THEN
        RAISE EXCEPTION 'Integration permissions missing';
    END IF;
END;
$$;
