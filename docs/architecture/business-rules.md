# Prime & Press - Core Business Rules

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.4

These rules are mandatory design requirements.

Module-specific policies and external statutory
requirements require separate verification.

## 1. Approved business policies

| Policy | Approved default |
|---|---|
| Inventory valuation | Weighted average |
| Negative stock | Warn and audit |
| Money storage | Integer minor units |
| Rounding | Half up, currency-aware |
| Business day cutoff | Configurable 4 AM |
| Initial timezone | Asia/Karachi |
| Initial currency | PKR |
| Stock deduction | Once on finalized paid sale |
| Financial corrections | Reversal entries |
| Paid bill editing | Prohibited |
| Void after kitchen send | Manager approval and reason |
| Refund stock restoration | Verified physical movement only |
| Document numbering | Branch-specific controlled sequences |
| Tax rates | Configurable and accountant-verified |
| Payroll statutory rules | Jurisdiction-specific verification |
| Financial period reopening | Privileged approval and audit |
| Loyalty points | Transaction ledger |
| Promotions | Deterministic rules |

## 2. Orders and kitchen

ORD-001: All sales channels use one order pipeline.

ORD-002: Every order belongs to an authorized branch.

ORD-003: Order channel is stored explicitly.

ORD-004: Prices and applicable taxes are snapshotted.

ORD-005: Order totals are calculated on the server.

ORD-006: Only valid order state transitions are allowed.

ORD-007: Kitchen tickets are routed by station.

ORD-008: Kitchen preparation and payment states
are tracked separately.

ORD-009: Edits after kitchen submission must produce
visible kitchen ticket changes.

ORD-010: Voids after kitchen submission require
manager approval and a recorded reason.

ORD-011: Prepared food that is discarded must be
recorded as wastage without duplicate deduction.

ORD-012: Sold-out updates must reach connected
authorized sales channels within seconds.

ORD-013: Concurrent order edits require version
validation.

ORD-014: Retried order submissions must not
create duplicate orders.

## 3. Billing and money

BIL-001: Monetary amounts use integer minor units.

BIL-002: Currency codes are mandatory.

BIL-003: Server totals are authoritative.

BIL-004: Binary floating-point arithmetic is
prohibited for production money calculations.

BIL-005: Half-up rounding applies at documented
currency-aware calculation boundaries, subject to
verified jurisdiction-specific fiscal rules.

BIL-006: Calculation order is:

1. Item price and quantity.
2. Modifiers.
3. Line discounts.
4. Bill discounts.
5. Service charge.
6. Applicable tax.
7. Final rounding and reconciliation.

Tax-inclusive calculations require their own
approved formula and test cases.

BIL-007: Split bills must reconcile to the original
bill total.

BIL-008: Rounding remainders must be allocated
deterministically.

BIL-009: Paid bills are immutable.

BIL-010: Corrections use authorized refunds or
reversal documents.

BIL-011: Historical prices and taxes must not change
when current configuration changes.

BIL-012: Financial amounts and allocations must
reconcile across bills, payments and refunds.

## 4. Payments and cash shifts

PAY-001: Payment requests require idempotency.

PAY-002: Concurrent payments must not overpay
or settle the same obligation twice.

PAY-003: Payment success requires authoritative
confirmation from the applicable payment workflow.

PAY-004: External payment timeouts must not be
treated as confirmed success or failure without
appropriate reconciliation.

PAY-005: Refunds require authorization, reason
and an original payment reference.

PAY-006: Refund amounts must not exceed the
remaining refundable amount.

PAY-007: Cash shifts record opening float,
cash movements and closing counts.

PAY-008: Expected and counted cash differences
must be recorded and flagged.

PAY-009: Z-reports close the applicable business day.

PAY-010: Raw card numbers, CVV and card PINs
must never enter system storage.

PAY-011: Internet-dependent card payments must
not be falsely confirmed while offline.

## 5. Inventory

INV-001: Stock is an append-only movement ledger.

INV-002: Stock balances are derived from movements.

INV-003: Direct stock quantity overwrite is prohibited.

INV-004: A finalized paid sale triggers recipe-based
deduction exactly once.

INV-005: Recipe versions and applicable ingredient
quantities must be preserved for historical deductions.

