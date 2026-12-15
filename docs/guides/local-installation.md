# Prime & Press local installation

## Prerequisites

- Windows PowerShell 5.1
- Node.js 22 and npm
- PostgreSQL 19
- Redis-compatible Memurai service
- Provisioned prime_and_press database
- Required least-privilege PostgreSQL roles
- Configured API and frontend .env files

Never commit passwords, authentication keys or recovery codes.

## Installation plan

From the repository root:

```powershell
.\scripts\install-local.ps1 -Mode Plan -Port 55432
```

Plan mode validates migration files without executing migrations.

## Fresh local database installation

Use only an empty, correctly provisioned database.

```powershell
.\scripts\install-local.ps1 -Mode Apply -Port 5432 -InitializeDatabase -BootstrapAdmin -StartApplication
```

The command installs the initial 15 migrations, applies the organization
seed, installs migrations 016-046, verifies the registry, installs
dependencies, builds both applications, creates the first administrator
with MFA, and starts the local application.

Administrator bootstrap requires interactive password and TOTP enrollment.

Database provisioning and environment configuration remain prerequisites.

Do not run InitializeDatabase against an existing application database.
If installation fails after a migration commits, stop and inspect the
registry. Automatic recovery from a partially installed database is not
implemented.

## Existing database

Do not supply InitializeDatabase or BootstrapAdmin for an existing
installation.

## Validation status

Manual isolated fresh-clone installation and authenticated login have
passed. The reusable runner requires an independent execution test.

Cloud deployment, full offline synchronization and operational
transaction workflows remain outside the verified local installation
scope.
