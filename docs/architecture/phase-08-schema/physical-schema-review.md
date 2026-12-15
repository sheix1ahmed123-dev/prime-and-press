# Phase 8 physical schema review

Structural rollback rehearsal: PASS.

## Design refinement

Added crm.customer_order_links.
Physical table count increased from 58 to 59.

## Release blockers

- Customer authentication and verified account linking.
- Customer ownership enforcement in application services.
- Atomic loyalty balance and redemption validation.
- Versioned loyalty policy and point expiry allocation.
- Promotion condition and action parameter validation.
- Published promotion and accepted quotation immutability.
- Promotion currency, budget and coupon limit enforcement.
- Consent verification immediately before dispatch.
- QR token expiry, revocation and session validation.
- Kiosk device status and device type validation.
- Cart size and modifier eligibility validation.
- Idempotent integration with existing selling engine.
- Delivery order/customer mapping consistency.
- Delivery capacity and rider authorization.
- Provider webhook authentication and replay protection.
- Reservation capacity and hold expiration processing.
- Reservation status and table blocking synchronization.
- Reservation and banquet transition enforcement.
- Banquet quotation snapshots and deposit allocation validation.
- Actual concurrent booking conflict tests.
- Restricted API projections and permission assignments.
- Authenticated HTTP and frontend integration.

Structural constraint existence is not behavioral proof.
All operational writes remain disabled.
No external integrations are verified.
No permanent migration has been applied.
