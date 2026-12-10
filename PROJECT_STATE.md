# Prime & Press - Project State

## Project overview

- Product: Prime & Press
- Type: Commercial Restaurant Management System
- Development mode: CHAT_ONLY
- Development team: Solo
- Submission deadline: 15 December 2026
- Planned development time: 6 hours per day
- Total phases: 14 (Phase 0 through Phase 13)
- Total business modules: 30
- Business modules completed: 0
- AI/ML features: Not included

## Current progress

- Last updated: 10 December 2026
- Current phase: Phase 1 completed; Phase 2 awaiting entry approval
- Current step: Phase 2 entry gate
- Completed Phase 0 steps: 8 of 8
- Phase 0 progress: 100%
- Completed phases: 1 of 14

## Phase 0 checklist

- [x] 0.1 Environment and hardware verification
- [x] 0.2 Project folder and Git repository setup
- [x] 0.3 Architecture confirmation
- [x] 0.4 PostgreSQL and Redis configuration
- [x] 0.5 Backend foundation
- [x] 0.6 Frontend foundation
- [x] 0.7 Testing, CI and security
- [x] 0.8 Final verification and Git commit

### Step 0.8 breakdown

- [x] 0.8.1 Unified startup command
- [x] 0.8.2 Project state and documentation
- [x] 0.8.3 Final verification and first Git commit

## Development roadmap

| Phase | Scope | Status |
|---|---|---|
| 0 | Environment and foundations | Complete |
| 1 | Requirements and system design | Complete |
| 2 | Platform core and authentication | Pending |
| 3 | Menu and inventory | Pending |
| 4 | Selling core and offline operations | Pending |
| 5 | Reporting and finance | Pending |
| 6 | Supply chain | Pending |
| 7 | Staff and workforce management | Pending |
| 8 | Customers and sales channels | Pending |
| 9 | Multi-branch and hotel operations | Pending |
| 10 | Operational control modules | Pending |
| 11 | External integrations | Pending |
| 12 | Security, performance and hardening | Pending |
| 13 | Pilot, deployment and handover | Pending |

## Approved architecture decisions

- Architecture: Modular monolith
- Tenancy: Single company with multiple branches
- Offline strategy: Dedicated local branch server
- Central deployment: Cloud
- Local development infrastructure: Native Windows services
- API architecture: REST with versioned endpoints
- API prefix: /api/v1
- Authoritative database: PostgreSQL
- Operational cache and coordination: Redis
- Application timestamps: UTC
- Business reporting: Branch-specific business dates

## Technology stack

### Installed and configured

- Node.js 22
- Express
- TypeScript
- PostgreSQL 19 native development
- Memurai Redis-compatible development service
- React
- Vite
- Tailwind CSS
- React Router
- Lucide React
- Zod
- Pino
- Helmet
- Vitest
- Supertest
- React Testing Library
- ESLint
- Git

### Approved but not yet implemented

- Prisma ORM
- Argon2id password hashing
- Secure authentication and session management
- Role-based access control
- Socket.IO
- BullMQ
- IndexedDB
- Progressive Web App features
- OpenAPI documentation
- Playwright end-to-end testing

## Frontend design requirements

- White and light-grey visual theme.
- Charcoal primary buttons.
- Neutral borders and subtle shadows.
- No dominant blue theme.
- Realistic restaurant management interface.
- Food images where appropriate.
- Responsive desktop, tablet and mobile layouts.
- Centered login screen.
- Prime & Press branding above the login form.
- No split-screen login layout.
- Semantic status colors for operational information.
- Accessible keyboard and touch interactions.

## Authentication and access requirements

- Authentication is mandatory for protected modules.
- Customers must not access administrative interfaces.
- Customer portal must remain separate from staff operations.
- Backend must enforce role and branch permissions.
- No fake login or authentication bypass.
- No plaintext passwords.
- No hardcoded production credentials.
- Login currently provides interface only.
- Actual authentication is pending Phase 2.

## Financial and inventory integrity

- Use fixed-precision or integer monetary representations.
- Calculate authoritative financial totals on the server.
- Protect financial operations using idempotency.
- Preserve immutable paid transaction records.
- Use authorized reversals for financial corrections.
- Maintain inventory movement ledgers.
- Prevent duplicate recipe-based inventory deductions.
- Use transactional double-entry accounting.
- Never invent tax rules or payment provider behavior.

## Security and performance requirements

Security and financial integrity must not be compromised
because of deadline pressure.

Refer to:

- SECURITY.md
- docs/architecture/performance-strategy.md

Production load capacity must be measured using representative
workloads and deployment infrastructure.

No production security or scalability claims without evidence.

