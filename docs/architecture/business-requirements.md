# Prime & Press - Business Requirements

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.1
- Product: Prime & Press
- Product type: Commercial Restaurant Management System
- Deadline: 15 December 2026

## 1. Business objectives

Prime & Press is a commercial restaurant management
system supporting standalone restaurants and hotel
restaurant operations.

The product must support all 30 business modules
defined in the master development prompt.

Initial operational requirements must not become
hardcoded limitations on future product capabilities.

No AI or machine learning features are required.

## 2. Ownership and branch model

- Single company ownership.
- Company-owned branches.
- Initially one operational branch.
- Multiple branches supported by architecture.
- Initially one to two POS terminals per branch.
- Branch and terminal counts must be configurable.
- Branch-specific configuration and reporting.
- Central company-level administration.
- Branch-level access control.
- No franchise ownership model currently approved.

## 3. Geography and currency

- Initial deployment country: Pakistan.
- Initial base currency: PKR.
- International-ready architecture.
- Configurable branch base currencies.
- Currency-aware monetary precision.
- Configurable currency display formats.
- Recorded exchange rates for applicable transactions.
- Historical financial records preserve original
  transaction currency and applicable exchange rate.
- Cross-currency reporting requires explicit conversion.
- Financial calculations must not use floating-point
  arithmetic for authoritative monetary amounts.

## 4. Sales channels

The product scope includes:

- Dine-in.
- Takeaway.
- Delivery.
- Online ordering.
- QR-based ordering.
- Self-service kiosks.
- Call-center ordering.
- Hotel restaurant operations.

All sales channels must use consistent server-side
pricing, tax, order and payment business rules.

## 5. Offline operations

Approved architecture:

- Central cloud server.
- Dedicated local branch server.
- Local PostgreSQL database.
- Local network communication.
- Durable synchronization queue.

Essential offline operations:

- POS order creation.
- Cash billing.
- Waiter application.
- Kitchen display system.
- Local receipt printing.
- Associated inventory movements.

Offline transactions must synchronize safely when
internet connectivity is restored.

Required safeguards:

- Unique transaction identifiers.
- Idempotent synchronization.
- Duplicate prevention.
- Device and branch authentication.
- Durable event storage.
- Conflict detection and reconciliation.
- Auditable synchronization history.
- Retry and recovery mechanisms.
- Explicit handling of failed synchronization.

External payment authorization and external delivery
services depend on provider availability.

Never mark an unconfirmed card payment as successful.

## 6. Taxation and invoicing

- Configurable tax rules.
- Jurisdiction-specific configuration.
- Inclusive and exclusive tax support.
- Tax exemptions where applicable.
- Configurable service charges.
- Invoice numbering and financial auditability.
- Historical tax values preserved on finalized sales.
- Authorized financial corrections and reversals.

Pakistan-specific tax and fiscal invoicing requirements
must be verified for the actual operating jurisdiction
before production use.

No invented tax rates or unverified compliance claims.

## 7. Payment methods

Initially approved:

- Cash.
- Card.

Product architecture must also support:

- Split payments.
- Bank transfers.
- Mobile wallets.
- Refunds.
- Payment reversals.
- Payment reconciliation.

External payment integrations require verified
provider documentation and authorized credentials.

Prime & Press must not store raw card numbers,
CVV values or card PINs.

Financial transactions require:

- Server-side total calculation.
- Transactional consistency.
- Idempotency.
- Immutable finalized financial records.
- Authorized reversal workflows.
- Audit trails.

## 8. Delivery integrations

- Internal delivery workflow.
- Configurable external delivery adapters.
- External order mapping.
- Delivery status synchronization.
- Duplicate external order prevention.
- Integration failure handling.
- Reconciliation and audit history.

No external delivery provider is currently selected.

Provider availability, API access, commercial terms
and sandbox credentials must be verified separately.

## 9. Hardware requirements

Essential hardware:

- Desktop computers.
- Laptops.
- Touchscreen POS terminals.
- Thermal receipt printers.
- Kitchen display screens.
- Waiter smartphones and tablets.

Additional supported or integration-dependent hardware:

- Cash drawers.
- Barcode scanners.
- Card payment terminals.
- Customer self-service kiosks.
- Biometric attendance devices.
- Digital weighing scales.

Actual compatibility must be verified using
supported devices and documented interfaces.

Physical hardware integration must not be marked
verified without appropriate testing.

## 10. Data migration

- New installation support.
- CSV import and export.
- Excel import and export.
- Menu and product migration.
- Inventory opening balance migration.
- Customer and staff migration where authorized.
- Validation before import.
- Duplicate detection.
- Import error reporting.
- Auditable import operations.
- Safe handling of sensitive personal information.

