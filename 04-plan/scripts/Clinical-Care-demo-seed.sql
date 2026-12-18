-- Workforce scheduling demo data.
-- Run after the workforce application has created the "plan-workforce" schema and tables.
-- All table and sequence references are qualified with the "plan-workforce" schema.
-- The script only replaces records owned by tenant "super-tenant".
-- Coexistence: cleanup is scoped to site NORTH-CLINIC and to this dataset's own skills, qualifications, leave types and rule set,
-- so Factory-Workforce-demo-seed.sql (site PLANT-LYON) can be loaded in the same tenant and the two schedules worked in parallel.
-- Aligned with the machine/team scheduling model: machine tables are cleaned and schedules set allow_uncovered_needs.

BEGIN;

-- Keep direct SQL inserts ahead of rows already created by the application.
SELECT setval('"plan-workforce".site_sequence', GREATEST((SELECT last_value FROM "plan-workforce".site_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_site), 1)), true);
SELECT setval('"plan-workforce".skill_sequence', GREATEST((SELECT last_value FROM "plan-workforce".skill_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_skill), 1)), true);
SELECT setval('"plan-workforce".qualification_sequence', GREATEST((SELECT last_value FROM "plan-workforce".qualification_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_qualification), 1)), true);
SELECT setval('"plan-workforce".position_sequence', GREATEST((SELECT last_value FROM "plan-workforce".position_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_position), 1)), true);
SELECT setval('"plan-workforce".employee_sequence', GREATEST((SELECT last_value FROM "plan-workforce".employee_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee), 1)), true);
SELECT setval('"plan-workforce".team_sequence', GREATEST((SELECT last_value FROM "plan-workforce".team_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_team), 1)), true);
SELECT setval('"plan-workforce".shift_template_sequence', GREATEST((SELECT last_value FROM "plan-workforce".shift_template_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_shift_template), 1)), true);
SELECT setval('"plan-workforce".workforce_rule_set_sequence', GREATEST((SELECT last_value FROM "plan-workforce".workforce_rule_set_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_rule_set), 1)), true);
SELECT setval('"plan-workforce".employee_contract_sequence', GREATEST((SELECT last_value FROM "plan-workforce".employee_contract_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_contract), 1)), true);
SELECT setval('"plan-workforce".employee_availability_sequence', GREATEST((SELECT last_value FROM "plan-workforce".employee_availability_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_availability), 1)), true);
SELECT setval('"plan-workforce".availability_block_sequence', GREATEST((SELECT last_value FROM "plan-workforce".availability_block_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_availability_block), 1)), true);
SELECT setval('"plan-workforce".employee_preference_sequence', GREATEST((SELECT last_value FROM "plan-workforce".employee_preference_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_preference), 1)), true);
SELECT setval('"plan-workforce".leave_type_sequence', GREATEST((SELECT last_value FROM "plan-workforce".leave_type_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_leave_type), 1)), true);
SELECT setval('"plan-workforce".leave_request_sequence', GREATEST((SELECT last_value FROM "plan-workforce".leave_request_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_leave_request), 1)), true);
SELECT setval('"plan-workforce".workforce_calendar_sequence', GREATEST((SELECT last_value FROM "plan-workforce".workforce_calendar_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_calendar_entry), 1)), true);
SELECT setval('"plan-workforce".coverage_requirement_sequence', GREATEST((SELECT last_value FROM "plan-workforce".coverage_requirement_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_coverage_requirement), 1)), true);
SELECT setval('"plan-workforce".workforce_schedule_sequence', GREATEST((SELECT last_value FROM "plan-workforce".workforce_schedule_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_schedule), 1)), true);
SELECT setval('"plan-workforce".schedule_assignment_sequence', GREATEST((SELECT last_value FROM "plan-workforce".schedule_assignment_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_schedule_assignment), 1)), true);
SELECT setval('"plan-workforce".machine_sequence', GREATEST((SELECT last_value FROM "plan-workforce".machine_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine), 1)), true);
SELECT setval('"plan-workforce".machine_shift_requirement_sequence', GREATEST((SELECT last_value FROM "plan-workforce".machine_shift_requirement_sequence), COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine_shift_requirement), 1)), true);

