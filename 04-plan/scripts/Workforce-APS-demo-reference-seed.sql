-- Workforce reference data used by the APS S1 automotive and S3 textile demo seed.
-- Run after the Workforce application has created the "plan-workforce" schema and tables.
-- The full Workforce planning examples remain in Factory-Workforce-demo-seed.sql and
-- Clinical-Care-demo-seed.sql; this file supplies the site, shifts, operators and machines
-- expected by the APS demo.
-- Safe to rerun: rows are scoped by tenant, site code, employee/skill/machine code and shift name.

BEGIN;

SELECT setval('"plan-workforce".site_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".site_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_site), 1)), true);
SELECT setval('"plan-workforce".skill_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".skill_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_skill), 1)), true);
SELECT setval('"plan-workforce".employee_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".employee_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee), 1)), true);
SELECT setval('"plan-workforce".shift_template_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".shift_template_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_shift_template), 1)), true);
SELECT setval('"plan-workforce".machine_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".machine_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine), 1)), true);
SELECT setval('"plan-workforce".workforce_rule_set_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".workforce_rule_set_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_rule_set), 1)), true);
SELECT setval('"plan-workforce".employee_contract_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".employee_contract_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_contract), 1)), true);
SELECT setval('"plan-workforce".machine_shift_requirement_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".machine_shift_requirement_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine_shift_requirement), 1)), true);
SELECT setval('"plan-workforce".workforce_schedule_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".workforce_schedule_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_schedule), 1)), true);

INSERT INTO "plan-workforce".t_site
    (id, tenant, code, name, timezone, address, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".site_sequence'), 'super-tenant', 'APS-DEMO',
     'Usine Démo', 'Europe/Paris', 'Site de démonstration APS',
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
SELECT nextval('"plan-workforce".skill_sequence'), 'super-tenant', skill.code, skill.name, skill.category,
       true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('AUTO-PRESS', 'Automotive press operation', 'Automotive'),
    ('AUTO-MACH', 'Automotive machining', 'Automotive'),
    ('AUTO-ASSEMBLY', 'Automotive assembly', 'Automotive'),
    ('TEXTILE-CUT', 'Textile cutting', 'Textile'),
    ('TEXTILE-SEW', 'Textile sewing', 'Textile'),
    ('TEXTILE-FINISH', 'Textile finishing and quality', 'Textile')
) AS skill(code, name, category)
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_skill existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = skill.code
);

INSERT INTO "plan-workforce".t_shift_template
    (id, tenant, site_id, name, category, start_time, end_time, pause_minutes, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".shift_template_sequence'), 'super-tenant', site.id,
       shift.name, shift.category, shift.start_time, shift.end_time, 30, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('Matin', 'DAY', TIME '06:00', TIME '14:00'),
    ('Après-midi', 'EVENING', TIME '14:00', TIME '22:00'),
    ('Nuit', 'NIGHT', TIME '22:00', TIME '06:00')
) AS shift(name, category, start_time, end_time)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_shift_template existing
    WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.name = shift.name
);

INSERT INTO "plan-workforce".t_employee
    (id, tenant, code, title, first_name, last_name, email, phone, status, start_date, end_date,
     site_id, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_sequence'), 'super-tenant', employee.code, employee.title,
       employee.first_name, employee.last_name, lower(employee.code) || '@demo.example.test',
       '+33 4 00 00 ' || right(employee.code, 2), 'ACTIVE', CURRENT_DATE - 365, NULL,
       site.id, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('APS-001', 'Ms', 'Camille', 'Durand'),
    ('APS-002', 'Mr', 'Hugo', 'Lambert'),
    ('APS-003', 'Ms', 'Lea', 'Fontaine'),
    ('APS-004', 'Mr', 'Maxime', 'Roux'),
    ('APS-005', 'Ms', 'Ines', 'Girard'),
    ('APS-006', 'Mr', 'Theo', 'Bonnet'),
    ('APS-007', 'Ms', 'Manon', 'Dupuis'),
    ('APS-008', 'Mr', 'Nathan', 'Lefevre'),
    ('APS-009', 'Ms', 'Chloe', 'Mercier'),
    ('APS-010', 'Mr', 'Louis', 'Blanc'),
    ('APS-011', 'Ms', 'Jade', 'Guerin'),
    ('APS-012', 'Mr', 'Arthur', 'Muller')
) AS employee(code, title, first_name, last_name)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = employee.code
);

INSERT INTO "plan-workforce".t_employee_skill (employee_id, skill_id, level, valid_from, valid_to)
SELECT employee.id, skill.id, assignment.level, CURRENT_DATE - 365, NULL
FROM (VALUES
    ('APS-001', 'AUTO-PRESS', 3), ('APS-002', 'AUTO-PRESS', 2),
    ('APS-001', 'AUTO-ASSEMBLY', 2), ('APS-002', 'AUTO-ASSEMBLY', 2),
    ('APS-003', 'AUTO-MACH', 3), ('APS-004', 'AUTO-MACH', 2),
    ('APS-005', 'AUTO-ASSEMBLY', 3), ('APS-006', 'AUTO-ASSEMBLY', 2),
    ('APS-007', 'TEXTILE-CUT', 3), ('APS-008', 'TEXTILE-CUT', 2),
    ('APS-009', 'TEXTILE-SEW', 3), ('APS-010', 'TEXTILE-FINISH', 3),
    ('APS-007', 'TEXTILE-SEW', 2), ('APS-008', 'TEXTILE-FINISH', 2),
    ('APS-011', 'TEXTILE-SEW', 3), ('APS-012', 'TEXTILE-FINISH', 3)
) AS assignment(employee_code, skill_code, level)
JOIN "plan-workforce".t_employee employee
    ON employee.tenant = 'super-tenant' AND employee.code = assignment.employee_code
JOIN "plan-workforce".t_skill skill
    ON skill.tenant = 'super-tenant' AND skill.code = assignment.skill_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_skill existing
    WHERE existing.employee_id = employee.id AND existing.skill_id = skill.id
);

INSERT INTO "plan-workforce".t_machine
    (id, tenant, code, name, category, site_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_sequence'), 'super-tenant', machine.code, machine.name, machine.category,
       site.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-A', 'S1 Press and stamping', 'AUTOMOTIVE'),
    ('S1-B', 'S1 Machining', 'AUTOMOTIVE'),
    ('S1-C', 'S1 Final assembly', 'AUTOMOTIVE'),
    ('S1-D', 'S1 Utility vehicle line', 'AUTOMOTIVE'),
    ('S1-E', 'S1 Special series and quality', 'AUTOMOTIVE'),
    ('S3-CUT', 'S3 Fabric cutting', 'TEXTILE'),
    ('S3-SEW', 'S3 Garment sewing', 'TEXTILE'),
    ('S3-WASH', 'S3 Denim washing', 'TEXTILE'),
    ('S3-FINISH', 'S3 Finishing and inspection', 'TEXTILE'),
    ('S3-PACK', 'S3 Packing and shipping', 'TEXTILE')
) AS machine(code, name, category)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = machine.code
);

INSERT INTO "plan-workforce".t_workforce_rule_set
    (id, tenant, code, name, rule_set_version, indicative, locked, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_rule_set_sequence'), 'super-tenant', 'APS-DEMO-RULES',
       'APS demo weekday rules', 1, false, false, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule_set
    WHERE tenant = 'super-tenant' AND code = 'APS-DEMO-RULES'
);

INSERT INTO "plan-workforce".t_workforce_rule (rule_set_id, rule_type, rule_value, order_index)
SELECT rule_set.id, rule.rule_type, rule.rule_value, rule.order_index
FROM (VALUES
    ('H05_MIN_REST_HOURS', 11, 0),
    ('H06_MAX_DAILY_HOURS', 8, 1),
    ('H06_MAX_WEEKLY_HOURS', 40, 2),
    ('H07_MAX_CONSECUTIVE_DAYS', 5, 3),
    ('H08_MIN_WEEKLY_REST_HOURS', 35, 4)
) AS rule(rule_type, rule_value, order_index)
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'APS-DEMO-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule existing
    WHERE existing.rule_set_id = rule_set.id AND existing.rule_type = rule.rule_type
);

INSERT INTO "plan-workforce".t_employee_contract
    (id, tenant, code, employee_id, rule_set_id, contract_type, fte, min_hours, max_hours,
     hourly_rate, contract_start_date, contract_end_date, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_contract_sequence'), 'super-tenant',
       'CONTRACT-' || employee.code, employee.id, rule_set.id, 'PERMANENT',
       1.000, NULL, 40.00, 24.00, CURRENT_DATE - 365, NULL, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_employee employee
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'APS-DEMO-RULES'
WHERE employee.tenant = 'super-tenant' AND employee.code LIKE 'APS-%'
  AND NOT EXISTS (
      SELECT 1 FROM "plan-workforce".t_employee_contract existing
      WHERE existing.tenant = 'super-tenant' AND existing.employee_id = employee.id
  );

CREATE TEMPORARY TABLE tmp_aps_machine_need (
    machine_code varchar NOT NULL,
    skill_code varchar NOT NULL
) ON COMMIT DROP;

INSERT INTO tmp_aps_machine_need VALUES
    ('S1-A', 'AUTO-PRESS'),
    ('S1-B', 'AUTO-MACH'),
    ('S1-C', 'AUTO-ASSEMBLY'),
    ('S1-D', 'AUTO-ASSEMBLY'),
    ('S1-E', 'AUTO-ASSEMBLY'),
    ('S3-CUT', 'TEXTILE-CUT'),
    ('S3-SEW', 'TEXTILE-SEW'),
    ('S3-WASH', 'TEXTILE-SEW'),
    ('S3-FINISH', 'TEXTILE-FINISH'),
    ('S3-PACK', 'TEXTILE-FINISH');

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_machine_shift_requirement
    (id, tenant, machine_id, shift_template_id, day_type, start_date, end_date, operator_count, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_shift_requirement_sequence'), 'super-tenant',
       machine.id, shift.id, 'WEEKDAY', week.week_start, week.week_start + 4, 1, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_aps_machine_need need
CROSS JOIN week
JOIN "plan-workforce".t_machine machine
    ON machine.tenant = 'super-tenant' AND machine.code = need.machine_code
JOIN "plan-workforce".t_site site ON site.id = machine.site_id AND site.code = 'APS-DEMO'
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = 'Matin'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine_shift_requirement existing
    WHERE existing.tenant = 'super-tenant'
      AND existing.machine_id = machine.id
      AND existing.shift_template_id = shift.id
      AND existing.day_type = 'WEEKDAY'
      AND existing.start_date = week.week_start
);

INSERT INTO "plan-workforce".t_machine_shift_skill_need
    (machine_shift_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, 2
FROM tmp_aps_machine_need need
JOIN "plan-workforce".t_machine machine
    ON machine.tenant = 'super-tenant' AND machine.code = need.machine_code
JOIN "plan-workforce".t_site site ON site.id = machine.site_id AND site.code = 'APS-DEMO'
JOIN "plan-workforce".t_shift_template shift
    ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = 'Matin'
JOIN "plan-workforce".t_machine_shift_requirement requirement
    ON requirement.tenant = 'super-tenant'
   AND requirement.machine_id = machine.id
   AND requirement.shift_template_id = shift.id
   AND requirement.day_type = 'WEEKDAY'
   AND requirement.start_date = date_trunc('week', CURRENT_DATE)::date + 7
JOIN "plan-workforce".t_skill skill
    ON skill.tenant = 'super-tenant' AND skill.code = need.skill_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine_shift_skill_need existing
    WHERE existing.machine_shift_requirement_id = requirement.id AND existing.skill_id = skill.id
);

WITH week AS (
    SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start
)
INSERT INTO "plan-workforce".t_workforce_schedule
    (id, tenant, code, site_id, rule_set_id, start_date, end_date, status, engine,
     max_time_seconds, seed, generation_attempt, allow_uncovered_needs,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_schedule_sequence'), 'super-tenant',
       'APS-WEEK-' || to_char(week.week_start, 'YYYYMMDD'), site.id, rule_set.id,
       week.week_start, week.week_start + 4, 'DRAFT', 'cp_sat',
       60, 0, 0, false, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-workforce".t_site site
JOIN "plan-workforce".t_workforce_rule_set rule_set
    ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'APS-DEMO-RULES'
CROSS JOIN week
WHERE site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
  AND NOT EXISTS (
      SELECT 1 FROM "plan-workforce".t_workforce_schedule existing
      WHERE existing.tenant = 'super-tenant'
        AND existing.code = 'APS-WEEK-' || to_char(week.week_start, 'YYYYMMDD')
  );

DO $precheck$
DECLARE
    missing_count integer;
BEGIN
    SELECT count(*) INTO missing_count
    FROM (VALUES
        ('S1-A'), ('S1-B'), ('S1-C'), ('S1-D'), ('S1-E'),
        ('S3-CUT'), ('S3-SEW'), ('S3-WASH'), ('S3-FINISH'), ('S3-PACK')
    ) AS expected(code)
    WHERE NOT EXISTS (
        SELECT 1 FROM "plan-workforce".t_machine machine
        JOIN "plan-workforce".t_site site ON site.id = machine.site_id
        WHERE machine.tenant = 'super-tenant' AND site.code = 'APS-DEMO' AND machine.code = expected.code
    );

    IF missing_count <> 0 THEN
        RAISE EXCEPTION 'APS Workforce reference seed is incomplete: % expected machines are missing.',
            missing_count;
    END IF;
END;
$precheck$;

COMMIT;
