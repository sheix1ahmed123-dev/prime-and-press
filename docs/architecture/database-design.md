# Prime & Press - Database Architecture

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.4
- Modules covered: 30
- Individual module schemas approved: 0

## 1. Database technology

- PostgreSQL relational database.
- Prisma ORM.
- Modular monolith architecture.
- Separate logical schemas for bounded business areas.
- PostgreSQL is the authoritative business data store.
- Redis is used for caching, jobs and coordination.
- Redis must not be the sole financial data store.
- UUID primary identifiers.
- BIGINT monetary amounts in currency minor units.
- Fixed-precision NUMERIC quantities and unit costs.
- UTC timestamps.
- Configurable branch timezones.
- Initial timezone: Asia/Karachi.
- Initial currency: PKR.
- Transactional outbox and inbox.
- Version columns for concurrent updates.

## 2. Company hierarchy

Company
  Brand
    Branch
      Floor or Section
        Restaurant Table

The initial deployment is single-company with one branch.

The database must support additional company-owned
branches without structural redesign.

Franchise functionality remains in scope but inactive
for the initial company-owned deployment.

## 3. Common database conventions

Business entities must include appropriate fields:

- id
- company_id
- branch_id
- created_at
- updated_at
- created_by
- updated_by
- version
- deleted_at where soft deletion is appropriate

Company and branch identifiers are mandatory wherever
required by ownership and authorization boundaries.

Immutable ledgers and event records use append-only
metadata rather than mutable lifecycle fields.

All foreign keys, nullability rules and data types
must be defined at the individual Schema Gate.

Naming conventions:

- Database tables: snake_case.
- Database columns: snake_case.
- Primary identifiers: UUID.
- Foreign keys: referenced_entity_id.
- Timestamps: timezone-aware UTC.
- Status fields: explicitly validated values.

## 4. Module entity outlines

### Module 01 - Admin and System Settings

- companies
- brands
- branches
- users
- roles
- permissions
- role_permissions
- user_role_assignments
- sessions
- devices
- settings
- document_sequences
- audit_logs
- backup_records
- feature_flags

### Module 02 - Multi-Branch and Franchise

- branch_configurations
- branch_price_overrides
- franchise_agreements
- royalty_records

### Module 03 - POS

- orders
- order_lines
- order_line_modifiers
- order_events
- discount_records
- void_requests

### Module 04 - Table and Floor Management

- floors
- restaurant_tables
- table_sessions
- table_assignments
- waitlist_entries

### Module 05 - Reservation and Banquet

- reservations
- banquet_halls
- event_packages
- banquet_bookings
- booking_deposits

### Module 06 - Waiter / Captain App

- waiter_assignments
- course_requests
- service_requests

### Module 07 - QR Self-Ordering and Kiosk

- qr_codes
- kiosk_devices
- customer_order_sessions
- call_waiter_requests

### Module 08 - Kitchen Display System

- kitchen_stations
- kitchen_tickets
- kitchen_ticket_lines
- kitchen_ticket_events

### Module 09 - Menu and Recipe Management

- categories
- menu_items
- item_variants
- modifier_groups
- modifiers
- combos
- recipes
- recipe_lines
- allergens
- menus
- menu_schedules
- price_lists
- tax_groups
- item_availability

### Module 10 - Central Kitchen and Production

- production_orders
- production_batches
- production_inputs
- production_outputs
- yield_records
- prep_sheets

### Module 11 - Online Ordering and Delivery

- delivery_orders
- delivery_zones
- delivery_fees
- rider_assignments
- delivery_tracking
- external_order_mappings

### Module 12 - Call Center

- call_records
- phone_order_sessions
- customer_service_requests

### Module 13 - Inventory Management

- ingredients
- units
- unit_conversions
- stock_locations
- stock_ledger
- stock_balances
- stock_counts
- stock_count_lines
- stock_batches
- wastage_records

### Module 14 - Procurement and Purchasing

- purchase_requests
- purchase_request_lines
- purchase_orders
- purchase_order_lines
- goods_received_notes
- grn_lines
- vendor_invoices
- invoice_match_records

### Module 15 - Supplier / Vendor Management

- vendors
- vendor_contacts
- vendor_contracts
- vendor_price_lists
- vendor_ratings
- payment_terms

