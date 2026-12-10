# Prime & Press - Roles and Permissions Architecture

## Document control

- Version: 1.0
- Approved: 10 December 2026
- Status: APPROVED
- Phase: 1
- Step: 1.3
- Default roles: 21
- Authorization model: Granular RBAC
- Default authorization: Deny

## 1. Security objectives

- Prevent unauthorized access.
- Enforce company and branch boundaries.
- Protect customer and employee privacy.
- Protect financial and inventory integrity.
- Apply least-privilege access.
- Audit sensitive operations.
- Prevent unauthorized privilege escalation.
- Separate customer and staff access.

Security must not be compromised for deadline pressure.

## 2. Default role catalog

| ID | Role | Default scope | Responsibilities |
|---|---|---|---|
| 1 | Super Admin | Company | System settings, users, permissions, branches, audit |
| 2 | Owner / Director | Company | Business oversight, reports, authorized approvals |
| 3 | Branch Manager | Assigned branches | Operations, supervision, branch reports and approvals |
| 4 | Cashier | Branch, terminal, shift | POS, payments, receipts and cashier shifts |
| 5 | Waiter / Captain | Branch and assigned tables | Orders, table service and bill requests |
| 6 | Kitchen Staff | Assigned kitchen stations | Preparation orders, timers and status |
| 7 | Head Chef | Assigned branch kitchens | Kitchen supervision, recipes and preparation |
| 8 | Storekeeper | Assigned stock locations | Receiving, stock counts, wastage and transfers |
| 9 | Procurement Officer | Authorized purchasing scope | Suppliers, purchase requests and purchase orders |
| 10 | Accountant | Authorized financial scope | Accounting, reconciliation, expenses and reports |
| 11 | HR Manager | Authorized employee scope | Employees, attendance, payroll and recruitment |
| 12 | Employee | Own records | Payslips, attendance, leave, schedules and training |
| 13 | Call Center Agent | Assigned service scope | Customer lookup, phone orders and complaints |
| 14 | Delivery Rider | Assigned deliveries | Delivery information and status updates |
| 15 | Marketing Manager | Authorized marketing scope | Promotions, loyalty and campaigns |
| 16 | Reservation Manager | Assigned branches | Reservations, banquets and events |
| 17 | Quality and Safety Officer | Assigned branches | Hygiene checks, inspections and corrective actions |
| 18 | Maintenance Officer | Assigned assets | Maintenance schedules and repair tickets |
| 19 | Hotel / Room Service Staff | Assigned hotel operations | Room service and authorized guest billing |
| 20 | Auditor | Authorized read-only scope | Audit, financial and compliance records |
| 21 | Customer | Own customer resources | Orders, reservations, profile and loyalty |

Roles must be stored as configurable data.

Authorized administrators may create custom staff roles.

Custom roles cannot bypass mandatory security boundaries.

The Customer role belongs to the customer access domain.
It must not be assignable as a privileged staff role.

## 3. High-level access matrix

Legend:

- M: Manage within explicit permissions.
- L: Limited or read-only access.
- D: Denied.

| Feature | Admin | Manager | Cashier | Waiter | Chef | Customer |
|---|---|---|---|---|---|---|
| System settings | M | L | D | D | D | D |
| Users and roles | M | L | D | D | D | D |
| POS orders | L | M | M | M | L | D |
| Payments | L | M | M | D | D | L |
| Tables | L | M | M | M | D | D |
| Kitchen | L | M | L | L | M | D |
| Menu | M | M | L | L | L | L |
| Inventory | L | M | D | D | L | D |
| Finance | L | L | D | D | D | D |
| Payroll | L | L | D | D | D | D |
| Reports | L | M | L | D | L | D |
| Audit logs | M | L | D | D | D | D |
| Customer portal | D | D | D | D | D | M |

This matrix is a high-level design.

Manage does not mean unrestricted access.

Limited access must be translated into explicit
permissions and resource restrictions.

Customer payment access means only authorized
payments and receipts associated with their own orders.

Customer access to menu data excludes internal
recipes, ingredient costs and confidential stock data.

Exact permission assignments require module-level
specification approval before implementation.

