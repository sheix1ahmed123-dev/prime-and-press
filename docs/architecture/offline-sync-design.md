# Prime & Press - Offline Synchronization Architecture

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.5
- Offline strategy: Local branch server
- Deployment: Central cloud and local branch servers

## 1. Architecture

Central cloud:

- Central API.
- Central PostgreSQL.
- Redis-compatible service.
- Background workers.
- Administration dashboard.
- Customer portal.
- Central reporting.
- Integration services.

Local branch:

- Local API.
- Local PostgreSQL.
- Local operational services.
- Durable synchronization queue.
- POS terminals.
- Waiter applications.
- Kitchen display systems.
- Supported local hardware.

Cloud and branch servers share applicable
business logic and versioned contracts.

Branch devices communicate with the local
server through the authorized local network.

Internet availability must not be required
for approved essential local operations.

## 2. Offline capability matrix

| Operation | Offline availability |
|---|---|
| POS order creation | Available |
| Cash billing | Available |
| Local receipt printing | Available with configured hardware |
| Waiter application | Available on LAN |
| Table management | Available |
| Kitchen display | Available |
| Local menu browsing | Available |
| Inventory deduction | Available |
| Local cashier shift closing | Available |
| Internet-dependent card payment | Restricted |
| External delivery platforms | Unavailable |
| Cloud-originated orders | Pending or restricted |
| Central reporting | Last synchronized data |
| Fiscal authority submission | Subject to verified regulations |

Availability assumes a functioning local
server, local network and required hardware.

Local server failure is a separate recovery
scenario from internet disconnection.

## 3. Synchronization workflow

1. Validate the local authenticated operation.
2. Execute the authorized business transaction.
3. Save the business change and outbox event
   in the same PostgreSQL transaction.
4. Publish authorized local real-time updates.
5. Keep unsynchronized events in durable storage.
6. Establish authenticated cloud communication.
7. Send pending events in controlled batches.
8. Validate event identity and branch scope.
9. Validate schema version and event dependencies.
10. Detect duplicate event delivery.
11. Apply the authorized central transaction.
12. Commit the inbox acknowledgement.
13. Return the durable acknowledgement.
14. Mark the local event acknowledged.

Do not acknowledge an event before its
required central database commit.

A lost acknowledgement must not cause
duplicate financial effects.

## 4. Event contract

Example:

{
  "eventId": "unique-event-uuid",
  "eventType": "payment.recorded",
  "schemaVersion": 1,
  "companyId": "company-uuid",
  "branchId": "branch-uuid",
  "deviceId": "device-uuid",
  "actorId": "user-uuid",
  "aggregateId": "payment-uuid",
  "aggregateVersion": 1,
  "branchSequence": "128",
  "occurredAt": "2026-12-10T02:45:00Z",
  "payload": {
    "currency": "PKR",
    "amountMinor": "245000",
    "method": "cash"
  }
}

The example is a proposed contract,
not a real payment transaction.

Requirements:

- Globally unique event identifiers.
- Explicit event type.
- Versioned event schema.
- Company and branch identity.
- Authorized device identity.
- Actor attribution.
- Aggregate identity and version.
- Monotonic branch event sequencing.
- UTC occurrence timestamp.
- Separate cloud receipt timestamp.
- Validated event payload.

Client timestamps and identity fields
must not be trusted without validation.

## 5. Data ownership

| Data | Write authority |
|---|---|
| Menu and prices | Central versioned configuration |
| Roles and permissions | Central authority |
| Local POS orders | Assigned branch server |
| Active table sessions | Assigned branch server |
| Kitchen tickets | Assigned branch server |
| Cash payments | Authorized branch server |
| Inventory movements | Authorized stock-location owner |
| Financial journals | Authorized accounting service |
| Customer profiles | Central authority |
| Loyalty redemption | Central or approved offline allowance |
| Document sequences | Controlled numbering authority |

Cloud-originated orders require branch
acceptance before branch fulfillment.

