# Prime & Press - Module Catalog and Dependencies

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.2
- Total modules: 30
- MVP modules: 9
- Core modules: 15
- Advanced modules: 6

## 1. Scope

Prime & Press is a complete commercial restaurant
management system.

All 30 modules from the original master development
prompt remain in scope.

MVP, Core and Advanced classifications determine
implementation priority, not permanent scope removal.

No AI or machine learning features are required.

## 2. Approved module catalog

| ID | Module | Tier | Dependencies | Phase |
|---|---|---|---|---|
| 1 | Admin and System Settings | MVP | None | 2 |
| 2 | Multi-Branch and Franchise | Core | 1, 9, 25 | 9 |
| 3 | POS | MVP | 1, 4, 9, 13 | 4 |
| 4 | Table and Floor Management | MVP | 1 | 4 |
| 5 | Reservation and Banquet | Core | 1, 4, 21, 24 | 8 |
| 6 | Waiter / Captain App | MVP | 3, 4, 9 | 4 |
| 7 | QR Self-Ordering and Kiosk | Core | 3, 4, 9, 24 | 8 |
| 8 | Kitchen Display System | MVP | 3, 9 | 4 |
| 9 | Menu and Recipe Management | MVP | 1, 13 master data | 3 |
| 10 | Central Kitchen and Production | Advanced | 2, 9, 13, 16 | 9 |
| 11 | Online Ordering and Delivery | Core | 3, 9, 21, 24 | 8 |
| 12 | Call Center | Core | 3, 11, 21 | 8 |
| 13 | Inventory Management | MVP | 1; 9 and 24 for deductions | 3 |
| 14 | Procurement and Purchasing | Core | 13, 15, 23 | 6 |
| 15 | Supplier / Vendor Management | Core | 1; 23 for statements | 6 |
| 16 | Warehouse and Transfers | Core | 13, 14, 15 | 6 |
| 17 | HR and Payroll | Core | 1, 23; 18 for payroll | 7 |
| 18 | Attendance and Shift Scheduling | Core | 17 employee records | 7 |
| 19 | Employee Self-Service | Core | 17, 18 | 7 |
| 20 | Training and Compliance | Advanced | 17, 19 | 7 |
| 21 | CRM and Loyalty | Core | 1, 3, 24 | 8 |
| 22 | Feedback and Reviews | Advanced | 3, 21 | 10 |
| 23 | Finance and Accounting | Core | 13, 24 | 5 |
| 24 | Payments and Billing | MVP | 1, 3 | 4 |
| 25 | Reports and Analytics | MVP | 3, 8, 13, 24 | 5 |
| 26 | Quality, Hygiene and Safety | Advanced | 13, 17 | 10 |
| 27 | Asset and Maintenance | Advanced | 1, 14, 23 | 10 |
| 28 | Marketing and Promotions | Core | 9, 21, 24 | 8 |
| 29 | PMS Integration and Room Service | Advanced | 3, 5, 24, 30 adapter | 9 |
| 30 | Integrations and API Layer | Core | Relevant module contracts | 11 |

## 3. Module responsibilities

### Module 01 - Admin and System Settings

- User management.
- Roles and permissions.
- Company and branch configuration.
- Tax and currency settings.
- Numbering sequences.
- Audit logs.
- Backups.
- Feature flags.
- System health.

### Module 02 - Multi-Branch and Franchise

- Branch onboarding.
- Central menu and pricing.
- Branch-specific overrides.
- Consolidated branch reporting.
- Company and brand hierarchy.
- Franchise royalty tracking.

Franchise features remain in the product scope but
are inactive for the approved company-owned deployment.

### Module 03 - POS

- Dine-in, takeaway and drive-thru orders.
- Unified order processing.
- Split and merged bills.
- Discounts and authorized voids.
- Cash drawers and cashier shifts.
- Receipt printing.
- Offline operations.

### Module 04 - Table and Floor Management

- Floor plans.
- Table availability and status.
- Table merging, splitting and transfers.
- Waiter assignment.
- Waitlist management.

### Module 05 - Reservation and Banquet

- Table reservations.
- Banquet halls and event packages.
- Booking deposits.
- Hotel guest linking.
- Cancellation rules.

### Module 06 - Waiter / Captain App

- Tableside ordering.
- Item modifiers and preparation notes.
- Course firing.
- Bill requests.
- Tips.
- Table transfers.
- Local network operation.

### Module 07 - QR Self-Ordering and Kiosk

- QR menus.
- Customer self-ordering.
- Kiosk ordering.
- Call-waiter requests.
- Self-payment.
- Customer order status.

### Module 08 - Kitchen Display System

