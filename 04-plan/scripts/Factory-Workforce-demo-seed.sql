-- Workforce scheduling demo data: factory staffing scenario.
-- Run after the workforce application has created the "plan-workforce" schema and tables.
-- All table and sequence references are qualified with the "plan-workforce" schema.
-- The script only replaces records owned by tenant "super-tenant".
-- Coexistence: cleanup is scoped to site PLANT-LYON and to this dataset's own skills, qualifications, leave types (FAC-*)
-- and rule set, so Clinical-Care-demo-seed.sql (site NORTH-CLINIC) can be loaded in the same tenant and the two schedules
-- worked in parallel (different sites may have overlapping schedule periods).
--
-- Scenario
--   * 26 employees in 3 teams (A morning, B afternoon, C night/flex), cross-trained on several skills.
--   * 6 physical machines (CNC lathe, CNC milling centre, welding cell, assembly line, packaging line, laser cutter),
--     each needing an exact number of operators per shift, with skills/levels and qualifications.
--   * 3 shifts (Morning 06-14, Afternoon 14-22, Night 22-06) over the week, plus a weekend packaging need.
--   * Per-employee availability (mandatory window, soft team windows, a mandatory unavailable block), approved leave,
--     shift preferences, a part-time contract and an expiring welding certificate.
--   * Hard rules: rest, daily/weekly hours, consecutive days, weekly rest, night shifts per week.
--   * The legacy position-based path is kept: a Quality Inspector coverage requirement on the morning shift.
--   * One DRAFT schedule for the week starting next Monday, ready for preflight -> generate -> import -> validate.
--
-- Optional "uncovered need" demo (not enabled by default)
--   LASER-01 needs the LASER skill and the LASER-CERT qualification, which nobody holds, so its requirement is
--   seeded inactive. To see uncovered needs reported instead of blocking generation, run after this script:
--     UPDATE "plan-workforce".t_machine_shift_requirement SET active = true
--       WHERE tenant = 'super-tenant'
--         AND machine_id IN (SELECT id FROM "plan-workforce".t_machine WHERE tenant = 'super-tenant' AND code = 'LASER-01');
--     UPDATE "plan-workforce".t_workforce_schedule SET allow_uncovered_needs = true
--       WHERE tenant = 'super-tenant' AND code LIKE 'FAC-WEEK-%';
--   With allow_uncovered_needs = false the same requirement blocks generation with NO_QUALIFIED_MACHINE_OPERATOR.

BEGIN;

-- Machine assignments carry no position; relax the column on databases created before the machine model existed.
ALTER TABLE "plan-workforce".t_schedule_assignment ALTER COLUMN position_id DROP NOT NULL;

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

-- Remove only the rows owned by this dataset (site PLANT-LYON) so other datasets of the same tenant keep working.
-- Tenant-wide reference data (skills, qualifications, leave types, rule set) is removed by this dataset's own codes.
CREATE TEMPORARY TABLE tmp_scope_site ON COMMIT DROP AS
SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON';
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
DELETE FROM "plan-workforce".t_leave_type WHERE tenant = 'super-tenant' AND code IN ('FAC-ANNUAL', 'FAC-SICK');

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
                      WHERE tenant = 'super-tenant' AND code = 'FACTORY-RULES');
DELETE FROM "plan-workforce".t_workforce_rule_set WHERE tenant = 'super-tenant' AND code = 'FACTORY-RULES';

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
DELETE FROM "plan-workforce".t_qualification WHERE tenant = 'super-tenant' AND code IN ('WELD-CERT', 'SAFETY-TRAINING', 'LASER-CERT');
DELETE FROM "plan-workforce".t_skill WHERE tenant = 'super-tenant' AND code IN ('CNC-OP', 'WELD', 'ASSEMBLY', 'PACKAGING', 'QC', 'LASER');
DELETE FROM "plan-workforce".t_workforce_calendar_entry
WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM tmp_scope_site);

