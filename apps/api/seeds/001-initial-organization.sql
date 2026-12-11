BEGIN;

SET LOCAL ROLE prime_press_owner;
SET LOCAL statement_timeout = '10s';
SET LOCAL lock_timeout = '2s';

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press'
       OR session_user <> 'prime_press_migrator'
    THEN
        RAISE EXCEPTION 'Unsafe seed target';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 15 THEN
        RAISE EXCEPTION 'Migration ledger incomplete';
    END IF;
END;
$guard$;

INSERT INTO configuration.currencies
    (code, name, symbol, minor_unit_digits)
VALUES
    ('PKR', 'Pakistani Rupee', 'Rs', 2)
ON CONFLICT (code) DO NOTHING;

INSERT INTO organization.companies
    (name, code, country_code, default_currency)
VALUES
    ('Prime & Press', 'PRIME_PRESS', 'PK', 'PKR')
ON CONFLICT (code) DO NOTHING;

INSERT INTO organization.brands
    (company_id, name, code)
SELECT
    id, 'Prime & Press', 'PRIME_PRESS'
FROM organization.companies
WHERE code = 'PRIME_PRESS'
ON CONFLICT (company_id, code) DO NOTHING;

INSERT INTO organization.branches
    (
        company_id,
        brand_id,
        code,
        name,
        country_code,
        timezone,
        currency_code,
        business_day_cutoff
    )
SELECT
    c.id,
    b.id,
    'MAIN',
    'Main Branch',
    'PK',
    'Asia/Karachi',
    'PKR',
    TIME '04:00:00'
FROM organization.companies c
JOIN organization.brands b
    ON b.company_id = c.id
WHERE c.code = 'PRIME_PRESS'
  AND b.code = 'PRIME_PRESS'
ON CONFLICT (company_id, code) DO NOTHING;

INSERT INTO access.roles
    (
        company_id,
        code,
        name,
        identity_domain,
        is_system,
        is_privileged
    )
SELECT
    c.id,
    r.code,
    r.name,
    r.domain,
    TRUE,
    r.privileged
FROM organization.companies c
CROSS JOIN (
    VALUES
    ('SUPER_ADMIN','Super Admin','STAFF',TRUE),
    ('OWNER_DIRECTOR','Owner / Director','STAFF',TRUE),
    ('BRANCH_MANAGER','Branch Manager','STAFF',FALSE),
    ('CASHIER','Cashier','STAFF',FALSE),
    ('WAITER_CAPTAIN','Waiter / Captain','STAFF',FALSE),
    ('KITCHEN_STAFF','Kitchen Staff','STAFF',FALSE),
    ('HEAD_CHEF','Head Chef','STAFF',FALSE),
    ('STOREKEEPER','Storekeeper','STAFF',FALSE),
    ('PROCUREMENT_OFFICER','Procurement Officer','STAFF',FALSE),
    ('ACCOUNTANT','Accountant','STAFF',FALSE),
    ('HR_MANAGER','HR Manager','STAFF',FALSE),
    ('EMPLOYEE','Employee','STAFF',FALSE),
    ('CALL_CENTER_AGENT','Call Center Agent','STAFF',FALSE),
    ('DELIVERY_RIDER','Delivery Rider','STAFF',FALSE),
    ('MARKETING_MANAGER','Marketing Manager','STAFF',FALSE),
    ('RESERVATION_MANAGER','Reservation Manager','STAFF',FALSE),
    ('QUALITY_SAFETY_OFFICER','Quality and Safety Officer','STAFF',FALSE),
    ('MAINTENANCE_OFFICER','Maintenance Officer','STAFF',FALSE),
    ('HOTEL_ROOM_SERVICE_STAFF','Hotel / Room Service Staff','STAFF',FALSE),
    ('AUDITOR','Auditor','STAFF',FALSE),
    ('CUSTOMER','Customer','CUSTOMER',FALSE)
) AS r(code, name, domain, privileged)
WHERE c.code = 'PRIME_PRESS'
ON CONFLICT (company_id, code) DO NOTHING;

DO $verify$
BEGIN
    IF (SELECT count(*) FROM configuration.currencies
        WHERE code = 'PKR'
        AND minor_unit_digits = 2
        AND status = 'ACTIVE') <> 1
    OR (SELECT count(*) FROM organization.companies
        WHERE code = 'PRIME_PRESS'
        AND default_currency = 'PKR') <> 1
    OR (SELECT count(*) FROM organization.brands) <> 1
    OR (SELECT count(*) FROM organization.branches
        WHERE code = 'MAIN'
        AND currency_code = 'PKR'
        AND timezone = 'Asia/Karachi'
        AND business_day_cutoff = TIME '04:00:00') <> 1
    OR (SELECT count(*) FROM access.roles) <> 21
    OR (SELECT count(*) FROM access.roles
        WHERE identity_domain = 'STAFF') <> 20
    OR (SELECT count(*) FROM access.roles
        WHERE identity_domain = 'CUSTOMER'
        AND NOT is_privileged) <> 1
    OR (SELECT count(*) FROM access.roles
        WHERE code = 'SUPER_ADMIN'
        AND is_privileged
        AND is_system) <> 1
    THEN
        RAISE EXCEPTION 'Initial seed verification failed';
    END IF;

    RAISE NOTICE 'Currency: 1/1 PASS';
    RAISE NOTICE 'Company: 1/1 PASS';
    RAISE NOTICE 'Brand: 1/1 PASS';
    RAISE NOTICE 'Branch: 1/1 PASS';
    RAISE NOTICE 'Branch currency: PKR PASS';
    RAISE NOTICE 'Business day cutoff: 04:00 PASS';
    RAISE NOTICE 'Role definitions: 21/21 PASS';
    RAISE NOTICE 'Identity domain separation: PASS';
    RAISE NOTICE 'Super Admin protection: PASS';
END;
$verify$;

COMMIT;