- Kitchen station routing.
- Preparation timers.
- Bump screens.
- Expo and pass screens.
- Priority and rush alerts.
- Order recall.
- Real-time status updates.
- Local network operation.

### Module 09 - Menu and Recipe Management

- Menu items and categories.
- Modifiers and combinations.
- Ingredient recipes.
- Recipe costing.
- Allergens and nutrition.
- Time-based menus.
- Availability management.
- Branch-specific pricing support.

### Module 10 - Central Kitchen and Production

- Production orders.
- Batch preparation.
- Yield tracking.
- Branch dispatch.
- Par-level preparation sheets.

### Module 11 - Online Ordering and Delivery

- Website and application orders.
- Delivery aggregator adapters.
- Rider assignment.
- Live delivery tracking.
- Delivery zones and fees.
- Delivery status management.

### Module 12 - Call Center

- Caller identification lookup.
- Customer search.
- Telephone order entry.
- Address book.
- Complaint logging.

### Module 13 - Inventory Management

- Ingredient master data.
- Stock movement ledger.
- Stock counts and adjustments.
- Wastage tracking.
- Batch and expiry tracking.
- Recipe-based stock deductions.
- Inventory valuation.

### Module 14 - Procurement and Purchasing

- Purchase requests.
- Purchase orders.
- Goods received notes.
- Purchase approvals.
- Three-way invoice matching.
- Par-level reorder suggestions.

### Module 15 - Supplier / Vendor Management

- Supplier profiles.
- Contracts and price lists.
- Supplier performance ratings.
- Payment terms.
- Vendor statements.

### Module 16 - Warehouse and Transfers

- Central warehouse inventory.
- Inter-branch stock transfers.
- Dispatch and receiving notes.
- In-transit stock.
- Supplier returns.

### Module 17 - HR and Payroll

- Employee records.
- Recruitment and onboarding.
- Employment contracts.
- Leave management.
- Fixed salary and payroll runs.
- Overtime, allowances and deductions.
- Applicable statutory deductions.
- Loans and advances.
- Performance reviews.
- Exit and final settlement.

Statutory payroll rules require jurisdiction-specific
verification before production use.

### Module 18 - Attendance and Shift Scheduling

- PIN-based attendance.
- Compatible biometric and face-device adapters.
- Staff rosters.
- Overtime rules.
- Shift swaps.
- Late arrival and absence rules.
- Working hours export to payroll.

### Module 19 - Employee Self-Service

- Payslips.
- Leave requests.
- Schedule viewing.
- Shift-swap requests.
- Training records.
- Authorized document downloads.

### Module 20 - Training and Compliance

- Training courses.
- Food safety certificates.
- Certificate expiry alerts.
- SOP checklists.
- Employee acknowledgement records.

### Module 21 - CRM and Loyalty

- Customer profiles.
- Loyalty points and tiers.
- Vouchers and coupons.
- Birthday offers.
- SMS and WhatsApp campaign adapters.
- Customer consent management.

### Module 22 - Feedback and Reviews

- Post-meal surveys.
- Complaint tickets.
- Service-level tracking.
- Rating analytics.
- Review links.

### Module 23 - Finance and Accounting

- General ledger.
- Chart of accounts.
- Accounts payable.
- Accounts receivable.
- Bank reconciliation.
- Expenses and petty cash.
- Tax reporting data.
- Budgets.
- Accounting period close.
- Double-entry accounting.

### Module 24 - Payments and Billing

- Cash and card payments.
- Extensible wallet and gift-card support.
- Split payments.
- Refunds and reversals.
- Tips.
- Invoice generation.
- Fiscal invoicing adapters.
- Daily settlement.
- Z-report and shift close.

### Module 25 - Reports and Analytics

- Sales dashboards.
- Food cost reporting.
- Labor cost reporting.
- Wastage reporting.
- Menu engineering.
- Rule-based and statistical demand estimates.
- Scheduled report delivery.

No AI or machine learning models are permitted.

### Module 26 - Quality, Hygiene and Safety

- HACCP checklists.
- Temperature logs.
- Inspections.
- Incident reports.
- Corrective actions.

### Module 27 - Asset and Maintenance

- Asset register.
- Preventive maintenance schedules.
- Repair tickets.
- Warranty tracking.
- Maintenance contract tracking.

### Module 28 - Marketing and Promotions

- Discount rules.
- Happy-hour pricing.
- Combination deals.
- Coupon codes.
- Campaign tracking.
- Usage limits.

### Module 29 - PMS Integration and Room Service

- Post-to-room charges.
- Room service orders.
- Minibar transactions.
- Guest folio synchronization.
- House-account billing.