## Approved module specifications

None yet.

Module specifications require explicit approval before
implementation.

## Approved database schemas

None yet.

Database schemas require approval before migrations.

## API contracts

Implemented foundation endpoints:

- GET /api/v1/health
- GET /api/v1/ready

Business module API contracts: Pending.

## Verification evidence

| Check | Status |
|---|---|
| Native PostgreSQL connection | VERIFIED |
| Native Redis connection | VERIFIED |
| PostgreSQL transaction test | VERIFIED |
| Redis functional operations | VERIFIED |
| Backend health endpoint | VERIFIED |
| Backend readiness endpoint | VERIFIED |
| Backend automated tests | 16/16 passed |
| Frontend automated tests | 15/15 passed |
| Total automated tests | 31/31 passed |
| Backend TypeScript build | PASS |
| Frontend production build | PASS |
| Frontend ESLint | PASS |
| Backend dependency audit | 0 reported vulnerabilities |
| Frontend dependency audit | 0 reported vulnerabilities |
| Environment file exclusion | VERIFIED |
| Unified startup script | VERIFIED |
| GitHub Actions local configuration | VERIFIED |
| GitHub-hosted CI execution | NOT VERIFIED |
| Docker Compose execution | NOT VERIFIED |
| Production authentication | NOT IMPLEMENTED |
| External integrations | NOT IMPLEMENTED |
| Offline synchronization | NOT IMPLEMENTED |
| Production load capacity | NOT VERIFIED |
| Production security | NOT VERIFIED |
| Backup restoration | NOT VERIFIED |

## Development environment

- OS: Windows 11
- CPU: Intel Core i5-1240P
- Total RAM: 15.64 GB
- Dedicated GPU: None
- Latest observed available RAM: 4.14 GB
- Latest verified free disk space: 206.78 GB

## Development ports

| Service | Port |
|---|---|
| Backend API | 4000 |
| Admin frontend | 5174 |
| POS and KDS (reserved) | 5175 |
| Mobile frontend (reserved) | 5176 |
| Customer frontend (reserved) | 5177 |
| Native PostgreSQL | 5432 |
| Native Redis | 6379 |
| Docker PostgreSQL (reserved) | 5433 |
| Docker Redis (reserved) | 6380 |

Port 5173 is reserved for an unrelated Portfolio project.

## Repository status

- Local Git repository: Initialized
- Branch: main
- First commit: Phase 0 foundation checkpoint
- GitHub remote: Not configured
- Production deployment: Not configured

## Known limitations and risks

- Docker and WSL2 are not available for current development.
- Native PostgreSQL 19 and CI PostgreSQL 18 compatibility
  requires further verification.
- Memurai is approved for local development only.
- Production Redis infrastructure remains pending.
- GitHub CI execution has not been verified.
- Production API bundle isolation verified; cloud routing remains pending.
- Backend linting and dedicated secret scanning remain pending.
- CI actions require reviewed commit SHA pinning.
- Development secrets must be protected from cloud synchronization.
- Production database runtime and migration privileges
  must be separated.
- Offline synchronization introduces additional complexity.
- Deadline is aggressive for all 30 commercial modules.
- Incomplete modules must never be reported as complete.

## Open questions

Phase 1 must establish:

- Restaurant type and operating model.
- Branches and terminal counts.
- Country, currency and taxation.
- Order channels and payment methods.
- Restaurant hardware requirements.
- Staff roles and payroll rules.
- Delivery and external integration requirements.
- Offline operation and reconciliation rules.
- Expected concurrency and production capacity.
- Hosting budget and deployment requirements.

## Development rules

- Follow the master development prompt.
- Work one approved step at a time.
- Do not silently remove business modules.
- Do not expose secrets in chat or Git.
- Verify actual command outputs before approving work.
- Distinguish implemented, tested and planned features.
- Update this file after every approved development step.
- Never claim production readiness without evidence.

## Next three actions

1. Complete module requirements and dependency mapping.
2. Design user roles and permission matrix.
3. Design database architecture and business rules.


## Phase 0 final verification

- Backend tests: 16/16 passed.
- Frontend tests: 15/15 passed.
- Total automated tests: 31/31 passed.
- Backend and frontend builds: PASS.
- Frontend ESLint: PASS.
- Dependency audits: 0 reported vulnerabilities.
- Production bundle isolation: PASS.
- Sensitive staged file check: PASS.
- Basic secret pattern check: PASS.
- Unified startup command: PASS.
- Project documentation: PASS.
- GitHub-hosted CI execution: NOT VERIFIED.
- Docker Compose execution: NOT VERIFIED.
- Production security and load capacity: NOT VERIFIED.
- Phase 1 entry approved by product owner.


