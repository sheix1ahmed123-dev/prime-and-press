-- Customer identity and order ownership

ALTER TABLE crm.customers
ADD CONSTRAINT crm_customer_email_normalization
CHECK (
    (email IS NULL AND normalized_email IS NULL)
    OR (
        email IS NOT NULL
        AND normalized_email IS NOT NULL
        AND normalized_email = lower(trim(email))
    )
);

ALTER TABLE crm.customer_order_links
ADD UNIQUE (company_id,branch_id,customer_id,order_id);

ALTER TABLE delivery.delivery_orders
ADD CONSTRAINT delivery_customer_order_binding
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
REFERENCES crm.customer_order_links(
    company_id,branch_id,customer_id,order_id
);

-- Currency-bound promotions

ALTER TABLE marketing.campaigns
ADD UNIQUE (company_id,id,currency_code);

ALTER TABLE marketing.promotion_versions
ADD UNIQUE (company_id,id,currency_code);

ALTER TABLE marketing.promotion_redemptions
ADD CONSTRAINT promotion_redemption_currency_binding
FOREIGN KEY (company_id,promotion_version_id,currency_code)
REFERENCES marketing.promotion_versions(
    company_id,id,currency_code
);

ALTER TABLE marketing.promotion_redemptions
ADD CONSTRAINT promotion_customer_order_binding
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
REFERENCES crm.customer_order_links(
    company_id,branch_id,customer_id,order_id
);

-- Loyalty history and expiration integrity

ALTER TABLE crm.loyalty_transactions
ADD CONSTRAINT loyalty_expiry_integrity
CHECK (
    expires_at IS NULL
    OR (
        entry_type = 'EARN'
        AND expires_at > created_at
    )
);

ALTER TABLE crm.loyalty_transactions
ADD CONSTRAINT loyalty_no_self_reversal
CHECK (reversal_of IS NULL OR reversal_of <> id);

-- Ordering currency and session integrity

ALTER TABLE self_ordering.carts
ADD UNIQUE (
    company_id,branch_id,session_id,id,currency_code
);

ALTER TABLE self_ordering.order_submissions
ADD COLUMN currency_code varchar(3) NOT NULL;

ALTER TABLE self_ordering.order_submissions
ADD CONSTRAINT submission_cart_currency_binding
FOREIGN KEY (
    company_id,branch_id,session_id,cart_id,currency_code
)
REFERENCES self_ordering.carts(
    company_id,branch_id,session_id,id,currency_code
);

ALTER TABLE self_ordering.order_submissions
ADD CONSTRAINT submission_order_currency_binding
FOREIGN KEY (
    company_id,branch_id,order_id,currency_code
)
REFERENCES selling.orders(
    company_id,branch_id,id,currency_code
);

ALTER TABLE self_ordering.qr_codes
ADD CONSTRAINT qr_revocation_time
CHECK (revoked_at IS NULL OR revoked_at >= created_at);

ALTER TABLE self_ordering.ordering_sessions
ADD CONSTRAINT ordering_session_revocation_time
CHECK (revoked_at IS NULL OR revoked_at >= created_at);

-- Delivery integrity

ALTER TABLE delivery.delivery_fee_rules
ADD CONSTRAINT delivery_fee_threshold_integrity
CHECK (
    free_delivery_threshold_minor IS NULL
    OR free_delivery_threshold_minor >= minimum_order_minor
);

-- Reservation hold integrity

ALTER TABLE reservations.reservations
ADD CONSTRAINT reservation_hold_expiry_integrity
CHECK (
    hold_expires_at IS NULL
    OR (
        hold_expires_at > created_at
        AND hold_expires_at <= starts_at
    )
);

ALTER TABLE reservations.banquet_bookings
ADD CONSTRAINT banquet_hold_expiry_integrity
CHECK (
    hold_expires_at IS NULL
    OR (
        hold_expires_at > created_at
        AND hold_expires_at <= starts_at
    )
);

-- Published promotion protection

CREATE FUNCTION marketing.protect_published_version()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    IF OLD.status IN ('PUBLISHED','RETIRED') THEN
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'Published promotion cannot be deleted'
                USING ERRCODE = '55000';
        END IF;

        IF (
            to_jsonb(NEW) - ARRAY['status','version']
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - ARRAY['status','version']
        ) THEN
            RAISE EXCEPTION 'Published promotion rules are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF OLD.status = 'RETIRED'
           OR NEW.status NOT IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Invalid published promotion transition'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_published_version
BEFORE UPDATE OR DELETE
ON marketing.promotion_versions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_version();

-- Protect published rule children

CREATE FUNCTION marketing.protect_published_rule()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    parent_status text;
BEGIN
    IF TG_OP <> 'INSERT' THEN
        SELECT status INTO parent_status
        FROM marketing.promotion_versions
        WHERE company_id = OLD.company_id
          AND id = OLD.promotion_version_id
        FOR UPDATE;

        IF parent_status IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Published promotion children are immutable'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP <> 'DELETE' THEN
        SELECT status INTO parent_status
        FROM marketing.promotion_versions
        WHERE company_id = NEW.company_id
          AND id = NEW.promotion_version_id
        FOR UPDATE;

        IF parent_status IN ('PUBLISHED','RETIRED') THEN
            RAISE EXCEPTION 'Published promotion children are immutable'
                USING ERRCODE = '55000';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_conditions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_actions
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_branches
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

CREATE TRIGGER a_phase08_published_rule
BEFORE INSERT OR UPDATE OR DELETE
ON marketing.promotion_products
FOR EACH ROW
EXECUTE FUNCTION marketing.protect_published_rule();

-- Accepted quotation protection

CREATE FUNCTION reservations.protect_accepted_quote()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    IF OLD.status = 'ACCEPTED' THEN
        RAISE EXCEPTION 'Accepted quotation is immutable'
            USING ERRCODE = '55000';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER a_phase08_accepted_quote
BEFORE UPDATE OR DELETE
ON reservations.banquet_quotations
FOR EACH ROW
EXECUTE FUNCTION reservations.protect_accepted_quote();

-- Scoped operational indexes

CREATE INDEX phase08_loyalty_expiry_idx
ON crm.loyalty_transactions(
    company_id,account_id,expires_at
)
WHERE expires_at IS NOT NULL;

CREATE INDEX phase08_campaign_dispatch_idx
ON marketing.campaign_deliveries(
    company_id,status,created_at,id
);

CREATE INDEX phase08_session_expiry_idx
ON self_ordering.ordering_sessions(
    company_id,branch_id,expires_at
)
WHERE revoked_at IS NULL;

CREATE INDEX phase08_reservation_hold_idx
ON reservations.reservations(
    company_id,branch_id,hold_expires_at
)
WHERE status = 'HOLD';

CREATE INDEX phase08_banquet_hold_idx
ON reservations.banquet_bookings(
    company_id,branch_id,hold_expires_at
)
WHERE status = 'HOLD';

-- New functions remain inaccessible to runtime roles.

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA marketing
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA reservations
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;
