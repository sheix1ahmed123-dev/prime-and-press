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
