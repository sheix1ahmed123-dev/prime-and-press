# Prime & Press - Local Pilot Handover

## System overview

Prime & Press uses a React administration interface,
an Express and TypeScript API, PostgreSQL and Redis-compatible
infrastructure. The architecture supports one company with
multiple restaurant branches.

## Start the development installation

Follow docs/guides/local-installation.md.

Existing installations can use:

    powershell.exe -NoProfile -File ".\scripts\start-dev.ps1"

Administration: http://localhost:5174/login
API readiness: http://127.0.0.1:4000/api/v1/ready

Use authorized staff credentials and the matching authenticator
entry. Never reuse validation MFA keys for the main installation.

## Verified scope

- Thirteen administration workspace routes.
- Organization, catalog, inventory and restricted module interfaces.
- Isolated POS, kitchen and cash settlement validation.
- Concurrent payment protection and stock reconciliation.
- Fresh database installation with 46 migrations.
- Actual backup restoration and verification.

## Release restrictions

This checkpoint is a local development and pilot handover,
not certification of a production restaurant deployment.

Public customer ordering, offline synchronization execution,
provider-backed payments and production operational activation
require implementation and release verification.

Production hosting requires secure infrastructure, HTTPS,
independent secrets, access control verification and operational
monitoring. Do not expose development services publicly.

## Recovery

Preserve encrypted and access-controlled database backups.
Rehearse restoration in an isolated database. Never restore
over an active database merely to test recovery.

See the Phase 12 completion report for detailed evidence
and outstanding limitations.