Cloud and branch servers must not
independently modify the same active order.

Exact field-level ownership and event
dependencies require module approval.

## 6. Conflict resolution

- Never use unrestricted last-write-wins
  for financial or inventory records.
- Use aggregate version checks.
- Detect missing event dependencies.
- Preserve conflicting records.
- Record conflict reasons.
- Restrict manual reconciliation to
  authorized roles.
- Audit every reconciliation decision.
- Preserve immutable financial history.
- Use ledger-based stock reconciliation.
- Do not silently discard committed sales.

Central configuration changes must be
versioned and synchronized to branches.

Historical orders must preserve their
original price and tax snapshots.

## 7. Idempotency and ordering

The central inbox must enforce event
identifier uniqueness within its approved scope.

Repeated delivery of an accepted event
must return the existing durable result.

The same event identifier with a different
payload must be rejected and investigated.

Use aggregate versions and branch sequences
to detect missing or out-of-order events.

Out-of-order dependent events must wait
for required predecessor events.

Financial and inventory consumers require
source-based uniqueness constraints.

## 8. Synchronization states

- PENDING
- PROCESSING
- ACKNOWLEDGED
- RETRY_PENDING
- CONFLICT
- REVIEW_REQUIRED

Processing records must use recoverable
leases or equivalent crash-safe coordination.

Expired processing leases must be recoverable.

Pending committed transactions must never
be silently deleted.

Acknowledged event retention must follow
approved audit and recovery requirements.

## 9. Retry strategy

Temporary synchronization failures:

- Initial attempt: immediately.
- First retry: after 5 seconds.
- Second retry: after 15 seconds.
- Third retry: after 30 seconds.
- Further retries: exponential backoff.
- Maximum retry interval: 5 minutes.
- Apply jitter to prevent retry storms.

Permanent validation failures require
investigation and authorized resolution.

Retry processing must be bounded by
batch size and worker concurrency.

Do not blindly retry external payment
operations with an unknown outcome.

## 10. Document numbering

- Use branch-specific controlled sequences.
- Reserve non-overlapping ranges where appropriate.
- Prevent duplicate document numbers.
- Preserve traceability of numbering gaps.
- Never reuse fiscal invoice numbers.
- Validate range ownership during synchronization.
- Audit numbering conflicts.

Fiscal numbering requirements must be
verified for the applicable jurisdiction.

Range exhaustion must not generate
unapproved or duplicate fiscal numbers.

## 11. Offline authentication

Approved security defaults:

- Access token lifetime: 15 minutes.
- Refresh session maximum: 7 days.
- Offline authorization maximum: 12 hours
  since successful central authorization.
- Registered branch devices required.
- Locally enforced RBAC.
- Branch and resource scope enforcement.
- Durable local audit records.

Local access token renewal must not extend
the maximum offline authorization window.

Cloud revocations cannot immediately reach
a disconnected branch.

Bounded offline authorization limits
this unavoidable revocation delay.

Expired offline authorization must deny
protected operations unless a separately
approved emergency policy applies.

No hidden authentication bypass is permitted.

## 12. Offline security restrictions

The following operations are denied offline:

- New privileged role assignment.
- Payroll processing.
- Financial period closing.
- Unverified card payment confirmation.

Sensitive offline approvals must be
restricted, authorized and audited.

Cash operations remain available only
to appropriately authorized staff.

Local authorization must enforce the
same applicable business restrictions.

## 13. Secure branch communication

- Mutual TLS for branch synchronization.
- Branch-scoped service credentials.
- Registered branch server identity.
- Secure credential storage.
- Certificate rotation and revocation.
- Encrypted production network communication.
- Encrypted local storage and backups.
- Replay protection.
- Validated event schemas.
- Branch-scoped event authorization.
- Safe security logging.

Exact certificate provisioning and
rotation procedures require deployment design.

A branch must not synchronize records
on behalf of an unauthorized branch.

## 14. Payments and inventory integrity

Offline cash sales must preserve:

