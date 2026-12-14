# Phase 3 - Combined Database Design

## Development decision

Dependency-based parallel development: APPROVED.
All 30 modules remain mandatory.
Existing security requirements remain mandatory.
Module 1 incomplete features remain tracked.

Combined Phase 3 specification: APPROVED.
Physical database schema: PROPOSED.
Database migrations: NOT APPLIED.

## Scope

Module 9: Menu and Recipe Management.
Module 13: Inventory Management.
Module 15: Supplier Management foundation.

## Development steps

3.1 Combined specification - APPROVED.
3.2 Combined database design - IN PROGRESS.
3.3 Database migrations and backend APIs - PENDING.
3.4 Frontend and module integration - PENDING.
3.5 Consolidated verification and checkpoint - PENDING.

## Menu schema

menu.categories
menu.items
menu.item_variants
menu.modifier_groups
menu.modifier_options
menu.item_modifier_groups
menu.branch_prices
menu.branch_availability
menu.item_media

## Recipe schema

recipes.recipes
recipes.recipe_versions
recipes.recipe_ingredients
recipes.modifier_ingredients

## Inventory schema

inventory.units
inventory.unit_conversions
inventory.ingredient_categories
inventory.ingredients
inventory.stock_locations
inventory.stock_balances
inventory.stock_movements
inventory.stock_adjustments
inventory.stock_adjustment_lines
inventory.reorder_rules

## Supplier schema

suppliers.suppliers
suppliers.contacts
suppliers.addresses
suppliers.ingredients
suppliers.price_history
suppliers.branch_assignments
suppliers.documents

## Database conventions

UUID primary keys.
Company-scoped business records.
Composite foreign keys for company isolation.
Branch-scoped operational records.
BIGINT monetary amounts in currency minor units.
NUMERIC(20,6) quantities and unit costs.
UTC TIMESTAMPTZ timestamps.
Optimistic versioning for mutable records.
Immutable published recipe versions.
Append-only stock movements.
Restricted database privileges.
Parameterized SQL.
Bounded pagination.
Indexed foreign keys and operational queries.

## Mandatory business rules

Menu availability and stock quantity are separate.
Published recipes preserve historical versions.
Ingredient consumption uses recipe snapshots.
Stock ledger is the authoritative stock history.
Stock balances are transactional projections.
Paid-order deduction must occur exactly once.
Negative stock follows approved branch policy.
Stock adjustments require authorization and audit.
Sensitive adjustments require independent approval.
Stock costing uses approved weighted-average policy.
Reversals preserve original ledger history.
No floating-point money calculations.
Supplier prices preserve effective-date history.
No cross-company or unauthorized branch access.
No invented tax rates.
No external integration marked verified without evidence.

## Dependencies

Existing organization, identity, access and audit schemas.
Existing currency and tax configuration.
Existing stored-file infrastructure.
Existing approval and idempotency architecture.

Approval-dependent writes remain blocked until
the approval workflow is implemented.

## Integration boundaries

POS and billing consume menu and recipe snapshots.
Paid orders trigger idempotent stock movements.
Procurement creates authorized receiving movements.
Finance consumes verified inventory costing events.
Warehouse transfers preserve paired ledger entries.
Supplier payments belong to procurement and finance.

## Verification

One consolidated integration suite per major batch.
Do not repeat unrelated previously passed checks.
Verify schema constraints, money, stock concurrency,
idempotency, authorization and audit behavior.
Production readiness requires final hardening.

## Remaining schema work

Exact columns and data types.
Composite foreign keys.
Unique and check constraints.
Indexes and history protection.
Restricted grants.
Migration ordering and rollback strategy.
Physical schema approval before execution.

Total proposed business tables: 30.
