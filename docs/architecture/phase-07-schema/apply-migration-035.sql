\set ON_ERROR_STOP on

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 34 THEN
        RAISE EXCEPTION 'Incorrect migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN (
            'hr','payroll','workforce',
            'employee_portal','training'
        )
    ) THEN
        RAISE EXCEPTION 'Phase 7 schemas already exist';
    END IF;
END;
$$;

SET LOCAL ROLE prime_press_owner;

CREATE SCHEMA hr AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA hr FROM PUBLIC;

CREATE SCHEMA payroll AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA payroll FROM PUBLIC;

CREATE SCHEMA workforce AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA workforce FROM PUBLIC;

CREATE SCHEMA employee_portal AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA employee_portal FROM PUBLIC;

CREATE SCHEMA training AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA training FROM PUBLIC;

CREATE TABLE hr.departments (
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(200) NOT NULL,
    parent_id uuid,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE hr.departments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE hr.designations (
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    department_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(200) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE hr.designations ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE hr.employees (
    company_id uuid NOT NULL,
    display_name varchar(200) NOT NULL,
    employee_number varchar(200) NOT NULL,
    employment_status varchar(200) NOT NULL,
    hire_date date NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    termination_date date,
    user_id uuid,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE hr.employees ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE hr.employee_assignments (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    department_id uuid NOT NULL,
    designation_id uuid NOT NULL,
    effective_from date NOT NULL,
    effective_to date,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    manager_employee_id uuid,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON hr.employee_assignments (company_id,employee_id,id);

CREATE TABLE hr.employment_contracts (
    company_id uuid NOT NULL,
    contract_number varchar(200) NOT NULL,
    employee_id uuid NOT NULL,
    employment_type varchar(200) NOT NULL,
    end_date date,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    start_date date NOT NULL,
    status varchar(200) NOT NULL,
    stored_file_id uuid,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE hr.employment_contracts ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON hr.employment_contracts (company_id,employee_id,id);

CREATE TABLE hr.employee_documents (
    company_id uuid NOT NULL,
    document_type varchar(200) NOT NULL,
    employee_id uuid NOT NULL,
    expires_on date,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    issued_on date NOT NULL,
    stored_file_id uuid,
    verification_status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE hr.employee_documents ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON hr.employee_documents (company_id,employee_id,id);

CREATE TABLE hr.employee_status_history (
    actor_user_id uuid NOT NULL,
    company_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    effective_at timestamptz NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    new_status varchar(200) NOT NULL,
    previous_status varchar(200),
    reason varchar(4000) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE hr.employee_status_history ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON hr.employee_status_history (company_id,employee_id,id);

CREATE TABLE payroll.salary_structures (
    approval_request_id uuid,
    base_salary_minor bigint NOT NULL CHECK (base_salary_minor >= 0),
    company_id uuid NOT NULL,
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    effective_from date NOT NULL,
    effective_to date,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    pay_frequency varchar(200) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE payroll.salary_structures ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON payroll.salary_structures (company_id,employee_id,id);

CREATE TABLE payroll.salary_components (
    calculation_type varchar(200) NOT NULL,
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    component_type varchar(200) NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(200) NOT NULL,
    status varchar(200) NOT NULL,
    tax_treatment varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE payroll.salary_components ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE payroll.employee_salary_components (
    company_id uuid NOT NULL,
    component_id uuid NOT NULL,
    effective_from date NOT NULL,
    effective_to date,
    employee_id uuid NOT NULL,
    fixed_minor bigint CHECK (fixed_minor >= 0),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    rate numeric(20,6),
    salary_structure_id uuid NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE payroll.employee_salary_components ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON payroll.employee_salary_components (company_id,employee_id,id);

CREATE TABLE payroll.payroll_periods (
    calendar_id uuid NOT NULL,
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    end_date date,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_date date NOT NULL,
    start_date date NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE payroll.payroll_periods ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE payroll.payroll_runs (
    approval_request_id uuid,
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    created_by uuid NOT NULL,
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key varchar(200) NOT NULL,
    period_id uuid NOT NULL,
    policy_version_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE TABLE payroll.payroll_run_employees (
    base_minor bigint NOT NULL CHECK (base_minor >= 0),
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    deduction_minor bigint NOT NULL CHECK (deduction_minor >= 0),
    employee_id uuid NOT NULL,
    gross_minor bigint NOT NULL CHECK (gross_minor >= 0),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    net_minor bigint NOT NULL CHECK (net_minor >= 0),
    period_id uuid NOT NULL,
    run_id uuid NOT NULL,
    salary_structure_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON payroll.payroll_run_employees (company_id,employee_id,id);

CREATE TABLE payroll.payroll_run_lines (
    amount_minor bigint NOT NULL CHECK (amount_minor >= 0),
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    component_id uuid NOT NULL,
    component_type varchar(200) NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    quantity numeric(20,6) NOT NULL,
    rate numeric(20,6),
    run_employee_id uuid NOT NULL,
    source_id uuid,
    source_type varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE payroll.payroll_run_lines ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.payroll_run_lines ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON payroll.payroll_run_lines (company_id,employee_id,id);

CREATE TABLE payroll.payroll_adjustments (
    amount_minor bigint NOT NULL CHECK (amount_minor >= 0),
    approval_request_id uuid,
    company_id uuid NOT NULL,
    component_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    period_id uuid NOT NULL,
    reason varchar(4000) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE payroll.payroll_adjustments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON payroll.payroll_adjustments (company_id,employee_id,id);

CREATE TABLE payroll.payslips (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payslip_number varchar(200) NOT NULL,
    published_at timestamptz,
    run_employee_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    stored_file_id uuid,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE payroll.payslips ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.payslips ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON payroll.payslips (company_id,employee_id,id);

CREATE TABLE payroll.salary_disbursements (
    amount_minor bigint NOT NULL CHECK (amount_minor >= 0),
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key varchar(200) NOT NULL,
    provider_reference varchar(200),
    run_employee_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE payroll.salary_disbursements ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.salary_disbursements ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON payroll.salary_disbursements (company_id,employee_id,id);

CREATE TABLE payroll.payroll_posting_events (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    journal_entry_id uuid,
    payload_digest bytea NOT NULL CHECK (octet_length(payload_digest) = 32),
    run_id uuid NOT NULL,
    source_event_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

ALTER TABLE payroll.payroll_posting_events ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.payroll_posting_events ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE TABLE workforce.shift_templates (
    branch_id uuid NOT NULL,
    break_minutes integer NOT NULL CHECK (break_minutes >= 0),
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    end_day_offset integer NOT NULL CHECK (end_day_offset >= 0),
    end_local_time time NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(200) NOT NULL,
    start_local_time time NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

ALTER TABLE workforce.shift_templates ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.shift_templates ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE TABLE workforce.shift_assignments (
    branch_id uuid NOT NULL,
    business_date date NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    ends_at timestamptz NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    starts_at timestamptz NOT NULL,
    status varchar(200) NOT NULL,
    template_id uuid NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.shift_assignments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.shift_assignments ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.shift_assignments (company_id,employee_id,id);

CREATE TABLE workforce.attendance_events (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    device_id uuid,
    employee_id uuid NOT NULL,
    event_type varchar(200) NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key varchar(200) NOT NULL,
    occurred_at timestamptz NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now(),
    shift_assignment_id uuid NOT NULL,
    source_type varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.attendance_events ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.attendance_events ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.attendance_events (company_id,employee_id,id);

CREATE TABLE workforce.attendance_records (
    branch_id uuid NOT NULL,
    break_minutes integer NOT NULL CHECK (break_minutes >= 0),
    clock_in_at timestamptz NOT NULL,
    clock_out_at timestamptz,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    shift_assignment_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    worked_minutes integer NOT NULL CHECK (worked_minutes >= 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.attendance_records ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.attendance_records ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.attendance_records (company_id,employee_id,id);

CREATE TABLE workforce.attendance_breaks (
    attendance_record_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    ends_at timestamptz NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    starts_at timestamptz NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.attendance_breaks ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.attendance_breaks ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.attendance_breaks (company_id,employee_id,id);

CREATE TABLE workforce.attendance_corrections (
    approval_request_id uuid,
    attendance_record_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    proposed_clock_in varchar(200) NOT NULL,
    proposed_clock_out varchar(200),
    reason varchar(4000) NOT NULL,
    requested_by uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.attendance_corrections (company_id,employee_id,id);

CREATE TABLE workforce.overtime_requests (
    approval_request_id uuid,
    approved_minutes integer CHECK (approved_minutes >= 0),
    attendance_record_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    requested_minutes integer NOT NULL CHECK (requested_minutes >= 0),
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE workforce.overtime_requests ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.overtime_requests ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON workforce.overtime_requests (company_id,employee_id,id);

CREATE TABLE workforce.leave_types (
    annual_entitlement_minutes integer NOT NULL CHECK (annual_entitlement_minutes >= 0),
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    is_paid boolean NOT NULL,
    name varchar(200) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE workforce.leave_types ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE workforce.leave_requests (
    approval_request_id uuid,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    ends_at timestamptz NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    leave_type_id uuid NOT NULL,
    reason varchar(4000) NOT NULL,
    requested_minutes integer NOT NULL CHECK (requested_minutes >= 0),
    starts_at timestamptz NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE workforce.leave_requests ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON workforce.leave_requests (company_id,employee_id,id);

CREATE TABLE workforce.leave_ledger (
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key varchar(200) NOT NULL,
    leave_type_id uuid NOT NULL,
    occurred_at timestamptz NOT NULL,
    quantity_delta_minutes integer NOT NULL,
    source_id uuid,
    source_type varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE workforce.leave_ledger ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON workforce.leave_ledger (company_id,employee_id,id);

CREATE TABLE workforce.attendance_devices (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    external_device_reference varchar(200) NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_code varchar(200) NOT NULL,
    registered_device_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id)
);

ALTER TABLE workforce.attendance_devices ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE workforce.attendance_devices ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE TABLE employee_portal.employee_requests (
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    request_type varchar(200) NOT NULL,
    resolved_at timestamptz,
    status varchar(200) NOT NULL,
    subject varchar(200) NOT NULL,
    submitted_at timestamptz,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE employee_portal.employee_requests ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON employee_portal.employee_requests (company_id,employee_id,id);

CREATE TABLE employee_portal.profile_change_requests (
    approval_request_id uuid,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    field_code varchar(200) NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    proposed_value varchar(4000) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE employee_portal.profile_change_requests ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON employee_portal.profile_change_requests (company_id,employee_id,id);

CREATE TABLE employee_portal.employee_request_history (
    actor_user_id uuid NOT NULL,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    new_status varchar(200) NOT NULL,
    occurred_at timestamptz NOT NULL,
    previous_status varchar(200),
    request_id uuid NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE employee_portal.employee_request_history ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON employee_portal.employee_request_history (company_id,employee_id,id);

CREATE TABLE employee_portal.document_acknowledgements (
    acknowledged_at timestamptz NOT NULL,
    company_id uuid NOT NULL,
    document_version varchar(200) NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    stored_file_id uuid,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE employee_portal.document_acknowledgements ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON employee_portal.document_acknowledgements (company_id,employee_id,id);

CREATE TABLE training.courses (
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    description varchar(4000) NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    status varchar(200) NOT NULL,
    title varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE training.courses ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.course_versions (
    company_id uuid NOT NULL,
    course_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    passing_score numeric(20,6) NOT NULL,
    published_at timestamptz,
    status varchar(200) NOT NULL,
    validity_days integer NOT NULL CHECK (validity_days >= 0),
    version_number integer NOT NULL CHECK (version_number >= 0),
    UNIQUE (company_id,id)
);

ALTER TABLE training.course_versions ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.course_materials (
    company_id uuid NOT NULL,
    course_version_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    sequence_number integer NOT NULL CHECK (sequence_number >= 0),
    status varchar(200) NOT NULL,
    stored_file_id uuid,
    title varchar(200) NOT NULL,
    UNIQUE (company_id,id)
);

ALTER TABLE training.course_materials ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.training_assignments (
    assigned_by uuid NOT NULL,
    company_id uuid NOT NULL,
    course_version_id uuid NOT NULL,
    due_at timestamptz NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.training_assignments ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.training_assignments (company_id,employee_id,id);

CREATE TABLE training.assessment_attempts (
    assignment_id uuid NOT NULL,
    attempt_number integer NOT NULL CHECK (attempt_number >= 0),
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    score numeric(20,6),
    started_at timestamptz NOT NULL,
    status varchar(200) NOT NULL,
    submitted_at timestamptz,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.assessment_attempts ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.assessment_attempts (company_id,employee_id,id);

CREATE TABLE training.training_completions (
    assessment_attempt_id uuid,
    assignment_id uuid NOT NULL,
    company_id uuid NOT NULL,
    completed_at timestamptz NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    result varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.training_completions ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.training_completions (company_id,employee_id,id);

CREATE TABLE training.certifications (
    certificate_number varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    completion_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    expires_at timestamptz,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    issued_at timestamptz NOT NULL,
    status varchar(200) NOT NULL,
    stored_file_id uuid,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.certifications ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.certifications (company_id,employee_id,id);

CREATE TABLE training.compliance_requirements (
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    course_id uuid NOT NULL,
    designation_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    is_mandatory boolean NOT NULL,
    renewal_days integer NOT NULL CHECK (renewal_days >= 0),
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE training.compliance_requirements ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.employee_compliance_records (
    certification_id uuid,
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    evaluated_at timestamptz NOT NULL,
    expires_at timestamptz,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.employee_compliance_records ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.employee_compliance_records (company_id,employee_id,id);

CREATE TABLE payroll.payroll_calendars (
    code varchar(200) NOT NULL,
    company_id uuid NOT NULL,
    currency_code varchar(3) NOT NULL REFERENCES configuration.currencies(code),
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(200) NOT NULL,
    status varchar(200) NOT NULL,
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    UNIQUE (company_id,id)
);

ALTER TABLE payroll.payroll_calendars ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE payroll.payroll_policy_versions (
    calendar_id uuid NOT NULL,
    company_id uuid NOT NULL,
    effective_from date NOT NULL,
    effective_to date,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    policy_snapshot jsonb NOT NULL CHECK (jsonb_typeof(policy_snapshot) = 'object'),
    status varchar(200) NOT NULL,
    version_number integer NOT NULL CHECK (version_number >= 0),
    UNIQUE (company_id,id)
);

ALTER TABLE payroll.payroll_policy_versions ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE payroll.employee_period_claims (
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    period_id uuid NOT NULL,
    run_employee_id uuid NOT NULL,
    status varchar(200) NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE payroll.employee_period_claims ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON payroll.employee_period_claims (company_id,employee_id,id);

CREATE TABLE payroll.calculation_snapshots (
    branch_id uuid NOT NULL,
    company_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    input_snapshot jsonb NOT NULL CHECK (jsonb_typeof(input_snapshot) = 'object'),
    payload_digest bytea NOT NULL CHECK (octet_length(payload_digest) = 32),
    policy_version_id uuid NOT NULL,
    run_employee_id uuid NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,branch_id,id),
    UNIQUE (company_id,employee_id,id),
    UNIQUE (company_id,branch_id,employee_id,id)
);

ALTER TABLE payroll.calculation_snapshots ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

ALTER TABLE payroll.calculation_snapshots ADD FOREIGN KEY (company_id,branch_id) REFERENCES organization.branches(company_id,id);

CREATE INDEX ON payroll.calculation_snapshots (company_id,employee_id,id);

CREATE TABLE workforce.leave_allocations (
    allocated_minutes integer NOT NULL CHECK (allocated_minutes >= 0),
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    leave_ledger_id uuid NOT NULL,
    leave_request_id uuid NOT NULL,
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE workforce.leave_allocations ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON workforce.leave_allocations (company_id,employee_id,id);

CREATE TABLE training.assessment_questions (
    company_id uuid NOT NULL,
    course_version_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    maximum_score numeric(20,6) NOT NULL,
    question_text varchar(4000) NOT NULL,
    sequence_number integer NOT NULL CHECK (sequence_number >= 0),
    status varchar(200) NOT NULL,
    UNIQUE (company_id,id)
);

ALTER TABLE training.assessment_questions ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.assessment_options (
    company_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    is_correct boolean NOT NULL,
    option_text varchar(4000) NOT NULL,
    question_id uuid NOT NULL,
    sequence_number integer NOT NULL CHECK (sequence_number >= 0),
    UNIQUE (company_id,id)
);

ALTER TABLE training.assessment_options ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE TABLE training.assessment_responses (
    assessment_attempt_id uuid,
    awarded_score numeric(20,6),
    company_id uuid NOT NULL,
    employee_id uuid NOT NULL,
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    option_id uuid,
    question_id uuid NOT NULL,
    response_text varchar(4000),
    UNIQUE (company_id,id),
    UNIQUE (company_id,employee_id,id)
);

ALTER TABLE training.assessment_responses ADD FOREIGN KEY (company_id) REFERENCES organization.companies(id);

CREATE INDEX ON training.assessment_responses (company_id,employee_id,id);

ALTER TABLE hr.designations ADD FOREIGN KEY (company_id,department_id) REFERENCES hr.departments (company_id,id);

ALTER TABLE hr.employees ADD FOREIGN KEY (company_id,user_id) REFERENCES identity.users (company_id,id);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id,department_id) REFERENCES hr.departments (company_id,id);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id,designation_id) REFERENCES hr.designations (company_id,id);

ALTER TABLE hr.employee_assignments ADD FOREIGN KEY (company_id,manager_employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE hr.employment_contracts ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE hr.employment_contracts ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE hr.employee_documents ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE hr.employee_documents ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE hr.employee_status_history ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE hr.employee_status_history ADD FOREIGN KEY (company_id,actor_user_id) REFERENCES identity.users (company_id,id);

ALTER TABLE payroll.salary_structures ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.salary_structures ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE payroll.employee_salary_components ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.employee_salary_components ADD FOREIGN KEY (company_id,employee_id,salary_structure_id) REFERENCES payroll.salary_structures (company_id,employee_id,id);

ALTER TABLE payroll.employee_salary_components ADD FOREIGN KEY (company_id,component_id) REFERENCES payroll.salary_components (company_id,id);

ALTER TABLE payroll.payroll_periods ADD FOREIGN KEY (company_id,calendar_id) REFERENCES payroll.payroll_calendars (company_id,id);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id,period_id) REFERENCES payroll.payroll_periods (company_id,id);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id,created_by) REFERENCES identity.users (company_id,id);

ALTER TABLE payroll.payroll_runs ADD FOREIGN KEY (company_id,policy_version_id) REFERENCES payroll.payroll_policy_versions (company_id,id);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id,branch_id,run_id) REFERENCES payroll.payroll_runs (company_id,branch_id,id);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id,employee_id,salary_structure_id) REFERENCES payroll.salary_structures (company_id,employee_id,id);

ALTER TABLE payroll.payroll_run_employees ADD FOREIGN KEY (company_id,period_id) REFERENCES payroll.payroll_periods (company_id,id);

ALTER TABLE payroll.payroll_run_lines ADD FOREIGN KEY (company_id,branch_id,employee_id,run_employee_id) REFERENCES payroll.payroll_run_employees (company_id,branch_id,employee_id,id);

ALTER TABLE payroll.payroll_run_lines ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.payroll_run_lines ADD FOREIGN KEY (company_id,component_id) REFERENCES payroll.salary_components (company_id,id);

ALTER TABLE payroll.payroll_adjustments ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.payroll_adjustments ADD FOREIGN KEY (company_id,period_id) REFERENCES payroll.payroll_periods (company_id,id);

ALTER TABLE payroll.payroll_adjustments ADD FOREIGN KEY (company_id,component_id) REFERENCES payroll.salary_components (company_id,id);

ALTER TABLE payroll.payroll_adjustments ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE payroll.payslips ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.payslips ADD FOREIGN KEY (company_id,branch_id,employee_id,run_employee_id) REFERENCES payroll.payroll_run_employees (company_id,branch_id,employee_id,id);

ALTER TABLE payroll.payslips ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE payroll.salary_disbursements ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.salary_disbursements ADD FOREIGN KEY (company_id,branch_id,employee_id,run_employee_id) REFERENCES payroll.payroll_run_employees (company_id,branch_id,employee_id,id);

ALTER TABLE payroll.payroll_posting_events ADD FOREIGN KEY (company_id,branch_id,run_id) REFERENCES payroll.payroll_runs (company_id,branch_id,id);

ALTER TABLE workforce.shift_assignments ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.shift_assignments ADD FOREIGN KEY (company_id,branch_id,template_id) REFERENCES workforce.shift_templates (company_id,branch_id,id);

ALTER TABLE workforce.attendance_events ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.attendance_events ADD FOREIGN KEY (company_id,branch_id,employee_id,shift_assignment_id) REFERENCES workforce.shift_assignments (company_id,branch_id,employee_id,id);

ALTER TABLE workforce.attendance_records ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.attendance_records ADD FOREIGN KEY (company_id,branch_id,employee_id,shift_assignment_id) REFERENCES workforce.shift_assignments (company_id,branch_id,employee_id,id);

ALTER TABLE workforce.attendance_breaks ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.attendance_breaks ADD FOREIGN KEY (company_id,branch_id,employee_id,attendance_record_id) REFERENCES workforce.attendance_records (company_id,branch_id,employee_id,id);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id,branch_id,employee_id,attendance_record_id) REFERENCES workforce.attendance_records (company_id,branch_id,employee_id,id);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id,requested_by) REFERENCES identity.users (company_id,id);

ALTER TABLE workforce.attendance_corrections ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE workforce.overtime_requests ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.overtime_requests ADD FOREIGN KEY (company_id,branch_id,employee_id,attendance_record_id) REFERENCES workforce.attendance_records (company_id,branch_id,employee_id,id);

ALTER TABLE workforce.overtime_requests ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE workforce.leave_requests ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.leave_requests ADD FOREIGN KEY (company_id,leave_type_id) REFERENCES workforce.leave_types (company_id,id);

ALTER TABLE workforce.leave_requests ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE workforce.leave_ledger ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.leave_ledger ADD FOREIGN KEY (company_id,leave_type_id) REFERENCES workforce.leave_types (company_id,id);

ALTER TABLE employee_portal.employee_requests ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE employee_portal.profile_change_requests ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE employee_portal.profile_change_requests ADD FOREIGN KEY (company_id,approval_request_id) REFERENCES audit.approval_requests (company_id,id);

ALTER TABLE employee_portal.employee_request_history ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE employee_portal.employee_request_history ADD FOREIGN KEY (company_id,employee_id,request_id) REFERENCES employee_portal.employee_requests (company_id,employee_id,id);

ALTER TABLE employee_portal.employee_request_history ADD FOREIGN KEY (company_id,actor_user_id) REFERENCES identity.users (company_id,id);

ALTER TABLE employee_portal.document_acknowledgements ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE employee_portal.document_acknowledgements ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE training.course_versions ADD FOREIGN KEY (company_id,course_id) REFERENCES training.courses (company_id,id);

ALTER TABLE training.course_materials ADD FOREIGN KEY (company_id,course_version_id) REFERENCES training.course_versions (company_id,id);

ALTER TABLE training.course_materials ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE training.training_assignments ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.training_assignments ADD FOREIGN KEY (company_id,course_version_id) REFERENCES training.course_versions (company_id,id);

ALTER TABLE training.training_assignments ADD FOREIGN KEY (company_id,assigned_by) REFERENCES identity.users (company_id,id);

ALTER TABLE training.assessment_attempts ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.assessment_attempts ADD FOREIGN KEY (company_id,employee_id,assignment_id) REFERENCES training.training_assignments (company_id,employee_id,id);

ALTER TABLE training.training_completions ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.training_completions ADD FOREIGN KEY (company_id,employee_id,assignment_id) REFERENCES training.training_assignments (company_id,employee_id,id);

ALTER TABLE training.training_completions ADD FOREIGN KEY (company_id,employee_id,assessment_attempt_id) REFERENCES training.assessment_attempts (company_id,employee_id,id);

ALTER TABLE training.certifications ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.certifications ADD FOREIGN KEY (company_id,employee_id,completion_id) REFERENCES training.training_completions (company_id,employee_id,id);

ALTER TABLE training.certifications ADD FOREIGN KEY (company_id,stored_file_id) REFERENCES platform.stored_files (company_id,id);

ALTER TABLE training.compliance_requirements ADD FOREIGN KEY (company_id,designation_id) REFERENCES hr.designations (company_id,id);

ALTER TABLE training.compliance_requirements ADD FOREIGN KEY (company_id,course_id) REFERENCES training.courses (company_id,id);

ALTER TABLE training.employee_compliance_records ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.employee_compliance_records ADD FOREIGN KEY (company_id,requirement_id) REFERENCES training.compliance_requirements (company_id,id);

ALTER TABLE training.employee_compliance_records ADD FOREIGN KEY (company_id,employee_id,certification_id) REFERENCES training.certifications (company_id,employee_id,id);

ALTER TABLE payroll.payroll_policy_versions ADD FOREIGN KEY (company_id,calendar_id) REFERENCES payroll.payroll_calendars (company_id,id);

ALTER TABLE payroll.employee_period_claims ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.employee_period_claims ADD FOREIGN KEY (company_id,period_id) REFERENCES payroll.payroll_periods (company_id,id);

ALTER TABLE payroll.employee_period_claims ADD FOREIGN KEY (company_id,employee_id,run_employee_id) REFERENCES payroll.payroll_run_employees (company_id,employee_id,id);

ALTER TABLE payroll.calculation_snapshots ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE payroll.calculation_snapshots ADD FOREIGN KEY (company_id,branch_id,employee_id,run_employee_id) REFERENCES payroll.payroll_run_employees (company_id,branch_id,employee_id,id);

ALTER TABLE payroll.calculation_snapshots ADD FOREIGN KEY (company_id,policy_version_id) REFERENCES payroll.payroll_policy_versions (company_id,id);

ALTER TABLE workforce.leave_allocations ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE workforce.leave_allocations ADD FOREIGN KEY (company_id,employee_id,leave_request_id) REFERENCES workforce.leave_requests (company_id,employee_id,id);

ALTER TABLE workforce.leave_allocations ADD FOREIGN KEY (company_id,employee_id,leave_ledger_id) REFERENCES workforce.leave_ledger (company_id,employee_id,id);

ALTER TABLE training.assessment_questions ADD FOREIGN KEY (company_id,course_version_id) REFERENCES training.course_versions (company_id,id);

ALTER TABLE training.assessment_options ADD FOREIGN KEY (company_id,question_id) REFERENCES training.assessment_questions (company_id,id);

ALTER TABLE training.assessment_responses ADD FOREIGN KEY (company_id,employee_id) REFERENCES hr.employees (company_id,id);

ALTER TABLE training.assessment_responses ADD FOREIGN KEY (company_id,employee_id,assessment_attempt_id) REFERENCES training.assessment_attempts (company_id,employee_id,id);

ALTER TABLE training.assessment_responses ADD FOREIGN KEY (company_id,question_id) REFERENCES training.assessment_questions (company_id,id);

ALTER TABLE training.assessment_responses ADD FOREIGN KEY (company_id,option_id) REFERENCES training.assessment_options (company_id,id);

ALTER TABLE hr.departments
ADD FOREIGN KEY (company_id,parent_id)
REFERENCES hr.departments(company_id,id),
ADD CHECK (parent_id IS NULL OR parent_id <> id),
ADD UNIQUE (company_id,code);

ALTER TABLE hr.designations
ADD UNIQUE (company_id,department_id,id),
ADD UNIQUE (company_id,code);

ALTER TABLE hr.employee_assignments
ADD FOREIGN KEY (company_id,department_id,designation_id)
REFERENCES hr.designations(company_id,department_id,id),
ADD CHECK (manager_employee_id IS NULL OR manager_employee_id <> employee_id),
ADD CHECK (effective_to IS NULL OR effective_to >= effective_from);

ALTER TABLE hr.employees
ADD UNIQUE (company_id,employee_number),
ADD UNIQUE (company_id,user_id),
ADD CHECK (termination_date IS NULL OR termination_date >= hire_date),
ADD CHECK (employment_status IN ('DRAFT','ACTIVE','SUSPENDED','TERMINATED'));

ALTER TABLE hr.employment_contracts
ADD UNIQUE (company_id,contract_number),
ADD CHECK (end_date IS NULL OR end_date >= start_date);

ALTER TABLE payroll.salary_structures
ADD CHECK (effective_to IS NULL OR effective_to >= effective_from),
ADD CHECK (status IN ('DRAFT','APPROVED','RETIRED','CANCELLED'));

ALTER TABLE payroll.salary_components
ADD UNIQUE (company_id,code),
ADD CHECK (component_type IN ('EARNING','DEDUCTION'));

ALTER TABLE payroll.payroll_calendars
ADD UNIQUE (company_id,code);

ALTER TABLE payroll.payroll_policy_versions
ADD UNIQUE (company_id,calendar_id,version_number),
ADD CHECK (effective_to IS NULL OR effective_to >= effective_from);

ALTER TABLE payroll.payroll_periods
ADD UNIQUE (company_id,calendar_id,code),
ADD CHECK (end_date >= start_date),
ADD CHECK (payment_date >= start_date);

ALTER TABLE payroll.payroll_runs
ADD UNIQUE (company_id,idempotency_key),
ADD UNIQUE (company_id,branch_id,period_id,id,currency_code),
ADD CHECK (status IN ('DRAFT','CALCULATED','APPROVED','POSTED','CANCELLED'));

ALTER TABLE payroll.payroll_run_employees
ADD UNIQUE (company_id,run_id,employee_id),
ADD UNIQUE (company_id,employee_id,period_id,id),
ADD FOREIGN KEY (company_id,branch_id,period_id,run_id,currency_code)
REFERENCES payroll.payroll_runs(company_id,branch_id,period_id,id,currency_code),
ADD CHECK (deduction_minor <= gross_minor),
ADD CHECK (net_minor = gross_minor - deduction_minor);

ALTER TABLE payroll.employee_period_claims
ADD UNIQUE (company_id,employee_id,period_id),
ADD FOREIGN KEY (company_id,employee_id,period_id,run_employee_id)
REFERENCES payroll.payroll_run_employees(company_id,employee_id,period_id,id);

ALTER TABLE payroll.payroll_run_lines
ADD CHECK (component_type IN ('EARNING','DEDUCTION'));

ALTER TABLE payroll.calculation_snapshots
ADD UNIQUE (company_id,run_employee_id);

ALTER TABLE payroll.payslips
ADD UNIQUE (company_id,payslip_number),
ADD UNIQUE (company_id,run_employee_id);

ALTER TABLE payroll.salary_disbursements
ADD UNIQUE (company_id,idempotency_key);

ALTER TABLE payroll.payroll_posting_events
ADD UNIQUE (company_id,source_event_id);

ALTER TABLE workforce.shift_templates
ADD UNIQUE (company_id,branch_id,code),
ADD CHECK (end_day_offset IN (0,1)),
ADD CHECK (
    end_day_offset = 1 OR
    end_local_time > start_local_time
);

ALTER TABLE workforce.shift_assignments
ADD CHECK (ends_at > starts_at),
ADD CHECK (ends_at - starts_at <= interval '24 hours');

ALTER TABLE workforce.attendance_events
ADD UNIQUE (company_id,idempotency_key),
ADD CHECK (event_type IN ('CLOCK_IN','CLOCK_OUT','BREAK_START','BREAK_END'));

ALTER TABLE workforce.attendance_records
ADD UNIQUE (company_id,shift_assignment_id),
ADD CHECK (clock_out_at IS NULL OR clock_out_at > clock_in_at);

ALTER TABLE workforce.attendance_breaks
ADD CHECK (ends_at > starts_at);

ALTER TABLE workforce.overtime_requests
ADD CHECK (
    approved_minutes IS NULL OR
    approved_minutes <= requested_minutes
);

ALTER TABLE workforce.leave_types
ADD UNIQUE (company_id,code);

ALTER TABLE workforce.leave_requests
ADD CHECK (ends_at > starts_at),
ADD CHECK (requested_minutes > 0);

ALTER TABLE workforce.leave_ledger
ADD UNIQUE (company_id,idempotency_key),
ADD CHECK (quantity_delta_minutes <> 0);

ALTER TABLE workforce.leave_allocations
ADD UNIQUE (company_id,leave_request_id,leave_ledger_id),
ADD CHECK (allocated_minutes > 0);

ALTER TABLE employee_portal.profile_change_requests
ADD CHECK (field_code IN ('DISPLAY_NAME','PHONE','CONTACT_ADDRESS'));

ALTER TABLE employee_portal.document_acknowledgements
ADD UNIQUE (company_id,employee_id,stored_file_id,document_version);

ALTER TABLE training.courses
ADD UNIQUE (company_id,code);

ALTER TABLE training.course_versions
ADD UNIQUE (company_id,course_id,version_number),
ADD CHECK (passing_score BETWEEN 0 AND 100);

ALTER TABLE training.course_materials
ADD UNIQUE (company_id,course_version_id,sequence_number);

ALTER TABLE training.assessment_attempts
ADD UNIQUE (company_id,assignment_id,attempt_number),
ADD CHECK (attempt_number > 0),
ADD CHECK (score IS NULL OR score BETWEEN 0 AND 100),
ADD CHECK (submitted_at IS NULL OR submitted_at >= started_at);

ALTER TABLE training.assessment_questions
ADD UNIQUE (company_id,course_version_id,sequence_number),
ADD CHECK (maximum_score > 0);

ALTER TABLE training.assessment_options
ADD UNIQUE (company_id,question_id,id),
ADD UNIQUE (company_id,question_id,sequence_number);

ALTER TABLE training.assessment_responses
ADD UNIQUE (company_id,assessment_attempt_id,question_id),
ADD FOREIGN KEY (company_id,question_id,option_id)
REFERENCES training.assessment_options(company_id,question_id,id),
ADD CHECK (awarded_score IS NULL OR awarded_score >= 0);

ALTER TABLE training.certifications
ADD UNIQUE (company_id,certificate_number),
ADD CHECK (expires_at IS NULL OR expires_at > issued_at);

ALTER TABLE training.compliance_requirements
ADD UNIQUE (company_id,code);

ALTER TABLE training.employee_compliance_records
ADD UNIQUE (company_id,employee_id,requirement_id);

CREATE FUNCTION hr.reject_history_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Historical record is immutable'
        USING ERRCODE = '23514';
END;
$$;

CREATE FUNCTION hr.block_unverified_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'Workflow not verified; write disabled'
        USING ERRCODE = '23514';
END;
$$;

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON hr.employee_status_history FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON workforce.attendance_events FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON workforce.leave_ledger FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON employee_portal.employee_request_history FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON employee_portal.document_acknowledgements FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON payroll.calculation_snapshots FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE ON training.training_completions FOR EACH ROW EXECUTE FUNCTION hr.reject_history_mutation();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.payroll_runs FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.payroll_run_employees FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.payroll_run_lines FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.employee_period_claims FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.calculation_snapshots FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.payslips FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.salary_disbursements FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON payroll.payroll_posting_events FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.attendance_events FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.attendance_records FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.attendance_corrections FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.overtime_requests FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.leave_ledger FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON workforce.leave_allocations FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON training.assessment_attempts FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON training.assessment_responses FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON training.training_completions FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON training.certifications FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE TRIGGER unverified_write_gate BEFORE INSERT OR UPDATE OR DELETE ON training.employee_compliance_records FOR EACH ROW EXECUTE FUNCTION hr.block_unverified_write();

CREATE FUNCTION workforce.protect_shift_interval()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1 FROM hr.employees
    WHERE company_id = NEW.company_id
      AND id = NEW.employee_id
    FOR UPDATE;

    IF EXISTS (
        SELECT 1
        FROM workforce.shift_assignments s
        WHERE s.company_id = NEW.company_id
          AND s.employee_id = NEW.employee_id
          AND s.id <> NEW.id
          AND s.status <> 'CANCELLED'
          AND NEW.status <> 'CANCELLED'
          AND tstzrange(s.starts_at,s.ends_at,'[)')
              && tstzrange(NEW.starts_at,NEW.ends_at,'[)')
    ) THEN
        RAISE EXCEPTION 'Overlapping employee shift'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_shift_interval
BEFORE INSERT OR UPDATE ON workforce.shift_assignments
FOR EACH ROW
EXECUTE FUNCTION workforce.protect_shift_interval();

CREATE FUNCTION payroll.protect_salary_interval()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1 FROM hr.employees
    WHERE company_id = NEW.company_id
      AND id = NEW.employee_id
    FOR UPDATE;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'APPROVED' THEN
            RAISE EXCEPTION 'Approved salary is immutable'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.status = 'APPROVED' AND EXISTS (
        SELECT 1
        FROM payroll.salary_structures s
        WHERE s.company_id = NEW.company_id
          AND s.employee_id = NEW.employee_id
          AND s.id <> NEW.id
          AND s.status = 'APPROVED'
          AND daterange(s.effective_from,s.effective_to,'[]')
              && daterange(NEW.effective_from,NEW.effective_to,'[]')
    ) THEN
        RAISE EXCEPTION 'Overlapping approved salary'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_salary_interval
BEFORE INSERT OR UPDATE ON payroll.salary_structures
FOR EACH ROW
EXECUTE FUNCTION payroll.protect_salary_interval();

CREATE FUNCTION workforce.protect_leave_interval()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1 FROM hr.employees
    WHERE company_id = NEW.company_id
      AND id = NEW.employee_id
    FOR UPDATE;

    IF NEW.status = 'APPROVED' AND EXISTS (
        SELECT 1
        FROM workforce.leave_requests l
        WHERE l.company_id = NEW.company_id
          AND l.employee_id = NEW.employee_id
          AND l.id <> NEW.id
          AND l.status = 'APPROVED'
          AND tstzrange(l.starts_at,l.ends_at,'[)')
              && tstzrange(NEW.starts_at,NEW.ends_at,'[)')
    ) THEN
        RAISE EXCEPTION 'Overlapping approved leave'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_leave_interval
BEFORE INSERT OR UPDATE ON workforce.leave_requests
FOR EACH ROW
EXECUTE FUNCTION workforce.protect_leave_interval();

REVOKE ALL ON ALL TABLES IN SCHEMA hr FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA hr FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA hr FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA payroll FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA payroll FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA payroll FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA workforce FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA workforce FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA workforce FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA employee_portal FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA employee_portal FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA employee_portal FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA training FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA training FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

REVOKE ALL ON SCHEMA training FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

-- Phase 7 additional integrity constraints.
-- Existing migrations and original candidate remain unchanged.

ALTER TABLE payroll.payroll_calendars
ADD UNIQUE (company_id,id,currency_code);

ALTER TABLE payroll.payroll_periods
ADD UNIQUE (company_id,calendar_id,id);

ALTER TABLE payroll.payroll_policy_versions
ADD UNIQUE (company_id,calendar_id,id);

ALTER TABLE payroll.payroll_runs
ADD COLUMN calendar_id uuid NOT NULL,
ADD FOREIGN KEY (company_id,calendar_id,period_id)
REFERENCES payroll.payroll_periods(company_id,calendar_id,id),
ADD FOREIGN KEY (company_id,calendar_id,policy_version_id)
REFERENCES payroll.payroll_policy_versions(company_id,calendar_id,id),
ADD FOREIGN KEY (company_id,calendar_id,currency_code)
REFERENCES payroll.payroll_calendars(company_id,id,currency_code);

ALTER TABLE payroll.salary_structures
ADD UNIQUE (company_id,employee_id,id,currency_code);

ALTER TABLE payroll.payroll_run_employees
ADD FOREIGN KEY (
    company_id,employee_id,salary_structure_id,currency_code
)
REFERENCES payroll.salary_structures(
    company_id,employee_id,id,currency_code
),
ADD UNIQUE (company_id,employee_id,period_id);

ALTER TABLE payroll.employee_salary_components
ADD CHECK (
    (fixed_minor IS NOT NULL AND rate IS NULL)
    OR
    (fixed_minor IS NULL AND rate IS NOT NULL)
),
ADD CHECK (rate IS NULL OR rate >= 0),
ADD CHECK (effective_to IS NULL OR effective_to >= effective_from);

ALTER TABLE payroll.payroll_run_lines
ADD CHECK (quantity IS NULL OR quantity >= 0),
ADD CHECK (rate IS NULL OR rate >= 0);

ALTER TABLE workforce.attendance_records
ADD CHECK (
    clock_out_at IS NULL
    OR worked_minutes::numeric + break_minutes::numeric
       <= EXTRACT(EPOCH FROM (clock_out_at - clock_in_at)) / 60
);

ALTER TABLE workforce.attendance_corrections
ADD CHECK (
    proposed_clock_out IS NULL
    OR proposed_clock_out > proposed_clock_in
);

ALTER TABLE workforce.shift_templates
ADD CHECK (break_minutes < 1440);

ALTER TABLE training.training_assignments
ADD UNIQUE (company_id,employee_id,course_version_id,id);

ALTER TABLE training.assessment_attempts
ADD COLUMN course_version_id uuid NOT NULL,
ADD FOREIGN KEY (
    company_id,employee_id,course_version_id,assignment_id
)
REFERENCES training.training_assignments(
    company_id,employee_id,course_version_id,id
),
ADD UNIQUE (company_id,employee_id,course_version_id,id),
ADD UNIQUE (company_id,employee_id,assignment_id,id);

ALTER TABLE training.assessment_questions
ADD UNIQUE (company_id,course_version_id,id);

ALTER TABLE training.assessment_responses
ADD COLUMN course_version_id uuid NOT NULL,
ADD FOREIGN KEY (
    company_id,employee_id,course_version_id,assessment_attempt_id
)
REFERENCES training.assessment_attempts(
    company_id,employee_id,course_version_id,id
),
ADD FOREIGN KEY (company_id,course_version_id,question_id)
REFERENCES training.assessment_questions(
    company_id,course_version_id,id
);

ALTER TABLE training.training_completions
ADD FOREIGN KEY (
    company_id,employee_id,assignment_id,assessment_attempt_id
)
REFERENCES training.assessment_attempts(
    company_id,employee_id,assignment_id,id
),
ADD UNIQUE (company_id,employee_id,assignment_id);

CREATE INDEX payroll_period_interval_idx
ON payroll.payroll_periods(company_id,calendar_id,start_date,end_date);

CREATE INDEX salary_effective_interval_idx
ON payroll.salary_structures(company_id,employee_id,effective_from,effective_to)
WHERE status = 'APPROVED';

CREATE INDEX workforce_shift_interval_idx
ON workforce.shift_assignments(company_id,employee_id,starts_at,ends_at)
WHERE status <> 'CANCELLED';

CREATE INDEX workforce_leave_interval_idx
ON workforce.leave_requests(company_id,employee_id,starts_at,ends_at)
WHERE status = 'APPROVED';

CREATE INDEX workforce_break_interval_idx
ON workforce.attendance_breaks(company_id,attendance_record_id,starts_at,ends_at);

CREATE FUNCTION payroll.protect_calendar_period()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1
    FROM payroll.payroll_calendars
    WHERE company_id = NEW.company_id
      AND id = NEW.calendar_id
    FOR UPDATE;

    IF EXISTS (
        SELECT 1
        FROM payroll.payroll_periods p
        WHERE p.company_id = NEW.company_id
          AND p.calendar_id = NEW.calendar_id
          AND p.id <> NEW.id
          AND daterange(p.start_date,p.end_date,'[]')
              && daterange(NEW.start_date,NEW.end_date,'[]')
    ) THEN
        RAISE EXCEPTION 'Overlapping payroll period'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_calendar_period
BEFORE INSERT OR UPDATE ON payroll.payroll_periods
FOR EACH ROW
EXECUTE FUNCTION payroll.protect_calendar_period();

CREATE FUNCTION hr.protect_department_hierarchy()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1 FROM organization.companies
    WHERE id = NEW.company_id
    FOR UPDATE;

    IF NEW.parent_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        WITH RECURSIVE ancestors(id,parent_id) AS (
            SELECT d.id,d.parent_id
            FROM hr.departments d
            WHERE d.company_id = NEW.company_id
              AND d.id = NEW.parent_id

            UNION

            SELECT d.id,d.parent_id
            FROM hr.departments d
            JOIN ancestors a ON d.id = a.parent_id
            WHERE d.company_id = NEW.company_id
        )
        SELECT 1 FROM ancestors WHERE id = NEW.id
    ) THEN
        RAISE EXCEPTION 'Department hierarchy cycle'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_department_hierarchy
BEFORE INSERT OR UPDATE ON hr.departments
FOR EACH ROW
EXECUTE FUNCTION hr.protect_department_hierarchy();

CREATE FUNCTION hr.protect_manager_hierarchy()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
    PERFORM 1 FROM organization.companies
    WHERE id = NEW.company_id
    FOR UPDATE;

    IF NEW.manager_employee_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        WITH RECURSIVE managers(employee_id) AS (
            SELECT NEW.manager_employee_id

            UNION

            SELECT a.manager_employee_id
            FROM hr.employee_assignments a
            JOIN managers m ON a.employee_id = m.employee_id
            WHERE a.company_id = NEW.company_id
              AND a.id <> NEW.id
              AND a.manager_employee_id IS NOT NULL
              AND a.status = 'ACTIVE'
              AND daterange(a.effective_from,a.effective_to,'[]')
                  && daterange(NEW.effective_from,NEW.effective_to,'[]')
        )
        SELECT 1 FROM managers
        WHERE employee_id = NEW.employee_id
    ) THEN
        RAISE EXCEPTION 'Manager hierarchy cycle'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_manager_hierarchy
BEFORE INSERT OR UPDATE ON hr.employee_assignments
FOR EACH ROW
EXECUTE FUNCTION hr.protect_manager_hierarchy();

CREATE FUNCTION workforce.protect_break_interval()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    attendance_start timestamptz;
    attendance_end timestamptz;
BEGIN
    SELECT clock_in_at,clock_out_at
    INTO attendance_start,attendance_end
    FROM workforce.attendance_records
    WHERE company_id = NEW.company_id
      AND branch_id = NEW.branch_id
      AND employee_id = NEW.employee_id
      AND id = NEW.attendance_record_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Attendance record not found'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.starts_at < attendance_start
       OR attendance_end IS NULL
       OR NEW.ends_at > attendance_end THEN
        RAISE EXCEPTION 'Break outside attendance interval'
            USING ERRCODE = '23514';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM workforce.attendance_breaks b
        WHERE b.company_id = NEW.company_id
          AND b.attendance_record_id = NEW.attendance_record_id
          AND b.id <> NEW.id
          AND b.status <> 'CANCELLED'
          AND NEW.status <> 'CANCELLED'
          AND tstzrange(b.starts_at,b.ends_at,'[)')
              && tstzrange(NEW.starts_at,NEW.ends_at,'[)')
    ) THEN
        RAISE EXCEPTION 'Overlapping attendance break'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_break_interval
BEFORE INSERT OR UPDATE ON workforce.attendance_breaks
FOR EACH ROW
EXECUTE FUNCTION workforce.protect_break_interval();

CREATE FUNCTION training.protect_assessment_score()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    maximum numeric;
BEGIN
    SELECT maximum_score INTO maximum
    FROM training.assessment_questions
    WHERE company_id = NEW.company_id
      AND course_version_id = NEW.course_version_id
      AND id = NEW.question_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid assessment question'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.awarded_score IS NOT NULL
       AND NEW.awarded_score > maximum THEN
        RAISE EXCEPTION 'Assessment score exceeds maximum'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_assessment_score
BEFORE INSERT OR UPDATE ON training.assessment_responses
FOR EACH ROW
EXECUTE FUNCTION training.protect_assessment_score();

-- Fail closed: all Phase 7 mutations remain disabled.
-- Individual workflows will be enabled only after behavioral tests.

DO $$
DECLARE
    item record;
BEGIN
    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN (
            'hr','payroll','workforce',
            'employee_portal','training'
        )
    LOOP
        EXECUTE format(
            'CREATE TRIGGER z_phase07_write_gate
             BEFORE INSERT OR UPDATE OR DELETE ON %I.%I
             FOR EACH ROW
             EXECUTE FUNCTION hr.block_unverified_write()',
            item.schemaname,item.tablename
        );
    END LOOP;
END;
$$;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA
hr,payroll,workforce,employee_portal,training
FROM PUBLIC,prime_press_runtime,prime_press_auth,prime_press_worker;

INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('hr.directory.read',17,'Read employee directory','STAFF',TRUE,FALSE),
    ('hr.documents.read',17,'Read private employee documents','STAFF',TRUE,FALSE),
    ('payroll.compensation.read',17,'Read employee compensation','STAFF',TRUE,FALSE),
    ('payroll.runs.read',17,'Read payroll runs','STAFF',TRUE,FALSE),
    ('workforce.shifts.read',18,'Read shift schedules','STAFF',TRUE,FALSE),
    ('workforce.attendance.read',18,'Read employee attendance','STAFF',TRUE,FALSE),
    ('workforce.leave.read',18,'Read employee leave','STAFF',TRUE,FALSE),
    ('employee.self.read',19,'Read own employee records','STAFF',TRUE,FALSE),
    ('employee.self.payslips.read',19,'Read own published payslips','STAFF',TRUE,FALSE),
    ('training.catalog.read',20,'Read training catalog','STAFF',FALSE,FALSE),
    ('training.compliance.read',20,'Read employee compliance','STAFF',TRUE,FALSE),
    ('training.assessments.manage',20,'Manage assessment content','STAFF',TRUE,TRUE);

-- Permission definitions only.
-- No automatic role assignment.
-- No runtime table grants.
-- No employee-owned access until dedicated authorization is verified.

GRANT USAGE ON SCHEMA hr,payroll,workforce,training TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON hr.departments TO prime_press_runtime;

GRANT SELECT (code,company_id,department_id,id,name,status) ON hr.designations TO prime_press_runtime;

GRANT SELECT (company_id,display_name,employee_number,employment_status,hire_date,id,user_id) ON hr.employees TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,department_id,designation_id,effective_from,effective_to,employee_id,id,status) ON hr.employee_assignments TO prime_press_runtime;

GRANT SELECT (code,company_id,currency_code,id,name,status) ON payroll.payroll_calendars TO prime_press_runtime;

GRANT SELECT (calendar_id,code,company_id,end_date,id,payment_date,start_date,status) ON payroll.payroll_periods TO prime_press_runtime;

GRANT SELECT (branch_id,company_id,currency_code,id,period_id,status) ON payroll.payroll_runs TO prime_press_runtime;

GRANT SELECT (branch_id,break_minutes,code,company_id,end_day_offset,end_local_time,id,name,start_local_time,status) ON workforce.shift_templates TO prime_press_runtime;

GRANT SELECT (branch_id,business_date,company_id,employee_id,ends_at,id,starts_at,status) ON workforce.shift_assignments TO prime_press_runtime;

GRANT SELECT (branch_id,break_minutes,clock_in_at,clock_out_at,company_id,employee_id,id,shift_assignment_id,status,worked_minutes) ON workforce.attendance_records TO prime_press_runtime;

GRANT SELECT (annual_entitlement_minutes,code,company_id,id,is_paid,name,status) ON workforce.leave_types TO prime_press_runtime;

GRANT SELECT (code,company_id,id,status,title) ON training.courses TO prime_press_runtime;

GRANT SELECT (company_id,course_id,id,passing_score,status,validity_days,version_number) ON training.course_versions TO prime_press_runtime;

GRANT SELECT (company_id,course_version_id,due_at,employee_id,id,status) ON training.training_assignments TO prime_press_runtime;

GRANT SELECT (company_id,employee_id,evaluated_at,expires_at,id,requirement_id,status) ON training.employee_compliance_records TO prime_press_runtime;

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.code IN (
    'hr.directory.read',
    'payroll.runs.read',
    'workforce.shifts.read',
    'workforce.attendance.read',
    'workforce.leave.read',
    'training.catalog.read',
    'training.compliance.read',
    'employee.self.read'
);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'EMPLOYEE'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.code = 'employee.self.read';

-- Bind finance journal identity to the verified company/branch key.
-- Currency validation remains mandatory before posting is enabled.

ALTER TABLE payroll.payroll_posting_events
ADD FOREIGN KEY (company_id,branch_id,journal_entry_id)
REFERENCES finance.journal_entries(company_id,branch_id,id);

-- Compensation, payslips, private documents and assessment
-- answer keys deliberately receive no runtime privileges.


DO $$
DECLARE
    item record;
    role_name text;
    table_name text;
BEGIN
    IF (
        SELECT count(*)
        FROM pg_tables
        WHERE schemaname IN (
            'hr','payroll','workforce',
            'employee_portal','training'
        )
    ) <> 50 THEN
        RAISE EXCEPTION 'Incorrect Phase 7 table count';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN (
            'hr','payroll','workforce',
            'employee_portal','training'
        )
    LOOP
        FOREACH role_name IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            IF has_table_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER'
            ) OR has_any_column_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'INSERT,UPDATE'
            ) THEN
                RAISE EXCEPTION 'Unexpected write privilege: %.%',
                    item.schemaname,item.tablename;
            END IF;

            IF role_name <> 'prime_press_runtime'
               AND has_any_column_privilege(
                   role_name,
                   format('%I.%I',item.schemaname,item.tablename),
                   'SELECT'
               ) THEN
                RAISE EXCEPTION 'Unexpected read privilege';
            END IF;
        END LOOP;
    END LOOP;

    FOREACH table_name IN ARRAY ARRAY[
        'payroll.salary_structures',
        'payroll.payslips',
        'payroll.salary_disbursements',
        'training.assessment_options',
        'training.assessment_responses',
        'hr.employee_documents',
        'hr.employment_contracts'
    ]
    LOOP
        IF has_any_column_privilege(
            'prime_press_runtime',
            table_name,
            'SELECT'
        ) THEN
            RAISE EXCEPTION 'Sensitive data exposure: %',table_name;
        END IF;
    END LOOP;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE t.tgname = 'z_phase07_write_gate'
          AND t.tgenabled = 'O'
          AND n.nspname IN (
              'hr','payroll','workforce',
              'employee_portal','training'
          )
    ) <> 50 THEN
        RAISE EXCEPTION 'Missing write protection';
    END IF;

    RAISE NOTICE 'DATABASE SECURITY CHECKS: PASS';
END;
$$;

RESET ROLE;

SET LOCAL ROLE prime_press_runtime;

SELECT code,company_id,id,name,status FROM hr.departments LIMIT 0;
SELECT code,company_id,department_id,id,name,status FROM hr.designations LIMIT 0;
SELECT company_id,display_name,employee_number,employment_status,hire_date,id,user_id FROM hr.employees LIMIT 0;
SELECT branch_id,company_id,department_id,designation_id,effective_from,effective_to,employee_id,id,status FROM hr.employee_assignments LIMIT 0;
SELECT code,company_id,currency_code,id,name,status FROM payroll.payroll_calendars LIMIT 0;
SELECT calendar_id,code,company_id,end_date,id,payment_date,start_date,status FROM payroll.payroll_periods LIMIT 0;
SELECT branch_id,company_id,currency_code,id,period_id,status FROM payroll.payroll_runs LIMIT 0;
SELECT branch_id,break_minutes,code,company_id,end_day_offset,end_local_time,id,name,start_local_time,status FROM workforce.shift_templates LIMIT 0;
SELECT branch_id,business_date,company_id,employee_id,ends_at,id,starts_at,status FROM workforce.shift_assignments LIMIT 0;
SELECT branch_id,break_minutes,clock_in_at,clock_out_at,company_id,employee_id,id,shift_assignment_id,status,worked_minutes FROM workforce.attendance_records LIMIT 0;
SELECT annual_entitlement_minutes,code,company_id,id,is_paid,name,status FROM workforce.leave_types LIMIT 0;
SELECT code,company_id,id,status,title FROM training.courses LIMIT 0;
SELECT company_id,course_id,id,passing_score,status,validity_days,version_number FROM training.course_versions LIMIT 0;
SELECT company_id,course_version_id,due_at,employee_id,id,status FROM training.training_assignments LIMIT 0;
SELECT company_id,employee_id,evaluated_at,expires_at,id,requirement_id,status FROM training.employee_compliance_records LIMIT 0;

RESET ROLE;

INSERT INTO migration_control.applied_migrations (
    migration_name,checksum_sha256,applied_at,applied_by
)
VALUES (
    '035-phase-07-hr-workforce.sql',
    '0cf044f10095133b54ed54cf271e1aceb4e9a7715f8ddd3cb4e6a2254a2ecd4f',
    now(),
    current_user
);

COMMIT;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT table_schema,count(*) AS tables
FROM information_schema.tables
WHERE table_schema IN (
    'hr','payroll','workforce',
    'employee_portal','training'
)
AND table_type = 'BASE TABLE'
GROUP BY table_schema
ORDER BY table_schema;
