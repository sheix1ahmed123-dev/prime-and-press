# Phase 3 Physical Schema Review

Status: DRAFT - NOT APPLIED.

Included:
- 30 business tables across four schemas.
- Company and branch scoped foreign keys.
- Fixed precision money and quantity fields.
- Stock movement idempotency constraints.
- Stock ledger history protection.
- Published recipe history protection.
- Operational indexes.
- Default-deny database privileges.

Required before migration execution:
- Match existing organization and currency key definitions.
- Add scoped stored-file and approval-request foreign keys.
- Add actor foreign keys and appropriate audit references.
- Prevent overlapping price effective-date ranges.
- Enforce compatible unit dimensions and conversion consistency.
- Prevent category hierarchy cycles.
- Validate recipe publication and modifier snapshots.
- Define immutable price and posted-adjustment history.
- Enforce stock movement direction and reversal consistency.
- Define atomic ledger and stock balance posting.
- Define weighted-average costing and negative stock behavior.
- Define restricted runtime and worker permission mappings.
- Review indexes for all foreign-key and operational paths.
- Validate SQL in isolated database transaction.
- Approve final physical schema before application migration.

No production readiness claim.
No existing migration modified.
No database changes performed.