### Module 16 - Warehouse and Transfers

- stock_transfers
- stock_transfer_lines
- dispatch_notes
- receiving_notes
- vendor_returns

### Module 17 - HR and Payroll

- employees
- departments
- positions
- employment_contracts
- leave_types
- leave_balances
- payroll_runs
- payroll_lines
- salary_components
- employee_loans
- performance_reviews
- settlements

### Module 18 - Attendance and Shift Scheduling

- attendance_logs
- staff_shifts
- rosters
- roster_assignments
- shift_swap_requests
- overtime_records

### Module 19 - Employee Self-Service

- leave_requests
- employee_documents
- payslips
- employee_requests

### Module 20 - Training and Compliance

- training_courses
- training_enrollments
- training_records
- certificates
- sop_checklists
- acknowledgements

### Module 21 - CRM and Loyalty

- customers
- customer_addresses
- customer_consents
- loyalty_accounts
- loyalty_ledger
- loyalty_tiers
- vouchers
- campaigns

### Module 22 - Feedback and Reviews

- feedback
- surveys
- survey_responses
- complaint_tickets
- complaint_events

### Module 23 - Finance and Accounting

- accounts
- journal_entries
- journal_lines
- fiscal_periods
- receivables
- payables
- bank_accounts
- bank_statements
- reconciliation_records
- expenses
- budgets

### Module 24 - Payments and Billing

- bills
- bill_lines
- bill_splits
- payments
- payment_methods
- refunds
- invoices
- fiscal_invoice_records
- cash_shifts
- cash_movements
- settlements
- z_reports

### Module 25 - Reports and Analytics

- report_definitions
- report_schedules
- report_runs
- reporting_projections

### Module 26 - Quality, Hygiene and Safety

- inspection_templates
- inspection_records
- temperature_logs
- incident_reports
- corrective_actions

### Module 27 - Asset and Maintenance

- assets
- maintenance_schedules
- maintenance_tickets
- warranties
- maintenance_contracts

### Module 28 - Marketing and Promotions

- promotions
- promotion_rules
- coupons
- promotion_redemptions
- campaign_results

### Module 29 - PMS Integration and Room Service

- hotel_rooms
- guest_references
- room_service_details
- room_charge_records
- folio_sync_records
- minibar_transactions

### Module 30 - Integrations and API Layer

- integration_configurations
- integration_logs
- webhook_events
- api_keys
- integration_retry_records

## 5. Shared entities

- outbox_events
- inbox_events
- idempotency_keys
- approval_requests
- notifications
- file_records
- sync_checkpoints
- sync_conflicts
- exchange_rates
- currencies

Shared entities must have one authoritative owner.

The entity lists are conceptual outlines, not
instructions to create every listed table immediately.

Overlapping concepts such as settlements must receive
distinct names or schema-qualified ownership.

Junction tables, authentication support tables and
other required entities will be added at Schema Gates.

## 6. Core relationships

| Parent | Child | Relationship |
|---|---|---|
| Company | Brand | One-to-many |
| Brand | Branch | One-to-many |
| Branch | Floor | One-to-many |
| Floor | Restaurant Table | One-to-many |
| User | Role | Many-to-many, scoped |
| Role | Permission | Many-to-many |
| User | Session | One-to-many |
| Order | Order Line | One-to-many |
| Order | Kitchen Ticket | One-to-many |
| Order | Bill | One-to-many |
| Bill | Payment | One-to-many |
| Payment | Refund | One-to-many |
| Recipe | Ingredient | Many-to-many |
| Ingredient | Stock Ledger | One-to-many |
| Stock Location | Stock Ledger | One-to-many |
| Employee | Attendance Log | One-to-many |
| Payroll Run | Payroll Line | One-to-many |
| Customer | Order | One-to-many |
| Loyalty Account | Loyalty Ledger | One-to-many |
| Journal Entry | Journal Line | One-to-many |
| Purchase Order | Purchase Order Line | One-to-many |
| Goods Received Note | GRN Line | One-to-many |

Exact cardinality, optionality and allocation tables
must be confirmed during individual schema approval.

## 7. Money and precision

