# Phase 8 combined business rules

## CRM

- **P8-CRM-001:** Customer identity is company scoped.
- **P8-CRM-002:** Private customer data requires ownership or authorized staff access.
- **P8-CRM-003:** Customer account linking must be explicitly verified.
- **P8-CRM-004:** Guest orders do not automatically create authenticated accounts.
- **P8-CRM-005:** Normalized contact information is used for duplicate detection.
- **P8-CRM-006:** Customer merging requires audited authorization.
- **P8-CRM-007:** Marketing consent is purpose and channel specific.
- **P8-CRM-008:** Consent withdrawal prevents future marketing dispatch.
- **P8-CRM-009:** Historical financial records survive customer anonymization.
- **P8-CRM-010:** Loyalty balances derive from immutable ledger entries.
- **P8-CRM-011:** Points earning requires an eligible finalized transaction.
- **P8-CRM-012:** Repeated source events cannot earn duplicate points.
- **P8-CRM-013:** Redemption cannot exceed available points.
- **P8-CRM-014:** Concurrent redemptions require atomic balance validation.
- **P8-CRM-015:** Refunds reverse eligible points through compensating entries.
- **P8-CRM-016:** Point expiry follows versioned program rules.

## MARKETING

- **P8-MARKETING-001:** Promotion rules are versioned.
- **P8-MARKETING-002:** Published historical rules cannot be silently modified.
- **P8-MARKETING-003:** Eligibility is calculated by the server.
- **P8-MARKETING-004:** Promotion validity uses configured branch business time.
- **P8-MARKETING-005:** Promotion stacking follows explicit policy.
- **P8-MARKETING-006:** Discounts cannot exceed eligible amounts.
- **P8-MARKETING-007:** Currency must match the underlying transaction.
- **P8-MARKETING-008:** Coupon usage limits are enforced atomically.
- **P8-MARKETING-009:** Campaign budgets cannot be exceeded by concurrent redemption.
- **P8-MARKETING-010:** Redemption references the original transaction.
- **P8-MARKETING-011:** Refunds follow the original promotion policy.
- **P8-MARKETING-012:** Marketing dispatch requires valid consent.
- **P8-MARKETING-013:** Unsubscribe requests are respected before dispatch.
- **P8-MARKETING-014:** Provider success cannot be fabricated.

## SELF_ORDERING

- **P8-SELF_ORDERING-001:** QR tokens are stored as cryptographic hashes.
- **P8-SELF_ORDERING-002:** QR tokens are scoped to company branch and table.
- **P8-SELF_ORDERING-003:** Revoked and expired QR tokens are rejected.
- **P8-SELF_ORDERING-004:** A QR token does not grant staff privileges.
- **P8-SELF_ORDERING-005:** Kiosk devices require registration and revocation support.
- **P8-SELF_ORDERING-006:** Ordering sessions have bounded lifetimes.
- **P8-SELF_ORDERING-007:** Cart ownership is validated for every request.
- **P8-SELF_ORDERING-008:** Cart size and item quantities are bounded.
- **P8-SELF_ORDERING-009:** Menu availability is revalidated before submission.
- **P8-SELF_ORDERING-010:** Prices and taxes are calculated by the server.
- **P8-SELF_ORDERING-011:** Client supplied totals are not authoritative.
- **P8-SELF_ORDERING-012:** Order submission requires an idempotency key.
- **P8-SELF_ORDERING-013:** Identical retries cannot create duplicate orders.
- **P8-SELF_ORDERING-014:** Changed payloads using the same key are rejected.
- **P8-SELF_ORDERING-015:** Order creation uses the existing selling engine.

## DELIVERY

