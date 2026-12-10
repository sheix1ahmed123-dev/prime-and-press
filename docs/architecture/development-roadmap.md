# Prime & Press - Development Roadmap

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.6
- Product: Prime & Press
- Product type: Commercial restaurant management system
- Developer: Solo
- Working mode: CHAT_ONLY
- Daily development time: 6 hours
- Submission deadline: 15 December 2026

## 1. Product scope

All 30 modules remain in scope:

- MVP modules: 9
- Core modules: 15
- Advanced modules: 6

The product supports restaurant and hotel operations.

Initial deployment:

- Pakistan.
- PKR.
- International-ready architecture.
- Single company-owned branch.
- One to two POS terminals.
- Expandable multi-branch architecture.
- Central cloud deployment.
- Local branch server for offline operations.

No AI or machine learning features are required.

No module may be silently removed from scope.

## 2. Approved architecture

- Modular monolith.
- Node.js and Express.
- TypeScript.
- React and Vite.
- Tailwind CSS.
- PostgreSQL.
- Prisma ORM.
- Redis-compatible infrastructure.
- BullMQ.
- Socket.IO.
- REST API under /api/v1.
- OpenAPI documentation.
- Responsive PWA interfaces.
- Granular RBAC.
- Branch-scoped authorization.
- Separate customer and staff access.
- Local branch server synchronization.
- Transactional outbox and inbox.
- Ledger-based inventory.
- Double-entry accounting.

Existing Phase 0 foundation must be preserved.

## 3. Development phases

| Phase | Responsibility |
|---|---|
| 0 | Environment and foundations |
| 1 | Requirements and system design |
| 2 | Platform core |
| 3 | Menu, recipes and inventory |
| 4 | POS, tables, waiter, KDS and payments |
| 5 | Reports, finance and accounting |
| 6 | Procurement, suppliers and warehouse |
| 7 | HR, payroll, attendance and training |
| 8 | Customers, ordering and sales channels |
| 9 | Multi-branch, hotel and central kitchen |
| 10 | Feedback, quality and maintenance |
| 11 | External integrations and API layer |
| 12 | Security, performance and hardening |
| 13 | Pilot, deployment and handover |

## 4. Module implementation order

Phase 2:

- Module 1: Admin and System Settings.

Phase 3:

- Module 13: Inventory Management.
- Module 9: Menu and Recipe Management.
- Module 15: Basic supplier functionality.

Phase 4:

- Module 4: Table and Floor Management.
- Module 3: POS.
- Module 6: Waiter / Captain App.
- Module 8: Kitchen Display System.
- Module 24: Payments and Billing.

Phase 5:

- Module 25: Reports and Analytics.
- Module 23: Finance and Accounting.

Phase 6:

- Module 15: Complete Supplier / Vendor Management.
- Module 14: Procurement and Purchasing.
- Module 16: Warehouse and Transfers.

Phase 7:

- Module 17: HR and Payroll.
- Module 18: Attendance and Shift Scheduling.
- Module 19: Employee Self-Service.
- Module 20: Training and Compliance.

Phase 8:

- Module 21: CRM and Loyalty.
- Module 28: Marketing and Promotions.
- Module 7: QR Self-Ordering and Kiosk.
- Module 11: Online Ordering and Delivery.
- Module 12: Call Center.
- Module 5: Reservation and Banquet.

Phase 9:

- Module 2: Multi-Branch and Franchise.
- Module 29: PMS Integration and Room Service.
- Module 10: Central Kitchen and Production.

Phase 10:

- Module 22: Feedback and Reviews.
- Module 26: Quality, Hygiene and Safety.
- Module 27: Asset and Maintenance.

Phase 11:

- Module 30: Integrations and API Layer.

Phase 12:

- Cross-module security verification.
- Performance and concurrency testing.
- Offline synchronization verification.
- Backup and restore verification.
- Production hardening.

Phase 13:

- Pilot deployment.
- Operational acceptance testing.
- Deployment documentation.
- Handover.

Staged dependencies must follow the approved
module-dependencies.md document.

Security and testing are continuous activities,
not tasks postponed entirely until Phase 12.

## 5. Accelerated development schedule

| Date | Target |
|---|---|
| 10 December | Complete design and begin platform core |
| 11 December | Menu, recipes and inventory |
| 12 December | POS, waiter, tables, KDS and billing |
| 13 December | Finance, procurement, HR and customer modules |
| 14 December | Remaining modules, integrations and verification |
| 15 December | Submission and handover |

Maximum estimated development time before
submission day: 30 hours, assuming all five
six-hour working sessions remain available.

Actual remaining time may be lower.

This is an accelerated target schedule,
not a guaranteed production completion schedule.

The available time is insufficient to confidently
guarantee implementation and commercial verification
of all 30 modules.

Prioritize complete and verified dependency chains.

Do not claim incomplete modules are complete.

Do not remove modules without explicit approval.

