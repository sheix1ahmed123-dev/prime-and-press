# Prime & Press

A commercial restaurant management system designed for
restaurant operations, point of sale, kitchen management,
inventory, finance, staff and multi-branch operations.

## Development status

Currently under active development.

The project foundation is being established.
Business modules and production deployment are not complete.

See PROJECT_STATE.md for verified progress.

## Architecture

- React and TypeScript frontend
- Express and TypeScript backend
- PostgreSQL database
- Redis-compatible development infrastructure
- Modular monolith architecture
- Planned local branch server and cloud synchronization

## Repository structure

    apps/
      api/
      web-admin/
      pos/
      customer/
      mobile/
    packages/
      shared/
      ui/
    docs/
      architecture/
      contracts/
      guides/
      modules/
      runbooks/
    infra/
    scripts/
    tests/
    .github/workflows/

## Local development prerequisites

- Windows PowerShell
- Node.js 22
- npm
- Git
- PostgreSQL
- Memurai Redis-compatible development service

The current startup script is configured for the
approved native Windows development environment.

## Environment setup

Copy the appropriate .env.example files to .env
and configure local development values.

Never commit actual environment secrets.

## Install dependencies

From the repository root:

    npm --prefix apps/api ci
    npm --prefix apps/web-admin ci

## Start development environment

From the repository root:

    powershell.exe -NoProfile -File ".\scripts\start-dev.ps1"

## Development URLs

- Admin login: http://localhost:5174/login
- Backend API: http://127.0.0.1:4000
- Health: http://127.0.0.1:4000/api/v1/health
- Readiness: http://127.0.0.1:4000/api/v1/ready

## Automated testing

    npm --prefix apps/api test
    npm --prefix apps/web-admin test

## Build validation

    npm --prefix apps/api run typecheck
    npm --prefix apps/api run build
    npm --prefix apps/web-admin run lint
    npm --prefix apps/web-admin run build

## Security

See SECURITY.md.

Do not expose credentials, tokens or sensitive
customer and financial information.

## Performance

See docs/architecture/performance-strategy.md.

Production capacity must be verified through
representative load and stress testing.

## Project tracking

PROJECT_STATE.md records approved architecture decisions,
development progress, verification evidence, known
limitations and next actions.

## Distribution

Private commercial project under development.
No open-source license has been granted.
