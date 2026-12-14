# Phase 4 - Combined Selling Core Architecture

## 1. Approved scope

Modules 3, 4, 6, 8 and 24.

All 30 product modules remain in scope.
Phase 2 and Phase 3 pending completion requirements remain open.

## 2. Dining

floors:
- Company and branch ownership.
- Name, display order, status and optimistic version.

tables:
- Branch and floor ownership.
- Unique branch table code.
- Capacity and layout coordinates.
- Active/inactive lifecycle.

table_sessions:
- Opening and closing timestamps.
- Responsible staff member.
- One active occupancy session per physical table.
- Controlled session lifecycle.

table_session_members:
- Tables participating in an occupancy session.
- Support merged tables.
- Prevent concurrent active occupancy.

table_transfers:
- Source and destination table/session.
- Actor, reason, timestamp and audit reference.
- Atomic transfer with deterministic locking.

## 3. Selling

orders:
- Company, branch, channel and order type.
- Optional dining session and POS shift.
- Currency and business date.
- Fulfillment lifecycle separate from payment lifecycle.
- Server-calculated financial totals.
- Optimistic version and document identity.

order_items:
- Order and menu variant identity.
- Item name and price snapshots.
- Quantity, recipe version and fulfillment state.
- Immutable sent-item history.
- Controlled cancellation and reversal.

order_item_modifiers:
- Modifier option identity and name snapshot.
- Quantity and exact price delta.
- Validate assignment and selection limits.

order_item_taxes:
- Applied tax rule and rate snapshot.
- Taxable base and calculated tax amount.
- Inclusive/exclusive calculation policy.

order_discounts:
- Scope, reason and calculation basis.
- Exact approved amount.
- Independent approval reference where required.

order_status_history:
- Append-only order lifecycle events.

order_item_status_history:
- Append-only item lifecycle events.

order_service_events:
- Waiter assignment, service requests and serving events.

## 4. Kitchen

stations:
- Branch-specific preparation stations.
- Active status and display order.

station_routes:
- Menu item or category routing rules.
- Deterministic routing priority.

tickets:
- Order and station identity.
- Dispatch identity and preparation lifecycle.
- Idempotent ticket creation.

ticket_items:
- Order item identity and preparation quantity.
- Modifier and instruction snapshots.
- Queued, preparing, ready and served states.

ticket_status_history:
- Append-only kitchen lifecycle history.
- Actor, station and event timestamp.

## 5. Billing

bills:
- Order and branch identity.
- Currency, business date and document number.
- Subtotal, discounts, service charge, tax and rounding.
- Final total and settlement state.
- Immutable finalized financial amounts.

bill_lines:
- Order item allocation and price snapshots.
- Quantity and calculated financial amounts.
- Prevent duplicate billing of the same quantity.

bill_taxes:
- Tax rule and rate snapshots.
- Exact calculated amounts.

bill_adjustments:
- Discount, rounding and service charge allocations.
- Reason and approval references where required.

bill_status_history:
- Append-only billing lifecycle events.

## 6. Payments

payment_methods:
- Configurable payment methods.
- Cash and card capability.
- No default live external gateway credentials.

payment_attempts:
- Bill, amount and currency.
- Idempotency identity.
- Provider reference and attempt lifecycle.
- No PAN, CVV or sensitive card data.

payments:
- Confirmed payment transaction.
- Immutable amount, currency and confirmation identity.
- Cash tendered and change handling where applicable.

payment_allocations:
- Payment allocation to bills.
- Support split settlement.
- Prevent allocation beyond confirmed payment.

refunds:
- Original confirmed payment identity.
- Refund amount, reason and approval reference.
- Prevent cumulative refunds beyond eligible amount.
- No mutation of original confirmed payment.

## 7. POS

terminals:
- Branch and registered device identity.
- Active status and terminal code.

shifts:
- Terminal, cashier and opening cash.
- Open/closed lifecycle.
- Prevent duplicate active terminal shifts.

cash_movements:
- Append-only cash movement ledger.
- Payment, refund, cash-in and cash-out references.
- Controlled approval requirements.

shift_reconciliations:
- Expected cash and counted cash.
- Variance, actor and closing timestamp.
- Controlled finalization and audit.

## 8. Financial integrity

All monetary amounts use BIGINT minor units.
Quantities use NUMERIC(20,6).
Currency rounding uses configured currency precision.
No client-calculated total is authoritative.
Tax rules are configurable and never invented.

Order pricing uses active branch prices.
Existing order snapshots are not overwritten by catalog changes.
Bill finalization and payment settlement are distinct operations.
Finalized financial records require reversal instead of overwrite.
Refunds require cumulative amount validation.
Cash settlement must not fabricate external payment confirmation.

## 9. Security

Company and branch scoped foreign keys.
Permission checks inside write transactions.
No unrestricted runtime table grants.
Independent approval for sensitive actions.
Transactional audit and durable outbox.
No raw cardholder data.
Explicit column selection and bounded pagination.

## 10. Offline and concurrency

Local branch server remains authoritative for local selling.
Use durable transaction and event identities.
Duplicate requests require idempotent handling.
Use optimistic versions and deterministic row locking.
Prevent concurrent table occupancy and duplicate kitchen dispatch.
Prevent duplicate payment allocation and stock deduction.
External card success requires verified confirmation.
No automatic retry of uncertain external financial operations.

## 11. Inventory integration

Snapshot recipe version on the order item.
Stock deduction must occur exactly once at approved finalization.
Stock posting remains disabled until authorization,
valuation and accounting requirements are verified.
No direct modification of stock balances.
Reversals must reference original movements.

## 12. Performance

Reuse existing bounded database pools.
Index company, branch, status and business date queries.
Index foreign keys and active lifecycle queries.
Avoid unrestricted dashboard aggregates.
Use authorized real-time subscriptions.
Initial load target: 100 concurrent active users.
Growth verification target: 500 concurrent active users.
Performance targets are not yet measured.

## 13. Mandatory verification

- Concurrent table occupancy and transfers.
- Branch isolation and permission enforcement.
- Order and modifier validation.
- Server-side pricing and tax calculation.
- Duplicate kitchen dispatch protection.
- Split payments and partial settlement.
- Payment idempotency and uncertain provider results.
- Refund limits and immutable financial history.
- Stock deduction exactly once.
- Offline event replay and reconciliation.
- Audit atomicity and transaction rollback.
- Concurrent load and resource utilization.

## 14. Status

Combined specification approved.
Logical schema outline drafted.
Physical SQL schema and constraints pending.
Application database unchanged.
No new migration applied.
No production readiness claim.