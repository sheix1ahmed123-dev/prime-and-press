# Phase 11 - Integrations and API Layer

Module: 30

## Scope

- Tax authority integrations.
- Payment gateways and mobile wallets.
- Delivery aggregators.
- Communication providers.
- Biometric attendance devices.
- Receipt, kitchen and label printers.
- Hotel PMS.
- Accounting exports.
- Maps and routing.
- External API client management.

## Architecture

Reuse existing business-domain tables.
Use a centralized integrations schema.
Provider-specific adapters require official API contracts.
Existing event and job infrastructure must be assessed
before external execution.

## Security

- Company and branch scoped references.
- No plaintext credential storage.
- External secret references only.
- API key digest storage.
- Duplicate request and event protection.
- Restricted read permissions.
- Controlled permissions require approval.
- No automatic role assignments.
- Operational writes disabled.
- External execution disabled.

## Verification

Physical schema rollback rehearsal passed.
Fifteen scope indexes verified.
Fifteen insert and fifteen truncate gate checks passed.
Permanent migration application remains pending.
All external providers remain NOT VERIFIED.
No sandbox or production execution has been performed.

Provider-specific authentication, retry behavior,
secret resolution, webhook verification and activation
workflows remain pending.
