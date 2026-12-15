# Phase 7 - HR and Workforce Architecture

## Approved module scope

Module 17: HR and Payroll.
Module 18: Attendance and Shift Management.
Module 19: Employee Self-Service.
Module 20: Training and Compliance.

Five proposed schemas and 42 logical tables.

## Existing foundations

Reuse organization.companies and organization.branches.
Reuse identity.users and existing staff authentication.
Reuse access permissions and role assignments.
Reuse audit approval requests and audit events.
Reuse configuration.currencies.
Reuse platform private file storage and registered devices.
Reuse finance journal entries for future payroll posting.

Exact referenced composite keys must be inspected before
physical foreign keys are generated.

Do not create duplicate identity, branch, approval,
document-storage or general-ledger foundations.

## Physical database conventions

UUID identifiers.
Company-scoped composite foreign keys.
Branch-scoped foreign keys for branch records.
Employee ownership bound to parent records.
BIGINT monetary minor units.
NUMERIC exact rates and quantities.
Integer attendance and leave durations in minutes.
TIMESTAMPTZ for actual events.
DATE for payroll and branch business dates.
Explicit timezone conversion for shift schedules.
Optimistic version columns for mutable records.
Append-only event and history tables.
Bounded pagination and indexed access paths.

## HR business rules

HR001: Employee number is unique within company.
HR002: Staff identity maps to at most one employee per company.
HR003: Employee creation does not grant login or permissions.
HR004: Department hierarchy cannot contain cycles.
HR005: Designation must reference the correct department.
HR006: Assignments must reference same-company employees.
HR007: Branch assignment periods must be valid.
HR008: Manager hierarchy must prevent self-reference and cycles.
HR009: Approved contracts cannot be silently rewritten.
HR010: Employment status changes create immutable history.
HR011: Termination must trigger a verified access-revocation workflow.
HR012: Employee documents require private storage authorization.

## Payroll business rules

PAYR001: Salary structures are effective-dated.
PAYR002: Approved salary periods cannot overlap.
PAYR003: Monetary amounts use exact minor units.
PAYR004: Salary rates use exact decimal arithmetic.
PAYR005: Salary currency must match the approved payroll context.
PAYR006: Earnings and deductions are explicitly classified.
PAYR007: Tax and statutory deductions require verified configuration.
PAYR008: Payroll periods cannot overlap within a calendar.
PAYR009: Regular payroll cannot duplicate an employee-period payment.
PAYR010: Payroll input snapshots preserve calculation evidence.
PAYR011: Gross pay equals approved earning components.
PAYR012: Net pay equals gross less approved deductions.
PAYR013: Negative net pay requires a separately approved policy.
PAYR014: Overtime uses approved attendance evidence.
PAYR015: Leave deductions use approved leave and salary policies.
PAYR016: Payroll adjustments require authorized approval.
PAYR017: Approval binds the exact payroll version and payload.
PAYR018: Approved payroll snapshots are immutable.
PAYR019: Corrections require controlled reversal or adjustment.
PAYR020: Payslips are private and employee-owned.
PAYR021: Disbursement requires confirmed external payment evidence.
PAYR022: Financial posting uses durable unique source-event keys.
PAYR023: Payroll posting and disbursement remain disabled.
PAYR024: Salary and payroll permissions are separated from general HR.

## Attendance and shift business rules

ATT001: Shift templates use explicit local start and end times.
ATT002: Overnight shifts use an explicit day offset.
ATT003: Actual shift intervals use UTC timestamps.
ATT004: Active employee shift intervals cannot overlap.
ATT005: Clock events are immutable.
ATT006: Duplicate device or client events cannot create attendance twice.
ATT007: Clock-out cannot precede clock-in.
ATT008: Break intervals must remain within attendance.
ATT009: Break intervals cannot overlap.
ATT010: Worked duration cannot be negative.
ATT011: Attendance corrections preserve original event evidence.
ATT012: Correction approval binds the exact proposed timestamps.
ATT013: Approved overtime cannot exceed verified eligible duration.
ATT014: Leave entitlements are configurable.
ATT015: Approved leave intervals cannot overlap.
ATT016: Leave balances derive from immutable ledger entries.
ATT017: Leave deductions must be idempotent.
ATT018: Biometric adapters store no raw biometric templates.
ATT019: Unverified device events cannot become trusted attendance.
ATT020: Offline events retain original and received timestamps.