## 6. Mandatory module development gates

Every module requires:

1. Detailed module specification.
2. Explicit specification approval.
3. Database schema design.
4. Explicit schema approval.
5. Approved database migrations.
6. Backend implementation.
7. Frontend implementation.
8. Integration and automated testing.
9. Security and business-rule verification.
10. Documentation and Git checkpoint.

Related files may be implemented in batches.

Independent specification and schema approvals
must not be skipped.

No module is complete merely because its
frontend interface exists.

## 7. Frontend design standards

- White primary background: #FFFFFF.
- Secondary background: #F7F7F5.
- Borders: #E2E2E2.
- Secondary buttons: #E9E9E7.
- Primary buttons: #363636.
- Primary text: #202020.
- Success: #398054.
- Warning: #C28A30.
- Danger: #B94A48.

Requirements:

- Realistic restaurant-oriented interfaces.
- Consistent typography and spacing.
- Responsive layouts.
- Accessible controls.
- Centered login form below product branding.
- Role-aware navigation.
- Separate customer portal.
- Touch-friendly POS and kitchen controls.
- Meaningful operational status indicators.
- No fabricated production dashboard data.
- No unauthorized dashboard access.

## 8. Non-negotiable release requirements

- Secure authentication.
- Revocable sessions.
- Granular backend-enforced RBAC.
- Branch isolation.
- Customer and staff access separation.
- Accurate monetary calculations.
- Immutable finalized financial records.
- Balanced accounting entries.
- Append-only inventory ledger.
- Idempotent payments and stock deductions.
- Concurrency-safe financial transactions.
- Durable offline synchronization.
- Secure credential management.
- Automated business-rule tests.
- Automated authorization tests.
- Backup and restore verification.
- Representative load testing.
- Verified external integration behaviour.

Deadline pressure must not justify bypassing
security or financial integrity controls.

## 9. Performance targets

- Initial concurrent users: 100.
- Growth testing target: 500.
- Standard API p95: <= 300 ms.
- Internal order processing p95: <= 500 ms.
- Unexpected server errors: < 0.1%.
- Duplicate financial transactions: 0.
- Lost committed transactions: 0.
- Unauthorized data access: 0.

These are approved targets, not measured results.

## 10. Development environment strategy

- Native PostgreSQL and Redis-compatible service.
- Avoid unnecessary Docker installation locally.
- Install dependencies only when required.
- Keep unnecessary development servers stopped.
- Use bounded test worker concurrency.
- Check available RAM before intensive operations.
- Do not interfere with unrelated projects.
- Keep credentials outside tracked files.
- Use free and open-source tools where practical.
- Obtain approval before paid services.

## 11. Approved design documents

- docs/architecture/business-requirements.md
- docs/architecture/module-dependencies.md
- docs/architecture/roles-and-permissions.md
- docs/architecture/database-design.md
- docs/architecture/business-rules.md
- docs/architecture/api-design.md
- docs/architecture/offline-sync-design.md
- docs/architecture/development-roadmap.md

Supporting documents:

- SECURITY.md
- docs/architecture/performance-strategy.md
- PROJECT_STATE.md
- README.md

## 12. Implementation status at design completion

- Module responsibilities outlined: 30 of 30.
- Module entity outlines: 30 of 30.
- Default roles approved: 21.
- Business rules documented: 141.
- Offline test scenarios documented: 18.
- Individual module specifications approved: 0.
- Individual module schemas approved: 0.
- Business modules implemented: 0.
- Actual offline tests executed: 0.
- Previously passed foundation tests: 31.

Design approval is not implementation approval.

## 13. Outstanding verification

- Production authentication and authorization.
- Applicable Pakistan tax and fiscal regulations.
- Statutory payroll requirements.
- Actual payment provider behaviour.
- External delivery and hotel integrations.
- Physical hardware compatibility.
- Offline synchronization.
- Local branch server recovery.
- Production certificate management.
- Production database access restrictions.
- Backup and restore execution.
- Production security testing.
- Representative load testing.
- GitHub-hosted CI execution.
- Docker Compose execution.
- Production deployment.

These items remain PENDING or NOT VERIFIED.

## 14. Progress reporting

After each implementation step, report:

- Current phase and step.
- Completed and remaining steps.
- Files created or changed.
- Commands executed by the developer.
- Actual verification results.
- Passed and failed tests.
- Approved and pending specifications.
- Approved and pending schemas.
- Completed and incomplete modules.
- Outstanding security and integration risks.
- Next three actions.

Never invent execution results.

## 15. Approval record

The product owner approved:

- Complete system design.
- Development schedule.
- Accelerated implementation workflow.
- All 30 modules remaining in scope.
- Mandatory specification approvals.
- Mandatory schema approvals.
- Non-negotiable security requirements.
- Non-negotiable performance requirements.

Phase 2 begins with Module 1 specification
after Phase 1 verification and entry approval.
