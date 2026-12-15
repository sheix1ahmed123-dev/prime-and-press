DO $$
DECLARE
    cid uuid;
    bid uuid;
    customer uuid := gen_random_uuid();
    space uuid := gen_random_uuid();
    campaign uuid := gen_random_uuid();
    promo uuid := gen_random_uuid();
    pv uuid := gen_random_uuid();
    booking uuid := gen_random_uuid();
    quote uuid := gen_random_uuid();
    blocked boolean;
    start_time timestamptz := now() + interval '2 days';
BEGIN
    SELECT company_id,id INTO STRICT cid,bid
    FROM organization.branches
    ORDER BY id
    LIMIT 1;

    -- Verify fail-closed gate before temporarily
    -- disabling selected gates inside this rollback.

    blocked := false;

    BEGIN
        INSERT INTO crm.customers(
            company_id,customer_number,display_name
        )
        VALUES (cid,'P8-TEST','Synthetic customer');
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Write gate failed';
    END IF;

    RAISE NOTICE 'OPERATIONAL WRITE GATE: PASS';

    ALTER TABLE crm.customers
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.campaigns
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_versions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_conditions
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_spaces
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_bookings
        DISABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_quotations
        DISABLE TRIGGER z_phase08_write_gate;

    -- Synthetic records exist only inside rehearsal.

    INSERT INTO crm.customers(
        id,company_id,customer_number,display_name
    )
    VALUES (
        customer,cid,'P8-TEST','Synthetic customer'
    );

    blocked := false;

    BEGIN
        UPDATE crm.customers
        SET email = 'synthetic@example.invalid',
            normalized_email = NULL
        WHERE id = customer;
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Email normalization failed';
    END IF;

    RAISE NOTICE 'CUSTOMER NORMALIZATION: PASS';

    INSERT INTO marketing.campaigns(
        id,company_id,code,name,
        starts_at,ends_at,currency_code
    )
    VALUES (
        campaign,cid,'P8-CAMP','Synthetic campaign',
        now(),now()+interval '7 days','PKR'
    );

    INSERT INTO marketing.promotions(
        id,company_id,campaign_id,code,name
    )
    VALUES (
        promo,cid,campaign,'P8-PROMO','Synthetic promotion'
    );

    INSERT INTO marketing.promotion_versions(
        id,company_id,promotion_id,version_number,
        starts_at,ends_at,currency_code,status
    )
    VALUES (
        pv,cid,promo,1,now(),
        now()+interval '7 days','PKR','DRAFT'
    );

    INSERT INTO marketing.promotion_conditions(
        company_id,promotion_version_id,
        condition_type,parameters
    )
    VALUES (
        cid,pv,'MINIMUM_SPEND','{"amount_minor":1000}'::jsonb
    );

    UPDATE marketing.promotion_versions
    SET status = 'PUBLISHED'
    WHERE id = pv;

    blocked := false;

    BEGIN
        UPDATE marketing.promotion_versions
        SET maximum_discount_minor = 500
        WHERE id = pv;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Published version protection failed';
    END IF;

    RAISE NOTICE 'PUBLISHED PROMOTION IMMUTABILITY: PASS';

    blocked := false;

    BEGIN
        UPDATE marketing.promotion_conditions
        SET parameters = '{"amount_minor":1}'::jsonb
        WHERE promotion_version_id = pv;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Published rule protection failed';
    END IF;

    RAISE NOTICE 'PUBLISHED RULE IMMUTABILITY: PASS';

    INSERT INTO reservations.banquet_spaces(
        id,company_id,branch_id,code,name,capacity
    )
    VALUES (
        space,cid,bid,'P8-SPACE','Synthetic hall',100
    );

    INSERT INTO reservations.banquet_bookings(
        id,company_id,branch_id,space_id,customer_id,
        booking_number,guest_count,starts_at,ends_at,status
    )
    VALUES (
        booking,cid,bid,space,customer,'P8-B001',50,
        start_time,start_time+interval '2 hours','CONFIRMED'
    );

    blocked := false;

    BEGIN
        INSERT INTO reservations.banquet_bookings(
            company_id,branch_id,space_id,customer_id,
            booking_number,guest_count,starts_at,ends_at,status
        )
        VALUES (
            cid,bid,space,customer,'P8-B002',40,
            start_time+interval '1 hour',
            start_time+interval '3 hours','CONFIRMED'
        );
    EXCEPTION WHEN exclusion_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Overlapping booking accepted';
    END IF;

    RAISE NOTICE 'BANQUET OVERLAP REJECTION: PASS';

    INSERT INTO reservations.banquet_bookings(
        company_id,branch_id,space_id,customer_id,
        booking_number,guest_count,starts_at,ends_at,status
    )
    VALUES (
        cid,bid,space,customer,'P8-B003',40,
        start_time+interval '2 hours',
        start_time+interval '4 hours','CONFIRMED'
    );

    RAISE NOTICE 'ADJACENT BOOKING ACCEPTANCE: PASS';

    blocked := false;

    BEGIN
        INSERT INTO reservations.banquet_bookings(
            company_id,branch_id,space_id,customer_id,
            booking_number,guest_count,starts_at,ends_at,
            hold_expires_at,status
        )
        VALUES (
            cid,bid,space,customer,'P8-B004',40,
            start_time+interval '1 day',
            start_time+interval '1 day 2 hours',
            now()-interval '1 hour','HOLD'
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid booking hold accepted';
    END IF;

    RAISE NOTICE 'INVALID HOLD REJECTION: PASS';

    INSERT INTO reservations.banquet_quotations(
        id,company_id,branch_id,booking_id,
        version_number,currency_code,subtotal_minor,
        discount_minor,tax_minor,total_minor,
        valid_until,status
    )
    VALUES (
        quote,cid,bid,booking,1,'PKR',
        10000,1000,500,9500,
        now()+interval '1 day','ACCEPTED'
    );

    blocked := false;

    BEGIN
        UPDATE reservations.banquet_quotations
        SET total_minor = 100
        WHERE id = quote;
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Accepted quotation protection failed';
    END IF;

    RAISE NOTICE 'ACCEPTED QUOTATION IMMUTABILITY: PASS';

    -- Restore all temporarily disabled write gates.

    ALTER TABLE crm.customers
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.campaigns
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_versions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE marketing.promotion_conditions
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_spaces
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_bookings
        ENABLE TRIGGER z_phase08_write_gate;

    ALTER TABLE reservations.banquet_quotations
        ENABLE TRIGGER z_phase08_write_gate;

    RAISE NOTICE 'BEHAVIORAL CHECKS: 8/8 PASS';
END;
$$;