## Phase 1 progress

- Phase 1 entry: APPROVED
- Business requirements: APPROVED
- Completed steps: 6 of 6
- Phase progress: 100%

### Phase 1 checklist

- [x] 1.1 Business requirements discovery
- [x] 1.2 Module requirements and dependencies
- [x] 1.3 User roles and permissions
- [x] 1.4 Database architecture and business rules
- [x] 1.5 API and offline synchronization design
- [x] 1.6 Development schedule and design approval

### Approved business requirements

Source of truth:

docs/architecture/business-requirements.md

- Standalone and hotel restaurant support.
- Single company-owned branches.
- Initially one branch and one to two POS terminals.
- Pakistan initial deployment.
- PKR initial base currency.
- International multi-currency architecture.
- All sales channels.
- Offline POS, billing, waiter application and KDS.
- Configurable jurisdiction-specific taxation.
- Cash and card initially.
- Configurable delivery integration adapters.
- CSV and Excel migration support.
- Initially 5 to 20 staff per branch.
- Fixed salary initially with extensible payroll.
- English with multilingual-ready architecture.
- Paid services require approval.
- Initial concurrency target: 100 active users.
- Growth testing target: 500 active users.

### Performance targets

- Standard API p95: <= 300 ms.
- Internal order processing p95: <= 500 ms.
- Unexpected server error rate: below 0.1 percent.
- Duplicate financial transactions: zero.
- Lost committed transactions: zero.
- Unauthorized access: zero.

These are approved targets, not measured results.

### Outstanding external decisions

- Applicable tax and fiscal invoicing rules.
- Payment and delivery provider selection.
- Hardware compatibility.
- Production hosting and capacity.
- External integration verification.

### Next three actions

1. Complete Step 1.3 user roles and permissions.
2. Complete Step 1.4 database architecture.
3. Complete Step 1.5 API and offline synchronization.


## Phase 1.2 approval record

- Approved: 10 December 2026
- Module catalog: APPROVED
- Dependency mapping: APPROVED
- Implementation order: APPROVED
- Shared services: APPROVED
- Total modules mapped: 30 of 30
- MVP modules: 9
- Core modules: 15
- Advanced modules: 6
- Business modules implemented: 0 of 30

Source of truth:

docs/architecture/module-dependencies.md

All original modules remain in scope.

Detailed module specifications and schemas require
individual approval before implementation.

No business module implementation or external
integration verification was performed in this step.

### Next three actions

1. Complete Step 1.3 user roles and permissions.
2. Complete Step 1.4 database architecture and business rules.
3. Complete Step 1.5 API and offline synchronization design.


## Phase 1.3 approval record

- Approved: 10 December 2026
- Default roles: 21
- Granular RBAC: APPROVED
- Branch-level permissions: APPROVED
- Customer access separation: APPROVED
- Authentication security: APPROVED
- Sensitive operation approvals: APPROVED
- Default authorization: DENY

Source of truth:

docs/architecture/roles-and-permissions.md

### Approved security architecture

- Configurable staff roles.
- Resource-level permissions.
- Company and branch isolation.
- Separate customer authentication domain.
- Argon2id password hashing.
- Short-lived JWT access tokens.
- Rotating and revocable refresh sessions.
- Secure HttpOnly browser cookies.
- CSRF protection.
- Login rate limiting.
- Privileged production account MFA.
- Independent sensitive operation approvals.
- Branch-scoped offline authorization.
- Protected audit records.

### Implementation status

- Authentication implementation: PENDING
- Authorization implementation: PENDING
- Security regression tests: PENDING
- Production security verification: NOT VERIFIED

The 12 mandatory security test categories are planned.

Detailed permission assignments, token lifetimes,
approval thresholds and offline authorization rules
remain subject to implementation approval.

### Next three actions

1. Complete Step 1.4 database architecture and business rules.
2. Complete Step 1.5 API and offline synchronization design.
3. Complete Step 1.6 development schedule and design approval.


## Phase 1.4 approval record

- Approved: 10 December 2026
- Database architecture: APPROVED
- Module entity outlines: 30 of 30
- Business rules: APPROVED
- Individual module schemas approved: 0 of 30
- Business modules implemented: 0 of 30

### Source of truth

- docs/architecture/database-design.md
- docs/architecture/business-rules.md

### Approved database decisions

