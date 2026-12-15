# Phase 8 restricted API contract

Base path: /api/v1/staff/customer-channels

## Administrative resources

GET /:resource?page=1&limit=25&branchId=<uuid>

Resource definitions are maintained in api-resource-registry.json.

- Staff authentication required.
- Explicit permission required for each resource.
- Company resources require company-wide authorization.
- Branch resources require authorized branch scope.
- Company identity comes from authenticated authorization.
- Branch identifiers are validated UUIDs.
- Page range: 1 through 1000.
- Limit range: 1 through 100.
- Static allowlisted SQL identifiers.
- Parameterized query values.
- Explicit column projections.
- BIGINT values serialized as decimal strings.
- No-store response caching.
- No unrestricted search or export.

## Sensitive data exclusions

No customer email, phone, address or display name.
No customer account credentials.
No QR or ordering session token digests.
No coupon digests.
No provider secret references.
No support case subject or private notes.
No loyalty account balances or private transaction history.
No booking guest names or contact details.

## Disabled capabilities

Customer authentication and account linking.
Public ordering.
Cart submission and selling mutations.
Loyalty earning, redemption and adjustment.
Promotion publication and redemption.
Marketing message dispatch.
Delivery provider requests and callbacks.
Rider operational mutations.
Reservation and banquet mutations.
Deposits, payments and refunds.

No permission assignments or runtime grants are
authorized by this contract alone.

## Pending release gates

Atomic loyalty and promotion limits.
Customer identity and ownership enforcement.
QR and kiosk authorization.
Table reservation overlap behavioral tests.
Multi-connection concurrency tests.
Reservation capacity and status synchronization.
Expired hold processing.
Delivery slot capacity transactions.
Payment amount and deposit allocation verification.
Promotion campaign currency binding.
Published coupon policy and loyalty policy versioning.
Authenticated HTTP integration.
Production security and performance testing.