INV-006: Duplicate events must not deduct stock twice.

INV-007: Receipts, transfers, counts, adjustments
and wastage must create ledger movements.

INV-008: Every adjustment requires a reason.

INV-009: Weighted average is the approved
inventory valuation method.

INV-010: Weighted average receipt calculation:

(existing quantity * existing average cost
 + received quantity * receipt unit cost)
 / resulting positive quantity

INV-011: Use fixed-precision arithmetic for quantities
and unit costs.

INV-012: Default negative-stock policy is warn and audit.

INV-013: Negative-stock policies are configurable
per branch: block, warn or allow.

INV-014: Every negative-stock event must be recorded.

INV-015: Negative-stock valuation and subsequent
cost reconciliation require explicit implementation rules.

INV-016: Refunds must not automatically restore
ingredients consumed during preparation.

INV-017: Stock restoration requires a verified
physical movement and authorized reason.

INV-018: Variance reports compare theoretical
recipe usage with actual stock usage.

INV-019: Reorder suggestions use deterministic
min/max, par-level and recent usage calculations.

INV-020: Batch and expiry information must be
preserved where applicable.

## 6. Procurement and transfers

PUR-001: Procurement follows an authorized workflow:

Purchase request
Approval
Purchase order
Goods received note
Vendor invoice
Payment

PUR-002: Three-way matching compares purchase
order, received goods and supplier invoice.

PUR-003: Matching tolerances must be configurable
and approved.

PUR-004: Goods receipt posts stock and the appropriate
accounting obligation or accrual.

PUR-005: Vendor invoice posting must reconcile
receipt accruals without creating duplicate liabilities.

PUR-006: Stock transfers use dispatch, in-transit
and receiving states.

PUR-007: Transfers must reconcile source and
destination quantities.

PUR-008: Supplier returns require authorized
stock and financial correction records.

## 7. Finance and accounting

FIN-001: Finance uses double-entry accounting.

FIN-002: Every posted journal entry balances.

FIN-003: Posted entries are immutable.

FIN-004: Corrections use reversing entries.

FIN-005: Closed fiscal periods reject new postings.

FIN-006: Period reopening requires privileged
approval and audit.

FIN-007: Sales, purchases, payroll, expenses
and wastage use documented account mappings.

FIN-008: Duplicate source events must not create
duplicate journal entries.

FIN-009: Bank reconciliation matches statement
records against authoritative ledger entries.

FIN-010: Unmatched transactions must remain visible.

FIN-011: Financial reports must reconcile to
authoritative accounting records.

FIN-012: Deferred accounting events must remain
durable, visible and recoverable.

## 8. Time and business day

TIM-001: Store timestamps in UTC.

TIM-002: Store branch timezone separately.

TIM-003: Initial timezone is Asia/Karachi.

TIM-004: Default business-day cutoff is 4 AM
in the applicable branch local timezone.

TIM-005: Business-day cutoff is configurable.

TIM-006: Transactions before the cutoff belong
to the preceding trading day.

TIM-007: Reports, shifts and Z-reports use the
applicable business day.

TIM-008: Historical business-day assignments
must not silently change after configuration updates.

TIM-009: Timezone and daylight-saving edge cases
require automated tests where applicable.

## 9. Document numbering

DOC-001: Use controlled branch-specific sequences.

DOC-002: Document identifiers must be unique
within their approved numbering scope.

DOC-003: Sequence allocation must be concurrency-safe.

DOC-004: Sequence gaps must be traceable.

DOC-005: Fiscal invoice numbers must never be reused.

DOC-006: Offline numbering requires reserved
non-overlapping ranges or another approved mechanism.

DOC-007: Fiscal numbering must follow verified
jurisdiction-specific requirements.

## 10. Tax and fiscal invoicing

TAX-001: Tax rules are configurable data.

TAX-002: Support tax-inclusive and tax-exclusive pricing.

TAX-003: Support jurisdiction and branch-specific rates.

TAX-004: Support applicable exemptions and service charges.

TAX-005: Preserve historical tax calculation details.

TAX-006: Do not invent statutory tax rates.

TAX-007: Fiscal invoice requirements must be verified
against applicable official documentation.

TAX-008: Failed fiscal submissions must remain
visible and recoverable.