## 4. Granular permissions

Permission identifiers follow a resource and action
naming convention.

Initial examples:

- users.create
- users.read
- users.update
- users.deactivate
- roles.create
- roles.assign
- roles.permissions.update
- branches.read
- branches.manage
- orders.create
- orders.read
- orders.update
- orders.cancel
- orders.discount.approve
- payments.collect
- payments.read
- payments.refund
- payments.refund.approve
- inventory.read
- inventory.adjust
- inventory.adjust.approve
- inventory.transfer
- procurement.create
- procurement.approve
- payroll.read
- payroll.process
- payroll.approve
- finance.read
- finance.post
- finance.period.close
- reports.sales.read
- reports.finance.read
- audit.read

This is an initial permission namespace, not the
complete final permission catalog.

Each module must declare its exact permissions.

## 5. Authorization rules

Every protected API request must validate:

1. Valid authenticated session.
2. Active user account.
3. Required permission.
4. Company ownership.
5. Authorized branch scope.
6. Resource ownership or assignment.
7. Applicable business and approval rules.

Deny access when any mandatory validation fails.

Additional rules:

- Never trust a client-provided role.
- Never trust a client-provided company identifier.
- Validate client-provided branch identifiers.
- Never rely on hidden frontend buttons for security.
- Apply resource restrictions to database queries.
- Protect search, exports and reports.
- Protect real-time subscriptions.
- Protect background job execution.
- Prevent direct object reference vulnerabilities.
- Prevent unauthorized mass assignment.
- Prevent unauthorized privilege escalation.

Role assignments must be scoped to the appropriate
company, branch or resource context.

Users may have multiple authorized roles.

Permissions from one branch must not grant access
to another branch automatically.

## 6. Staff authentication

Staff authentication must provide:

- Centered Prime & Press login interface.
- Email and password authentication.
- Secure password hashing.
- Active account validation.
- Secure session creation.
- Role-aware dashboard navigation.
- Branch selection where authorized.
- Session expiration.
- Secure logout.
- Password reset.
- Account deactivation.
- Privileged account MFA.

Dashboard navigation must be based on permissions.

Direct navigation to an unauthorized route must
not grant access to protected data.

## 7. Customer access boundary

Customer-facing functionality includes:

- Public menu browsing.
- Public restaurant information.
- Authorized ordering.
- Own reservations.
- Own order history.
- Own receipts.
- Own loyalty information.
- Own profile management.
- Authorized promotions.

Customers must not access:

- Internal administration.
- Restaurant revenue and profits.
- Employee records or salaries.
- Supplier contracts and prices.
- Internal ingredient costs and recipes.
- Confidential stock quantities.
- Other customer records.
- Internal financial reports.
- System settings and audit logs.

Customer and staff authentication domains must
be logically separated.

Staff-only endpoints must reject customer sessions.

Guest ordering, if supported, requires secure
order-specific access controls.

Public endpoints must expose only explicitly
approved public fields.

## 8. Authentication security

Approved authentication architecture:

- Argon2id password hashing.
- Short-lived signed JWT access tokens.
- Rotating and revocable refresh sessions.
- Secure HttpOnly browser cookies.
- Appropriate SameSite cookie configuration.
- CSRF protection for cookie-authenticated mutations.
- HTTPS for production authentication.
- Account and IP-based login rate limiting.
- Progressive restrictions for failed login attempts.
- Expiring single-use password reset tokens.
- Privileged production account MFA.
- Server-side session revocation.
- Permission invalidation after role changes.

Additional safeguards:

- Validate token signature, issuer, audience and expiry.
- Store refresh session secrets securely.
- Detect refresh token reuse.
- Revoke compromised sessions.
- Never expose authentication secrets in logs.
- Never store authentication tokens in localStorage.
- Use generic authentication failure messages.
- Prevent account enumeration.
- Use secure signing key management and rotation.

Exact token lifetimes, password policy, MFA methods
and rate-limit thresholds require detailed approval.

## 9. Sensitive operation approvals