## Employee self-service business rules

ESS001: Employee identity derives from the authenticated session.
ESS002: Employee ID supplied by a client is never ownership proof.
ESS003: Employees can access only their authorized personal records.
ESS004: Employees cannot directly modify salary or permissions.
ESS005: Profile changes use a strict field allowlist.
ESS006: Requests and decisions retain immutable history.
ESS007: Document acknowledgement binds the exact version.
ESS008: Private documents require authorization on every retrieval.

## Training and compliance business rules

TRN001: Course versions preserve published training content.
TRN002: Assignments reference exact course versions.
TRN003: Assessment scores must remain within valid bounds.
TRN004: Attempt numbers are unique within assignments.
TRN005: Completion requires verified assessment evidence.
TRN006: Certificates reference the correct employee and completion.
TRN007: Certificate expiry must follow issuance.
TRN008: Compliance requirements are configurable and versioned.
TRN009: Expired certification cannot imply current compliance.
TRN010: Missing evidence must not be represented as compliance.

## Cross-cutting security rules

SEC701: Deny by default.
SEC702: Separate HR, compensation, payroll and self-service permissions.
SEC703: Enforce company, branch and employee ownership scope.
SEC704: Privileged access requires existing MFA policy.
SEC705: Approval requester cannot approve their own request.
SEC706: Revalidate permissions inside sensitive write transactions.
SEC707: Use parameterized SQL and strict request schemas.
SEC708: Never log salaries, private documents or biometric secrets.
SEC709: Private document access must be audited.
SEC710: Runtime roles receive explicit column-level privileges.
SEC711: Use stable locking order and bounded transactions.
SEC712: Use durable idempotency and exact payload fingerprints.
SEC713: Audit and outbox events commit with business changes.
SEC714: Unverified posting and external integrations remain blocked.
SEC715: No AI, fabricated attendance, salary or compliance records.

## Physical design requirements

Composite keys must bind employee, company and branch where
appropriate, including child payroll lines and attendance records.

Use database-level interval protection for approved salary
structures, shifts and leave. Select exclusion constraints or
transactional locking after checking available extensions.

Payroll regular-run uniqueness must work across branches.
Do not rely only on unique employee IDs inside individual runs.

Historical salary records must not be exposed through generic
employee-directory APIs.

Employee self-service must use dedicated ownership-bound APIs.
Do not expose it through a generic company-wide record reader.

Payroll posting events must bind the correct finance journal
company, branch and currency.

Approval execution must bind exact resource identity, version,
payload digest and approved action.

Private document metadata must not expose storage credentials,
unrestricted download URLs or encryption secrets.

## Physical schema refinements to resolve

Normalized payroll calendars and employee-period claims.
Payroll policy and calculation-rule version snapshots.
Employee compensation and statutory configuration history.
Leave allocation and correction evidence.
Training assessment questions and verified scoring evidence.
Employee bank and payment destination handling through a
separately protected design.

Additional normalized tables may be necessary.

## Consolidated verification plan

1. Existing migration checksums remain unchanged.
2. Composite foreign keys reject cross-company references.
3. Branch-bound records reject incorrect branch references.
4. Employee-owned records reject mismatched employee parents.
5. Duplicate regular payroll claims are rejected.
6. Salary effective-period overlaps are rejected.
7. Overlapping active shifts are rejected.
8. Duplicate attendance events are rejected.
9. Invalid attendance and break intervals are rejected.
10. Approved leave overlaps are rejected.
11. Duplicate leave ledger deductions are rejected.
12. Approved payroll records cannot be silently modified.
13. Unauthorized compensation access is rejected.
14. Cross-employee self-service access is rejected.
15. Invalid certificate dates and scores are rejected.
16. Runtime roles cannot execute unverified posting.
17. Migration rollback restores the original database baseline.
18. Exact payroll arithmetic and overflow checks pass.
19. Overnight shift and timezone calculations pass.
20. Concurrent payroll and attendance operations remain safe.

These are planned verification scenarios, not executed tests.

## Implementation status

Specification: APPROVED.
Logical schema: PROPOSED.
Physical schema: PENDING.
Permanent migration 035: NOT APPLIED.

Payroll posting: DISABLED.
Salary disbursement: DISABLED.
Biometric integration: NOT VERIFIED.
Statutory payroll compliance: NOT VERIFIED.

All previous module completion gates remain open where pending.