### Module 30 - Integrations and API Layer

- Payment gateway adapters.
- Tax authority API adapters.
- Delivery aggregator adapters.
- Accounting exports.
- Biometric device adapters.
- Printer integrations.
- Hotel PMS adapters.
- Webhooks.
- Retry queues.
- Secure API key management.

## 4. Approved implementation order

| Phase | Modules | Completion gate |
|---|---|---|
| 2 | 1 | Authentication, permissions and audit |
| 3 | 13, 9, basic 15 | Stock ledger and recipe correctness |
| 4 | 4, 3, 6, 8, 24 | Complete sale and offline workflow |
| 5 | 25, 23 | Trusted reports and balanced accounts |
| 6 | 15, 14, 16 | Procurement and stock transfers |
| 7 | 17, 18, 19, 20 | Attendance and payroll reconciliation |
| 8 | 21, 28, 7, 11, 12, 5 | Customer and channel workflows |
| 9 | 2, 29, 10 | Multi-branch and hotel operations |
| 10 | 22, 26, 27 | Operational control |
| 11 | 30 | External integration verification |
| 12 | All | Security, performance and reliability |
| 13 | All | Pilot, deployment and handover |

## 5. Staged dependency resolution

### Inventory and recipes

Create ingredient master data and the inventory ledger
before recipe management.

Connect automatic stock deductions to finalized sales
during the selling and payment phase.

Stock deduction must occur exactly once per applicable
finalized sale.

### HR and attendance

Create employee records before attendance management.

Implement attendance and shift calculations before
finalizing payroll calculation rules.

### Vendor management

Create basic vendor records during Phase 3.

Complete vendor contracts, statements and procurement
integration during Phase 6.

### Integration adapters

Define relevant adapter contracts alongside modules.

Actual provider integration verification occurs
when documentation, credentials and test environments
are available.

Unverified adapters must never simulate successful
real-world financial transactions.

### Reports

Build reports incrementally from authoritative data.

Extend financial, payroll and operational reports
as their source modules become available.

## 6. Shared services

- Authentication and session management.
- Role and branch authorization.
- Audit logging.
- Money and currency calculations.
- Configurable tax calculations.
- Events and transactional outbox.
- Background jobs and scheduler.
- Notification adapters.
- Approval workflows.
- File and document storage.
- Localization.
- Search and export.
- Offline synchronization.
- Logging, metrics and observability.

Shared services must be implemented centrally.

Modules must not duplicate security or financial
calculation logic.

## 7. Unified order lifecycle

1. Receive order from an approved sales channel.
2. Authenticate or identify the authorized actor.
3. Validate branch, menu, availability and pricing.
4. Persist the order using transactional operations.
5. Route preparation items to kitchen stations.
6. Track preparation and service status.
7. Calculate authoritative bill totals.
8. Confirm payment through an authorized workflow.
9. Finalize the financial transaction.
10. Apply recipe-based stock deductions exactly once.
11. Post accounting entries through durable events.
12. Update reports using authoritative records.

Payment and preparation sequencing may vary by channel.

All channels must preserve financial and stock integrity.

## 8. Module boundary rules

- Each module owns its business responsibilities.
- Use approved service and event contracts.
- Avoid uncontrolled cross-module database writes.
- Prevent circular implementation dependencies.
- Enforce branch scope on protected operations.
- Use database constraints and transactions.
- Use idempotency for retried financial operations.
- Keep PostgreSQL as the authoritative data source.
- Redis must not be the only durable financial store.
- External integrations require explicit verification.
- Never store raw card numbers, CVV or card PINs.

## 9. Module completion gates

Each applicable module requires:

1. Detailed module specification.
2. Explicit specification approval.
3. Database schema and relationships.
4. Explicit schema approval before migrations.
5. API and event contracts.
6. Backend implementation.
7. Frontend implementation.
8. Authorization and branch isolation tests.
9. Business rule and integration tests.
10. Documentation and Git checkpoint.

A visual interface alone is not a completed module.

Advanced modules must not bypass the MVP quality gate.

## 10. Security and performance

Refer to:

- SECURITY.md
- docs/architecture/performance-strategy.md
- docs/architecture/business-requirements.md

Approved performance targets remain unchanged.

No load capacity or production security claim is
permitted without appropriate testing.

## 11. Approval record

The product owner approved:

- All 30 modules.
- Original module identifiers and priority tiers.
- Module dependency mapping.
- Staged implementation order.
- Shared services.
- Module completion gates.

This document approves the high-level design only.

Detailed specifications, schemas, API contracts,
implementation and verification remain pending.
