import { describe, expect, it } from "vitest";
import { integrationResources } from "../src/modules/integrations/integration-resources.js";

const entries = Object.entries(integrationResources);

const forbiddenColumns = [
    "secret_reference_id",
    "key_digest",
    "key_identifier",
    "credential_kind",
    "credential_version",
    "endpoint_key",
    "evidence_digest",
    "payload_digest",
    "request_digest",
    "idempotency_key",
    "external_event_id",
    "verified_by",
    "safe_error_code",
    "reason_code",
];

describe("Integration resource security", () => {
    it("contains thirteen resources", () => {
        expect(entries).toHaveLength(13);
    });

    it("requires eight distinct read permissions", () => {
        expect(
            new Set(entries.map(([, r]) => r.permission)).size
        ).toBe(8);
    });

    it("excludes credential and API key tables", () => {
        const tables = entries.map(([, r]) => String(r.table));

        expect(tables).not.toContain(
            "integrations.credential_references"
        );

        expect(tables).not.toContain(
            "integrations.api_client_keys"
        );
    });

    it("has two company-scoped resources", () => {
        expect(
            entries.filter(([, r]) => r.scope === "COMPANY")
        ).toHaveLength(2);
    });

    it.each(entries)(
        "%s uses an integration table",
        (_name, resource) => {
            expect(resource.table).toMatch(
                /^integrations\.[a-z_]+$/
            );
        }
    );

    it.each(entries)(
        "%s requires a read permission",
        (_name, resource) => {
            expect(resource.permission).toMatch(
                /^integrations\.[a-z]+\.read$/
            );
        }
    );

    it.each(entries)(
        "%s excludes sensitive columns",
        (_name, resource) => {
            const fields = resource.fields
                .split(",")
                .map((field) => field.trim());

            for (const field of forbiddenColumns) {
                expect(fields).not.toContain(field);
                expect([...resource.columns]).not.toContain(field);
            }

            expect(resource.fields).not.toContain("*");
        }
    );

    it.each(entries)(
        "%s grants only required columns",
        (_name, resource) => {
            const expected = resource.fields
                .split(",")
                .map((field) => field.trim());

            expected.push("company_id");

            if (resource.scope === "BRANCH") {
                expected.push("branch_id");
            }

            expect([...resource.columns].sort()).toEqual(
                [...new Set(expected)].sort()
            );
        }
    );
});
