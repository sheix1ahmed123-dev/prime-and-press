# Phase 5 - Finance, Reports and Analytics

## Status

Module specification: APPROVED.
Logical database schema: PENDING APPROVAL.
Physical SQL schema: NOT YET IMPLEMENTED.
Baseline migration: 032.
Baseline Git checkpoint: c22267b.

## Scope

Module 23: Finance and Accounting.
Module 25: Reports and Analytics.

All 30 project modules remain in scope.
Existing Phase 2, 3 and 4 completion gates remain open.

## Architecture

Use the existing PostgreSQL database.
Introduce finance, analytics and reporting schemas.

Financial journals are authoritative accounting records.
Account balances and analytics metrics are rebuildable
projections, not independent financial sources of truth.

Use deterministic calculations only.
Do not introduce AI or machine learning.

## Common data requirements

- UUID primary keys.
- Explicit company and branch ownership.
- Composite foreign keys for scoped relationships.
- BIGINT monetary amounts in currency minor units.
- NUMERIC(20,6) quantities where applicable.
- TIMESTAMPTZ timestamps stored in UTC.
- Branch-local business dates.
- Explicit lifecycle states.
- Optimistic versions for mutable records.
- Append-only financial history.
- Parameterized queries and explicit field selection.

## Financial integrity rules

FIN-01: Posted journals must balance.
FIN-02: Posted journals and lines are immutable.
FIN-03: Corrections require linked reversal journals.
FIN-04: Source transactions must be durably deduplicated.
FIN-05: Closed periods reject new postings.
FIN-06: Company and branch isolation is mandatory.
FIN-07: Monetary calculations use exact minor units.
FIN-08: Allocations cannot exceed outstanding balances.
FIN-09: Sensitive approvals prohibit self-approval.
FIN-10: Unconfirmed payments cannot generate recognized sales revenue.
FIN-11: Currency consistency is mandatory.
FIN-12: Balance projections reconcile with journal lines.
FIN-13: Posting and period closing require concurrency protection.
FIN-14: Financial history cannot be silently deleted.
FIN-15: Sensitive financial operations require audit records.

## Journal posting

Journal entries begin in DRAFT status.

Posting requires:

- Authorized actor and branch scope.
- Open accounting period.
- Active and eligible accounts.
- Valid currency.
- At least two valid journal lines.
- Equal total debit and credit.
- Unique source event identity.
- Required independent approval.
- Atomic journal posting and audit recording.

Posting must lock the relevant financial period.
Period closing must serialize against journal posting.

Posted records cannot be edited or deleted.
Reversals must reference original journals and preserve
the complete accounting history.

A journal line must contain either a positive debit
or a positive credit, never both.

Account balances are derived from posted journal lines.
Opening balances require authorized opening journals.

## Receivables and payables

Maintain original amounts and settlement allocations.
Prevent over-allocation using transaction locks.
Reconcile subledger balances against control accounts.

Supplier invoices must not generate duplicate liabilities
when inventory receipt accruals already exist.

Future supplier, customer and payroll integrations require
verified source contracts before activation.

## Currency and tax

Use existing currency configuration.
Respect configured currency minor-unit precision.

Cross-currency journals and exchange-rate processing
remain disabled until explicitly designed and verified.

Do not invent tax rates or statutory accounting rules.
Fiscal and statutory compliance remains unverified.

## Analytics

Build incremental, rebuildable aggregates from verified
source transactions.

Use explicit company, branch, currency and date dimensions.

Do not combine monetary amounts across currencies without
an approved conversion policy.

Separate provisional order activity from recognized revenue.

Missing source data must be represented as unavailable,
not fabricated zero values.

Track aggregation checkpoints and freshness.

## Reporting

Report definitions must use approved query implementations.
Do not allow arbitrary user-supplied SQL.

Apply authorization at report execution and export retrieval.
Scope cached results by company, branch and access context.

Support bounded date ranges and pagination.

Default page size: 25.
Maximum page size: 100.

Heavy reports and exports use background jobs.
Initial export concurrency target: 2.

Export files require authorized retrieval, retention
controls and audit records.

## Security

Deny access by default.
Use separate owner, migrator, runtime and worker roles.
Do not grant unrestricted financial table writes.

Protect sensitive financial fields using column privileges.
Financial mutations remain disabled until authenticated
integration and integrity verification pass.

Reuse existing approval and audit infrastructure.

## Performance

Use bounded connection pools.
Use indexes matching actual report query patterns.
Avoid full historical scans on dashboard requests.
Use incremental aggregates and bounded background jobs.
Cache only authorized and correctly scoped results.

Validate execution plans and concurrency in consolidated
verification.

Performance targets are not yet measured.

## Dependencies

Existing organization, identity, configuration,
audit and platform schemas.

Existing selling, billing, payments, inventory and
supplier schemas.

Procurement, payroll and customer integrations remain
pending where their authoritative source tables do not
yet exist.

## Restricted implementation

Financial posting: DISABLED.
Payment settlement: DISABLED.
Stock posting: DISABLED.

Do not generate artificial financial transactions.

Initial development may implement restricted schema,
account configuration and authorized read interfaces.

## Verification gates

- Physical schema review.
- Foreign key and constraint verification.
- Transaction rollback rehearsal.
- Database role privilege verification.
- Balanced journal posting tests.
- Duplicate source event tests.
- Concurrent posting and closing tests.
- Reversal and allocation integrity tests.
- Authenticated company and branch isolation tests.
- Report reconciliation tests.
- Bounded query and export verification.
- Consolidated integration and security testing.

No production readiness claim until all required
verification gates pass.