TAX-009: Pending fiscal synchronization must not
be presented as successful fiscal registration.

TAX-010: Applicable Pakistan tax and fiscal rules
remain NOT VERIFIED.

Production activation requires applicable
jurisdiction-specific verification.

## 11. HR and payroll

HR-001: Initial payroll supports fixed monthly salary.

HR-002: Payroll architecture supports attendance,
leave, overtime, allowances and deductions.

HR-003: Payroll run states include:

Draft
Calculated
Approved
Posted
Paid

HR-004: Approved payroll runs are locked.

HR-005: Corrections use authorized adjustments.

HR-006: Payroll approval requires explicit permission.

HR-007: Payroll must reconcile with finance.

HR-008: Employee salary data is access-restricted.

HR-009: Statutory deductions and labor rules must
come from verified jurisdiction-specific requirements.

HR-010: Pakistan statutory payroll rules remain
NOT VERIFIED.

## 12. Loyalty and promotions

LOY-001: Loyalty points use a transaction ledger.

LOY-002: Earn, redeem, expiry and reversal
operations must be traceable.

LOY-003: Duplicate events must not award points twice.

LOY-004: Redemption must validate available balance.

PRO-001: Promotions use deterministic rules.

PRO-002: Promotion conditions may include time,
branch, items, customer tier and minimum spend.

PRO-003: Promotion priority and stacking policies
must be explicitly defined.

PRO-004: Usage limits must be concurrency-safe.

PRO-005: Applied promotions must be recorded
on the relevant transaction.

PRO-006: No AI or machine learning is required.

## 13. Security and approvals

SEC-001: Authorization defaults to deny.

SEC-002: Every protected operation validates
identity, permissions and applicable resource scope.

SEC-003: Customers cannot access staff-only resources.

SEC-004: Branch permissions must be enforced
in database access and service logic.

SEC-005: Sensitive operations require audit records.

SEC-006: Independent approval is required for
designated sensitive operations.

SEC-007: Unauthorized self-approval is prohibited.

SEC-008: Financial and stock records cannot be
deleted to conceal transaction history.

SEC-009: Approval execution must be idempotent.

SEC-010: Sensitive values must not enter logs.

## 14. Events and synchronization

EVT-001: Business changes and their outbox records
must commit in the same database transaction.

EVT-002: Event consumers must be idempotent.

EVT-003: Rolled-back changes must not publish
successful business events.

EVT-004: Failed events must remain recoverable.

EVT-005: Unsynchronized branch transactions
must never be silently discarded.

EVT-006: Conflicts must be visible and auditable.

EVT-007: Cloud synchronization must preserve
financial and inventory integrity.

EVT-008: Real-time messages are not substitutes
for durable business records.

Detailed synchronization rules belong to Step 1.5.

## 15. Mandatory verification

Automated tests must cover:

- Duplicate order submission.
- Concurrent order editing.
- Concurrent bill settlement.
- Double-tap payment.
- Payment retry after timeout.
- Duplicate stock deduction event.
- Negative-stock warning and audit.
- Weighted average costing.
- Stock ledger reconciliation.
- Split-bill rounding reconciliation.
- Refund limits.
- Paid bill immutability.
- Balanced journal entries.
- Closed fiscal period restrictions.
- Document number uniqueness.
- Business-day cutoff.
- Cross-branch access rejection.
- Customer access isolation.
- Offline synchronization replay.
- Unauthorized sensitive operation approval.

These are planned tests.

No business-rule implementation or execution
is claimed by this documentation.

## 16. Outstanding policy verification

The following remain pending:

- Applicable tax rates and fiscal regulations.
- Statutory payroll and labor requirements.
- Discount and refund approval thresholds.
- Procurement matching tolerances.
- Negative-stock cost reconciliation.
- Detailed rounding calculation boundaries.
- Offline numbering and conflict rules.
- External payment provider behaviour.
- Accounting account mappings.
- Module-specific state transitions.

## 17. Approval record

The product owner approved:

- Weighted average costing.
- Integer money storage.
- Half-up rounding.
- Configurable 4 AM business-day cutoff.
- Negative-stock warning and audit.
- Immutable financial records.
- Ledger-based inventory.
- Database security.
- Concurrency and idempotency design.

Individual module specifications and database
schemas still require explicit approval.
