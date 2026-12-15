# Phase 6 - Combined Supply Chain Schema Design

## Scope

Module 14: Procurement.
Module 15: Supplier and Vendor Management.
Module 16: Warehouse and Stock Transfers.

Specification approved.
Physical database implementation pending schema approval.

Proposed new tables: 32.
Procurement: 14.
Supplier extensions: 8.
Warehouse: 10.

Existing supplier, inventory, finance, identity,
organization and approval foundations must be reused.

## Procurement business rules

SC-001:
Purchase requisitions must contain valid ingredients,
units and positive quantities.

SC-002:
All unit conversions must use verified conversion
definitions and preserve the approved conversion snapshot.

SC-003:
RFQ quotations must belong to invited suppliers.

SC-004:
Quotation comparison must use comparable currency,
units, quantity, taxes, discounts and delivery conditions.

SC-005:
Purchase order totals must be calculated server-side.
Client-supplied totals are never authoritative.

SC-006:
Approval must bind the exact document identity,
version, operation payload and monetary values.

SC-007:
Approved purchase order commercial values are immutable.
Changes require an authorized amendment or replacement.

SC-008:
Receiving must support partial deliveries without
exceeding approved outstanding quantities.

SC-009:
Accepted and rejected quantities must equal the
physical received quantity.

SC-010:
Each accepted receipt line must produce stock effects
exactly once when stock posting is enabled.

SC-011:
Rejected or quarantined goods must not enter
available sellable stock.

SC-012:
Purchase returns must reference original accepted goods.
Cumulative returns cannot exceed eligible quantities.

SC-013:
Supplier invoice uniqueness must be enforced across
branches within the same company and supplier.

SC-014:
Three-way matching must compare purchase order lines,
accepted receipts, returns and supplier invoice lines.

SC-015:
Invoice discrepancies require an approved resolution.
No automatic payable creation for unmatched invoices.

SC-016:
A supplier invoice must not generate duplicate
financial liabilities or duplicate journal postings.

## Supplier business rules

SC-017:
Supplier master data must reuse the existing supplier
foundation instead of creating another supplier table.

SC-018:
Supplier availability and branch assignment must be
validated before procurement transactions.

SC-019:
Approved supplier contracts must retain historical
terms and immutable approved commercial values.

SC-020:
Effective payment terms must not overlap for the
same supplier and currency.

SC-021:
Supplier performance must use deterministic metrics
from verified source transactions.

SC-022:
Missing performance evidence must remain unavailable,
not be represented as a fabricated zero score.

SC-023:
Supplier suspension and reactivation require
authorized, reasoned and audited status transitions.

## Warehouse business rules

SC-024:
Warehouses must reference existing inventory stock
locations and must not maintain duplicate stock ledgers.

SC-025:
Zones and bins must belong to the correct warehouse,
company and branch.

SC-026:
Batch allocations must reference existing stock
movements and preserve ingredient identity.

SC-027:
Expired or quarantined batches must not be dispatched
as available stock without an approved exception.

SC-028:
FEFO selection is deterministic for expiry-tracked
ingredients, subject to approved availability rules.

SC-029:
Source and destination warehouse identities must differ.

SC-030:
Cross-branch transfers require source and destination
authorization appropriate to each workflow action.

SC-031:
Cumulative dispatch quantities cannot exceed the
approved transfer quantities.

SC-032:
Cumulative destination receipts cannot exceed
confirmed dispatched quantities.

SC-033:
Stock must remain accounted for during transit.
Source, in-transit and destination quantities must
reconcile without duplicate stock creation.

SC-034:
Transfers must preserve batch and carrying-cost identity.

SC-035:
Missing, damaged or excess stock requires an audited
discrepancy workflow and approved resolution.

SC-036:
Confirmed dispatch, receipt and stock movement history
must be immutable. Corrections use linked reversals.

## Shared security and integrity

SC-037:
All business queries must enforce company and
appropriate branch scope.

SC-038:
Authorization must be revalidated inside sensitive
write transactions.

SC-039:
Sensitive approvals must prevent self-approval and
must bind the exact operation payload.

SC-040:
Mutations require durable idempotency keys and
canonical payload fingerprints.

SC-041:
Same key and same payload may return the original result.
Same key with a different payload must be rejected.

SC-042:
Concurrent receiving, returns and transfer posting
must lock authoritative parent records in a stable order.

SC-043:
Stock, financial effects, audit and outbox events
must commit atomically where applicable.

SC-044:
Financial totals use integer minor units.
Quantity and unit cost calculations use exact decimals.

SC-045:
Operational roles must have no unrestricted table
writes or financial posting function access.

SC-046:
External supplier services must remain unverified
until real integration testing is completed.

SC-047:
Pagination, document sizes, worker concurrency and
database connection pools must remain bounded.

SC-048:
No AI or machine learning dependency is permitted.

## Index strategy

Use scoped unique document numbers.

Index company and branch identifiers with status
and business date for operational lists.

Index purchase order and receipt parent references.

Index supplier, ingredient and effective date
for contract and payment term lookups.

Index ingredient and expiry date for batch selection.

Index source and destination branch identifiers
for transfer queues.

Index unresolved discrepancies for review workflows.

Index all critical foreign-key lookup paths.

Use unique source references and idempotency indexes
for stock and financial effects.

Final index definitions require physical schema review.

## Physical schema requirements

Inspect existing PostgreSQL catalog definitions before
creating foreign keys.

Confirm actual supplier table names, existing composite
unique keys, column types and role privileges.

Add company-scoped and branch-scoped composite foreign
keys wherever required.

Do not weaken existing stock or financial restrictions.

Use database triggers and transaction services for
cross-row quantity limits and lifecycle integrity.

The final design must include durable invoice-line
evidence and exact receipt-line allocations.
The proposed invoice_matches JSON structure requires
review before physical implementation.

The final design must include durable in-transit
ledger representation and safe recovery after failures.

The final design must support partial dispatch,
partial receiving and discrepancy resolution.

Do not grant operational writes until required
behavioral tests have passed.

## Consolidated verification plan

1. Physical schema creation and rollback.
2. Scoped foreign-key and uniqueness enforcement.
3. Purchase order approval integrity.
4. Partial receiving and over-receiving prevention.
5. Duplicate receipt and stock effect prevention.
6. Purchase return quantity protection.
7. Three-way invoice matching.
8. Duplicate supplier invoice prevention.
9. Supplier contract and effective term validation.
10. Batch expiry and quarantine enforcement.
11. Transfer conservation and in-transit reconciliation.
12. Partial dispatch and receiving.
13. Concurrent receipt and transfer protection.
14. Unauthorized company and branch access rejection.
15. Immutable history and audited reversals.
16. Backup restoration and failure recovery.
17. Bounded query and representative load verification.

## Current feature gates

Stock posting: DISABLED.
Transfer posting: DISABLED.
Financial posting: DISABLED.
Supplier settlement: DISABLED.
Automatic approval: DISABLED.
External integrations: NOT VERIFIED.

## Completion status

Logical schema proposed.
Physical schema pending.
Permanent migration pending.
Backend implementation pending.
Frontend implementation pending.
Behavioral verification pending.

All 30 project modules remain in scope.