- Store monetary amounts in integer minor units.
- Store currency codes with monetary records.
- PKR 1.00 equals 100 minor units.
- Support currency-specific decimal precision.
- Use fixed-precision arithmetic for rates and costs.
- Never use binary floating point for financial logic.
- Use BigInt-safe API serialization.
- Store exchange rate, source and effective timestamp.
- Snapshot historical exchange rates.
- Define overflow and rounding behaviour.
- Validate financial totals on the server.

## 8. Database constraints

- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- Required field constraints.
- Company and branch consistency constraints.
- Valid status transitions.
- Valid quantity and monetary ranges.
- Unique financial transaction references.
- Unique stock movement source references.
- Unique fiscal invoice numbers in applicable scope.

Cross-row financial invariants require transactional
validation and appropriate database enforcement.

Posted journal entries must balance before posting.

## 9. Concurrency control

Use short database transactions.

Use row locks for critical payment, stock and
document sequence operations.

Use optimistic version checks for concurrent
order and configuration updates.

Use deterministic lock ordering where possible.

Retry eligible serialization failures and deadlocks
with bounded attempts.

Never retry an external financial operation blindly.

Do not hold database transactions open during
unbounded external network calls.

## 10. Idempotency

Payment, refund, order submission and stock deduction
operations must support safe retry behaviour.

Idempotency records must include:

- Operation scope.
- Idempotency key.
- Request fingerprint.
- Processing status.
- Result reference.
- Creation timestamp.
- Applicable retention policy.

Reject reuse of the same key with a different payload.

Database uniqueness must protect against concurrent
duplicate requests.

## 11. Planned indexes

Orders:

- branch_id, business_date
- branch_id, status, created_at

Stock ledger:

- location_id, ingredient_id, created_at

Payments:

- bill_id, status
- provider scope and provider_transaction_id

Audit logs:

- company_id, created_at
- branch_id, created_at

Kitchen tickets:

- branch_id, station_id, status, created_at

Attendance:

- employee_id, recorded_at

Sessions:

- user_id, expires_at

Outbox:

- status, available_at

Actual index definitions require query-pattern review.

Use EXPLAIN ANALYZE against representative test data.

Avoid unnecessary indexes that increase write cost.

## 12. Database performance

- Bounded database connection pools.
- Pagination for large result sets.
- Avoid N+1 queries.
- Avoid unbounded table scans.
- Use reporting projections where justified.
- Use short transactions.
- Monitor slow queries and lock contention.
- Use appropriate statement timeouts.
- Introduce partitioning only when justified by data.
- Scale connection capacity using measured demand.

Approved performance targets are not measured results.

## 13. Database security

- Separate production runtime and migration roles.
- Least-privilege database grants.
- Restricted database network access.
- Parameterized queries.
- Company and branch scoped data access.
- Protected audit records.
- Protected immutable financial records.
- Secure credential management.
- Encrypted production backups.
- Backup and restore verification.
- No raw card numbers, CVV or card PINs.
- No plaintext passwords or session secrets.

Password hashes and protected token representations
belong only in authorized authentication storage.

The existing development database owner is not
the final restricted production runtime role.

## 14. Offline database architecture

Each authorized branch server maintains the
required local operational database.

The cloud maintains central synchronized records.

- Globally unique identifiers.
- Device and branch identity.
- Durable local outbox.
- Idempotent central inbox.
- Synchronization checkpoints.
- Conflict records.
- Versioned master data.
- Ledger-based stock reconciliation.
- Controlled document numbering.

Entity ownership and write authority must be defined
before implementing synchronization.

Detailed conflict resolution belongs to Step 1.5.

## 15. Migration and Schema Gate

For every module:

1. Write the detailed module specification.
2. Obtain explicit specification approval.
3. Design fields, types and relationships.
4. Define constraints and indexes.
5. Define migration and rollback strategy.
6. Obtain explicit schema approval.
7. Create and execute approved migrations.
8. Create synthetic seed data.
9. Verify database integrity.
10. Run automated integration tests.

Do not run destructive schema changes automatically.

Production rollback must protect committed
financial and operational records.

## 16. Approval record

The product owner approved:

- PostgreSQL modular relational architecture.
- All 30 module entity outlines.
- UUID identifiers.
- Integer monetary storage.
- Fixed-precision quantities.
- Weighted average inventory costing.
- Database security and concurrency design.
- Financial and inventory integrity rules.

Individual module schemas remain unapproved.

No migration or business table was created
during this architecture step.