- **P8-DELIVERY-001:** Delivery addresses are private customer information.
- **P8-DELIVERY-002:** Order address snapshots preserve historical fulfillment data.
- **P8-DELIVERY-003:** Delivery eligibility uses configured zone rules.
- **P8-DELIVERY-004:** Delivery fees are calculated by the server.
- **P8-DELIVERY-005:** Delivery slot capacity is reserved atomically.
- **P8-DELIVERY-006:** Delivery orders reference existing selling orders.
- **P8-DELIVERY-007:** Rider assignments require authorized branch access.
- **P8-DELIVERY-008:** Riders only access their assigned delivery information.
- **P8-DELIVERY-009:** Delivery status follows an explicit transition graph.
- **P8-DELIVERY-010:** Provider events require authentication and deduplication.
- **P8-DELIVERY-011:** External provider credentials are never stored as plaintext.
- **P8-DELIVERY-012:** Unconfirmed provider operations remain pending.
- **P8-DELIVERY-013:** External delivery is unavailable without connectivity.
- **P8-DELIVERY-014:** Cash on delivery uses existing payment reconciliation.

## CALL_CENTER

- **P8-CALL_CENTER-001:** Agents require explicit branch scoped permissions.
- **P8-CALL_CENTER-002:** Customer lookup is bounded and rate limited.
- **P8-CALL_CENTER-003:** Customer lookup exposes minimum necessary information.
- **P8-CALL_CENTER-004:** Telephone orders use the shared selling engine.
- **P8-CALL_CENTER-005:** Agents cannot override server calculated prices.
- **P8-CALL_CENTER-006:** Customer interactions record actor and timestamp.
- **P8-CALL_CENTER-007:** Support case status changes are audited.
- **P8-CALL_CENTER-008:** Follow-up tasks require authorized ownership.
- **P8-CALL_CENTER-009:** Payment card secrets must not appear in call notes.
- **P8-CALL_CENTER-010:** Call recording requires separate consent and legal review.

## RESERVATIONS

- **P8-RESERVATIONS-001:** Reservation start time must precede end time.
- **P8-RESERVATIONS-002:** Party size must be positive.
- **P8-RESERVATIONS-003:** Assigned tables must belong to the reservation branch.
- **P8-RESERVATIONS-004:** Overlapping active table bookings are prevented atomically.
- **P8-RESERVATIONS-005:** Overlapping active banquet space bookings are prevented.
- **P8-RESERVATIONS-006:** Cancelled bookings release reserved capacity.
- **P8-RESERVATIONS-007:** Temporary holds have explicit expiration times.
- **P8-RESERVATIONS-008:** Expired holds cannot be confirmed.
- **P8-RESERVATIONS-009:** Walk-in waiting lists use deterministic ordering rules.
- **P8-RESERVATIONS-010:** Reservation status follows an explicit transition graph.
- **P8-RESERVATIONS-011:** Banquet quotations are versioned.
- **P8-RESERVATIONS-012:** Confirmed quotations preserve price snapshots.
- **P8-RESERVATIONS-013:** Deposits reference the existing payment engine.
- **P8-RESERVATIONS-014:** Refunds require existing payment authorization.
- **P8-RESERVATIONS-015:** Booking confirmation cannot fabricate payment success.
- **P8-RESERVATIONS-016:** Cancellation and no-show policies are versioned.

## SECURITY

- **P8-SECURITY-001:** All private queries enforce company scope.
- **P8-SECURITY-002:** Branch resources enforce authorized branch scope.
- **P8-SECURITY-003:** Customer ownership is derived from authenticated identity.
- **P8-SECURITY-004:** Client supplied customer identifiers are not trusted.
- **P8-SECURITY-005:** Public menu responses exclude internal costs and recipes.
- **P8-SECURITY-006:** Runtime roles receive minimum required column privileges.
- **P8-SECURITY-007:** Sensitive tokens and credentials are excluded from logs.
- **P8-SECURITY-008:** Operational writes remain blocked until release gates pass.
- **P8-SECURITY-009:** External integrations remain unverified until tested.
- **P8-SECURITY-010:** All automated business decisions use deterministic rules.