- Authorized cashier identity.
- Branch and terminal identity.
- Original order and bill references.
- Currency and monetary amounts.
- Business date.
- Payment confirmation.
- Applicable audit information.

A finalized paid sale must deduct
recipe-based stock exactly once.

Replayed events must not duplicate:

- Orders.
- Payments.
- Refunds.
- Stock movements.
- Journal entries.
- Loyalty transactions.

External payment outcomes must be
confirmed through authoritative workflows.

Unverified card transactions must never
be represented as successful payments.

## 15. Real-time recovery

Local POS, waiter and KDS communication
must operate independently of cloud connectivity.

Socket.IO subscriptions require authorization.

Disconnected clients must recover using
authorized snapshots or durable event replay.

The database remains authoritative.

Real-time notification failure must not
cause loss of committed business data.

## 16. User interface requirements

Show clear operational indicators:

- Internet connection status.
- Local server connection status.
- Pending synchronization count.
- Last successful synchronization.
- Synchronization conflicts.
- Restricted payment methods.
- Local operational availability.

Do not show a transaction as synchronized
before durable cloud acknowledgement.

Use the approved Prime & Press design:

- White background.
- Light grey borders.
- Charcoal primary buttons.
- Green, amber and red operational statuses.

Distinguish cloud outage from local
server or network failure.

## 17. Monitoring and recovery

Monitor:

- Pending event count.
- Age of oldest pending event.
- Synchronization throughput.
- Retry frequency.
- Conflict count.
- Local database health.
- Cloud connectivity.
- Disk capacity.
- Certificate expiry.
- Failed authorization attempts.

Use controlled alerts for abnormal conditions.

Recovery plans must include:

- Local server restart.
- Local database backup and restore.
- Cloud service outage.
- Local disk failure.
- Network equipment failure.
- Branch server replacement.
- Credential compromise.
- Synchronization backlog recovery.

Prevent two branch servers from acting as
the same active write authority.

Recovery time and recovery point targets
require infrastructure approval.

## 18. Mandatory verification scenarios

TEST-01: Internet disconnect during order creation.

TEST-02: POS and KDS communication without internet.

TEST-03: Offline cash payment and receipt generation.

TEST-04: Local server restart with pending transactions.

TEST-05: Reconnect after a full day of queued transactions.

TEST-06: Duplicate synchronization event delivery.

TEST-07: Cloud acknowledgement lost during synchronization.

TEST-08: Two waiters editing the same table.

TEST-09: Two cashiers settling the same bill.

TEST-10: Double-tap payment.

TEST-11: Client retry after timeout.

TEST-12: Duplicate stock deduction prevention.

TEST-13: Offline invoice numbering collision prevention.

TEST-14: Unauthorized device synchronization rejection.

TEST-15: Cross-branch event rejection.

TEST-16: Expired offline authorization rejection.

TEST-17: Missed real-time event recovery.

TEST-18: Financial and inventory reconciliation after reconnect.

These 18 scenarios are planned tests.

The full-day backlog scenario must not
bypass the 12-hour offline authorization limit.

Additional module-specific tests are required.

## 19. Outstanding verification

- Actual branch server hardware.
- Local network reliability.
- Branch server failover.
- Production certificate management.
- Applicable offline fiscal regulations.
- External payment provider behaviour.
- Offline loyalty allowance policy.
- Emergency authorization policy.
- Recovery time and recovery point targets.
- Production synchronization capacity.
- Security and load testing.

All remain pending or NOT VERIFIED.

## 20. Approval record

The product owner approved:

- Local branch server offline strategy.
- Durable transactional synchronization.
- Versioned event contracts.
- Conflict resolution and data ownership.
- Idempotent event processing.
- Controlled retry strategy.
- Real-time communication.
- Mutual TLS branch communication.
- Proposed session lifetimes.
- 12-hour offline authorization limit.
- Offline security restrictions.
- Mandatory offline and concurrency tests.

No synchronization implementation or
production verification is claimed
by this architecture document.
