# Prime & Press - API Architecture

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.5

## 1. Technology architecture

- Express and TypeScript.
- REST API.
- API version: /api/v1.
- OpenAPI and Swagger documentation.
- Zod request validation.
- PostgreSQL authoritative storage.
- Prisma ORM.
- Redis-compatible caching and coordination.
- BullMQ background jobs.
- Socket.IO real-time communication.
- Structured Pino logging.
- Centralized error handling.
- Modular monolith architecture.

Existing backend foundation must be preserved.

Cloud and local branch deployments must share
the same applicable business logic.

## 2. API namespaces

| Namespace | Responsibility |
|---|---|
| /api/v1/auth | Authentication and sessions |
| /api/v1/users | User management |
| /api/v1/roles | Roles and permissions |
| /api/v1/branches | Branch management |
| /api/v1/menu | Menu and recipes |
| /api/v1/orders | Unified order processing |
| /api/v1/tables | Floor and table management |
| /api/v1/reservations | Reservations and banquets |
| /api/v1/waiter | Waiter operations |
| /api/v1/kiosk | Kiosk operations |
| /api/v1/kitchen | Kitchen operations |
| /api/v1/production | Central kitchen production |
| /api/v1/delivery | Online ordering and delivery |
| /api/v1/call-center | Call center operations |
| /api/v1/bills | Billing |
| /api/v1/payments | Payment processing |
| /api/v1/inventory | Stock management |
| /api/v1/procurement | Purchasing |
| /api/v1/vendors | Supplier management |
| /api/v1/warehouse | Warehouse and transfers |
| /api/v1/employees | Employee management |
| /api/v1/attendance | Attendance and scheduling |
| /api/v1/employee-self-service | Employee self-service |
| /api/v1/payroll | Payroll |
| /api/v1/training | Training and compliance |
| /api/v1/loyalty | Loyalty management |
| /api/v1/feedback | Feedback and reviews |
| /api/v1/finance | Accounting |
| /api/v1/reports | Reports and analytics |
| /api/v1/quality | Quality and hygiene |
| /api/v1/assets | Asset and maintenance |
| /api/v1/promotions | Marketing and promotions |
| /api/v1/hotel | PMS and room service |
| /api/v1/customer | Customer-owned resources |
| /api/v1/public | Approved public resources |
| /api/v1/integrations | External integrations |
| /api/v1/sync | Branch synchronization |
| /api/v1/health | Process health |
| /api/v1/ready | Dependency readiness |

Namespaces are proposed organizational boundaries.

Exact endpoint methods, paths, permissions and
payloads require module specification approval.

All 30 modules remain in scope.

## 3. API response conventions

Successful response:

{
  "success": true,
  "data": {},
  "requestId": "request-uuid"
}

Error response:

{
  "success": false,
  "error": {
    "code": "ORDER_VERSION_CONFLICT",
    "message": "The order has been updated."
  },
  "requestId": "request-uuid"
}

Preserve existing response conventions.

Do not expose stack traces, SQL statements,
credentials or confidential internal details.

## 4. HTTP semantics

- GET: Retrieve authorized resources.
- POST: Create resources or execute commands.
- PATCH: Apply permitted partial updates.
- PUT: Replace resources where appropriate.
- DELETE: Remove eligible mutable resources.

Finalized financial records must not be deleted.

Expected HTTP status codes:

- 200: Successful request.
- 201: Resource created.
- 202: Accepted asynchronous operation.
- 400: Invalid request.
- 401: Authentication required.
- 403: Permission denied.
- 404: Resource unavailable.
- 409: State or version conflict.
- 413: Payload too large.
- 422: Business validation failure.
- 429: Rate limit exceeded.
- 500: Unexpected internal error.
- 503: Service temporarily unavailable.

Resource visibility rules must prevent
unauthorized resource enumeration.

## 5. Request and response validation

- Validate body, query parameters and route parameters.
- Reject invalid and unexpected writable fields.
- Validate identifiers and business constraints.
- Use explicit response field selection.
- Prevent unauthorized mass assignment.
- Apply maximum payload and collection sizes.
- Use ISO 8601 UTC timestamps.
- Serialize BigInt monetary values as integer strings.
- Serialize fixed-precision quantities without precision loss.
- Calculate financial totals on the server.
- Never trust client-calculated payment totals.

## 6. Authentication and authorization