- PostgreSQL modular relational architecture.
- Prisma ORM.
- UUID primary identifiers.
- Integer monetary minor units.
- Fixed-precision quantities and unit costs.
- UTC timestamps.
- Configurable branch timezone.
- Weighted average inventory valuation.
- Half-up currency-aware rounding.
- Configurable 4 AM business-day cutoff.
- Negative-stock warning and audit.
- Append-only inventory ledger.
- Immutable finalized financial records.
- Double-entry accounting.
- Transactional outbox and inbox.
- Concurrency-safe transactions.
- Idempotent financial operations.
- Restricted production database roles.

### Outstanding verification

- Applicable tax and fiscal regulations.
- Statutory payroll requirements.
- Negative-stock valuation reconciliation.
- Detailed rounding boundaries.
- Individual module specifications.
- Individual module schemas.
- Offline conflict resolution.
- Database performance benchmarks.
- Production security verification.

No database migration was executed in Step 1.4.

### Next three actions

1. Complete Step 1.5 API and offline synchronization design.
2. Complete Step 1.6 development schedule and design approval.
3. Obtain Phase 2 entry approval and begin Module 1 specification.


## Phase 1.5 approval record

- Approved: 10 December 2026
- API architecture: APPROVED
- Offline synchronization architecture: APPROVED
- Event contracts: APPROVED
- Conflict resolution: APPROVED
- Real-time communication: APPROVED
- Security policies: APPROVED
- Retry strategy: APPROVED
- Offline and concurrency test scenarios: 18
- Offline and concurrency tests executed: 0

### Source of truth

- docs/architecture/api-design.md
- docs/architecture/offline-sync-design.md

### Approved architecture decisions

- Versioned REST API under /api/v1.
- OpenAPI and Swagger documentation.
- Zod request validation.
- BigInt-safe monetary serialization.
- Granular RBAC and branch scope enforcement.
- Socket.IO real-time communication.
- BullMQ background jobs.
- Durable PostgreSQL transactional outbox.
- Idempotent synchronization inbox.
- Local branch server write authority.
- Central versioned configuration.
- Controlled conflict resolution.
- Exponential retry backoff with jitter.
- Mutual TLS branch synchronization.
- Registered branch devices.
- 15-minute access tokens.
- Maximum 7-day refresh sessions.
- Maximum 12-hour offline authorization.
- Restricted sensitive offline operations.
- Durable synchronization acknowledgements.

### Implementation status

- Business rules documented: 141
- Module entity outlines: 30 of 30
- Individual module schemas approved: 0 of 30
- Business modules implemented: 0 of 30
- Authentication implementation: PENDING
- Offline synchronization implementation: PENDING
- Real-time implementation: PENDING
- Production load testing: NOT VERIFIED
- Production security verification: NOT VERIFIED
- Offline fiscal requirements: NOT VERIFIED
- Branch server recovery: NOT VERIFIED

No new packages, database migrations or
business endpoints were created in Step 1.5.

### Next three actions

1. Complete Step 1.6 development schedule and design approval.
2. Verify and commit Phase 1 documentation.
3. Obtain Phase 2 entry approval and begin Module 1 specification.


## Phase 1 completion record

- Completion date: 10 December 2026
- Phase 0: COMPLETE
- Phase 1: COMPLETE
- Phase 1 steps completed: 6 of 6
- Phase 1 progress: 100%
- Overall phases completed: 2 of 14
- Remaining phases: 12
- Current gate: Phase 2 entry approval

### Final design verification

- Architecture documents: 8 of 8 verified.
- Module responsibilities: 30 of 30 documented.
- Module entity outlines: 30 of 30 verified.
- Default user roles: 21 approved.
- Business rules: 141 of 141 verified.
- Offline test scenarios: 18 of 18 documented.
- Duplicate business rule identifiers: 0.
- Duplicate module identifiers: 0.
- Development roadmap: APPROVED.
- Foundation regression: PASS.
- Production bundle isolation: PASS.

### Implementation status

- Individual module specifications approved: 0 of 30.
- Individual module schemas approved: 0 of 30.
- Business modules implemented: 0 of 30.
- Actual offline tests executed: 0 of 18.
- Production security: NOT VERIFIED.
- Production performance: NOT VERIFIED.
- External integrations: NOT VERIFIED.
- Production deployment: NOT VERIFIED.

### Approved development constraints

- All 30 modules remain in scope.
- Specification approval is mandatory.
- Schema approval is mandatory.
- Security controls cannot be bypassed.
- Financial and inventory integrity is mandatory.
- Actual verification results must be recorded.
- Deadline: 15 December 2026.
- Accelerated schedule is not a production guarantee.

### Phase 1 checkpoint

Commit message:

Complete Phase 1: requirements and system architecture

### Next three actions

1. Obtain Phase 2 entry approval.
2. Prepare and approve Module 1 specification.
3. Prepare and approve Module 1 database schema.
