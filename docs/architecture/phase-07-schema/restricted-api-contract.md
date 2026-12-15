# Phase 7 restricted API contract

Proposed base path: /api/v1/staff/workforce

GET /employees
GET /departments
GET /designations
GET /employee-assignments
GET /salary-structures
GET /payroll-periods
GET /payroll-runs
GET /shift-templates
GET /shift-assignments
GET /attendance-records
GET /leave-requests
GET /courses
GET /training-assignments
GET /compliance-records

Dedicated ownership-bound endpoints:

GET /self/profile
GET /self/shifts
GET /self/attendance
GET /self/leave
GET /self/payslips
GET /self/training

Every protected endpoint must use existing staff authentication
and current permission authorization.

Employee ownership must derive from the authenticated user ID,
not a client-supplied employee ID.

Compensation requires a separate permission and privileged
access policy. General HR permission is insufficient.

Self-service payslips must be published and employee-owned.
Private files require authorization on every retrieval.

Assessment answers and correct-option flags must never appear
in employee-facing assessment payloads.

All lists require bounded pagination, explicit selected columns
and parameterized company/branch/employee filters.

No generic unrestricted employee table reader.

Current implementation:
Calculation functions: CREATED.
Ownership policy helper: CREATED AND TARGETED TESTED.
Restricted route: CREATED BUT NOT MOUNTED.
Operational database-backed endpoints: PENDING.
Runtime database privileges: DENIED.
