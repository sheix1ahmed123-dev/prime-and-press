\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = pg_catalog,public;

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (SELECT count(*) FROM migration_control.applied_migrations) <> 39 THEN
        RAISE EXCEPTION 'Unexpected migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '040-%'
    ) THEN
        RAISE EXCEPTION 'Migration 040 already applied';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('feedback','quality','maintenance')
    ) THEN
        RAISE EXCEPTION 'Phase 10 schema already exists';
    END IF;
END;
$$;

CREATE TEMP TABLE phase10_before_permissions AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase10_before_roles AS
SELECT * FROM access.role_permissions;

SET LOCAL ROLE prime_press_owner;
CREATE SCHEMA feedback;
CREATE SCHEMA quality;
CREATE SCHEMA maintenance;

CREATE FUNCTION feedback.block_unverified_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Phase 10 operational writes are disabled'
        USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION feedback.protect_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Immutable control history cannot be modified'
        USING ERRCODE = '55000';
END;
$$;

CREATE TABLE feedback.survey_templates (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
code varchar(60) NOT NULL CHECK (length(btrim(code)) > 0),
name varchar(160) NOT NULL CHECK (length(btrim(name)) > 0),
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,code)
);

CREATE INDEX survey_templates_scope_idx ON feedback.survey_templates(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.survey_templates FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.survey_templates FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.survey_versions (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
template_id uuid NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','PUBLISHED','RETIRED')),
effective_from timestamptz,
effective_to timestamptz,
CHECK (effective_to IS NULL OR
    (effective_from IS NOT NULL AND effective_to > effective_from)),
CHECK (status <> 'PUBLISHED' OR effective_from IS NOT NULL),
UNIQUE (company_id,template_id,version_number),
FOREIGN KEY (company_id,template_id)
    REFERENCES feedback.survey_templates(company_id,id)
);

CREATE INDEX survey_versions_scope_idx ON feedback.survey_versions(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.survey_versions FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.survey_versions FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.survey_questions (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
survey_version_id uuid NOT NULL,
question_code varchar(60) NOT NULL,
question_text text NOT NULL CHECK (length(btrim(question_text)) > 0),
question_type varchar(20) NOT NULL
    CHECK (question_type IN ('RATING','TEXT','BOOLEAN')),
rating_min integer,
rating_max integer,
display_order integer NOT NULL CHECK (display_order > 0),
is_required boolean NOT NULL DEFAULT true,
CHECK (
    (question_type = 'RATING'
        AND rating_min IS NOT NULL
        AND rating_max IS NOT NULL
        AND rating_min >= 0
        AND rating_max <= 100
        AND rating_max > rating_min)
    OR
    (question_type <> 'RATING'
        AND rating_min IS NULL
        AND rating_max IS NULL)
),
UNIQUE (company_id,survey_version_id,question_code),
UNIQUE (company_id,survey_version_id,display_order),
UNIQUE (company_id,survey_version_id,id,question_type),
UNIQUE (company_id,survey_version_id,id,rating_min,rating_max),
FOREIGN KEY (company_id,survey_version_id)
    REFERENCES feedback.survey_versions(company_id,id)
);

CREATE INDEX survey_questions_scope_idx ON feedback.survey_questions(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.survey_questions FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.survey_questions FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.survey_responses (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
survey_version_id uuid NOT NULL,
customer_id uuid,
order_id uuid,
submission_key varchar(100) NOT NULL,
is_anonymous boolean NOT NULL DEFAULT false,
submitted_at timestamptz NOT NULL DEFAULT now(),
CHECK (length(btrim(submission_key)) > 0),
CHECK (NOT is_anonymous OR customer_id IS NULL),
UNIQUE (company_id,submission_key),
UNIQUE (company_id,branch_id,order_id,survey_version_id),
UNIQUE (company_id,branch_id,id,survey_version_id),
FOREIGN KEY (company_id,survey_version_id)
    REFERENCES feedback.survey_versions(company_id,id),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,order_id)
    REFERENCES selling.orders(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
    REFERENCES crm.customer_order_links(company_id,branch_id,customer_id,order_id)
);

CREATE INDEX survey_responses_scope_idx ON feedback.survey_responses(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.survey_responses FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.survey_responses FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON feedback.survey_responses FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE feedback.survey_answers (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
response_id uuid NOT NULL,
survey_version_id uuid NOT NULL,
question_id uuid NOT NULL,
question_type varchar(20) NOT NULL,
rating_value integer,
rating_min integer,
rating_max integer,
text_value text,
boolean_value boolean,
CHECK (
    (question_type = 'RATING'
        AND rating_value IS NOT NULL
        AND rating_min IS NOT NULL
        AND rating_max IS NOT NULL
        AND rating_value BETWEEN rating_min AND rating_max
        AND text_value IS NULL
        AND boolean_value IS NULL)
    OR
    (question_type = 'TEXT'
        AND text_value IS NOT NULL
        AND rating_value IS NULL
        AND rating_min IS NULL
        AND rating_max IS NULL
        AND boolean_value IS NULL)
    OR
    (question_type = 'BOOLEAN'
        AND boolean_value IS NOT NULL
        AND rating_value IS NULL
        AND rating_min IS NULL
        AND rating_max IS NULL
        AND text_value IS NULL)
),
UNIQUE (company_id,branch_id,response_id,question_id),
FOREIGN KEY (company_id,branch_id,response_id,survey_version_id)
    REFERENCES feedback.survey_responses(company_id,branch_id,id,survey_version_id),
FOREIGN KEY (company_id,survey_version_id,question_id,question_type)
    REFERENCES feedback.survey_questions(company_id,survey_version_id,id,question_type),
FOREIGN KEY (company_id,survey_version_id,question_id,rating_min,rating_max)
    REFERENCES feedback.survey_questions(company_id,survey_version_id,id,rating_min,rating_max)
);

CREATE INDEX survey_answers_scope_idx ON feedback.survey_answers(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.survey_answers FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.survey_answers FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON feedback.survey_answers FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE feedback.complaint_categories (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
code varchar(60) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,code)
);

CREATE INDEX complaint_categories_scope_idx ON feedback.complaint_categories(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.complaint_categories FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.complaint_categories FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.complaint_sla_policies (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
category_id uuid NOT NULL,
priority varchar(20) NOT NULL
    CHECK (priority IN ('LOW','NORMAL','HIGH','URGENT')),
policy_version integer NOT NULL CHECK (policy_version > 0),
response_minutes integer NOT NULL CHECK (response_minutes > 0),
resolution_minutes integer NOT NULL CHECK (resolution_minutes >= response_minutes),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','RETIRED')),
UNIQUE (company_id,category_id,priority,policy_version),
UNIQUE (company_id,id,category_id,priority),
FOREIGN KEY (company_id,category_id)
    REFERENCES feedback.complaint_categories(company_id,id)
);

CREATE INDEX complaint_sla_policies_scope_idx ON feedback.complaint_sla_policies(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.complaint_sla_policies FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.complaint_sla_policies FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.complaint_tickets (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
ticket_number varchar(60) NOT NULL,
category_id uuid NOT NULL,
sla_policy_id uuid NOT NULL,
customer_id uuid,
order_id uuid,
support_case_id uuid,
assigned_employee_assignment_id uuid,
subject varchar(200) NOT NULL,
description text NOT NULL,
priority varchar(20) NOT NULL
    CHECK (priority IN ('LOW','NORMAL','HIGH','URGENT')),
status varchar(20) NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','IN_PROGRESS','RESOLVED','CLOSED')),
opened_at timestamptz NOT NULL DEFAULT now(),
response_due_at timestamptz NOT NULL,
resolution_due_at timestamptz NOT NULL,
responded_at timestamptz,
resolved_at timestamptz,
resolution_notes text,
CHECK (response_due_at > opened_at),
CHECK (resolution_due_at >= response_due_at),
CHECK (responded_at IS NULL OR responded_at >= opened_at),
CHECK (resolved_at IS NULL OR resolved_at >= opened_at),
CHECK (status NOT IN ('RESOLVED','CLOSED') OR
    (resolved_at IS NOT NULL AND
     resolution_notes IS NOT NULL AND
     length(btrim(resolution_notes)) > 0)),
UNIQUE (company_id,branch_id,ticket_number),
UNIQUE (company_id,branch_id,support_case_id),
FOREIGN KEY (company_id,sla_policy_id,category_id,priority)
    REFERENCES feedback.complaint_sla_policies(company_id,id,category_id,priority),
FOREIGN KEY (company_id,customer_id)
    REFERENCES crm.customers(company_id,id),
FOREIGN KEY (company_id,branch_id,order_id)
    REFERENCES selling.orders(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,customer_id,order_id)
    REFERENCES crm.customer_order_links(company_id,branch_id,customer_id,order_id),
FOREIGN KEY (company_id,branch_id,support_case_id)
    REFERENCES call_center.support_cases(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,assigned_employee_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id)
);

CREATE INDEX complaint_tickets_scope_idx ON feedback.complaint_tickets(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.complaint_tickets FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.complaint_tickets FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.complaint_events (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
ticket_id uuid NOT NULL,
event_id uuid NOT NULL,
event_type varchar(40) NOT NULL,
previous_status varchar(20),
new_status varchar(20),
reason text NOT NULL,
occurred_at timestamptz NOT NULL DEFAULT now(),
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,ticket_id)
    REFERENCES feedback.complaint_tickets(company_id,branch_id,id)
);

CREATE INDEX complaint_events_scope_idx ON feedback.complaint_events(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.complaint_events FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.complaint_events FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON feedback.complaint_events FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE feedback.review_links (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
platform_code varchar(60) NOT NULL,
review_url varchar(2048) NOT NULL
    CHECK (review_url ~ '^https://[^[:space:]]+$'),
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,platform_code)
);

CREATE INDEX review_links_scope_idx ON feedback.review_links(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.review_links FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.review_links FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE feedback.rating_snapshots (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
survey_version_id uuid NOT NULL,
business_date date NOT NULL,
response_count bigint NOT NULL CHECK (response_count >= 0),
normalized_average numeric(7,4),
CHECK (
    (response_count = 0 AND normalized_average IS NULL)
    OR
    (response_count > 0 AND normalized_average IS NOT NULL
        AND normalized_average BETWEEN 0 AND 100)
),
UNIQUE (company_id,branch_id,survey_version_id,business_date),
FOREIGN KEY (company_id,survey_version_id)
    REFERENCES feedback.survey_versions(company_id,id)
);

CREATE INDEX rating_snapshots_scope_idx ON feedback.rating_snapshots(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON feedback.rating_snapshots FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON feedback.rating_snapshots FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON feedback.rating_snapshots FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE maintenance.asset_categories (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
code varchar(60) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,code)
);

CREATE INDEX asset_categories_scope_idx ON maintenance.asset_categories(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.asset_categories FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.asset_categories FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.asset_locations (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
code varchar(60) NOT NULL,
name varchar(160) NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,branch_id,code)
);

CREATE INDEX asset_locations_scope_idx ON maintenance.asset_locations(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.asset_locations FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.asset_locations FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.assets (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
category_id uuid NOT NULL,
location_id uuid NOT NULL,
asset_code varchar(60) NOT NULL,
name varchar(160) NOT NULL,
serial_number varchar(160),
acquired_on date,
retired_on date,
retirement_approval_id uuid,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE','UNDER_REPAIR','RETIRED')),
CHECK (retired_on IS NULL OR acquired_on IS NULL OR retired_on >= acquired_on),
CHECK (status <> 'RETIRED' OR
    (retired_on IS NOT NULL AND retirement_approval_id IS NOT NULL)),
UNIQUE (company_id,branch_id,asset_code),
FOREIGN KEY (company_id,category_id)
    REFERENCES maintenance.asset_categories(company_id,id),
FOREIGN KEY (company_id,branch_id,location_id)
    REFERENCES maintenance.asset_locations(company_id,branch_id,id),
FOREIGN KEY (company_id,retirement_approval_id)
    REFERENCES audit.approval_requests(company_id,id)
);

CREATE INDEX assets_scope_idx ON maintenance.assets(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.assets FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.assets FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.asset_status_history (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
event_id uuid NOT NULL,
previous_status varchar(20),
new_status varchar(20) NOT NULL,
reason text NOT NULL,
occurred_at timestamptz NOT NULL DEFAULT now(),
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id)
);

CREATE INDEX asset_status_history_scope_idx ON maintenance.asset_status_history(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.asset_status_history FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.asset_status_history FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON maintenance.asset_status_history FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE maintenance.maintenance_schedules (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
schedule_code varchar(60) NOT NULL,
interval_days integer NOT NULL CHECK (interval_days > 0),
next_due_on date NOT NULL,
last_completed_on date,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','PAUSED','RETIRED')),
CHECK (last_completed_on IS NULL OR next_due_on > last_completed_on),
UNIQUE (company_id,branch_id,asset_id,schedule_code),
UNIQUE (company_id,branch_id,asset_id,id),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id)
);

CREATE INDEX maintenance_schedules_scope_idx ON maintenance.maintenance_schedules(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.maintenance_schedules FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.maintenance_schedules FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.maintenance_work_orders (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
schedule_id uuid,
assigned_employee_assignment_id uuid,
work_order_number varchar(60) NOT NULL,
work_type varchar(20) NOT NULL
    CHECK (work_type IN ('PREVENTIVE','REPAIR','INSPECTION')),
priority varchar(20) NOT NULL
    CHECK (priority IN ('LOW','NORMAL','HIGH','URGENT')),
description text NOT NULL,
opened_at timestamptz NOT NULL DEFAULT now(),
due_at timestamptz,
completed_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','IN_PROGRESS','COMPLETED','CANCELLED')),
CHECK (due_at IS NULL OR due_at >= opened_at),
CHECK (completed_at IS NULL OR completed_at >= opened_at),
CHECK (status <> 'COMPLETED' OR completed_at IS NOT NULL),
UNIQUE (company_id,branch_id,work_order_number),
UNIQUE (company_id,branch_id,asset_id,id),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,asset_id,schedule_id)
    REFERENCES maintenance.maintenance_schedules(company_id,branch_id,asset_id,id),
FOREIGN KEY (company_id,branch_id,assigned_employee_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id)
);

CREATE INDEX maintenance_work_orders_scope_idx ON maintenance.maintenance_work_orders(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.maintenance_work_orders FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.maintenance_work_orders FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.work_order_events (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
work_order_id uuid NOT NULL,
event_id uuid NOT NULL,
event_type varchar(40) NOT NULL,
previous_status varchar(20),
new_status varchar(20),
reason text NOT NULL,
occurred_at timestamptz NOT NULL DEFAULT now(),
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,work_order_id)
    REFERENCES maintenance.maintenance_work_orders(company_id,branch_id,id)
);

CREATE INDEX work_order_events_scope_idx ON maintenance.work_order_events(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.work_order_events FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.work_order_events FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON maintenance.work_order_events FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE maintenance.maintenance_service_records (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
work_order_id uuid NOT NULL,
asset_id uuid NOT NULL,
performed_by_assignment_id uuid,
supplier_id uuid,
service_notes text NOT NULL,
completed_at timestamptz NOT NULL,
UNIQUE (company_id,branch_id,work_order_id),
FOREIGN KEY (company_id,branch_id,asset_id,work_order_id)
    REFERENCES maintenance.maintenance_work_orders(company_id,branch_id,asset_id,id),
FOREIGN KEY (company_id,branch_id,performed_by_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id),
FOREIGN KEY (company_id,supplier_id)
    REFERENCES suppliers.suppliers(company_id,id)
);

CREATE INDEX maintenance_service_records_scope_idx ON maintenance.maintenance_service_records(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.maintenance_service_records FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.maintenance_service_records FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON maintenance.maintenance_service_records FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE maintenance.asset_warranties (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
supplier_id uuid,
warranty_reference varchar(100) NOT NULL,
starts_on date NOT NULL,
ends_on date NOT NULL,
coverage_notes text,
CHECK (ends_on >= starts_on),
UNIQUE (company_id,branch_id,asset_id,warranty_reference),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id),
FOREIGN KEY (company_id,supplier_id)
    REFERENCES suppliers.suppliers(company_id,id)
);

CREATE INDEX asset_warranties_scope_idx ON maintenance.asset_warranties(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.asset_warranties FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.asset_warranties FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.maintenance_contracts (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
supplier_id uuid NOT NULL,
contract_number varchar(100) NOT NULL,
starts_on date NOT NULL,
ends_on date NOT NULL,
currency_code varchar(3) NOT NULL
    REFERENCES configuration.currencies(code),
contract_minor bigint NOT NULL CHECK (contract_minor >= 0),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','ACTIVE','EXPIRED','TERMINATED')),
CHECK (ends_on > starts_on),
UNIQUE (company_id,branch_id,contract_number,asset_id),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id),
FOREIGN KEY (company_id,supplier_id)
    REFERENCES suppliers.suppliers(company_id,id)
);

CREATE INDEX maintenance_contracts_scope_idx ON maintenance.maintenance_contracts(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.maintenance_contracts FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.maintenance_contracts FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE maintenance.maintenance_costs (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
work_order_id uuid NOT NULL,
cost_event_id uuid NOT NULL,
cost_type varchar(20) NOT NULL
    CHECK (cost_type IN ('LABOR','PARTS','SERVICE','OTHER')),
currency_code varchar(3) NOT NULL
    REFERENCES configuration.currencies(code),
amount_minor bigint NOT NULL CHECK (amount_minor > 0),
journal_id uuid,
posting_status varchar(20) NOT NULL DEFAULT 'PENDING'
    CHECK (posting_status IN ('PENDING','POSTED','REJECTED')),
CHECK (posting_status <> 'POSTED' OR journal_id IS NOT NULL),
UNIQUE (company_id,cost_event_id),
UNIQUE (company_id,journal_id),
FOREIGN KEY (company_id,branch_id,work_order_id)
    REFERENCES maintenance.maintenance_work_orders(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,journal_id)
    REFERENCES finance.journal_entries(company_id,branch_id,id)
);

CREATE INDEX maintenance_costs_scope_idx ON maintenance.maintenance_costs(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON maintenance.maintenance_costs FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON maintenance.maintenance_costs FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.checklist_templates (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
code varchar(60) NOT NULL,
name varchar(160) NOT NULL,
checklist_type varchar(20) NOT NULL
    CHECK (checklist_type IN ('HACCP','HYGIENE','SAFETY','OTHER')),
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','INACTIVE')),
UNIQUE (company_id,code)
);

CREATE INDEX checklist_templates_scope_idx ON quality.checklist_templates(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.checklist_templates FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.checklist_templates FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.checklist_versions (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
template_id uuid NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','RETIRED')),
approved_by uuid,
approved_at timestamptz,
CHECK (status <> 'APPROVED' OR
    (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
UNIQUE (company_id,template_id,version_number),
FOREIGN KEY (company_id,template_id)
    REFERENCES quality.checklist_templates(company_id,id),
FOREIGN KEY (company_id,approved_by)
    REFERENCES identity.users(company_id,id)
);

CREATE INDEX checklist_versions_scope_idx ON quality.checklist_versions(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.checklist_versions FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.checklist_versions FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.checklist_items (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
checklist_version_id uuid NOT NULL,
item_code varchar(60) NOT NULL,
requirement_text text NOT NULL,
display_order integer NOT NULL CHECK (display_order > 0),
is_critical boolean NOT NULL DEFAULT false,
UNIQUE (company_id,checklist_version_id,item_code),
UNIQUE (company_id,checklist_version_id,display_order),
UNIQUE (company_id,checklist_version_id,id),
FOREIGN KEY (company_id,checklist_version_id)
    REFERENCES quality.checklist_versions(company_id,id)
);

CREATE INDEX checklist_items_scope_idx ON quality.checklist_items(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.checklist_items FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.checklist_items FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.inspection_schedules (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
checklist_version_id uuid NOT NULL,
schedule_code varchar(60) NOT NULL,
interval_days integer NOT NULL CHECK (interval_days > 0),
next_due_at timestamptz NOT NULL,
status varchar(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE','PAUSED','RETIRED')),
UNIQUE (company_id,branch_id,schedule_code),
UNIQUE (company_id,branch_id,id,checklist_version_id),
FOREIGN KEY (company_id,checklist_version_id)
    REFERENCES quality.checklist_versions(company_id,id)
);

CREATE INDEX inspection_schedules_scope_idx ON quality.inspection_schedules(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.inspection_schedules FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.inspection_schedules FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.inspections (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
checklist_version_id uuid NOT NULL,
schedule_id uuid,
inspector_assignment_id uuid NOT NULL,
inspection_number varchar(60) NOT NULL,
started_at timestamptz NOT NULL DEFAULT now(),
completed_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'IN_PROGRESS'
    CHECK (status IN ('IN_PROGRESS','COMPLETED','CANCELLED')),
overall_result varchar(20)
    CHECK (overall_result IN ('PASS','FAIL')),
CHECK (completed_at IS NULL OR completed_at >= started_at),
CHECK (status <> 'COMPLETED' OR
    (completed_at IS NOT NULL AND overall_result IS NOT NULL)),
UNIQUE (company_id,branch_id,inspection_number),
UNIQUE (company_id,branch_id,id,checklist_version_id),
FOREIGN KEY (company_id,checklist_version_id)
    REFERENCES quality.checklist_versions(company_id,id),
FOREIGN KEY (company_id,branch_id,schedule_id,checklist_version_id)
    REFERENCES quality.inspection_schedules(company_id,branch_id,id,checklist_version_id),
FOREIGN KEY (company_id,branch_id,inspector_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id)
);

CREATE INDEX inspections_scope_idx ON quality.inspections(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.inspections FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.inspections FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.inspection_results (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
inspection_id uuid NOT NULL,
checklist_version_id uuid NOT NULL,
checklist_item_id uuid NOT NULL,
result varchar(20) NOT NULL
    CHECK (result IN ('PASS','FAIL','NOT_APPLICABLE')),
notes text,
checked_at timestamptz NOT NULL DEFAULT now(),
CHECK (result <> 'FAIL' OR
    (notes IS NOT NULL AND length(btrim(notes)) > 0)),
UNIQUE (company_id,branch_id,inspection_id,checklist_item_id),
FOREIGN KEY (company_id,branch_id,inspection_id,checklist_version_id)
    REFERENCES quality.inspections(company_id,branch_id,id,checklist_version_id),
FOREIGN KEY (company_id,checklist_version_id,checklist_item_id)
    REFERENCES quality.checklist_items(company_id,checklist_version_id,id)
);

CREATE INDEX inspection_results_scope_idx ON quality.inspection_results(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.inspection_results FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.inspection_results FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON quality.inspection_results FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE quality.temperature_limit_versions (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at),
limit_code varchar(60) NOT NULL,
version_number integer NOT NULL CHECK (version_number > 0),
measurement_unit varchar(1) NOT NULL
    CHECK (measurement_unit IN ('C','F')),
minimum_value numeric(10,3) NOT NULL,
maximum_value numeric(10,3) NOT NULL,
approved_by uuid,
approved_at timestamptz,
status varchar(20) NOT NULL DEFAULT 'DRAFT'
    CHECK (status IN ('DRAFT','APPROVED','RETIRED')),
CHECK (minimum_value <= maximum_value),
CHECK (status <> 'APPROVED' OR
    (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
UNIQUE (company_id,limit_code,version_number),
UNIQUE (company_id,id,measurement_unit,minimum_value,maximum_value),
FOREIGN KEY (company_id,approved_by)
    REFERENCES identity.users(company_id,id)
);

CREATE INDEX temperature_limit_versions_scope_idx ON quality.temperature_limit_versions(company_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.temperature_limit_versions FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.temperature_limit_versions FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.temperature_logs (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
asset_id uuid NOT NULL,
limit_version_id uuid NOT NULL,
recorded_by_assignment_id uuid NOT NULL,
measurement_unit varchar(1) NOT NULL
    CHECK (measurement_unit IN ('C','F')),
measured_value numeric(10,3) NOT NULL,
minimum_value numeric(10,3) NOT NULL,
maximum_value numeric(10,3) NOT NULL,
measured_at timestamptz NOT NULL,
measurement_event_id uuid NOT NULL,
result varchar(20) GENERATED ALWAYS AS (
    CASE WHEN measured_value BETWEEN minimum_value AND maximum_value
        THEN 'PASS' ELSE 'FAIL' END
) STORED,
UNIQUE (company_id,measurement_event_id),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,recorded_by_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id),
FOREIGN KEY (company_id,limit_version_id,measurement_unit,minimum_value,maximum_value)
    REFERENCES quality.temperature_limit_versions(company_id,id,measurement_unit,minimum_value,maximum_value)
);

CREATE INDEX temperature_logs_scope_idx ON quality.temperature_logs(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.temperature_logs FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.temperature_logs FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON quality.temperature_logs FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE TABLE quality.safety_incidents (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
incident_number varchar(60) NOT NULL,
asset_id uuid,
production_batch_id uuid,
reported_by_assignment_id uuid NOT NULL,
severity varchar(20) NOT NULL
    CHECK (severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
description text NOT NULL,
occurred_at timestamptz NOT NULL,
status varchar(20) NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','INVESTIGATING','RESOLVED','CLOSED')),
UNIQUE (company_id,branch_id,incident_number),
FOREIGN KEY (company_id,branch_id,asset_id)
    REFERENCES maintenance.assets(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,production_batch_id)
    REFERENCES production.production_batches(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,reported_by_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id)
);

CREATE INDEX safety_incidents_scope_idx ON quality.safety_incidents(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.safety_incidents FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.safety_incidents FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.corrective_actions (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
inspection_result_id uuid,
temperature_log_id uuid,
incident_id uuid,
assigned_employee_assignment_id uuid NOT NULL,
verified_by_assignment_id uuid,
action_description text NOT NULL,
due_at timestamptz NOT NULL,
completed_at timestamptz,
verified_at timestamptz,
verification_notes text,
status varchar(20) NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN','IN_PROGRESS','COMPLETED','VERIFIED','CLOSED')),
CHECK (num_nonnulls(inspection_result_id,temperature_log_id,incident_id) = 1),
CHECK (due_at >= created_at),
CHECK (completed_at IS NULL OR completed_at >= created_at),
CHECK (verified_at IS NULL OR
    (completed_at IS NOT NULL AND verified_at >= completed_at)),
CHECK (status NOT IN ('COMPLETED','VERIFIED','CLOSED') OR completed_at IS NOT NULL),
CHECK (status NOT IN ('VERIFIED','CLOSED') OR
    (verified_at IS NOT NULL
        AND verified_by_assignment_id IS NOT NULL
        AND verified_by_assignment_id <> assigned_employee_assignment_id
        AND verification_notes IS NOT NULL
        AND length(btrim(verification_notes)) > 0)),
FOREIGN KEY (company_id,branch_id,inspection_result_id)
    REFERENCES quality.inspection_results(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,temperature_log_id)
    REFERENCES quality.temperature_logs(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,incident_id)
    REFERENCES quality.safety_incidents(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,assigned_employee_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id,verified_by_assignment_id)
    REFERENCES hr.employee_assignments(company_id,branch_id,id)
);

CREATE INDEX corrective_actions_scope_idx ON quality.corrective_actions(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.corrective_actions FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.corrective_actions FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TABLE quality.corrective_action_events (
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
company_id uuid NOT NULL REFERENCES organization.companies(id),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now(),
created_by uuid,
version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
UNIQUE (company_id,id),
FOREIGN KEY (company_id,created_by)
    REFERENCES identity.users(company_id,id),
CHECK (updated_at >= created_at)
,branch_id uuid NOT NULL,
UNIQUE (company_id,branch_id,id),
FOREIGN KEY (company_id,branch_id)
    REFERENCES organization.branches(company_id,id),
corrective_action_id uuid NOT NULL,
event_id uuid NOT NULL,
event_type varchar(40) NOT NULL,
previous_status varchar(20),
new_status varchar(20),
reason text NOT NULL,
occurred_at timestamptz NOT NULL DEFAULT now(),
UNIQUE (company_id,event_id),
FOREIGN KEY (company_id,branch_id,corrective_action_id)
    REFERENCES quality.corrective_actions(company_id,branch_id,id)
);

CREATE INDEX corrective_action_events_scope_idx ON quality.corrective_action_events(company_id,branch_id,created_at DESC,id);

CREATE TRIGGER z_phase10_write_gate BEFORE INSERT OR UPDATE OR DELETE ON quality.corrective_action_events FOR EACH ROW EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER z_phase10_truncate_gate BEFORE TRUNCATE ON quality.corrective_action_events FOR EACH STATEMENT EXECUTE FUNCTION feedback.block_unverified_write();

CREATE TRIGGER a_phase10_immutable_history BEFORE UPDATE OR DELETE ON quality.corrective_action_events FOR EACH ROW EXECUTE FUNCTION feedback.protect_history();

CREATE INDEX complaint_tickets_sla_idx
ON feedback.complaint_tickets
(company_id,branch_id,status,resolution_due_at);

CREATE INDEX complaint_events_ticket_idx
ON feedback.complaint_events
(company_id,branch_id,ticket_id,occurred_at);

CREATE INDEX survey_responses_version_idx
ON feedback.survey_responses
(company_id,branch_id,survey_version_id,submitted_at);

CREATE INDEX inspection_schedules_due_idx
ON quality.inspection_schedules
(company_id,branch_id,status,next_due_at);

CREATE INDEX temperature_logs_asset_idx
ON quality.temperature_logs
(company_id,branch_id,asset_id,measured_at DESC);

CREATE INDEX corrective_actions_due_idx
ON quality.corrective_actions
(company_id,branch_id,status,due_at);

CREATE INDEX safety_incidents_status_idx
ON quality.safety_incidents
(company_id,branch_id,status,severity);

CREATE INDEX maintenance_schedules_due_idx
ON maintenance.maintenance_schedules
(company_id,branch_id,status,next_due_on);

CREATE INDEX maintenance_work_orders_status_idx
ON maintenance.maintenance_work_orders
(company_id,branch_id,status,due_at);

CREATE INDEX asset_warranties_expiry_idx
ON maintenance.asset_warranties
(company_id,branch_id,ends_on);

CREATE INDEX maintenance_contracts_expiry_idx
ON maintenance.maintenance_contracts
(company_id,branch_id,status,ends_on);

CREATE INDEX maintenance_costs_order_idx
ON maintenance.maintenance_costs
(company_id,branch_id,work_order_id);

REVOKE ALL ON SCHEMA feedback FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA feedback FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA feedback FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA quality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA quality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA quality FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA maintenance FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA maintenance FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA maintenance FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

INSERT INTO access.permissions
(code,module_code,name,identity_domain,is_sensitive,requires_approval)
VALUES
('feedback.surveys.read',22,'Read survey configuration','STAFF',TRUE,FALSE),
('feedback.responses.read',22,'Read restricted survey responses','STAFF',TRUE,FALSE),
('feedback.complaints.read',22,'Read complaint records','STAFF',TRUE,FALSE),
('feedback.analytics.read',22,'Read feedback analytics','STAFF',TRUE,FALSE),
('feedback.surveys.manage',22,'Manage survey configuration','STAFF',TRUE,TRUE),
('feedback.complaints.manage',22,'Manage complaints','STAFF',TRUE,TRUE),
('feedback.complaints.close',22,'Close complaints','STAFF',TRUE,TRUE),

('quality.checklists.read',26,'Read quality checklists','STAFF',TRUE,FALSE),
('quality.inspections.read',26,'Read inspection records','STAFF',TRUE,FALSE),
('quality.temperatures.read',26,'Read temperature records','STAFF',TRUE,FALSE),
('quality.incidents.read',26,'Read incidents and corrective actions','STAFF',TRUE,FALSE),
('quality.configuration.manage',26,'Manage quality configuration','STAFF',TRUE,TRUE),
('quality.inspections.manage',26,'Manage inspections','STAFF',TRUE,TRUE),
('quality.corrective_actions.close',26,'Verify and close corrective actions','STAFF',TRUE,TRUE),

('maintenance.assets.read',27,'Read asset register','STAFF',TRUE,FALSE),
('maintenance.schedules.read',27,'Read maintenance schedules','STAFF',TRUE,FALSE),
('maintenance.work_orders.read',27,'Read maintenance work orders','STAFF',TRUE,FALSE),
('maintenance.contracts.read',27,'Read restricted contracts and costs','STAFF',TRUE,FALSE),
('maintenance.assets.manage',27,'Manage asset records','STAFF',TRUE,TRUE),
('maintenance.work_orders.manage',27,'Manage maintenance work orders','STAFF',TRUE,TRUE),
('maintenance.assets.retire',27,'Approve asset retirement','STAFF',TRUE,TRUE);

RESET ROLE;

DO $$
DECLARE
    item record;
    table_count integer;
    gate_count integer;
    truncate_count integer;
    history_count integer;
BEGIN

    SELECT count(*) INTO table_count
    FROM pg_tables
    WHERE schemaname IN ('feedback','quality','maintenance');

    IF table_count <> 33 THEN
        RAISE EXCEPTION 'Incorrect table count: %',table_count;
    END IF;

    IF EXISTS (
        SELECT schemaname
        FROM pg_tables
        WHERE schemaname IN ('feedback','quality','maintenance')
        GROUP BY schemaname
        HAVING count(*) <> 11
    ) THEN
        RAISE EXCEPTION 'Incorrect module table count';
    END IF;

    SELECT count(*) INTO gate_count
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('feedback','quality','maintenance')
      AND t.tgname = 'z_phase10_write_gate'
      AND t.tgenabled = 'O';

    IF gate_count <> 33 THEN
        RAISE EXCEPTION 'Incorrect write gate count';
    END IF;

    SELECT count(*) INTO truncate_count
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('feedback','quality','maintenance')
      AND t.tgname = 'z_phase10_truncate_gate'
      AND t.tgenabled = 'O';

    IF truncate_count <> 33 THEN
        RAISE EXCEPTION 'Incorrect truncate gate count';
    END IF;

    SELECT count(*) INTO history_count
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('feedback','quality','maintenance')
      AND t.tgname = 'a_phase10_immutable_history'
      AND t.tgenabled = 'O';

    IF history_count <> 10 THEN
        RAISE EXCEPTION 'Incorrect immutable history count: %',history_count;
    END IF;

    IF (
        SELECT count(*) FROM access.permissions
        WHERE code ~ '^(feedback|quality|maintenance)\.'
    ) <> 21 THEN
        RAISE EXCEPTION 'Incorrect permission count';
    END IF;

    IF (
        SELECT count(*) FROM access.permissions
        WHERE code ~ '^(feedback|quality|maintenance)\.'
          AND requires_approval = FALSE
          AND identity_domain = 'STAFF'
    ) <> 12 THEN
        RAISE EXCEPTION 'Incorrect read permission count';
    END IF;

    IF (
        SELECT count(*) FROM access.permissions
        WHERE code ~ '^(feedback|quality|maintenance)\.'
          AND requires_approval = TRUE
          AND identity_domain = 'STAFF'
    ) <> 9 THEN
        RAISE EXCEPTION 'Incorrect controlled permission count';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_before_permissions
        EXCEPT
        SELECT * FROM access.permissions
    ) THEN
        RAISE EXCEPTION 'Previous permissions modified';
    END IF;

    IF (
        SELECT count(*) FROM access.permissions
    ) <> (
        SELECT count(*) + 21 FROM phase10_before_permissions
    ) THEN
        RAISE EXCEPTION 'Unexpected permission changes';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_before_roles
        EXCEPT
        SELECT * FROM access.role_permissions
    ) OR EXISTS (
        SELECT * FROM access.role_permissions
        EXCEPT
        SELECT * FROM phase10_before_roles
    ) THEN
        RAISE EXCEPTION 'Existing role permissions modified';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN ('feedback','quality','maintenance')
    LOOP
        IF has_table_privilege(
            'prime_press_runtime',
            format('%I.%I',item.schemaname,item.tablename),
            'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'
        ) THEN
            RAISE EXCEPTION 'Unexpected runtime table access: %',item;
        END IF;

        IF has_any_column_privilege(
            'prime_press_runtime',
            format('%I.%I',item.schemaname,item.tablename),
            'SELECT,INSERT,UPDATE,REFERENCES'
        ) THEN
            RAISE EXCEPTION 'Unexpected runtime column access: %',item;
        END IF;
    END LOOP;

    RAISE NOTICE 'TABLES: 33/33 PASS';
    RAISE NOTICE 'WRITE GATES: 33/33 PASS';
    RAISE NOTICE 'TRUNCATE GATES: 33/33 PASS';
    RAISE NOTICE 'IMMUTABLE HISTORY: 10/10 PASS';
    RAISE NOTICE 'PERMISSIONS: 21/21 PASS';
    RAISE NOTICE 'EXISTING ROLE PERMISSIONS: PRESERVED';
    RAISE NOTICE 'RUNTIME TABLE AND COLUMN ACCESS: DENIED';

END;
$$;

SELECT schemaname,count(*) AS tables
FROM pg_tables
WHERE schemaname IN ('feedback','quality','maintenance')
GROUP BY schemaname
ORDER BY schemaname;

SELECT n.nspname AS schema_name,
       count(*) AS constraints
FROM pg_constraint c
JOIN pg_class t ON t.oid = c.conrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname IN ('feedback','quality','maintenance')
GROUP BY n.nspname
ORDER BY n.nspname;

SELECT n.nspname AS schema_name,
       count(*) AS foreign_keys
FROM pg_constraint c
JOIN pg_class t ON t.oid = c.conrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname IN ('feedback','quality','maintenance')
AND c.contype = 'f'
GROUP BY n.nspname
ORDER BY n.nspname;

SELECT schemaname,count(*) AS indexes
FROM pg_indexes
WHERE schemaname IN ('feedback','quality','maintenance')
GROUP BY schemaname
ORDER BY schemaname;

ROLLBACK;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('feedback','quality','maintenance')
    ) THEN
        RAISE EXCEPTION 'Rollback verification failed';
    END IF;

    IF (SELECT count(*) FROM migration_control.applied_migrations) <> 39 THEN
        RAISE EXCEPTION 'Migration history changed';
    END IF;

    RAISE NOTICE 'ROLLBACK VERIFICATION: PASS';
END;
$$;