-- Remove only the rows owned by this dataset (site NORTH-CLINIC) so other datasets of the same tenant keep working.
-- Tenant-wide reference data (skills, qualifications, leave types, rule set) is removed by this dataset's own codes.
CREATE TEMPORARY TABLE tmp_scope_site ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'NORTH-CLINIC';
CREATE TEMPORARY TABLE tmp_scope_employee ON COMMIT DROP AS
SELECT id, code FROM "plan-workforce".t_employee
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);
CREATE TEMPORARY TABLE tmp_scope_schedule ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_workforce_schedule
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);
CREATE TEMPORARY TABLE tmp_scope_machine_requirement ON COMMIT DROP AS
SELECT requirement.id FROM "plan-workforce".t_machine_shift_requirement requirement
JOIN "plan-workforce".t_machine machine ON machine.id = requirement.machine_id
WHERE requirement.tenant = 'super-tenant' AND machine.site_id IN (SELECT id FROM tmp_scope_site);
CREATE TEMPORARY TABLE tmp_scope_coverage ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_coverage_requirement
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);
CREATE TEMPORARY TABLE tmp_scope_leave ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_leave_request
WHERE tenant = 'super-tenant' AND employee_id IN (SELECT id FROM tmp_scope_employee);
CREATE TEMPORARY TABLE tmp_scope_team ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_team
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);
CREATE TEMPORARY TABLE tmp_scope_position ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_position
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);

DELETE FROM "plan-workforce".t_schedule_assignment
WHERE tenant = 'super-tenant' AND schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_schedule_finding
WHERE tenant = 'super-tenant' AND schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_workforce_publication_notification
WHERE publication_id IN (
    SELECT id FROM "plan-workforce".t_workforce_schedule_publication
    WHERE tenant = 'super-tenant' AND schedule_id IN (SELECT id FROM tmp_scope_schedule)
);
DELETE FROM "plan-workforce".t_workforce_schedule_publication
WHERE tenant = 'super-tenant' AND schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_workforce_schedule_assignment_audit
WHERE schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_workforce_schedule_scenario_job
WHERE schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_schedule_imported_job
WHERE schedule_id IN (SELECT id FROM tmp_scope_schedule);
DELETE FROM "plan-workforce".t_workforce_schedule WHERE id IN (SELECT id FROM tmp_scope_schedule);

DELETE FROM "plan-workforce".t_machine_shift_skill_need
WHERE machine_shift_requirement_id IN (SELECT id FROM tmp_scope_machine_requirement);
DELETE FROM "plan-workforce".t_machine_shift_qualification_need
WHERE machine_shift_requirement_id IN (SELECT id FROM tmp_scope_machine_requirement);
DELETE FROM "plan-workforce".t_machine_shift_requirement WHERE id IN (SELECT id FROM tmp_scope_machine_requirement);
DELETE FROM "plan-workforce".t_machine
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);

DELETE FROM "plan-workforce".t_coverage_skill_need
WHERE coverage_requirement_id IN (SELECT id FROM tmp_scope_coverage);
DELETE FROM "plan-workforce".t_coverage_requirement WHERE id IN (SELECT id FROM tmp_scope_coverage);

DELETE FROM "plan-workforce".t_leave_request_history
WHERE leave_request_id IN (SELECT id FROM tmp_scope_leave);
DELETE FROM "plan-workforce".t_leave_request WHERE id IN (SELECT id FROM tmp_scope_leave);
DELETE FROM "plan-workforce".t_leave_type WHERE tenant = 'super-tenant' AND code IN ('ANNUAL', 'SICK');

DELETE FROM "plan-workforce".t_employee_availability
WHERE tenant = 'super-tenant' AND employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_availability_block
WHERE tenant = 'super-tenant' AND employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_preference
WHERE tenant = 'super-tenant' AND employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_contract
WHERE tenant = 'super-tenant' AND employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_workforce_rule
WHERE rule_set_id IN (SELECT id FROM "plan-workforce".t_workforce_rule_set
                      WHERE tenant = 'super-tenant' AND code = 'STANDARD-40H');