- Argon2id password hashing.
- Signed short-lived JWT access tokens.
- Access token lifetime: 15 minutes.
- Refresh session maximum lifetime: 7 days.
- Rotating and revocable refresh sessions.
- Secure HttpOnly browser cookies.
- Appropriate SameSite cookie configuration.
- CSRF protection for cookie-authenticated mutations.
- Login rate limiting.
- Privileged production account MFA.
- Server-side permission and session validation.
- Company and branch scope enforcement.
- Resource ownership and assignment checks.
- Default authorization: deny.

Staff and customer authentication domains
must remain logically separated.

Role changes and account deactivation must
invalidate affected authorization.

## 7. API security controls

- Parameterized database queries.
- Restricted production CORS origins.
- HTTPS for production communication.
- Security headers.
- Endpoint-specific rate limits.
- Request size limits.
- Safe error responses.
- Secure credential management.
- Protected file upload validation.
- Sensitive log redaction.
- Audited sensitive operations.
- Webhook signature verification.
- External request timeout controls.
- SSRF prevention for external integrations.
- Replay protection for sensitive requests.

No security control may be bypassed merely
to improve performance or meet a deadline.

## 8. Idempotency and concurrency

Critical mutation endpoints require
idempotency and concurrency protection.

Examples:

- Order submission.
- Payment creation.
- Refund creation.
- Inventory deduction.
- Journal posting.
- Synchronization event processing.

Idempotency keys must be scoped to the
authorized operation and business context.

Reuse with a different request fingerprint
must be rejected.

Use version checks for concurrent edits.

Use database transactions and row locks
for critical financial and stock operations.

Do not blindly retry external payments.

## 9. Pagination and reporting

- Apply bounded pagination.
- Validate filters and sort fields.
- Use deterministic ordering.
- Prefer cursor pagination for large event streams.
- Avoid unbounded database queries.
- Avoid N+1 query patterns.
- Run expensive exports as background jobs.
- Enforce authorization on report downloads.
- Use reporting projections when justified.

Exact page-size limits require endpoint review.

## 10. Background jobs

BullMQ is the approved job-processing technology.

Background jobs may include:

- Report generation.
- Notifications.
- External integration retries.
- Synchronization coordination.
- Scheduled operational tasks.

Durable business events must originate from
PostgreSQL transactional outbox records.

Redis job loss must not cause permanent loss
of committed financial transactions.

Jobs must support:

- Idempotent processing.
- Bounded concurrency.
- Controlled retry policies.
- Failure visibility.
- Recovery after restart.
- Appropriate execution timeouts.

## 11. Real-time communication

Socket.IO supports:

- Kitchen ticket updates.
- Table occupancy.
- Waiter service requests.
- Order status updates.
- Payment status updates.
- Sold-out menu updates.
- Synchronization status.

Proposed channels:

- branch:{branchId}
- branch:{branchId}:kitchen:{stationId}
- branch:{branchId}:tables
- branch:{branchId}:orders
- user:{userId}

Every subscription requires server-side
authentication and authorization.

Channel membership must not expose
confidential data to unrelated roles.

Clients must recover missed updates using
authorized snapshots or event replay.

Real-time messages are not authoritative
financial or inventory storage.

## 12. Performance targets

- Initial concurrent users: 100.
- Growth testing target: 500.
- Standard API p95: <= 300 ms.
- Internal order processing p95: <= 500 ms.
- Unexpected server error rate: < 0.1%.
- Duplicate financial transactions: 0.
- Lost committed transactions: 0.
- Unauthorized data access: 0.

These are approved targets, not measured results.

Performance controls:

- Bounded connection pools.
- Endpoint-specific rate limits.
- Database query optimization.
- Appropriate caching.
- Bounded background job concurrency.
- Request and external service timeouts.
- Graceful shutdown.
- Backpressure under excessive load.
- Health and readiness monitoring.

Production capacity requires representative
infrastructure and workload testing.

## 13. API documentation and testing

Each module must define:

- Endpoint purpose.
- HTTP method and path.
- Authentication requirements.
- Required permissions.
- Branch and resource restrictions.
- Request schema.
- Response schema.
- Error codes.
- Idempotency requirements.
- Concurrency behaviour.
- Business rules.
- Automated tests.

OpenAPI documentation must remain consistent
with implemented and tested contracts.

## 14. Approval record

The product owner approved:

- REST API architecture.
- Versioned API contracts.
- Authentication security policies.
- API security and load management.
- Idempotency and concurrency design.
- Socket.IO real-time communication.
- BullMQ background jobs.
- API documentation requirements.

Implementation and production verification
remain pending.

No new API endpoint was implemented
during this design step.
