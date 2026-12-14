GRANT INSERT (
    company_id,branch_id,variant_id,
    is_available,unavailable_reason
) ON menu.branch_availability TO prime_press_runtime;

GRANT UPDATE (
    is_available,unavailable_reason,
    version,updated_at
) ON menu.branch_availability TO prime_press_runtime;