DELETE FROM "plan-workforce".t_workforce_rule_set WHERE tenant = 'super-tenant' AND code = 'STANDARD-40H';

DELETE FROM "plan-workforce".t_employee_skill
WHERE employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_qualification
WHERE employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_profile_history
WHERE employee_id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_employee_file
WHERE id IN (SELECT id FROM tmp_scope_employee);
-- Linked files reference the owning employee by code; the join column name is resolved from the catalog.
DO $cleanup$
DECLARE
    owner_column text;
BEGIN
    SELECT column_name INTO owner_column
    FROM information_schema.columns
    WHERE table_schema = 'plan-workforce' AND table_name = 't_employee_linked_file'
      AND lower(trim(column_name)) = 'employee';
    IF owner_column IS NOT NULL THEN
        EXECUTE format('DELETE FROM "plan-workforce".t_employee_linked_file WHERE tenant = %L AND %I IN (SELECT code FROM tmp_scope_employee)',
                       'super-tenant', owner_column);
    END IF;
END;
$cleanup$;
DELETE FROM "plan-workforce".t_team_member WHERE team_id IN (SELECT id FROM tmp_scope_team);
DELETE FROM "plan-workforce".t_position_skill WHERE position_id IN (SELECT id FROM tmp_scope_position);
DELETE FROM "plan-workforce".t_team WHERE id IN (SELECT id FROM tmp_scope_team);
DELETE FROM "plan-workforce".t_employee WHERE id IN (SELECT id FROM tmp_scope_employee);
DELETE FROM "plan-workforce".t_position WHERE id IN (SELECT id FROM tmp_scope_position);
DELETE FROM "plan-workforce".t_shift_template_break
WHERE shift_template_id IN (SELECT id FROM "plan-workforce".t_shift_template
                            WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site));
DELETE FROM "plan-workforce".t_shift_template
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);
DELETE FROM "plan-workforce".t_qualification WHERE tenant = 'super-tenant' AND code IN ('RN-LICENSE', 'BLS-CERT', 'FIRST-AID-CERT');
DELETE FROM "plan-workforce".t_skill WHERE tenant = 'super-tenant' AND code IN ('BLS', 'MED-ADMIN', 'PATIENT-CARE', 'FIRST-AID');
DELETE FROM "plan-workforce".t_workforce_calendar_entry
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);

