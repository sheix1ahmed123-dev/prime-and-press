# Phase 8 combined schema design

Status: logical proposal prepared.
Combined module specification: approved.
Physical schema: pending exact dependency compatibility.

## Scope

Modules 21, 28, 7, 11, 12 and 5.
Six schemas and 58 proposed tables.

## Physical integrity

- UUID primary keys.
- Company-scoped composite foreign keys.
- Branch-scoped composite foreign keys.
- BIGINT monetary values in minor currency units.
- BIGINT loyalty point values.
- Fixed precision numeric quantities.
- TIMESTAMPTZ for absolute timestamps.
- Explicit business dates where needed.
- Optimistic version fields for mutable records.
- Immutable financial and points history.
- Unique source-event and idempotency constraints.
- Indexed company and branch scoped queries.
- Bounded pagination.
- Atomic capacity reservation and redemption.
- Exclusion constraints for overlapping active bookings.
- Versioned promotion and quotation snapshots.
- Cryptographic QR and session token hashes.

## Shared dependencies

Organization and branch management.
Identity and access control.
Menu products, variants and modifiers.
Selling orders and order items.
Dining tables and sessions.
Billing and payment records.
Inventory and finance.
Audit and platform events.
Existing workforce identities where applicable.

## Restricted implementation boundary

No direct public customer database access.
No unrestricted runtime SELECT privileges.
No public ordering endpoint activation.
No loyalty redemption or balance mutation.
No promotion redemption mutation.
No delivery provider activation.
No booking deposit processing.
No reservation writes until concurrency verification.
No duplicate selling or payment engine.

External foreign keys must match the actual
referenced columns and unique constraints.

## Migration

Migration 036 is proposed.
No application migration is authorized by this file.
Physical schema approval is required before application.