Migration from proprietary restaurant software
requires a separate verified data mapping.

## 11. Staff and payroll

- Initial planning assumption: 5 to 20 staff per branch.
- Staff count must remain configurable.
- Branch-specific staff assignment.
- Role-based permissions.
- Attendance and shift management.

Initial payroll model:

- Fixed monthly salary.

Extended payroll scope:

- Overtime.
- Allowances.
- Deductions.
- Attendance-based calculations.
- Configurable payroll rules.
- Payroll approval and audit history.

Actual payroll calculations must follow verified
applicable employment and taxation requirements.

## 12. Language and user interface

- Initial application language: English.
- Multilingual-ready architecture.
- White and light-grey visual theme.
- Charcoal primary buttons.
- Neutral borders.
- Subtle shadows.
- Realistic restaurant management interface.
- Centered login form.
- Prime & Press branding above login.
- Responsive layouts.
- Accessible keyboard and touch interactions.
- Semantic operational status colors.

Customer-facing and staff-facing interfaces must
remain logically separated.

## 13. Authentication and authorization

- Authentication mandatory for protected operations.
- Backend authorization on every protected request.
- Deny-by-default permissions.
- Company and branch-level access enforcement.
- Secure password hashing.
- Secure session expiration and revocation.
- Brute-force protection.
- Privileged action auditing.
- Customer access restricted to authorized resources.
- No frontend-only security enforcement.
- No fake authentication or authorization bypass.

Detailed role and permission definitions will be
approved during Step 1.3.

## 14. Inventory and accounting integrity

- Inventory movement ledger.
- Transactional stock updates.
- Recipe-based stock deductions.
- Prevent duplicate stock deductions.
- Authorized stock adjustments.
- Historical stock movement auditability.
- Double-entry accounting.
- Immutable finalized financial records.
- Authorized financial reversals.
- Consistent financial and inventory reconciliation.

Detailed business rules require approval before
module implementation.

## 15. Performance requirements

Approved engineering targets:

- Initial concurrent active users: 100.
- Growth testing target: 500 concurrent active users.
- Standard API p95 latency: 300 milliseconds or less.
- Internal order processing p95: 500 milliseconds or less.
- Unexpected server error rate: below 0.1 percent.
- Duplicate financial transactions: zero.
- Lost committed transactions: zero.
- Unauthorized data access: zero.

Planned load testing stages:

- 10 concurrent users.
- 50 concurrent users.
- 100 concurrent users.
- 250 concurrent users.
- 500 concurrent users.

Performance targets are not measured results.

Representative workload definitions, request rates,
test duration, infrastructure sizing and acceptance
criteria must be finalized before load testing.

External provider latency must be measured separately.

Avoid heavy stress testing on the development laptop.

## 16. Security requirements

Security must not be compromised for deadline pressure.

Required controls include:

- Secure authentication.
- Backend authorization.
- Input validation.
- Parameterized database operations.
- Rate limiting.
- Secure secret management.
- Financial transaction integrity.
- Audit logging.
- Backup and restoration.
- Encryption where appropriate.
- Dependency security checks.
- Offline synchronization security.
- Security regression testing.

Refer to SECURITY.md for the security policy.

## 17. Budget and external services

- Free and open-source solutions preferred.
- Paid services require explicit user approval.
- No automatic subscriptions or purchases.
- No unauthorized external service activation.
- No unverified external integration claims.
- Production hosting costs remain subject to approval.

## 18. Scope and deadline

- All 30 original business modules remain in scope.
- No silent module removal.
- Deadline: 15 December 2026.
- Planned working time: 6 hours per day.
- Development team: Solo.

The deadline is an aggressive delivery target.

Incomplete implementation, integration or verification
must be documented honestly.

Production readiness must not be claimed without
appropriate verification.

## 19. Outstanding implementation decisions

The following remain pending:

- Detailed module specifications.
- Complete role and permission matrix.
- Database schema approval.
- API contract approval.
- Offline synchronization protocol.
- Actual operating jurisdiction and tax rules.
- Payment provider selection.
- Delivery provider selection.
- Physical hardware models.
- Production hosting configuration.
- Representative performance test workload.
- Deployment and backup procedures.

## 20. Approval record

The product owner approved:

- Refined Phase 1.1 business requirements.
- Pakistan as initial deployment country.
- PKR as initial base currency.
- International-ready architecture.
- Single company-owned branches.
- Recommended performance targets.
- All refined business requirements.

Approval does not constitute implementation or
production verification of these requirements.