INSERT INTO "plan-workforce".t_site
    (id, tenant, code, name, timezone, address, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".site_sequence'), 'super-tenant', 'NORTH-CLINIC',
     'Northside Community Clinic', 'Europe/Paris', '18 Rue des Lilas, Lyon',
     true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed')
ON CONFLICT (tenant, code) DO UPDATE
SET name = EXCLUDED.name,
    timezone = EXCLUDED.timezone,
    address = EXCLUDED.address,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

INSERT INTO "plan-workforce".t_skill
    (id, tenant, code, name, category, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".skill_sequence'), 'super-tenant', 'BLS', 'Basic Life Support', 'Clinical', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".skill_sequence'), 'super-tenant', 'MED-ADMIN', 'Medication Administration', 'Clinical', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".skill_sequence'), 'super-tenant', 'PATIENT-CARE', 'Patient Care', 'Care', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".skill_sequence'), 'super-tenant', 'FIRST-AID', 'First Aid', 'Care', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

INSERT INTO "plan-workforce".t_qualification
    (id, tenant, code, name, regulated, validity_days, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".qualification_sequence'), 'super-tenant', 'RN-LICENSE', 'Registered Nurse License', true, 1095, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".qualification_sequence'), 'super-tenant', 'BLS-CERT', 'Basic Life Support Certificate', true, 730, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".qualification_sequence'), 'super-tenant', 'FIRST-AID-CERT', 'First Aid Certificate', true, 730, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

INSERT INTO "plan-workforce".t_position
    (id, tenant, code, name, site_id, color, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".position_sequence'), 'super-tenant', position_data.code, position_data.name, site.id,
       position_data.color, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('NURSE', 'Registered Nurse', '#2563EB'),
    ('CARE-ASSISTANT', 'Care Assistant', '#16A34A')
) AS position_data(code, name, color)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

INSERT INTO "plan-workforce".t_position_skill (position_id, skill_id)
SELECT pos.id, skill.id
FROM (VALUES
    ('NURSE', 'BLS'),
    ('NURSE', 'MED-ADMIN'),
    ('CARE-ASSISTANT', 'PATIENT-CARE'),
    ('CARE-ASSISTANT', 'FIRST-AID')
) AS required_skill(position_code, skill_code)
JOIN "plan-workforce".t_position pos ON pos.tenant = 'super-tenant' AND pos.code = required_skill.position_code
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = required_skill.skill_code;

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee
    (id, tenant, code, title, first_name, last_name, email, phone, status, start_date, end_date,
     site_id, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_sequence'), 'super-tenant', employee.code, employee.title,
       employee.first_name, employee.last_name, employee.email, employee.phone, employee.status,
       week.week_start - 365, NULL, site.id,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('EMP-001', 'Ms', 'Amira', 'Benali', 'amira.benali@example.test', '+33 4 11 22 33 01', 'ACTIVE'),
    ('EMP-002', 'Mr', 'Lucas', 'Moreau', 'lucas.moreau@example.test', '+33 4 11 22 33 02', 'ACTIVE'),
    ('EMP-003', 'Ms', 'Sofia', 'Martin', 'sofia.martin@example.test', '+33 4 11 22 33 03', 'ACTIVE'),
    ('EMP-004', 'Mr', 'Noah', 'Petit', 'noah.petit@example.test', '+33 4 11 22 33 04', 'PROBATION')
) AS employee(code, title, first_name, last_name, email, phone, status)
CROSS JOIN week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

INSERT INTO "plan-workforce".t_employee_skill (employee_id, skill_id, level, valid_from, valid_to)
SELECT employee.id, skill.id, assignment.level, CURRENT_DATE - 365, NULL
FROM (VALUES
    ('EMP-001', 'BLS', 3),
    ('EMP-001', 'MED-ADMIN', 3),
    ('EMP-002', 'BLS', 3),
    ('EMP-002', 'MED-ADMIN', 2),
    ('EMP-003', 'PATIENT-CARE', 3),
    ('EMP-003', 'FIRST-AID', 3),
    ('EMP-004', 'PATIENT-CARE', 2),
    ('EMP-004', 'FIRST-AID', 2)
) AS assignment(employee_code, skill_code, level)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = assignment.employee_code
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = assignment.skill_code;

INSERT INTO "plan-workforce".t_employee_qualification (employee_id, qualification_id, obtained_date, expiry_date, justification)
SELECT employee.id, qualification.id, CURRENT_DATE - 300, CURRENT_DATE + 430, 'Demo credential record'
FROM (VALUES
    ('EMP-001', 'RN-LICENSE'),
    ('EMP-001', 'BLS-CERT'),
    ('EMP-002', 'RN-LICENSE'),
    ('EMP-002', 'BLS-CERT'),
    ('EMP-003', 'FIRST-AID-CERT'),
    ('EMP-004', 'FIRST-AID-CERT')
) AS credential(employee_code, qualification_code)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = credential.employee_code
JOIN "plan-workforce".t_qualification qualification
    ON qualification.tenant = 'super-tenant' AND qualification.code = credential.qualification_code;

INSERT INTO "plan-workforce".t_team
    (id, tenant, code, name, site_id, manager_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".team_sequence'), 'super-tenant', 'CLINICAL-DAY', 'Clinical Care Team',
       site.id, manager.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
JOIN "plan-workforce".t_employee manager ON manager.tenant = 'super-tenant' AND manager.code = 'EMP-001'
WHERE site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_team_member (team_id, employee_id, start_date, end_date, order_index)
SELECT team.id, employee.id, week.week_start - 30, NULL,
       row_number() OVER (ORDER BY employee.code) - 1
FROM "plan-workforce".t_team team
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant'
    AND employee.site_id = team.site_id AND employee.code LIKE 'EMP-%'
CROSS JOIN week
WHERE team.tenant = 'super-tenant' AND team.code = 'CLINICAL-DAY';

INSERT INTO "plan-workforce".t_shift_template
    (id, tenant, site_id, name, category, start_time, end_time, pause_minutes, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".shift_template_sequence'), 'super-tenant', site.id,
       shift.name, shift.category, shift.start_time, shift.end_time, 30, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('Day Shift', 'DAY', TIME '07:00', TIME '15:00'),
    ('Evening Shift', 'EVENING', TIME '15:00', TIME '23:00')
) AS shift(name, category, start_time, end_time)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

-- Scheduled break per shift; the duration equals the shift's pause_minutes (30).
INSERT INTO "plan-workforce".t_shift_template_break (shift_template_id, order_index, start_time, end_time)
SELECT shift.id, shift_break.order_index, shift_break.start_time, shift_break.end_time
FROM (VALUES
    ('Day Shift', 0, TIME '11:30', TIME '12:00'),
    ('Evening Shift', 0, TIME '19:00', TIME '19:30')
) AS shift_break(shift_name, order_index, start_time, end_time)
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.name = shift_break.shift_name
   AND shift.site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'NORTH-CLINIC');

INSERT INTO "plan-workforce".t_workforce_rule_set
    (id, tenant, code, name, rule_set_version, indicative, locked, active,
     create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".workforce_rule_set_sequence'), 'super-tenant', 'STANDARD-40H',
     'Standard 40-hour care week', 1, false, false, true,
     CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

INSERT INTO "plan-workforce".t_workforce_rule (rule_set_id, rule_type, rule_value, order_index)
SELECT rule_set.id, rule.rule_type, rule.rule_value, rule.order_index
FROM (VALUES
    ('H05_MIN_REST_HOURS', 11, 0),
    ('H06_MAX_DAILY_HOURS', 8, 1),
    ('H06_MAX_WEEKLY_HOURS', 40, 2),
    ('H07_MAX_CONSECUTIVE_DAYS', 5, 3)
) AS rule(rule_type, rule_value, order_index)
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'STANDARD-40H';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
-- No demo minimum: generated demand may be lower than a full-time contract minimum.
INSERT INTO "plan-workforce".t_employee_contract
    (id, tenant, code, employee_id, rule_set_id, contract_type, fte, min_hours, max_hours,
     hourly_rate, contract_start_date, contract_end_date, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_contract_sequence'), 'super-tenant',
       'CONTRACT-' || employee.code, employee.id, rule_set.id, 'PERMANENT',
       1.000, NULL, 40.00,
       CASE WHEN employee.code IN ('EMP-001', 'EMP-002') THEN 28.50 ELSE 22.00 END,
       week.week_start - 365, NULL, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'STANDARD-40H'
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'EMP-%';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_availability
    (id, tenant, employee_id, day_of_week, start_time, end_time, kind, mandatory,
     valid_from, valid_to, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_availability_sequence'), 'super-tenant', employee.id,
       day.day_of_week, TIME '07:00', TIME '23:00', 'AVAILABLE', false,
       week.week_start, week.week_start + 13,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
CROSS JOIN generate_series(1, 5) AS day(day_of_week)
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'EMP-%';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_availability_block
    (id, tenant, employee_id, starts_at, ends_at, kind, mandatory, note,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".availability_block_sequence'), 'super-tenant', employee.id,
       week.week_start + 5 + TIME '08:00', week.week_start + 5 + TIME '12:00',
       'UNAVAILABLE', false, 'Personal appointment; outside the scheduled work week',
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code = 'EMP-001';

INSERT INTO "plan-workforce".t_employee_preference
    (id, tenant, employee_id, day_of_week, shift_code, avoid, weight, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_preference_sequence'), 'super-tenant', employee.id,
       1, 'Evening Shift', false, 4, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
WHERE employee.tenant = 'super-tenant' AND employee.code = 'EMP-004';

INSERT INTO "plan-workforce".t_leave_type
    (id, tenant, code, name, paid, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".leave_type_sequence'), 'super-tenant', 'ANNUAL', 'Annual leave', true, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".leave_type_sequence'), 'super-tenant', 'SICK', 'Sick leave', true, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_leave_request
    (id, tenant, code, employee_id, leave_type_id, start_date, end_date, reason, status,
     submitted_at, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".leave_request_sequence'), 'super-tenant', request.code, employee.id,
       leave_type.id, week.week_start + request.start_offset,
       week.week_start + request.end_offset, request.reason, request.status,
       CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('LEAVE-001', 'EMP-001', 'ANNUAL', 14, 15, 'Planned family trip', 'REQUESTED'),
    ('LEAVE-002', 'EMP-004', 'SICK', 21, 22, 'Medical recovery', 'APPROVED')
) AS request(code, employee_code, leave_type_code, start_offset, end_offset, reason, status)
JOIN "plan-workforce".t_employee employee
    ON employee.tenant = 'super-tenant' AND employee.code = request.employee_code
JOIN "plan-workforce".t_leave_type leave_type
    ON leave_type.tenant = 'super-tenant' AND leave_type.code = request.leave_type_code
CROSS JOIN week;

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_leave_request_history
    (leave_request_id, transition_order, from_status, to_status, changed_at, changed_by, comment)
SELECT leave_request.id, transition.order_index, transition.from_status, transition.to_status,
       CURRENT_TIMESTAMP, transition.changed_by, transition.comment
FROM (VALUES
    ('LEAVE-001', 0, NULL::varchar, 'REQUESTED', 'employee.demo', 'Submitted for manager review'),
    ('LEAVE-002', 0, NULL::varchar, 'REQUESTED', 'employee.demo', 'Submitted with supporting documentation'),
    ('LEAVE-002', 1, 'REQUESTED', 'APPROVED', 'manager.demo', 'Approved by the team manager')
) AS transition(request_code, order_index, from_status, to_status, changed_by, comment)
JOIN "plan-workforce".t_leave_request leave_request
    ON leave_request.tenant = 'super-tenant' AND leave_request.code = transition.request_code
CROSS JOIN week;

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_workforce_calendar_entry
    (id, tenant, site_id, name, entry_type, start_date, end_date,
     exclude_from_planning, demand_multiplier, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_calendar_sequence'), 'super-tenant', site.id,
       'Community Health Day', 'HOLIDAY', week.week_start + 5, week.week_start + 5,
       true, NULL, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
CROSS JOIN week
WHERE site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_coverage_requirement
    (id, tenant, site_id, position_id, shift_template_id, day_type, start_date, end_date,
     minimum_count, target_count, maximum_count, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".coverage_requirement_sequence'), 'super-tenant', site.id,
       pos.id, shift.id, 'WEEKDAY', week.week_start, week.week_start + 4,
       1, 1, 1, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('NURSE', 'Day Shift'),
    ('NURSE', 'Evening Shift'),
    ('CARE-ASSISTANT', 'Day Shift'),
    ('CARE-ASSISTANT', 'Evening Shift')
) AS coverage(position_code, shift_name)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC'
JOIN "plan-workforce".t_position pos
    ON pos.tenant = 'super-tenant' AND pos.code = coverage.position_code
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.name = coverage.shift_name
CROSS JOIN week;

INSERT INTO "plan-workforce".t_coverage_skill_need (coverage_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, 2
FROM "plan-workforce".t_coverage_requirement requirement
JOIN "plan-workforce".t_position pos ON pos.id = requirement.position_id
JOIN "plan-workforce".t_skill skill
    ON skill.tenant = 'super-tenant'
   AND skill.code = CASE pos.code
       WHEN 'NURSE' THEN 'BLS'
       ELSE 'PATIENT-CARE'
   END
WHERE requirement.tenant = 'super-tenant' AND pos.code IN ('NURSE', 'CARE-ASSISTANT');

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_workforce_schedule
    (id, tenant, code, site_id, rule_set_id, start_date, end_date, status, engine,
     max_time_seconds, seed, generation_attempt, allow_uncovered_needs, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_schedule_sequence'), 'super-tenant', 'DEMO-WEEK-' || to_char(week.week_start, 'YYYYMMDD'),
       site.id, rule_set.id, week.week_start, week.week_start + 6, 'DRAFT', 'cp_sat',
       30, 0, 0, false, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'STANDARD-40H'
CROSS JOIN week
WHERE site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC';

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
),
assignment_data(employee_code, position_code, shift_name, day_offset) AS (
    VALUES
        ('EMP-001', 'NURSE', 'Day Shift', 0),
        ('EMP-001', 'NURSE', 'Day Shift', 1),
        ('EMP-001', 'NURSE', 'Day Shift', 2),
        ('EMP-001', 'NURSE', 'Day Shift', 3),
        ('EMP-001', 'NURSE', 'Day Shift', 4),
        ('EMP-002', 'NURSE', 'Evening Shift', 0),
        ('EMP-002', 'NURSE', 'Evening Shift', 1),
        ('EMP-002', 'NURSE', 'Evening Shift', 2),
        ('EMP-002', 'NURSE', 'Evening Shift', 3),
        ('EMP-002', 'NURSE', 'Evening Shift', 4),
        ('EMP-003', 'CARE-ASSISTANT', 'Day Shift', 0),
        ('EMP-003', 'CARE-ASSISTANT', 'Day Shift', 1),
        ('EMP-003', 'CARE-ASSISTANT', 'Day Shift', 2),
        ('EMP-003', 'CARE-ASSISTANT', 'Day Shift', 3),
        ('EMP-003', 'CARE-ASSISTANT', 'Day Shift', 4),
        ('EMP-004', 'CARE-ASSISTANT', 'Evening Shift', 0),
        ('EMP-004', 'CARE-ASSISTANT', 'Evening Shift', 1),
        ('EMP-004', 'CARE-ASSISTANT', 'Evening Shift', 2),
        ('EMP-004', 'CARE-ASSISTANT', 'Evening Shift', 3),
        ('EMP-004', 'CARE-ASSISTANT', 'Evening Shift', 4)
)
INSERT INTO "plan-workforce".t_schedule_assignment
    (id, tenant, schedule_id, employee_id, position_id, shift_template_id, work_date,
     start_at, end_at, plan_job_id, source_task_id, locked, origin,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".schedule_assignment_sequence'), 'super-tenant', schedule.id,
       employee.id, pos.id, shift.id, week.week_start + assignment.day_offset,
       (week.week_start + assignment.day_offset + shift.start_time) AT TIME ZONE site.timezone,
       (week.week_start + assignment.day_offset + shift.end_time) AT TIME ZONE site.timezone,
       900001, 'coverage-' || requirement.id || '-' || (week.week_start + assignment.day_offset)::text || '-0',
       false, 'MANUAL',
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM assignment_data assignment
CROSS JOIN week
JOIN "plan-workforce".t_employee employee
    ON employee.tenant = 'super-tenant' AND employee.code = assignment.employee_code
JOIN "plan-workforce".t_position pos
    ON pos.tenant = 'super-tenant' AND pos.code = assignment.position_code
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.name = assignment.shift_name
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'NORTH-CLINIC'
JOIN "plan-workforce".t_coverage_requirement requirement
    ON requirement.tenant = 'super-tenant'
   AND requirement.site_id = site.id
   AND requirement.position_id = pos.id
   AND requirement.shift_template_id = shift.id
   AND requirement.active
   AND (requirement.start_date IS NULL OR requirement.start_date <= week.week_start + assignment.day_offset)
   AND (requirement.end_date IS NULL OR requirement.end_date >= week.week_start + assignment.day_offset)
JOIN "plan-workforce".t_workforce_schedule schedule
    ON schedule.tenant = 'super-tenant'
   AND schedule.code = 'DEMO-WEEK-' || to_char(week.week_start, 'YYYYMMDD');

DO $demo$
DECLARE
    demo_week_start date := date_trunc('week', CURRENT_DATE)::date + 7;
    demo_schedule_id bigint;
    demo_site_id bigint;
    demo_schedule_status varchar;
    matching_coverage_count integer;
    demo_assignment_count integer;
BEGIN
    SELECT id, site_id, status
    INTO demo_schedule_id, demo_site_id, demo_schedule_status
    FROM "plan-workforce".t_workforce_schedule
    WHERE tenant = 'super-tenant'
      AND code = 'DEMO-WEEK-' || to_char(demo_week_start, 'YYYYMMDD');

    IF demo_schedule_id IS NULL THEN
        RAISE EXCEPTION 'Demo schedule was not created for week starting %.', demo_week_start;
    END IF;
    IF demo_schedule_status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Demo schedule % must be DRAFT to allow generation.', demo_schedule_id;
    END IF;

    SELECT count(*)
    INTO matching_coverage_count
    FROM "plan-workforce".t_coverage_requirement
    WHERE tenant = 'super-tenant'
      AND site_id = demo_site_id
      AND active
      AND (start_date IS NULL OR start_date <= demo_week_start + 6)
      AND (end_date IS NULL OR end_date >= demo_week_start);

    IF matching_coverage_count <> 4 THEN
        RAISE EXCEPTION 'Expected 4 active coverage requirements for demo schedule %, found %.',
            demo_schedule_id, matching_coverage_count;
    END IF;

    SELECT count(*)
    INTO demo_assignment_count
    FROM "plan-workforce".t_schedule_assignment
    WHERE tenant = 'super-tenant'
      AND schedule_id = demo_schedule_id;

    IF demo_assignment_count <> 20 THEN
        RAISE EXCEPTION 'Expected 20 starter assignments for demo schedule %, found %.',
            demo_schedule_id, demo_assignment_count;
    END IF;
END;
$demo$;

COMMIT;

SELECT 'employees' AS demo_data, count(*) AS records FROM "plan-workforce".t_employee WHERE tenant = 'super-tenant' AND code LIKE 'EMP-%'
UNION ALL
SELECT 'positions', count(*) FROM "plan-workforce".t_position WHERE tenant = 'super-tenant' AND code IN ('NURSE', 'CARE-ASSISTANT')
UNION ALL
SELECT 'shift templates', count(*) FROM "plan-workforce".t_shift_template WHERE tenant = 'super-tenant' AND name IN ('Day Shift', 'Evening Shift')
UNION ALL
SELECT 'coverage requirements', count(*) FROM "plan-workforce".t_coverage_requirement
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'NORTH-CLINIC')
UNION ALL
SELECT 'schedule assignments', count(*) FROM "plan-workforce".t_schedule_assignment
WHERE tenant = 'super-tenant' AND schedule_id IN (SELECT id FROM "plan-workforce".t_workforce_schedule
                                                    WHERE tenant = 'super-tenant' AND code LIKE 'DEMO-WEEK-%');

SELECT schedule.id AS schedule_id,
       schedule.code AS schedule_code,
       schedule.status,
       schedule.start_date,
       schedule.end_date,
       site.name AS site,
       count(DISTINCT requirement.id) AS matching_coverage_requirements
FROM "plan-workforce".t_workforce_schedule schedule
JOIN "plan-workforce".t_site site ON site.id = schedule.site_id
LEFT JOIN "plan-workforce".t_coverage_requirement requirement
    ON requirement.tenant = schedule.tenant
   AND requirement.site_id = schedule.site_id
   AND requirement.active
   AND (requirement.start_date IS NULL OR requirement.start_date <= schedule.end_date)
   AND (requirement.end_date IS NULL OR requirement.end_date >= schedule.start_date)
WHERE schedule.tenant = 'super-tenant'
  AND schedule.code = 'DEMO-WEEK-' || to_char(date_trunc('week', CURRENT_DATE)::date + 7, 'YYYYMMDD')
GROUP BY schedule.id, schedule.code, schedule.status, schedule.start_date, schedule.end_date, site.name;
