# Phase 9 combined database design

Modules: 2, 10, 29.

## Architecture

Existing single-company multi-branch architecture.
Franchise partners do not become independent tenants.
Existing organization, inventory, recipe, selling,
billing, finance and CRM records remain authoritative.

All monetary amounts use integer minor units.
Quantities use fixed precision numeric values.
Timestamps use timezone-aware PostgreSQL timestamps.
External identifiers do not establish authorization.

## Multi-branch rules

MB01: Company identity is derived from authenticated scope.
MB02: Branch access requires explicit authorization.
MB03: Branch groups do not automatically grant permissions.
MB04: Published policy changes require versioning.
MB05: Franchise agreements must have valid effective dates.
MB06: Fee calculations use approved deterministic rules.
MB07: Currency must match the associated agreement.
MB08: Statements must reconcile against authoritative sales.
MB09: No duplicate financial posting.
MB10: Configuration changes require immutable audit history.

## Central kitchen rules

CK01: Facilities and production lines are branch scoped.
CK02: Production uses an approved recipe version.
CK03: Recipe scaling uses fixed precision calculations.
CK04: Unit conversions must use compatible dimensions.
CK05: Consumption and output must use existing stock ledger.
CK06: No direct stock balance mutation.
CK07: Batch finalization requires atomic transactions.
CK08: Failed quality checks block release.
CK09: Expired or quarantined lots cannot be dispatched.
CK10: Wastage requires reason and stock event linkage.
CK11: Distribution reuses existing warehouse transfers.
CK12: Received quantity cannot exceed dispatched quantity.
CK13: Duplicate production events must not post twice.
CK14: Cost snapshots must reconcile with inventory and finance.
CK15: Reversals preserve original production history.

## Hotel and PMS rules

HT01: Rooms belong to a specific hotel property.
HT02: Room types cannot cross hotel properties.
HT03: Guest stays must have valid date ranges.
HT04: Concurrent room occupancy must be prevented.
HT05: Guest count must respect approved room capacity.
HT06: Room service reuses existing selling orders.
HT07: Guest identity and room authorization must be verified.
HT08: Folio charges use authoritative bill amounts.
HT09: PMS confirmation must precede confirmed charge status.
HT10: Unknown provider outcomes require reconciliation.
HT11: External retries must use idempotency controls.
HT12: Provider credentials remain outside API responses.
HT13: Meal entitlement usage requires an atomic ledger.
HT14: Reconciliation must preserve provider and local evidence.
HT15: No real provider integration without verified credentials
and an approved sandbox or test environment.

## Pending release gates

- Published branch policy immutability and effective-date overlap.
- Franchise fee period overlap and financial posting.
- Destination branch authorization for distribution.
- Recipe version, unit dimension and stock location validation.
- Batch state transitions and quality release workflow.
- Atomic stock consumption, output and reversal.
- Room occupancy exclusion and room capacity enforcement.
- Meal entitlement consumption ledger.
- Folio bill amount, currency and guest ownership binding.
- Verified provider confirmation and retry reconciliation.
- Concurrent transaction and authenticated API tests.
- Restricted read resource projections and column-level grants.
- Production performance and security verification.

All operational writes remain disabled until the applicable
release gates pass. No external PMS calls are enabled.