-- Site ---------------------------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_site
    (id, tenant, code, name, timezone, address, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".site_sequence'), 'super-tenant', 'PLANT-LYON',
     'Isygo Manufacturing Plant', 'Europe/Paris', '42 Avenue des Usines, Villeurbanne',
     true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed')
ON CONFLICT (tenant, code) DO UPDATE
SET name = EXCLUDED.name,
    timezone = EXCLUDED.timezone,
    address = EXCLUDED.address,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

-- Skills and qualifications ----------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_skill
    (id, tenant, code, name, category, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".skill_sequence'), 'super-tenant', skill.code, skill.name, skill.category,
       true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('CNC-OP', 'CNC Machine Operation', 'Machining'),
    ('WELD', 'Welding', 'Fabrication'),
    ('ASSEMBLY', 'Assembly', 'Production'),
    ('PACKAGING', 'Packaging', 'Logistics'),
    ('QC', 'Quality Control', 'Quality'),
    ('LASER', 'Laser Cutting', 'Machining')
) AS skill(code, name, category);

INSERT INTO "plan-workforce".t_qualification
    (id, tenant, code, name, regulated, validity_days, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".qualification_sequence'), 'super-tenant', q.code, q.name, true, q.validity_days,
       true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('WELD-CERT', 'ISO 9606 Welder Certificate', 1095),
    ('SAFETY-TRAINING', 'Machine Safety Training', 365),
    ('LASER-CERT', 'Laser Safety Certificate', 730)
) AS q(code, name, validity_days);

-- Position (legacy coverage path) ---------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_position
    (id, tenant, code, name, site_id, color, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".position_sequence'), 'super-tenant', 'QC-INSPECTOR', 'Quality Inspector', site.id,
       '#9333EA', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
WHERE site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

INSERT INTO "plan-workforce".t_position_skill (position_id, skill_id)
SELECT pos.id, skill.id
FROM "plan-workforce".t_position pos
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = 'QC'
WHERE pos.tenant = 'super-tenant' AND pos.code = 'QC-INSPECTOR';

-- Employees ------------------------------------------------------------------------------------------------
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee
    (id, tenant, code, title, first_name, last_name, email, phone, status, start_date, end_date,
     site_id, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_sequence'), 'super-tenant', employee.code, employee.title,
       employee.first_name, employee.last_name,
       lower(employee.first_name || '.' || employee.last_name) || '@factory.example.test',
       '+33 4 72 00 00 ' || right(employee.code, 2), employee.status,
       week.week_start - 365, NULL, site.id,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('FAC-001', 'Ms', 'Camille', 'Durand', 'ACTIVE'),
    ('FAC-002', 'Mr', 'Hugo', 'Lambert', 'ACTIVE'),
    ('FAC-003', 'Ms', 'Lea', 'Fontaine', 'ACTIVE'),
    ('FAC-004', 'Mr', 'Maxime', 'Roux', 'ACTIVE'),
    ('FAC-005', 'Ms', 'Ines', 'Girard', 'ACTIVE'),
    ('FAC-006', 'Mr', 'Theo', 'Bonnet', 'ACTIVE'),
    ('FAC-007', 'Ms', 'Manon', 'Dupuis', 'ACTIVE'),
    ('FAC-008', 'Mr', 'Nathan', 'Lefevre', 'ACTIVE'),
    ('FAC-009', 'Ms', 'Chloe', 'Mercier', 'ACTIVE'),
    ('FAC-010', 'Mr', 'Louis', 'Blanc', 'ACTIVE'),
    ('FAC-011', 'Ms', 'Jade', 'Guerin', 'ACTIVE'),
    ('FAC-012', 'Mr', 'Arthur', 'Muller', 'ACTIVE'),
    ('FAC-013', 'Ms', 'Zoe', 'Henry', 'ACTIVE'),
    ('FAC-014', 'Mr', 'Jules', 'Rousseau', 'ACTIVE'),
    ('FAC-015', 'Ms', 'Alice', 'Vincent', 'ACTIVE'),
    ('FAC-016', 'Mr', 'Adam', 'Morin', 'ACTIVE'),
    ('FAC-017', 'Ms', 'Lina', 'Nicolas', 'ACTIVE'),
    ('FAC-018', 'Mr', 'Raphael', 'Perrin', 'ACTIVE'),
    ('FAC-019', 'Ms', 'Sarah', 'Garnier', 'ACTIVE'),
    ('FAC-020', 'Mr', 'Tom', 'Chevalier', 'ACTIVE'),
    ('FAC-021', 'Ms', 'Emma', 'Francois', 'ACTIVE'),
    ('FAC-022', 'Mr', 'Ethan', 'Legrand', 'ACTIVE'),
    ('FAC-023', 'Ms', 'Louise', 'Gauthier', 'ACTIVE'),
    ('FAC-024', 'Mr', 'Gabriel', 'Faure', 'ACTIVE'),
    ('FAC-025', 'Ms', 'Anais', 'Andre', 'ACTIVE'),
    ('FAC-026', 'Mr', 'Paul', 'Lemoine', 'PROBATION')
) AS employee(code, title, first_name, last_name, status)
CROSS JOIN week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

-- Employee skills (level 1-3). Pools overlap so every employee is useful on several machines.
INSERT INTO "plan-workforce".t_employee_skill (employee_id, skill_id, level, valid_from, valid_to)
SELECT employee.id, skill.id, assignment.level, CURRENT_DATE - 365, NULL
FROM (VALUES
    ('FAC-001', 'CNC-OP', 3), ('FAC-002', 'CNC-OP', 3), ('FAC-003', 'CNC-OP', 2), ('FAC-004', 'CNC-OP', 2),
    ('FAC-005', 'CNC-OP', 3), ('FAC-006', 'CNC-OP', 2), ('FAC-009', 'CNC-OP', 3), ('FAC-010', 'CNC-OP', 2),
    ('FAC-011', 'CNC-OP', 2), ('FAC-012', 'CNC-OP', 3), ('FAC-017', 'CNC-OP', 2), ('FAC-018', 'CNC-OP', 3),
    ('FAC-019', 'CNC-OP', 2), ('FAC-025', 'CNC-OP', 3),
    ('FAC-007', 'WELD', 3), ('FAC-008', 'WELD', 2), ('FAC-013', 'WELD', 3), ('FAC-014', 'WELD', 2),
    ('FAC-020', 'WELD', 3),
    ('FAC-003', 'ASSEMBLY', 2), ('FAC-004', 'ASSEMBLY', 3), ('FAC-007', 'ASSEMBLY', 2), ('FAC-008', 'ASSEMBLY', 2),
    ('FAC-009', 'ASSEMBLY', 2), ('FAC-010', 'ASSEMBLY', 3), ('FAC-013', 'ASSEMBLY', 2), ('FAC-014', 'ASSEMBLY', 2),
    ('FAC-015', 'ASSEMBLY', 3), ('FAC-016', 'ASSEMBLY', 2), ('FAC-021', 'ASSEMBLY', 2), ('FAC-022', 'ASSEMBLY', 3),
    ('FAC-025', 'ASSEMBLY', 2), ('FAC-026', 'ASSEMBLY', 3),
    ('FAC-005', 'PACKAGING', 2), ('FAC-006', 'PACKAGING', 3), ('FAC-011', 'PACKAGING', 2), ('FAC-012', 'PACKAGING', 2),
    ('FAC-015', 'PACKAGING', 2), ('FAC-016', 'PACKAGING', 3), ('FAC-017', 'PACKAGING', 2), ('FAC-018', 'PACKAGING', 2),
    ('FAC-019', 'PACKAGING', 3), ('FAC-020', 'PACKAGING', 2), ('FAC-021', 'PACKAGING', 3), ('FAC-022', 'PACKAGING', 2),
    ('FAC-023', 'PACKAGING', 2), ('FAC-024', 'PACKAGING', 3), ('FAC-026', 'PACKAGING', 2),
    ('FAC-008', 'QC', 3), ('FAC-023', 'QC', 3), ('FAC-024', 'QC', 2)
) AS assignment(employee_code, skill_code, level)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = assignment.employee_code
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = assignment.skill_code;

-- Qualifications. FAC-013's welding certificate expires on the third day of the demo week.
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_qualification (employee_id, qualification_id, obtained_date, expiry_date, justification)
SELECT employee.id, qualification.id,
       CASE WHEN credential.employee_code = 'FAC-013' AND credential.qualification_code = 'WELD-CERT'
            THEN week.week_start - 1093 ELSE week.week_start - 300 END,
       CASE WHEN credential.employee_code = 'FAC-013' AND credential.qualification_code = 'WELD-CERT'
            THEN week.week_start + 2 ELSE week.week_start + 400 END,
       'Demo credential record'
FROM (VALUES
    ('FAC-007', 'WELD-CERT'), ('FAC-008', 'WELD-CERT'), ('FAC-013', 'WELD-CERT'),
    ('FAC-014', 'WELD-CERT'), ('FAC-020', 'WELD-CERT'),
    ('FAC-005', 'SAFETY-TRAINING'), ('FAC-006', 'SAFETY-TRAINING'), ('FAC-011', 'SAFETY-TRAINING'),
    ('FAC-012', 'SAFETY-TRAINING'), ('FAC-015', 'SAFETY-TRAINING'), ('FAC-016', 'SAFETY-TRAINING'),
    ('FAC-017', 'SAFETY-TRAINING'), ('FAC-018', 'SAFETY-TRAINING'), ('FAC-019', 'SAFETY-TRAINING'),
    ('FAC-020', 'SAFETY-TRAINING'), ('FAC-021', 'SAFETY-TRAINING'), ('FAC-022', 'SAFETY-TRAINING'),
    ('FAC-023', 'SAFETY-TRAINING'), ('FAC-024', 'SAFETY-TRAINING'), ('FAC-026', 'SAFETY-TRAINING')
) AS credential(employee_code, qualification_code)
CROSS JOIN week
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = credential.employee_code
JOIN "plan-workforce".t_qualification qualification
    ON qualification.tenant = 'super-tenant' AND qualification.code = credential.qualification_code;

-- Teams: A (morning), B (afternoon), C (night/flex) ---------------------------------------------------------
INSERT INTO "plan-workforce".t_team
    (id, tenant, code, name, site_id, manager_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".team_sequence'), 'super-tenant', team.code, team.name,
       site.id, manager.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TEAM-A', 'Team A - Morning', 'FAC-001'),
    ('TEAM-B', 'Team B - Afternoon', 'FAC-010'),
    ('TEAM-C', 'Team C - Night and flex', 'FAC-019')
) AS team(code, name, manager_code)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON'
JOIN "plan-workforce".t_employee manager
    ON manager.tenant = 'super-tenant' AND manager.code = team.manager_code;

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_team_member (team_id, employee_id, start_date, end_date, order_index)
SELECT team.id, employee.id, week.week_start - 30, NULL,
       row_number() OVER (PARTITION BY team.id ORDER BY employee.code) - 1
FROM "plan-workforce".t_employee employee
CROSS JOIN week
JOIN "plan-workforce".t_team team
    ON team.tenant = 'super-tenant'
   AND team.code = CASE
        WHEN right(employee.code, 3)::int <= 9 THEN 'TEAM-A'
        WHEN right(employee.code, 3)::int <= 18 THEN 'TEAM-B'
        ELSE 'TEAM-C'
   END
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'FAC-%';

-- Shifts -----------------------------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_shift_template
    (id, tenant, site_id, name, category, start_time, end_time, pause_minutes, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".shift_template_sequence'), 'super-tenant', site.id,
       shift.name, shift.category, shift.start_time, shift.end_time, 30, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('Morning Shift', 'DAY', TIME '06:00', TIME '14:00'),
    ('Afternoon Shift', 'EVENING', TIME '14:00', TIME '22:00'),
    ('Night Shift', 'NIGHT', TIME '22:00', TIME '06:00')
) AS shift(name, category, start_time, end_time)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

-- Scheduled breaks per shift (several per shift are possible). Their total equals the shift's pause_minutes (30).
-- The night break at 00:30 falls after midnight of the 22:00-06:00 shift.
INSERT INTO "plan-workforce".t_shift_template_break (shift_template_id, order_index, start_time, end_time)
SELECT shift.id, shift_break.order_index, shift_break.start_time, shift_break.end_time
FROM (VALUES
    ('Morning Shift', 0, TIME '10:00', TIME '10:15'),
    ('Morning Shift', 1, TIME '12:00', TIME '12:15'),
    ('Afternoon Shift', 0, TIME '16:00', TIME '16:15'),
    ('Afternoon Shift', 1, TIME '18:00', TIME '18:15'),
    ('Night Shift', 0, TIME '00:30', TIME '01:00')
) AS shift_break(shift_name, order_index, start_time, end_time)
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.name = shift_break.shift_name
   AND shift.site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON');

-- Rules and contracts ------------------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_workforce_rule_set
    (id, tenant, code, name, rule_set_version, indicative, locked, active,
     create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".workforce_rule_set_sequence'), 'super-tenant', 'FACTORY-RULES',
     'Factory 3x8 production rules', 1, false, false, true,
     CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

INSERT INTO "plan-workforce".t_workforce_rule (rule_set_id, rule_type, rule_value, order_index)
SELECT rule_set.id, rule.rule_type, rule.rule_value, rule.order_index
FROM (VALUES
    ('H05_MIN_REST_HOURS', 11, 0),
    ('H06_MAX_DAILY_HOURS', 8, 1),
    ('H06_MAX_WEEKLY_HOURS', 40, 2),
    ('H07_MAX_CONSECUTIVE_DAYS', 5, 3),
    ('H08_MIN_WEEKLY_REST_HOURS', 35, 4),
    ('MAX_NIGHT_SHIFTS_PER_WEEK', 3, 5)
) AS rule(rule_type, rule_value, order_index)
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'FACTORY-RULES';

-- No demo minimum: generated demand may be lower than a full-time contract minimum.
-- FAC-023 works half time (FTE 0.5, 20 h/week) to exercise FTE-normalised fairness.
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_contract
    (id, tenant, code, employee_id, rule_set_id, contract_type, fte, min_hours, max_hours,
     hourly_rate, contract_start_date, contract_end_date, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_contract_sequence'), 'super-tenant',
       'CONTRACT-' || employee.code, employee.id, rule_set.id, 'PERMANENT',
       CASE WHEN employee.code = 'FAC-023' THEN 0.500 ELSE 1.000 END, NULL,
       CASE WHEN employee.code = 'FAC-023' THEN 20.00 ELSE 40.00 END,
       CASE WHEN employee.code IN ('FAC-001', 'FAC-010', 'FAC-019') THEN 30.00 ELSE 24.00 END,
       week.week_start - 365, NULL, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'FACTORY-RULES'
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'FAC-%';

-- Availability -------------------------------------------------------------------------------------------------
-- Soft team windows (Mon-Fri): team A prefers mornings, team B afternoons; team C has no preferred window.
-- FAC-004 is a mandatory morning-only worker: a positive mandatory window restricts candidates.
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_availability
    (id, tenant, employee_id, day_of_week, start_time, end_time, kind, mandatory,
     valid_from, valid_to, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_availability_sequence'), 'super-tenant', employee.id,
       day.day_of_week,
       CASE WHEN right(employee.code, 3)::int <= 9 THEN TIME '06:00' ELSE TIME '14:00' END,
       CASE WHEN right(employee.code, 3)::int <= 9 THEN TIME '14:00' ELSE TIME '22:00' END,
       'AVAILABLE', (employee.code = 'FAC-004'),
       week.week_start, week.week_start + 13,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
CROSS JOIN generate_series(1, 5) AS day(day_of_week)
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'FAC-%'
  AND right(employee.code, 3)::int <= 18;

-- FAC-001: mandatory unavailable Thursday afternoon (safety training).
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_employee_availability_block
    (id, tenant, employee_id, starts_at, ends_at, kind, mandatory, note,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".availability_block_sequence'), 'super-tenant', employee.id,
       week.week_start + 3 + TIME '14:00', week.week_start + 3 + TIME '22:00',
       'UNAVAILABLE', true, 'Mandatory safety training',
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
CROSS JOIN week
WHERE employee.tenant = 'super-tenant' AND employee.code = 'FAC-001';

-- Preferences: FAC-012 avoids Tuesday nights, FAC-019 prefers them.
INSERT INTO "plan-workforce".t_employee_preference
    (id, tenant, employee_id, day_of_week, shift_code, avoid, weight, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_preference_sequence'), 'super-tenant', employee.id,
       2, 'Night Shift', preference.avoid, preference.weight, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('FAC-012', true, 5),
    ('FAC-019', false, 4)
) AS preference(employee_code, avoid, weight)
JOIN "plan-workforce".t_employee employee
    ON employee.tenant = 'super-tenant' AND employee.code = preference.employee_code;

-- Leave --------------------------------------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_leave_type
    (id, tenant, code, name, paid, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".leave_type_sequence'), 'super-tenant', 'FAC-ANNUAL', 'Annual leave (factory)', true, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'),
    (nextval('"plan-workforce".leave_type_sequence'), 'super-tenant', 'FAC-SICK', 'Sick leave (factory)', true, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed');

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
    ('LEAVE-F01', 'FAC-005', 'FAC-ANNUAL', 2, 3, 'Family event', 'APPROVED'),
    ('LEAVE-F02', 'FAC-015', 'FAC-ANNUAL', 9, 10, 'Planned holiday (next week)', 'REQUESTED')
) AS request(code, employee_code, leave_type_code, start_offset, end_offset, reason, status)
JOIN "plan-workforce".t_employee employee
    ON employee.tenant = 'super-tenant' AND employee.code = request.employee_code
JOIN "plan-workforce".t_leave_type leave_type
    ON leave_type.tenant = 'super-tenant' AND leave_type.code = request.leave_type_code
CROSS JOIN week;

INSERT INTO "plan-workforce".t_leave_request_history
    (leave_request_id, transition_order, from_status, to_status, changed_at, changed_by, comment)
SELECT leave_request.id, transition.order_index, transition.from_status, transition.to_status,
       CURRENT_TIMESTAMP, transition.changed_by, transition.comment
FROM (VALUES
    ('LEAVE-F01', 0, NULL::varchar, 'REQUESTED', 'employee.demo', 'Submitted for manager review'),
    ('LEAVE-F01', 1, 'REQUESTED', 'APPROVED', 'manager.demo', 'Approved by the team leader'),
    ('LEAVE-F02', 0, NULL::varchar, 'REQUESTED', 'employee.demo', 'Submitted for manager review')
) AS transition(request_code, order_index, from_status, to_status, changed_by, comment)
JOIN "plan-workforce".t_leave_request leave_request
    ON leave_request.tenant = 'super-tenant' AND leave_request.code = transition.request_code;

-- Machines and their shift requirements ----------------------------------------------------------------------------
INSERT INTO "plan-workforce".t_machine
    (id, tenant, code, name, category, site_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_sequence'), 'super-tenant', machine.code, machine.name, machine.category,
       site.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('CNC-01', 'CNC Lathe 1', 'CNC'),
    ('CNC-02', 'CNC Milling Center 2', 'CNC'),
    ('WELD-01', 'Robotic Welding Cell', 'WELDING'),
    ('ASM-01', 'Assembly Line 1', 'ASSEMBLY'),
    ('PACK-01', 'Packaging Line 1', 'PACKAGING'),
    ('LASER-01', 'Laser Cutter', 'CUTTING')
) AS machine(code, name, category)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

-- One row per machine/shift/day type: exact operator count, required skill level and qualification.
CREATE TEMPORARY TABLE tmp_machine_need (
    machine_code varchar, shift_name varchar, day_type varchar, operators int,
    skill_code varchar, skill_level int, qualification_code varchar, active boolean
) ON COMMIT DROP;

INSERT INTO tmp_machine_need VALUES
    ('CNC-01',  'Morning Shift',   'WEEKDAY', 2, 'CNC-OP',    2, NULL,              true),
    ('CNC-01',  'Afternoon Shift', 'WEEKDAY', 2, 'CNC-OP',    2, NULL,              true),
    ('CNC-01',  'Night Shift',     'WEEKDAY', 1, 'CNC-OP',    2, NULL,              true),
    ('CNC-02',  'Morning Shift',   'WEEKDAY', 2, 'CNC-OP',    2, NULL,              true),
    ('WELD-01', 'Morning Shift',   'WEEKDAY', 1, 'WELD',      2, 'WELD-CERT',       true),
    ('WELD-01', 'Afternoon Shift', 'WEEKDAY', 1, 'WELD',      2, 'WELD-CERT',       true),
    ('ASM-01',  'Morning Shift',   'WEEKDAY', 3, 'ASSEMBLY',  2, NULL,              true),
    ('ASM-01',  'Afternoon Shift', 'WEEKDAY', 2, 'ASSEMBLY',  2, NULL,              true),
    ('PACK-01', 'Morning Shift',   'WEEKDAY', 2, 'PACKAGING', 2, 'SAFETY-TRAINING', true),
    ('PACK-01', 'Afternoon Shift', 'WEEKDAY', 2, 'PACKAGING', 2, 'SAFETY-TRAINING', true),
    ('PACK-01', 'Night Shift',     'WEEKDAY', 2, 'PACKAGING', 2, 'SAFETY-TRAINING', true),
    ('PACK-01', 'Morning Shift',   'WEEKEND', 1, 'PACKAGING', 2, 'SAFETY-TRAINING', true),
    -- Nobody holds LASER / LASER-CERT: kept inactive, see the optional uncovered-need demo in the header.
    ('LASER-01','Morning Shift',   'WEEKDAY', 1, 'LASER',     2, 'LASER-CERT',      false);

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_machine_shift_requirement
    (id, tenant, machine_id, shift_template_id, day_type, start_date, end_date, operator_count, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_shift_requirement_sequence'), 'super-tenant', machine.id, shift.id,
       need.day_type, week.week_start, week.week_start + 13, need.operators, need.active,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_machine_need need
CROSS JOIN week
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.name = need.shift_name;

INSERT INTO "plan-workforce".t_machine_shift_skill_need (machine_shift_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, need.skill_level
FROM tmp_machine_need need
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.name = need.shift_name
JOIN "plan-workforce".t_machine_shift_requirement requirement
    ON requirement.tenant = 'super-tenant' AND requirement.machine_id = machine.id
   AND requirement.shift_template_id = shift.id AND requirement.day_type = need.day_type
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = need.skill_code
WHERE need.skill_code IS NOT NULL;

INSERT INTO "plan-workforce".t_machine_shift_qualification_need (machine_shift_requirement_id, qualification_id)
SELECT requirement.id, qualification.id
FROM tmp_machine_need need
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.name = need.shift_name
JOIN "plan-workforce".t_machine_shift_requirement requirement
    ON requirement.tenant = 'super-tenant' AND requirement.machine_id = machine.id
   AND requirement.shift_template_id = shift.id AND requirement.day_type = need.day_type
JOIN "plan-workforce".t_qualification qualification
    ON qualification.tenant = 'super-tenant' AND qualification.code = need.qualification_code
WHERE need.qualification_code IS NOT NULL;

-- Legacy position coverage: one quality inspector on weekday mornings.
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_coverage_requirement
    (id, tenant, site_id, position_id, shift_template_id, day_type, start_date, end_date,
     minimum_count, target_count, maximum_count, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".coverage_requirement_sequence'), 'super-tenant', site.id,
       pos.id, shift.id, 'WEEKDAY', week.week_start, week.week_start + 13,
       1, 1, 1, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
JOIN "plan-workforce".t_position pos ON pos.tenant = 'super-tenant' AND pos.code = 'QC-INSPECTOR'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.name = 'Morning Shift'
CROSS JOIN week
WHERE site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

INSERT INTO "plan-workforce".t_coverage_skill_need (coverage_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, 2
FROM "plan-workforce".t_coverage_requirement requirement
JOIN "plan-workforce".t_position pos ON pos.id = requirement.position_id AND pos.code = 'QC-INSPECTOR'
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = 'QC'
WHERE requirement.tenant = 'super-tenant';

-- Schedule (DRAFT, ready for preflight -> generate) --------------------------------------------------------------------
WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_workforce_schedule
    (id, tenant, code, site_id, rule_set_id, start_date, end_date, status, engine,
     max_time_seconds, seed, generation_attempt, allow_uncovered_needs, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_schedule_sequence'), 'super-tenant',
       'FAC-WEEK-' || to_char(week.week_start, 'YYYYMMDD'),
       site.id, rule_set.id, week.week_start, week.week_start + 6, 'DRAFT', 'cp_sat',
       60, 0, 0, false, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'FACTORY-RULES'
CROSS JOIN week
WHERE site.tenant = 'super-tenant' AND site.code = 'PLANT-LYON';

DO $demo$
DECLARE
    demo_week_start date := date_trunc('week', CURRENT_DATE)::date + 7;
    demo_schedule_id bigint;
    demo_schedule_status varchar;
    employee_count integer;
    team_count integer;
    machine_count integer;
    active_machine_requirement_count integer;
    active_coverage_count integer;
BEGIN
    SELECT id, status
    INTO demo_schedule_id, demo_schedule_status
    FROM "plan-workforce".t_workforce_schedule
    WHERE tenant = 'super-tenant'
      AND code = 'FAC-WEEK-' || to_char(demo_week_start, 'YYYYMMDD');

    IF demo_schedule_id IS NULL THEN
        RAISE EXCEPTION 'Factory demo schedule was not created for week starting %.', demo_week_start;
    END IF;
    IF demo_schedule_status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Factory demo schedule % must be DRAFT to allow generation.', demo_schedule_id;
    END IF;

    SELECT count(*) INTO employee_count
    FROM "plan-workforce".t_employee WHERE tenant = 'super-tenant' AND code LIKE 'FAC-%';
    IF employee_count <> 26 THEN
        RAISE EXCEPTION 'Expected 26 factory employees, found %.', employee_count;
    END IF;

    SELECT count(*) INTO team_count
    FROM "plan-workforce".t_team WHERE tenant = 'super-tenant' AND code LIKE 'TEAM-%';
    IF team_count <> 3 THEN
        RAISE EXCEPTION 'Expected 3 teams, found %.', team_count;
    END IF;

    SELECT count(*) INTO machine_count
    FROM "plan-workforce".t_machine WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON');
    IF machine_count <> 6 THEN
        RAISE EXCEPTION 'Expected 6 machines, found %.', machine_count;
    END IF;

    SELECT count(*) INTO active_machine_requirement_count
    FROM "plan-workforce".t_machine_shift_requirement requirement
    JOIN "plan-workforce".t_machine machine ON machine.id = requirement.machine_id
    WHERE requirement.tenant = 'super-tenant' AND requirement.active AND machine.site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON');
    IF active_machine_requirement_count <> 12 THEN
        RAISE EXCEPTION 'Expected 12 active machine shift requirements, found %.', active_machine_requirement_count;
    END IF;

    SELECT count(*) INTO active_coverage_count
    FROM "plan-workforce".t_coverage_requirement WHERE tenant = 'super-tenant' AND active AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON');
    IF active_coverage_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 active coverage requirement, found %.', active_coverage_count;
    END IF;
END;
$demo$;

COMMIT;

SELECT 'employees' AS demo_data, count(*) AS records FROM "plan-workforce".t_employee WHERE tenant = 'super-tenant' AND code LIKE 'FAC-%'
UNION ALL
SELECT 'teams', count(*) FROM "plan-workforce".t_team WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON')
UNION ALL
SELECT 'machines', count(*) FROM "plan-workforce".t_machine WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON')
UNION ALL
SELECT 'machine shift requirements (active)', count(*)
FROM "plan-workforce".t_machine_shift_requirement requirement
JOIN "plan-workforce".t_machine machine ON machine.id = requirement.machine_id
WHERE requirement.tenant = 'super-tenant' AND requirement.active AND machine.site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON')
UNION ALL
SELECT 'shift templates', count(*) FROM "plan-workforce".t_shift_template WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON')
UNION ALL
SELECT 'coverage requirements', count(*) FROM "plan-workforce".t_coverage_requirement WHERE tenant = 'super-tenant' AND site_id IN (SELECT id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'PLANT-LYON');

-- Operator slots required per day type (WEEKDAY = Mon-Fri, WEEKEND = Sat-Sun) against the employee pool.
SELECT requirement.day_type,
       sum(requirement.operator_count) AS operator_slots_per_day,
       (SELECT count(*) FROM "plan-workforce".t_employee WHERE tenant = 'super-tenant' AND code LIKE 'FAC-%') AS employees
FROM "plan-workforce".t_machine_shift_requirement requirement
JOIN "plan-workforce".t_machine machine ON machine.id = requirement.machine_id
JOIN "plan-workforce".t_site site ON site.id = machine.site_id AND site.code = 'PLANT-LYON'
WHERE requirement.tenant = 'super-tenant' AND requirement.active
GROUP BY requirement.day_type
ORDER BY requirement.day_type;

SELECT schedule.id AS schedule_id, schedule.code AS schedule_code, schedule.status,
       schedule.start_date, schedule.end_date, schedule.allow_uncovered_needs, site.name AS site
FROM "plan-workforce".t_workforce_schedule schedule
JOIN "plan-workforce".t_site site ON site.id = schedule.site_id
WHERE schedule.tenant = 'super-tenant'
  AND schedule.code = 'FAC-WEEK-' || to_char(date_trunc('week', CURRENT_DATE)::date + 7, 'YYYYMMDD');