| Operation | Initiator | Approver |
|---|---|---|
| High-value discount | Cashier | Branch Manager |
| Paid order reversal | Cashier | Authorized Manager |
| Refund | Cashier | Authorized Manager |
| Stock adjustment | Storekeeper | Branch Manager |
| Purchase order | Procurement Officer | Authorized Manager |
| Payroll processing | HR Manager | Authorized Payroll Approver |
| Accounting period close | Accountant | Authorized Finance Approver |
| Privileged role assignment | Authorized Admin | Independent Authorized Approver |

Approval requirements:

- Configurable thresholds.
- Explicit approval permissions.
- Branch and resource scope validation.
- Independent approval for sensitive operations.
- No unauthorized self-approval.
- Approval reason recording.
- Initiator and approver identification.
- Timestamp recording.
- Auditable approval and rejection history.
- Prevent duplicate execution.
- Revalidate approved operations before execution.

An approval must apply to the exact requested
operation and its approved values.

Changing material values requires renewed approval.

Single-person emergency recovery requires a
separately approved and audited policy.

Initial administrator provisioning must use a
controlled bootstrap procedure.

## 10. Offline authorization

Offline branch operations require:

- Authenticated local users.
- Branch-scoped authorization.
- Authorized device identity.
- Time-limited offline sessions.
- Locally enforced permissions.
- Restricted privileged operations.
- Durable local audit records.
- Reconnection validation.
- Permission synchronization.
- Session revocation synchronization.

Offline authorization must not depend entirely
on continuous cloud connectivity.

Revocations made in the cloud cannot reach a
disconnected branch immediately.

This risk requires bounded offline authorization,
restricted sensitive operations and reconciliation.

Exact offline security policy will be designed
during Step 1.5.

## 11. Audit requirements

Audit relevant security and business events:

- Successful and failed authentication.
- Logout and session revocation.
- Password reset.
- MFA changes.
- User creation and deactivation.
- Role and permission changes.
- Branch access changes.
- Discounts and voids.
- Refunds and reversals.
- Stock adjustments.
- Purchase approvals.
- Payroll approvals.
- Financial period closing.
- Sensitive exports.
- Offline security events.

Audit records should include:

- Actor identity.
- Company and branch context.
- Action.
- Resource identifier.
- Timestamp.
- Request identifier.
- Result.
- Reason where applicable.
- Safe before and after values where applicable.

Audit records must be protected against unauthorized
modification and deletion.

Never include passwords, raw tokens, card numbers,
CVV values or unnecessary personal information.

## 12. Mandatory security tests

1. Unauthenticated API access rejection.
2. Invalid and expired token rejection.
3. Customer accessing admin API rejection.
4. Unauthorized role escalation rejection.
5. Cross-branch data access rejection.
6. Access to another customer's records rejection.
7. Unauthorized refund rejection.
8. Unauthorized payroll access rejection.
9. Session revocation verification.
10. Login brute-force protection.
11. CSRF protection verification.
12. Offline authorization restrictions.

Additional module-specific tests must cover:

- Resource ownership.
- Custom role restrictions.
- Multi-role scope isolation.
- Sensitive operation self-approval prevention.
- Refresh token reuse.
- Permission changes.
- Export authorization.
- Real-time subscription authorization.
- Unauthorized audit modification.

These tests are planned, not yet executed.

## 13. Implementation status

- Role architecture: APPROVED.
- Granular RBAC design: APPROVED.
- Branch-level authorization: APPROVED.
- Customer access boundary: APPROVED.
- Authentication security design: APPROVED.
- Sensitive operation approval design: APPROVED.
- Authentication implementation: PENDING.
- Authorization implementation: PENDING.
- Security regression tests: PENDING.
- Production security verification: NOT VERIFIED.

No authentication bypass or simulated successful
login is permitted.

## 14. Approval record

The product owner approved:

- 21 configurable default roles.
- Granular role-based access control.
- Branch-level permissions.
- Separate customer access.
- Authentication security.
- Sensitive operation approval workflows.

Detailed permissions, session lifetimes, approval
thresholds and database schemas remain subject
to individual implementation approval.

Refer to:

- SECURITY.md
- docs/architecture/business-requirements.md
- docs/architecture/module-dependencies.md
- docs/architecture/performance-strategy.md
