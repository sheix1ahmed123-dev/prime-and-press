# Public Customer Ordering Foundation

## Status

Customer-facing application shell and database provenance foundation
have been added.

## Security boundary

Migration 047 does not remove the Phase 8 operational write gate.

Public customer ordering must never impersonate a staff user.

A customer-originated selling order is represented by:

- `origin_type = CUSTOMER`
- `created_by IS NULL`
- a valid `customer_ordering_session_id`
- an allowed customer channel: ONLINE, QR, or KIOSK

Staff-originated orders retain:

- `origin_type = STAFF`
- a non-null staff `created_by`

## Existing protections retained

The existing self-ordering session/cart/submission structures remain
the authoritative foundation.

The existing Phase 8 operational write gate remains enabled until
the public API is validated against an isolated database.

The existing staff selling API is not exposed as a public endpoint.

Server-side menu pricing and branch availability remain authoritative.

## Customer frontend

`apps/customer` is a dedicated responsive Vite/React application.

The current UI implements:

- menu presentation
- takeaway/delivery selection
- cart
- quantity management
- responsive layout
- checkout boundary

The displayed seed cards are presentation fixtures only.

They must be replaced by the public menu API before live ordering is
enabled.

## Activation rule

Do not advertise public order submission as production-ready until:

1. public menu reads use live database data;
2. session/cart APIs are validated;
3. server-side price recalculation is active;
4. idempotent order submission is active;
5. isolated integration tests pass;
6. restaurant-side order reception is verified;
7. production rate limiting and deployment controls are verified.
