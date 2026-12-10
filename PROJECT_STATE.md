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
- Current phase: Phase 0 completed; Phase 1 awaiting approval
- Current step: Phase 1 entry gate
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
| 1 | Requirements and system design | Pending |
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

1. Approve Phase 0 completion and Phase 1 entry.
2. Complete Phase 1 business requirements discovery.
3. Approve system design and module implementation priorities.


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
- Phase 1 requires explicit entry approval.
