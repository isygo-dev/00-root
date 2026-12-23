-- S3 - Usine textile TextileFactory : données Workforce (insertion uniquement).
-- Source : 04-plan/docs/senario/s3-textile.md. Schéma "plan-workforce", tenant super-tenant.
-- À lancer APRÈS la création des tables par l'application Workforce et AVANT S3-Textile-APS-seed.sql.
-- Échelle réduite pour rester résoluble : 142 employés (650 dans le scénario), 18 équipes, 25 machines (420 dans le scénario).
-- Production sur 5 jours (lundi-vendredi) : le type de jour WEEKDAY ne couvre pas le samedi. Le planning TX-PROD couvre 7 jours (limite de 5 000 tâches de Plan Core). Postes de nuit limités à la coupe, la confection et le lavage.
-- Le document source est tronqué après le projet P4 : les projets P5 (vestes) et P6 (vêtements personnalisés) sont des hypothèses côté APS.
-- Chaque ligne est un INSERT protégé par WHERE NOT EXISTS : relancer le script n'ajoute pas de doublon.

BEGIN;

SELECT setval('"plan-workforce".site_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".site_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_site), 1)), true);
SELECT setval('"plan-workforce".skill_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".skill_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_skill), 1)), true);
SELECT setval('"plan-workforce".qualification_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".qualification_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_qualification), 1)), true);
SELECT setval('"plan-workforce".position_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".position_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_position), 1)), true);
SELECT setval('"plan-workforce".employee_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".employee_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee), 1)), true);
SELECT setval('"plan-workforce".team_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".team_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_team), 1)), true);
SELECT setval('"plan-workforce".shift_template_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".shift_template_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_shift_template), 1)), true);
SELECT setval('"plan-workforce".workforce_rule_set_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".workforce_rule_set_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_rule_set), 1)), true);
SELECT setval('"plan-workforce".employee_contract_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".employee_contract_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_contract), 1)), true);
SELECT setval('"plan-workforce".availability_block_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".availability_block_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_employee_availability_block), 1)), true);
SELECT setval('"plan-workforce".machine_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".machine_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine), 1)), true);
SELECT setval('"plan-workforce".machine_shift_requirement_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".machine_shift_requirement_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_machine_shift_requirement), 1)), true);
SELECT setval('"plan-workforce".machine_unavailability_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".machine_unavailability_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_machine_unavailability), 1)), true);
SELECT setval('"plan-workforce".coverage_requirement_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".coverage_requirement_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_coverage_requirement), 1)), true);
SELECT setval('"plan-workforce".workforce_schedule_sequence',
              GREATEST((SELECT last_value FROM "plan-workforce".workforce_schedule_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-workforce".t_workforce_schedule), 1)), true);

-- First Monday after today: every dated row (needs, absences, maintenance, schedules) is relative to it.
CREATE TEMPORARY TABLE tmp_week ON COMMIT DROP AS
SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start;

INSERT INTO "plan-workforce".t_site
    (id, tenant, code, name, timezone, address, active, create_date, created_by, update_date, updated_by)
VALUES
    (nextval('"plan-workforce".site_sequence'), 'super-tenant', 'TEXTILE-FACTORY', 'Usine Textile TextileFactory', 'Europe/Paris', 'Usine de confection TextileFactory (démo S3)', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed')
ON CONFLICT (tenant, code) DO NOTHING;

INSERT INTO "plan-workforce".t_skill
    (id, tenant, code, name, category, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".skill_sequence'), 'super-tenant', skill.code, skill.name, skill.category, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-CUT', 'Coupe', 'Textile'),
    ('TX-PREP', 'Préparation des composants', 'Textile'),
    ('TX-SEW', 'Couture industrielle', 'Textile'),
    ('TX-SEW-TECH', 'Couture technique (sport)', 'Textile'),
    ('TX-DENIM', 'Confection denim', 'Textile'),
    ('TX-WASH', 'Lavage et délavage', 'Textile'),
    ('TX-IRON', 'Repassage et finition', 'Textile'),
    ('TX-QC', 'Contrôle qualité textile', 'Textile'),
    ('TX-PACK', 'Emballage et expédition', 'Textile'),
    ('TX-EMBROID', 'Broderie et personnalisation', 'Textile'),
    ('TX-METHODS', 'Méthodes et gammes', 'Textile'),
    ('TX-STORE', 'Magasinage et réception', 'Textile'),
    ('TX-SUPERVISION', 'Supervision d’atelier', 'Textile')
) AS skill(code, name, category)
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_skill existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = skill.code
);

INSERT INTO "plan-workforce".t_qualification
    (id, tenant, code, name, regulated, validity_days, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".qualification_sequence'), 'super-tenant', qualification.code, qualification.name, true, qualification.validity_days, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-CHEM', 'Habilitation produits chimiques (lavage)', 730),
    ('TX-FORKLIFT', 'CACES conduite de chariot', 1825)
) AS qualification(code, name, validity_days)
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_qualification existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = qualification.code
);

INSERT INTO "plan-workforce".t_shift_template
    (id, tenant, site_id, name, category, start_time, end_time, pause_minutes, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".shift_template_sequence'), 'super-tenant', site.id, shift.name, shift.category, shift.start_time, shift.end_time,
       shift.pause_minutes, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('Matin', 'DAY', TIME '06:00', TIME '14:00', 30),
    ('Après-midi', 'EVENING', TIME '14:00', TIME '22:00', 30),
    ('Nuit', 'NIGHT', TIME '22:00', TIME '06:00', 30)
) AS shift(name, category, start_time, end_time, pause_minutes)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_shift_template existing
    WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.name = shift.name
);

INSERT INTO "plan-workforce".t_shift_template_break (shift_template_id, order_index, start_time, end_time)
SELECT shift.id, shift_break.order_index, shift_break.start_time, shift_break.end_time
FROM (VALUES
    ('Matin', 0, TIME '10:00', TIME '10:30'),
    ('Après-midi', 0, TIME '18:00', TIME '18:30'),
    ('Nuit', 0, TIME '02:00', TIME '02:30')
) AS shift_break(shift_name, order_index, start_time, end_time)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = shift_break.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_shift_template_break existing
    WHERE existing.shift_template_id = shift.id AND existing.order_index = shift_break.order_index
);

INSERT INTO "plan-workforce".t_workforce_rule_set
    (id, tenant, code, name, rule_set_version, indicative, locked, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_rule_set_sequence'), 'super-tenant', 'TX-RULES', 'TextileFactory - règles 3x8, 6 jours', 1, false, false, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule_set WHERE tenant = 'super-tenant' AND code = 'TX-RULES'
);

INSERT INTO "plan-workforce".t_workforce_rule (rule_set_id, rule_type, rule_value, order_index)
SELECT rule_set.id, rule.rule_type, rule.rule_value, rule.order_index
FROM (VALUES
    ('H05_MIN_REST_HOURS', 11, 0),
    ('H06_MAX_DAILY_HOURS', 8, 1),
    ('H06_MAX_WEEKLY_HOURS', 48, 2),
    ('H07_MAX_CONSECUTIVE_DAYS', 6, 3),
    ('H08_MIN_WEEKLY_REST_HOURS', 35, 4),
    ('MAX_NIGHT_SHIFTS_PER_WEEK', 5, 5)
) AS rule(rule_type, rule_value, order_index)
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'TX-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule existing
    WHERE existing.rule_set_id = rule_set.id AND existing.rule_type = rule.rule_type
);

INSERT INTO "plan-workforce".t_employee
    (id, tenant, code, title, first_name, last_name, email, phone, status, start_date, end_date,
     site_id, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_sequence'), 'super-tenant', employee.code, employee.title, employee.first_name, employee.last_name,
       lower(employee.code) || '@textilefactory.example.test', '+33 1 00 00 ' || right(employee.code, 2), 'ACTIVE', CURRENT_DATE - 365, NULL,
       site.id, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-APP-M01', 'Mr', 'Camille', 'Durand'),
    ('TX-APP-M02', 'Ms', 'Hugo', 'Lefevre'),
    ('TX-APP-M03', 'Mr', 'Lea', 'Petit'),
    ('TX-APP-M04', 'Ms', 'Maxime', 'Lambert'),
    ('TX-APP-M05', 'Mr', 'Ines', 'Mercier'),
    ('TX-APP-M06', 'Ms', 'Theo', 'Robert'),
    ('TX-STO-M01', 'Mr', 'Manon', 'Fontaine'),
    ('TX-STO-M02', 'Ms', 'Nathan', 'Blanc'),
    ('TX-STO-M03', 'Mr', 'Chloe', 'Richard'),
    ('TX-STO-M04', 'Ms', 'Louis', 'Roux'),
    ('TX-STO-M05', 'Mr', 'Jade', 'Guerin'),
    ('TX-STO-A01', 'Ms', 'Arthur', 'Moreau'),
    ('TX-STO-A02', 'Mr', 'Emma', 'Girard'),
    ('TX-STO-A03', 'Ms', 'Lucas', 'Muller'),
    ('TX-STO-A04', 'Mr', 'Sarah', 'Simon'),
    ('TX-STO-A05', 'Ms', 'Adam', 'Bonnet'),
    ('TX-MET-M01', 'Mr', 'Alice', 'Martin'),
    ('TX-MET-M02', 'Ms', 'Noah', 'Laurent'),
    ('TX-MET-M03', 'Mr', 'Zoe', 'Dupuis'),
    ('TX-MET-M04', 'Ms', 'Paul', 'Bernard'),
    ('TX-CUP-M01', 'Mr', 'Camille', 'Lambert'),
    ('TX-CUP-M02', 'Ms', 'Hugo', 'Mercier'),
    ('TX-CUP-M03', 'Mr', 'Lea', 'Robert'),
    ('TX-CUP-M04', 'Ms', 'Maxime', 'Fontaine'),
    ('TX-CUP-M05', 'Mr', 'Ines', 'Blanc'),
    ('TX-CUP-M06', 'Ms', 'Theo', 'Richard'),
    ('TX-CUP-A01', 'Mr', 'Manon', 'Roux'),
    ('TX-CUP-A02', 'Ms', 'Nathan', 'Guerin'),
    ('TX-CUP-A03', 'Mr', 'Chloe', 'Moreau'),
    ('TX-CUP-A04', 'Ms', 'Louis', 'Girard'),
    ('TX-CUP-A05', 'Mr', 'Jade', 'Muller'),
    ('TX-CUP-A06', 'Ms', 'Arthur', 'Simon'),
    ('TX-CUP-N01', 'Mr', 'Emma', 'Bonnet'),
    ('TX-CUP-N02', 'Ms', 'Lucas', 'Martin'),
    ('TX-CUP-N03', 'Mr', 'Sarah', 'Laurent'),
    ('TX-CUP-N04', 'Ms', 'Adam', 'Dupuis'),
    ('TX-CUP-N05', 'Mr', 'Alice', 'Bernard'),
    ('TX-CUP-N06', 'Ms', 'Noah', 'Durand'),
    ('TX-PRE-M01', 'Mr', 'Zoe', 'Lefevre'),
    ('TX-PRE-M02', 'Ms', 'Paul', 'Petit'),
    ('TX-PRE-M03', 'Mr', 'Camille', 'Fontaine'),
    ('TX-PRE-M04', 'Ms', 'Hugo', 'Blanc'),
    ('TX-PRE-M05', 'Mr', 'Lea', 'Richard'),
    ('TX-PRE-M06', 'Ms', 'Maxime', 'Roux'),
    ('TX-PRE-A01', 'Mr', 'Ines', 'Guerin'),
    ('TX-PRE-A02', 'Ms', 'Theo', 'Moreau'),
    ('TX-PRE-A03', 'Mr', 'Manon', 'Girard'),
    ('TX-PRE-A04', 'Ms', 'Nathan', 'Muller'),
    ('TX-PRE-A05', 'Mr', 'Chloe', 'Simon'),
    ('TX-PRE-A06', 'Ms', 'Louis', 'Bonnet'),
    ('TX-CNF-M01', 'Mr', 'Jade', 'Martin'),
    ('TX-CNF-M02', 'Ms', 'Arthur', 'Laurent'),
    ('TX-CNF-M03', 'Mr', 'Emma', 'Dupuis'),
    ('TX-CNF-M04', 'Ms', 'Lucas', 'Bernard'),
    ('TX-CNF-M05', 'Mr', 'Sarah', 'Durand'),
    ('TX-CNF-M06', 'Ms', 'Adam', 'Lefevre'),
    ('TX-CNF-M07', 'Mr', 'Alice', 'Petit'),
    ('TX-CNF-M08', 'Ms', 'Noah', 'Lambert'),
    ('TX-CNF-M09', 'Mr', 'Zoe', 'Mercier'),
    ('TX-CNF-M10', 'Ms', 'Paul', 'Robert'),
    ('TX-CNF-M11', 'Mr', 'Camille', 'Roux'),
    ('TX-CNF-M12', 'Ms', 'Hugo', 'Guerin'),
    ('TX-CNF-M13', 'Mr', 'Lea', 'Moreau'),
    ('TX-CNF-M14', 'Ms', 'Maxime', 'Girard'),
    ('TX-CNF-M15', 'Mr', 'Ines', 'Muller'),
    ('TX-CNF-M16', 'Ms', 'Theo', 'Simon'),
    ('TX-CNF-A01', 'Mr', 'Manon', 'Bonnet'),
    ('TX-CNF-A02', 'Ms', 'Nathan', 'Martin'),
    ('TX-CNF-A03', 'Mr', 'Chloe', 'Laurent'),
    ('TX-CNF-A04', 'Ms', 'Louis', 'Dupuis'),
    ('TX-CNF-A05', 'Mr', 'Jade', 'Bernard'),
    ('TX-CNF-A06', 'Ms', 'Arthur', 'Durand'),
    ('TX-CNF-A07', 'Mr', 'Emma', 'Lefevre'),
    ('TX-CNF-A08', 'Ms', 'Lucas', 'Petit'),
    ('TX-CNF-A09', 'Mr', 'Sarah', 'Lambert'),
    ('TX-CNF-A10', 'Ms', 'Adam', 'Mercier'),
    ('TX-CNF-A11', 'Mr', 'Alice', 'Robert'),
    ('TX-CNF-A12', 'Ms', 'Noah', 'Fontaine'),
    ('TX-CNF-A13', 'Mr', 'Zoe', 'Blanc'),
    ('TX-CNF-A14', 'Ms', 'Paul', 'Richard'),
    ('TX-CNF-A15', 'Mr', 'Camille', 'Girard'),
    ('TX-CNF-A16', 'Ms', 'Hugo', 'Muller'),
    ('TX-CNF-N01', 'Mr', 'Lea', 'Simon'),
    ('TX-CNF-N02', 'Ms', 'Maxime', 'Bonnet'),
    ('TX-CNF-N03', 'Mr', 'Ines', 'Martin'),
    ('TX-CNF-N04', 'Ms', 'Theo', 'Laurent'),
    ('TX-CNF-N05', 'Mr', 'Manon', 'Dupuis'),
    ('TX-CNF-N06', 'Ms', 'Nathan', 'Bernard'),
    ('TX-CNF-N07', 'Mr', 'Chloe', 'Durand'),
    ('TX-CNF-N08', 'Ms', 'Louis', 'Lefevre'),
    ('TX-CNF-N09', 'Mr', 'Jade', 'Petit'),
    ('TX-CNF-N10', 'Ms', 'Arthur', 'Lambert'),
    ('TX-CNF-N11', 'Mr', 'Emma', 'Mercier'),
    ('TX-CNF-N12', 'Ms', 'Lucas', 'Robert'),
    ('TX-CNF-N13', 'Mr', 'Sarah', 'Fontaine'),
    ('TX-CNF-N14', 'Ms', 'Adam', 'Blanc'),
    ('TX-CNF-N15', 'Mr', 'Alice', 'Richard'),
    ('TX-CNF-N16', 'Ms', 'Noah', 'Roux'),
    ('TX-FIN-M01', 'Mr', 'Zoe', 'Guerin'),
    ('TX-FIN-M02', 'Ms', 'Paul', 'Moreau'),
    ('TX-FIN-M03', 'Mr', 'Camille', 'Bonnet'),
    ('TX-FIN-M04', 'Ms', 'Hugo', 'Martin'),
    ('TX-FIN-M05', 'Mr', 'Lea', 'Laurent'),
    ('TX-FIN-M06', 'Ms', 'Maxime', 'Dupuis'),
    ('TX-FIN-M07', 'Mr', 'Ines', 'Bernard'),
    ('TX-FIN-M08', 'Ms', 'Theo', 'Durand'),
    ('TX-FIN-A01', 'Mr', 'Manon', 'Lefevre'),
    ('TX-FIN-A02', 'Ms', 'Nathan', 'Petit'),
    ('TX-FIN-A03', 'Mr', 'Chloe', 'Lambert'),
    ('TX-FIN-A04', 'Ms', 'Louis', 'Mercier'),
    ('TX-FIN-A05', 'Mr', 'Jade', 'Robert'),
    ('TX-FIN-A06', 'Ms', 'Arthur', 'Fontaine'),
    ('TX-FIN-A07', 'Mr', 'Emma', 'Blanc'),
    ('TX-FIN-A08', 'Ms', 'Lucas', 'Richard'),
    ('TX-QUA-M01', 'Mr', 'Sarah', 'Roux'),
    ('TX-QUA-M02', 'Ms', 'Adam', 'Guerin'),
    ('TX-QUA-M03', 'Mr', 'Alice', 'Moreau'),
    ('TX-QUA-M04', 'Ms', 'Noah', 'Girard'),
    ('TX-QUA-M05', 'Mr', 'Zoe', 'Muller'),
    ('TX-QUA-M06', 'Ms', 'Paul', 'Simon'),
    ('TX-QUA-M07', 'Mr', 'Camille', 'Dupuis'),
    ('TX-QUA-A01', 'Ms', 'Hugo', 'Bernard'),
    ('TX-QUA-A02', 'Mr', 'Lea', 'Durand'),
    ('TX-QUA-A03', 'Ms', 'Maxime', 'Lefevre'),
    ('TX-QUA-A04', 'Mr', 'Ines', 'Petit'),
    ('TX-QUA-A05', 'Ms', 'Theo', 'Lambert'),
    ('TX-QUA-A06', 'Mr', 'Manon', 'Mercier'),
    ('TX-QUA-A07', 'Ms', 'Nathan', 'Robert'),
    ('TX-EMB-M01', 'Mr', 'Chloe', 'Fontaine'),
    ('TX-EMB-M02', 'Ms', 'Louis', 'Blanc'),
    ('TX-EMB-M03', 'Mr', 'Jade', 'Richard'),
    ('TX-EMB-M04', 'Ms', 'Arthur', 'Roux'),
    ('TX-EMB-M05', 'Mr', 'Emma', 'Guerin'),
    ('TX-EMB-M06', 'Ms', 'Lucas', 'Moreau'),
    ('TX-EMB-M07', 'Mr', 'Sarah', 'Girard'),
    ('TX-EMB-A01', 'Ms', 'Adam', 'Muller'),
    ('TX-EMB-A02', 'Mr', 'Alice', 'Simon'),
    ('TX-EMB-A03', 'Ms', 'Noah', 'Bonnet'),
    ('TX-EMB-A04', 'Mr', 'Zoe', 'Martin'),
    ('TX-EMB-A05', 'Ms', 'Paul', 'Laurent'),
    ('TX-EMB-A06', 'Mr', 'Camille', 'Lefevre'),
    ('TX-EMB-A07', 'Ms', 'Hugo', 'Petit')
) AS employee(code, title, first_name, last_name)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = employee.code
);

INSERT INTO "plan-workforce".t_employee_skill (employee_id, skill_id, level, valid_from, valid_to)
SELECT employee.id, skill.id, assignment.level, CURRENT_DATE - 365, NULL
FROM (VALUES
    ('TX-APP-M01', 'TX-STORE', 3),
    ('TX-APP-M01', 'TX-PACK', 2),
    ('TX-APP-M01', 'TX-SUPERVISION', 3),
    ('TX-APP-M02', 'TX-STORE', 4),
    ('TX-APP-M02', 'TX-PACK', 3),
    ('TX-APP-M03', 'TX-STORE', 2),
    ('TX-APP-M03', 'TX-PACK', 1),
    ('TX-APP-M04', 'TX-STORE', 3),
    ('TX-APP-M04', 'TX-PACK', 2),
    ('TX-APP-M05', 'TX-STORE', 4),
    ('TX-APP-M05', 'TX-PACK', 3),
    ('TX-APP-M06', 'TX-STORE', 2),
    ('TX-APP-M06', 'TX-PACK', 1),
    ('TX-STO-M01', 'TX-STORE', 3),
    ('TX-STO-M01', 'TX-PACK', 2),
    ('TX-STO-M01', 'TX-SUPERVISION', 3),
    ('TX-STO-M02', 'TX-STORE', 4),
    ('TX-STO-M02', 'TX-PACK', 3),
    ('TX-STO-M03', 'TX-STORE', 2),
    ('TX-STO-M03', 'TX-PACK', 1),
    ('TX-STO-M04', 'TX-STORE', 3),
    ('TX-STO-M04', 'TX-PACK', 2),
    ('TX-STO-M05', 'TX-STORE', 4),
    ('TX-STO-M05', 'TX-PACK', 3),
    ('TX-STO-A01', 'TX-STORE', 2),
    ('TX-STO-A01', 'TX-PACK', 1),
    ('TX-STO-A01', 'TX-SUPERVISION', 3),
    ('TX-STO-A02', 'TX-STORE', 3),
    ('TX-STO-A02', 'TX-PACK', 2),
    ('TX-STO-A03', 'TX-STORE', 4),
    ('TX-STO-A03', 'TX-PACK', 3),
    ('TX-STO-A04', 'TX-STORE', 2),
    ('TX-STO-A04', 'TX-PACK', 1),
    ('TX-STO-A05', 'TX-STORE', 3),
    ('TX-STO-A05', 'TX-PACK', 2),
    ('TX-MET-M01', 'TX-METHODS', 4),
    ('TX-MET-M01', 'TX-QC', 3),
    ('TX-MET-M01', 'TX-SUPERVISION', 3),
    ('TX-MET-M02', 'TX-METHODS', 2),
    ('TX-MET-M02', 'TX-QC', 1),
    ('TX-MET-M03', 'TX-METHODS', 3),
    ('TX-MET-M03', 'TX-QC', 2),
    ('TX-MET-M04', 'TX-METHODS', 4),
    ('TX-MET-M04', 'TX-QC', 3),
    ('TX-CUP-M01', 'TX-CUT', 2),
    ('TX-CUP-M01', 'TX-PREP', 1),
    ('TX-CUP-M01', 'TX-SUPERVISION', 3),
    ('TX-CUP-M02', 'TX-CUT', 3),
    ('TX-CUP-M02', 'TX-PREP', 2),
    ('TX-CUP-M03', 'TX-CUT', 4),
    ('TX-CUP-M03', 'TX-PREP', 3),
    ('TX-CUP-M04', 'TX-CUT', 2),
    ('TX-CUP-M04', 'TX-PREP', 1),
    ('TX-CUP-M05', 'TX-CUT', 3),
    ('TX-CUP-M05', 'TX-PREP', 2),
    ('TX-CUP-M06', 'TX-CUT', 4),
    ('TX-CUP-M06', 'TX-PREP', 3),
    ('TX-CUP-A01', 'TX-CUT', 2),
    ('TX-CUP-A01', 'TX-PREP', 1),
    ('TX-CUP-A01', 'TX-SUPERVISION', 3),
    ('TX-CUP-A02', 'TX-CUT', 3),
    ('TX-CUP-A02', 'TX-PREP', 2),
    ('TX-CUP-A03', 'TX-CUT', 4),
    ('TX-CUP-A03', 'TX-PREP', 3),
    ('TX-CUP-A04', 'TX-CUT', 2),
    ('TX-CUP-A04', 'TX-PREP', 1),
    ('TX-CUP-A05', 'TX-CUT', 3),
    ('TX-CUP-A05', 'TX-PREP', 2),
    ('TX-CUP-A06', 'TX-CUT', 4),
    ('TX-CUP-A06', 'TX-PREP', 3),
    ('TX-CUP-N01', 'TX-CUT', 2),
    ('TX-CUP-N01', 'TX-PREP', 1),
    ('TX-CUP-N01', 'TX-SUPERVISION', 3),
    ('TX-CUP-N02', 'TX-CUT', 3),
    ('TX-CUP-N02', 'TX-PREP', 2),
    ('TX-CUP-N03', 'TX-CUT', 4),
    ('TX-CUP-N03', 'TX-PREP', 3),
    ('TX-CUP-N04', 'TX-CUT', 2),
    ('TX-CUP-N04', 'TX-PREP', 1),
    ('TX-CUP-N05', 'TX-CUT', 3),
    ('TX-CUP-N05', 'TX-PREP', 2),
    ('TX-CUP-N06', 'TX-CUT', 4),
    ('TX-CUP-N06', 'TX-PREP', 3),
    ('TX-PRE-M01', 'TX-PREP', 2),
    ('TX-PRE-M01', 'TX-CUT', 1),
    ('TX-PRE-M01', 'TX-SUPERVISION', 3),
    ('TX-PRE-M02', 'TX-PREP', 3),
    ('TX-PRE-M02', 'TX-CUT', 2),
    ('TX-PRE-M03', 'TX-PREP', 4),
    ('TX-PRE-M03', 'TX-CUT', 3),
    ('TX-PRE-M04', 'TX-PREP', 2),
    ('TX-PRE-M04', 'TX-CUT', 1),
    ('TX-PRE-M05', 'TX-PREP', 3),
    ('TX-PRE-M05', 'TX-CUT', 2),
    ('TX-PRE-M06', 'TX-PREP', 4),
    ('TX-PRE-M06', 'TX-CUT', 3),
    ('TX-PRE-A01', 'TX-PREP', 2),
    ('TX-PRE-A01', 'TX-CUT', 1),
    ('TX-PRE-A01', 'TX-SUPERVISION', 3),
    ('TX-PRE-A02', 'TX-PREP', 3),
    ('TX-PRE-A02', 'TX-CUT', 2),
    ('TX-PRE-A03', 'TX-PREP', 4),
    ('TX-PRE-A03', 'TX-CUT', 3),
    ('TX-PRE-A04', 'TX-PREP', 2),
    ('TX-PRE-A04', 'TX-CUT', 1),
    ('TX-PRE-A05', 'TX-PREP', 3),
    ('TX-PRE-A05', 'TX-CUT', 2),
    ('TX-PRE-A06', 'TX-PREP', 4),
    ('TX-PRE-A06', 'TX-CUT', 3),
    ('TX-CNF-M01', 'TX-SEW', 2),
    ('TX-CNF-M01', 'TX-SEW-TECH', 1),
    ('TX-CNF-M01', 'TX-SUPERVISION', 3),
    ('TX-CNF-M02', 'TX-SEW', 3),
    ('TX-CNF-M02', 'TX-DENIM', 2),
    ('TX-CNF-M03', 'TX-SEW', 4),
    ('TX-CNF-M03', 'TX-WASH', 3),
    ('TX-CNF-M04', 'TX-SEW', 2),
    ('TX-CNF-M04', 'TX-SEW-TECH', 1),
    ('TX-CNF-M05', 'TX-SEW', 3),
    ('TX-CNF-M05', 'TX-DENIM', 2),
    ('TX-CNF-M06', 'TX-SEW', 4),
    ('TX-CNF-M06', 'TX-WASH', 3),
    ('TX-CNF-M07', 'TX-SEW', 2),
    ('TX-CNF-M07', 'TX-SEW-TECH', 1),
    ('TX-CNF-M08', 'TX-SEW', 3),
    ('TX-CNF-M08', 'TX-DENIM', 2),
    ('TX-CNF-M09', 'TX-SEW', 4),
    ('TX-CNF-M09', 'TX-WASH', 3),
    ('TX-CNF-M10', 'TX-SEW', 2),
    ('TX-CNF-M10', 'TX-SEW-TECH', 1),
    ('TX-CNF-M11', 'TX-SEW', 3),
    ('TX-CNF-M11', 'TX-DENIM', 2),
    ('TX-CNF-M12', 'TX-SEW', 4),
    ('TX-CNF-M12', 'TX-WASH', 3),
    ('TX-CNF-M13', 'TX-SEW', 2),
    ('TX-CNF-M13', 'TX-SEW-TECH', 1),
    ('TX-CNF-M14', 'TX-SEW', 3),
    ('TX-CNF-M14', 'TX-DENIM', 2),
    ('TX-CNF-M15', 'TX-SEW', 4),
    ('TX-CNF-M15', 'TX-WASH', 3),
    ('TX-CNF-M16', 'TX-SEW', 2),
    ('TX-CNF-M16', 'TX-SEW-TECH', 1),
    ('TX-CNF-A01', 'TX-SEW', 3),
    ('TX-CNF-A01', 'TX-SEW-TECH', 2),
    ('TX-CNF-A01', 'TX-SUPERVISION', 3),
    ('TX-CNF-A02', 'TX-SEW', 4),
    ('TX-CNF-A02', 'TX-DENIM', 3),
    ('TX-CNF-A03', 'TX-SEW', 2),
    ('TX-CNF-A03', 'TX-WASH', 1),
    ('TX-CNF-A04', 'TX-SEW', 3),
    ('TX-CNF-A04', 'TX-SEW-TECH', 2),
    ('TX-CNF-A05', 'TX-SEW', 4),
    ('TX-CNF-A05', 'TX-DENIM', 3),
    ('TX-CNF-A06', 'TX-SEW', 2),
    ('TX-CNF-A06', 'TX-WASH', 1),
    ('TX-CNF-A07', 'TX-SEW', 3),
    ('TX-CNF-A07', 'TX-SEW-TECH', 2),
    ('TX-CNF-A08', 'TX-SEW', 4),
    ('TX-CNF-A08', 'TX-DENIM', 3),
    ('TX-CNF-A09', 'TX-SEW', 2),
    ('TX-CNF-A09', 'TX-WASH', 1),
    ('TX-CNF-A10', 'TX-SEW', 3),
    ('TX-CNF-A10', 'TX-SEW-TECH', 2),
    ('TX-CNF-A11', 'TX-SEW', 4),
    ('TX-CNF-A11', 'TX-DENIM', 3),
    ('TX-CNF-A12', 'TX-SEW', 2),
    ('TX-CNF-A12', 'TX-WASH', 1),
    ('TX-CNF-A13', 'TX-SEW', 3),
    ('TX-CNF-A13', 'TX-SEW-TECH', 2),
    ('TX-CNF-A14', 'TX-SEW', 4),
    ('TX-CNF-A14', 'TX-DENIM', 3),
    ('TX-CNF-A15', 'TX-SEW', 2),
    ('TX-CNF-A15', 'TX-WASH', 1),
    ('TX-CNF-A16', 'TX-SEW', 3),
    ('TX-CNF-A16', 'TX-SEW-TECH', 2),
    ('TX-CNF-N01', 'TX-SEW', 4),
    ('TX-CNF-N01', 'TX-SEW-TECH', 3),
    ('TX-CNF-N01', 'TX-SUPERVISION', 3),
    ('TX-CNF-N02', 'TX-SEW', 2),
    ('TX-CNF-N02', 'TX-DENIM', 1),
    ('TX-CNF-N03', 'TX-SEW', 3),
    ('TX-CNF-N03', 'TX-WASH', 2),
    ('TX-CNF-N04', 'TX-SEW', 4),
    ('TX-CNF-N04', 'TX-SEW-TECH', 3),
    ('TX-CNF-N05', 'TX-SEW', 2),
    ('TX-CNF-N05', 'TX-DENIM', 1),
    ('TX-CNF-N06', 'TX-SEW', 3),
    ('TX-CNF-N06', 'TX-WASH', 2),
    ('TX-CNF-N07', 'TX-SEW', 4),
    ('TX-CNF-N07', 'TX-SEW-TECH', 3),
    ('TX-CNF-N08', 'TX-SEW', 2),
    ('TX-CNF-N08', 'TX-DENIM', 1),
    ('TX-CNF-N09', 'TX-SEW', 3),
    ('TX-CNF-N09', 'TX-WASH', 2),
    ('TX-CNF-N10', 'TX-SEW', 4),
    ('TX-CNF-N10', 'TX-SEW-TECH', 3),
    ('TX-CNF-N11', 'TX-SEW', 2),
    ('TX-CNF-N11', 'TX-DENIM', 1),
    ('TX-CNF-N12', 'TX-SEW', 3),
    ('TX-CNF-N12', 'TX-WASH', 2),
    ('TX-CNF-N13', 'TX-SEW', 4),
    ('TX-CNF-N13', 'TX-SEW-TECH', 3),
    ('TX-CNF-N14', 'TX-SEW', 2),
    ('TX-CNF-N14', 'TX-DENIM', 1),
    ('TX-CNF-N15', 'TX-SEW', 3),
    ('TX-CNF-N15', 'TX-WASH', 2),
    ('TX-CNF-N16', 'TX-SEW', 4),
    ('TX-CNF-N16', 'TX-SEW-TECH', 3),
    ('TX-FIN-M01', 'TX-IRON', 2),
    ('TX-FIN-M01', 'TX-QC', 1),
    ('TX-FIN-M01', 'TX-SUPERVISION', 3),
    ('TX-FIN-M02', 'TX-IRON', 3),
    ('TX-FIN-M02', 'TX-EMBROID', 2),
    ('TX-FIN-M03', 'TX-IRON', 4),
    ('TX-FIN-M03', 'TX-QC', 3),
    ('TX-FIN-M04', 'TX-IRON', 2),
    ('TX-FIN-M04', 'TX-EMBROID', 1),
    ('TX-FIN-M05', 'TX-IRON', 3),
    ('TX-FIN-M05', 'TX-QC', 2),
    ('TX-FIN-M06', 'TX-IRON', 4),
    ('TX-FIN-M06', 'TX-EMBROID', 3),
    ('TX-FIN-M07', 'TX-IRON', 2),
    ('TX-FIN-M07', 'TX-QC', 1),
    ('TX-FIN-M08', 'TX-IRON', 3),
    ('TX-FIN-M08', 'TX-EMBROID', 2),
    ('TX-FIN-A01', 'TX-IRON', 4),
    ('TX-FIN-A01', 'TX-QC', 3),
    ('TX-FIN-A01', 'TX-SUPERVISION', 3),
    ('TX-FIN-A02', 'TX-IRON', 2),
    ('TX-FIN-A02', 'TX-EMBROID', 1),
    ('TX-FIN-A03', 'TX-IRON', 3),
    ('TX-FIN-A03', 'TX-QC', 2),
    ('TX-FIN-A04', 'TX-IRON', 4),
    ('TX-FIN-A04', 'TX-EMBROID', 3),
    ('TX-FIN-A05', 'TX-IRON', 2),
    ('TX-FIN-A05', 'TX-QC', 1),
    ('TX-FIN-A06', 'TX-IRON', 3),
    ('TX-FIN-A06', 'TX-EMBROID', 2),
    ('TX-FIN-A07', 'TX-IRON', 4),
    ('TX-FIN-A07', 'TX-QC', 3),
    ('TX-FIN-A08', 'TX-IRON', 2),
    ('TX-FIN-A08', 'TX-EMBROID', 1),
    ('TX-QUA-M01', 'TX-QC', 3),
    ('TX-QUA-M01', 'TX-IRON', 2),
    ('TX-QUA-M01', 'TX-SUPERVISION', 3),
    ('TX-QUA-M02', 'TX-QC', 4),
    ('TX-QUA-M02', 'TX-IRON', 3),
    ('TX-QUA-M03', 'TX-QC', 2),
    ('TX-QUA-M03', 'TX-IRON', 1),
    ('TX-QUA-M04', 'TX-QC', 3),
    ('TX-QUA-M04', 'TX-IRON', 2),
    ('TX-QUA-M05', 'TX-QC', 4),
    ('TX-QUA-M05', 'TX-IRON', 3),
    ('TX-QUA-M06', 'TX-QC', 2),
    ('TX-QUA-M06', 'TX-IRON', 1),
    ('TX-QUA-M07', 'TX-QC', 3),
    ('TX-QUA-M07', 'TX-IRON', 2),
    ('TX-QUA-A01', 'TX-QC', 4),
    ('TX-QUA-A01', 'TX-IRON', 3),
    ('TX-QUA-A01', 'TX-SUPERVISION', 3),
    ('TX-QUA-A02', 'TX-QC', 2),
    ('TX-QUA-A02', 'TX-IRON', 1),
    ('TX-QUA-A03', 'TX-QC', 3),
    ('TX-QUA-A03', 'TX-IRON', 2),
    ('TX-QUA-A04', 'TX-QC', 4),
    ('TX-QUA-A04', 'TX-IRON', 3),
    ('TX-QUA-A05', 'TX-QC', 2),
    ('TX-QUA-A05', 'TX-IRON', 1),
    ('TX-QUA-A06', 'TX-QC', 3),
    ('TX-QUA-A06', 'TX-IRON', 2),
    ('TX-QUA-A07', 'TX-QC', 4),
    ('TX-QUA-A07', 'TX-IRON', 3),
    ('TX-EMB-M01', 'TX-PACK', 2),
    ('TX-EMB-M01', 'TX-STORE', 1),
    ('TX-EMB-M01', 'TX-SUPERVISION', 3),
    ('TX-EMB-M02', 'TX-PACK', 3),
    ('TX-EMB-M02', 'TX-STORE', 2),
    ('TX-EMB-M03', 'TX-PACK', 4),
    ('TX-EMB-M03', 'TX-STORE', 3),
    ('TX-EMB-M04', 'TX-PACK', 2),
    ('TX-EMB-M04', 'TX-STORE', 1),
    ('TX-EMB-M05', 'TX-PACK', 3),
    ('TX-EMB-M05', 'TX-STORE', 2),
    ('TX-EMB-M06', 'TX-PACK', 4),
    ('TX-EMB-M06', 'TX-STORE', 3),
    ('TX-EMB-M07', 'TX-PACK', 2),
    ('TX-EMB-M07', 'TX-STORE', 1),
    ('TX-EMB-A01', 'TX-PACK', 3),
    ('TX-EMB-A01', 'TX-STORE', 2),
    ('TX-EMB-A01', 'TX-SUPERVISION', 3),
    ('TX-EMB-A02', 'TX-PACK', 4),
    ('TX-EMB-A02', 'TX-STORE', 3),
    ('TX-EMB-A03', 'TX-PACK', 2),
    ('TX-EMB-A03', 'TX-STORE', 1),
    ('TX-EMB-A04', 'TX-PACK', 3),
    ('TX-EMB-A04', 'TX-STORE', 2),
    ('TX-EMB-A05', 'TX-PACK', 4),
    ('TX-EMB-A05', 'TX-STORE', 3),
    ('TX-EMB-A06', 'TX-PACK', 2),
    ('TX-EMB-A06', 'TX-STORE', 1),
    ('TX-EMB-A07', 'TX-PACK', 3),
    ('TX-EMB-A07', 'TX-STORE', 2)
) AS assignment(employee_code, skill_code, level)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = assignment.employee_code
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = assignment.skill_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_skill existing
    WHERE existing.employee_id = employee.id AND existing.skill_id = skill.id
);

INSERT INTO "plan-workforce".t_employee_qualification (employee_id, qualification_id, obtained_date, expiry_date, justification)
SELECT employee.id, qualification.id, CURRENT_DATE - credential.obtained_days_ago, CURRENT_DATE + credential.expires_in_days, 'Demo credential record'
FROM (VALUES
    ('TX-STO-M01', 'TX-FORKLIFT', 150, 207),
    ('TX-STO-M03', 'TX-FORKLIFT', 150, 209),
    ('TX-STO-M05', 'TX-FORKLIFT', 150, 211),
    ('TX-STO-A01', 'TX-FORKLIFT', 150, 212),
    ('TX-STO-A03', 'TX-FORKLIFT', 150, 214),
    ('TX-STO-A05', 'TX-FORKLIFT', 150, 216),
    ('TX-CNF-M03', 'TX-CHEM', 150, 253),
    ('TX-CNF-M06', 'TX-CHEM', 150, 256),
    ('TX-CNF-M09', 'TX-CHEM', 150, 259),
    ('TX-CNF-M12', 'TX-CHEM', 150, 262),
    ('TX-CNF-M15', 'TX-CHEM', 150, 265),
    ('TX-CNF-A03', 'TX-CHEM', 150, 269),
    ('TX-CNF-A06', 'TX-CHEM', 150, 272),
    ('TX-CNF-A09', 'TX-CHEM', 150, 275),
    ('TX-CNF-A12', 'TX-CHEM', 150, 278),
    ('TX-CNF-A15', 'TX-CHEM', 150, 281),
    ('TX-CNF-N03', 'TX-CHEM', 150, 285),
    ('TX-CNF-N06', 'TX-CHEM', 150, 288),
    ('TX-CNF-N09', 'TX-CHEM', 150, 291),
    ('TX-CNF-N12', 'TX-CHEM', 150, 294),
    ('TX-CNF-N15', 'TX-CHEM', 150, 297)
) AS credential(employee_code, qualification_code, obtained_days_ago, expires_in_days)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = credential.employee_code
JOIN "plan-workforce".t_qualification qualification ON qualification.tenant = 'super-tenant' AND qualification.code = credential.qualification_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_qualification existing
    WHERE existing.employee_id = employee.id AND existing.qualification_id = qualification.id
);

INSERT INTO "plan-workforce".t_employee_contract
    (id, tenant, code, employee_id, rule_set_id, contract_type, fte, min_hours, max_hours,
     hourly_rate, contract_start_date, contract_end_date, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_contract_sequence'), 'super-tenant', 'CT-' || employee.code, employee.id, rule_set.id, 'PERMANENT',
       contract.fte, contract.min_hours, contract.max_hours, contract.hourly_rate, CURRENT_DATE - 365, NULL, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-APP-M01', 1, 35, 48, 19),
    ('TX-APP-M02', 1, 35, 48, 19),
    ('TX-APP-M03', 1, 35, 48, 19),
    ('TX-APP-M04', 1, 35, 48, 19),
    ('TX-APP-M05', 1, 35, 48, 19),
    ('TX-APP-M06', 1, 35, 48, 19),
    ('TX-STO-M01', 1, 35, 48, 19),
    ('TX-STO-M02', 1, 35, 48, 19),
    ('TX-STO-M03', 1, 35, 48, 19),
    ('TX-STO-M04', 1, 35, 48, 19),
    ('TX-STO-M05', 1, 35, 48, 19),
    ('TX-STO-A01', 1, 35, 48, 19),
    ('TX-STO-A02', 1, 35, 48, 19),
    ('TX-STO-A03', 1, 35, 48, 19),
    ('TX-STO-A04', 1, 35, 48, 19),
    ('TX-STO-A05', 1, 35, 48, 19),
    ('TX-MET-M01', 1, 35, 48, 28),
    ('TX-MET-M02', 1, 35, 48, 28),
    ('TX-MET-M03', 1, 35, 48, 28),
    ('TX-MET-M04', 1, 35, 48, 28),
    ('TX-CUP-M01', 1, 35, 48, 22),
    ('TX-CUP-M02', 1, 35, 48, 22),
    ('TX-CUP-M03', 1, 35, 48, 22),
    ('TX-CUP-M04', 1, 35, 48, 22),
    ('TX-CUP-M05', 1, 35, 48, 22),
    ('TX-CUP-M06', 1, 35, 48, 22),
    ('TX-CUP-A01', 1, 35, 48, 22),
    ('TX-CUP-A02', 1, 35, 48, 22),
    ('TX-CUP-A03', 1, 35, 48, 22),
    ('TX-CUP-A04', 1, 35, 48, 22),
    ('TX-CUP-A05', 1, 35, 48, 22),
    ('TX-CUP-A06', 1, 35, 48, 22),
    ('TX-CUP-N01', 1, 35, 48, 22),
    ('TX-CUP-N02', 1, 35, 48, 22),
    ('TX-CUP-N03', 1, 35, 48, 22),
    ('TX-CUP-N04', 1, 35, 48, 22),
    ('TX-CUP-N05', 1, 35, 48, 22),
    ('TX-CUP-N06', 1, 35, 48, 22),
    ('TX-PRE-M01', 1, 35, 48, 20),
    ('TX-PRE-M02', 1, 35, 48, 20),
    ('TX-PRE-M03', 1, 35, 48, 20),
    ('TX-PRE-M04', 1, 35, 48, 20),
    ('TX-PRE-M05', 1, 35, 48, 20),
    ('TX-PRE-M06', 1, 35, 48, 20),
    ('TX-PRE-A01', 1, 35, 48, 20),
    ('TX-PRE-A02', 1, 35, 48, 20),
    ('TX-PRE-A03', 1, 35, 48, 20),
    ('TX-PRE-A04', 1, 35, 48, 20),
    ('TX-PRE-A05', 1, 35, 48, 20),
    ('TX-PRE-A06', 1, 35, 48, 20),
    ('TX-CNF-M01', 1, 35, 48, 21),
    ('TX-CNF-M02', 1, 35, 48, 21),
    ('TX-CNF-M03', 1, 35, 48, 21),
    ('TX-CNF-M04', 1, 35, 48, 21),
    ('TX-CNF-M05', 1, 35, 48, 21),
    ('TX-CNF-M06', 1, 35, 48, 21),
    ('TX-CNF-M07', 1, 35, 48, 21),
    ('TX-CNF-M08', 1, 35, 48, 21),
    ('TX-CNF-M09', 1, 35, 48, 21),
    ('TX-CNF-M10', 1, 35, 48, 21),
    ('TX-CNF-M11', 1, 35, 48, 21),
    ('TX-CNF-M12', 1, 35, 48, 21),
    ('TX-CNF-M13', 1, 35, 48, 21),
    ('TX-CNF-M14', 1, 35, 48, 21),
    ('TX-CNF-M15', 1, 35, 48, 21),
    ('TX-CNF-M16', 1, 35, 48, 21),
    ('TX-CNF-A01', 1, 35, 48, 21),
    ('TX-CNF-A02', 1, 35, 48, 21),
    ('TX-CNF-A03', 1, 35, 48, 21),
    ('TX-CNF-A04', 1, 35, 48, 21),
    ('TX-CNF-A05', 1, 35, 48, 21),
    ('TX-CNF-A06', 1, 35, 48, 21),
    ('TX-CNF-A07', 1, 35, 48, 21),
    ('TX-CNF-A08', 1, 35, 48, 21),
    ('TX-CNF-A09', 1, 35, 48, 21),
    ('TX-CNF-A10', 1, 35, 48, 21),
    ('TX-CNF-A11', 1, 35, 48, 21),
    ('TX-CNF-A12', 1, 35, 48, 21),
    ('TX-CNF-A13', 1, 35, 48, 21),
    ('TX-CNF-A14', 1, 35, 48, 21),
    ('TX-CNF-A15', 1, 35, 48, 21),
    ('TX-CNF-A16', 1, 35, 48, 21),
    ('TX-CNF-N01', 1, 35, 48, 21),
    ('TX-CNF-N02', 1, 35, 48, 21),
    ('TX-CNF-N03', 1, 35, 48, 21),
    ('TX-CNF-N04', 1, 35, 48, 21),
    ('TX-CNF-N05', 1, 35, 48, 21),
    ('TX-CNF-N06', 1, 35, 48, 21),
    ('TX-CNF-N07', 1, 35, 48, 21),
    ('TX-CNF-N08', 1, 35, 48, 21),
    ('TX-CNF-N09', 1, 35, 48, 21),
    ('TX-CNF-N10', 1, 35, 48, 21),
    ('TX-CNF-N11', 1, 35, 48, 21),
    ('TX-CNF-N12', 1, 35, 48, 21),
    ('TX-CNF-N13', 1, 35, 48, 21),
    ('TX-CNF-N14', 1, 35, 48, 21),
    ('TX-CNF-N15', 1, 35, 48, 21),
    ('TX-CNF-N16', 1, 35, 48, 21),
    ('TX-FIN-M01', 1, 35, 48, 20),
    ('TX-FIN-M02', 1, 35, 48, 20),
    ('TX-FIN-M03', 1, 35, 48, 20),
    ('TX-FIN-M04', 1, 35, 48, 20),
    ('TX-FIN-M05', 1, 35, 48, 20),
    ('TX-FIN-M06', 1, 35, 48, 20),
    ('TX-FIN-M07', 1, 35, 48, 20),
    ('TX-FIN-M08', 1, 35, 48, 20),
    ('TX-FIN-A01', 1, 35, 48, 20),
    ('TX-FIN-A02', 1, 35, 48, 20),
    ('TX-FIN-A03', 1, 35, 48, 20),
    ('TX-FIN-A04', 1, 35, 48, 20),
    ('TX-FIN-A05', 1, 35, 48, 20),
    ('TX-FIN-A06', 1, 35, 48, 20),
    ('TX-FIN-A07', 1, 35, 48, 20),
    ('TX-FIN-A08', 1, 35, 48, 20),
    ('TX-QUA-M01', 1, 35, 48, 23),
    ('TX-QUA-M02', 1, 35, 48, 23),
    ('TX-QUA-M03', 1, 35, 48, 23),
    ('TX-QUA-M04', 1, 35, 48, 23),
    ('TX-QUA-M05', 1, 35, 48, 23),
    ('TX-QUA-M06', 1, 35, 48, 23),
    ('TX-QUA-M07', 1, 35, 48, 23),
    ('TX-QUA-A01', 1, 35, 48, 23),
    ('TX-QUA-A02', 1, 35, 48, 23),
    ('TX-QUA-A03', 1, 35, 48, 23),
    ('TX-QUA-A04', 1, 35, 48, 23),
    ('TX-QUA-A05', 1, 35, 48, 23),
    ('TX-QUA-A06', 1, 35, 48, 23),
    ('TX-QUA-A07', 1, 35, 48, 23),
    ('TX-EMB-M01', 1, 35, 48, 19),
    ('TX-EMB-M02', 1, 35, 48, 19),
    ('TX-EMB-M03', 1, 35, 48, 19),
    ('TX-EMB-M04', 1, 35, 48, 19),
    ('TX-EMB-M05', 1, 35, 48, 19),
    ('TX-EMB-M06', 1, 35, 48, 19),
    ('TX-EMB-M07', 1, 35, 48, 19),
    ('TX-EMB-A01', 1, 35, 48, 19),
    ('TX-EMB-A02', 1, 35, 48, 19),
    ('TX-EMB-A03', 1, 35, 48, 19),
    ('TX-EMB-A04', 1, 35, 48, 19),
    ('TX-EMB-A05', 1, 35, 48, 19),
    ('TX-EMB-A06', 1, 35, 48, 19),
    ('TX-EMB-A07', 1, 35, 48, 19)
) AS contract(employee_code, fte, min_hours, max_hours, hourly_rate)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = contract.employee_code
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'TX-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_contract existing
    WHERE existing.tenant = 'super-tenant' AND existing.employee_id = employee.id
);

INSERT INTO "plan-workforce".t_team
    (id, tenant, code, name, site_id, manager_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".team_sequence'), 'super-tenant', team.code, team.name, site.id, manager.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-APP-M', 'Approvisionnement - Matin', 'TX-APP-M01'),
    ('TX-STO-M', 'Stockage - Matin', 'TX-STO-M01'),
    ('TX-STO-A', 'Stockage - Après-midi', 'TX-STO-A01'),
    ('TX-MET-M', 'Bureau méthodes - Matin', 'TX-MET-M01'),
    ('TX-CUP-M', 'Coupe - Matin', 'TX-CUP-M01'),
    ('TX-CUP-A', 'Coupe - Après-midi', 'TX-CUP-A01'),
    ('TX-CUP-N', 'Coupe - Nuit', 'TX-CUP-N01'),
    ('TX-PRE-M', 'Préparation - Matin', 'TX-PRE-M01'),
    ('TX-PRE-A', 'Préparation - Après-midi', 'TX-PRE-A01'),
    ('TX-CNF-M', 'Confection - Matin', 'TX-CNF-M01'),
    ('TX-CNF-A', 'Confection - Après-midi', 'TX-CNF-A01'),
    ('TX-CNF-N', 'Confection - Nuit', 'TX-CNF-N01'),
    ('TX-FIN-M', 'Finition - Matin', 'TX-FIN-M01'),
    ('TX-FIN-A', 'Finition - Après-midi', 'TX-FIN-A01'),
    ('TX-QUA-M', 'Contrôle qualité - Matin', 'TX-QUA-M01'),
    ('TX-QUA-A', 'Contrôle qualité - Après-midi', 'TX-QUA-A01'),
    ('TX-EMB-M', 'Emballage et expédition - Matin', 'TX-EMB-M01'),
    ('TX-EMB-A', 'Emballage et expédition - Après-midi', 'TX-EMB-A01')
) AS team(code, name, manager_code)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_employee manager ON manager.tenant = 'super-tenant' AND manager.code = team.manager_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_team existing WHERE existing.tenant = 'super-tenant' AND existing.code = team.code
);

INSERT INTO "plan-workforce".t_team_member (team_id, employee_id, start_date, end_date, order_index)
SELECT team.id, employee.id, CURRENT_DATE - 365, NULL, member.order_index
FROM (VALUES
    ('TX-APP-M', 'TX-APP-M01', 0),
    ('TX-APP-M', 'TX-APP-M02', 1),
    ('TX-APP-M', 'TX-APP-M03', 2),
    ('TX-APP-M', 'TX-APP-M04', 3),
    ('TX-APP-M', 'TX-APP-M05', 4),
    ('TX-APP-M', 'TX-APP-M06', 5),
    ('TX-STO-M', 'TX-STO-M01', 0),
    ('TX-STO-M', 'TX-STO-M02', 1),
    ('TX-STO-M', 'TX-STO-M03', 2),
    ('TX-STO-M', 'TX-STO-M04', 3),
    ('TX-STO-M', 'TX-STO-M05', 4),
    ('TX-STO-A', 'TX-STO-A01', 0),
    ('TX-STO-A', 'TX-STO-A02', 1),
    ('TX-STO-A', 'TX-STO-A03', 2),
    ('TX-STO-A', 'TX-STO-A04', 3),
    ('TX-STO-A', 'TX-STO-A05', 4),
    ('TX-MET-M', 'TX-MET-M01', 0),
    ('TX-MET-M', 'TX-MET-M02', 1),
    ('TX-MET-M', 'TX-MET-M03', 2),
    ('TX-MET-M', 'TX-MET-M04', 3),
    ('TX-CUP-M', 'TX-CUP-M01', 0),
    ('TX-CUP-M', 'TX-CUP-M02', 1),
    ('TX-CUP-M', 'TX-CUP-M03', 2),
    ('TX-CUP-M', 'TX-CUP-M04', 3),
    ('TX-CUP-M', 'TX-CUP-M05', 4),
    ('TX-CUP-M', 'TX-CUP-M06', 5),
    ('TX-CUP-A', 'TX-CUP-A01', 0),
    ('TX-CUP-A', 'TX-CUP-A02', 1),
    ('TX-CUP-A', 'TX-CUP-A03', 2),
    ('TX-CUP-A', 'TX-CUP-A04', 3),
    ('TX-CUP-A', 'TX-CUP-A05', 4),
    ('TX-CUP-A', 'TX-CUP-A06', 5),
    ('TX-CUP-N', 'TX-CUP-N01', 0),
    ('TX-CUP-N', 'TX-CUP-N02', 1),
    ('TX-CUP-N', 'TX-CUP-N03', 2),
    ('TX-CUP-N', 'TX-CUP-N04', 3),
    ('TX-CUP-N', 'TX-CUP-N05', 4),
    ('TX-CUP-N', 'TX-CUP-N06', 5),
    ('TX-PRE-M', 'TX-PRE-M01', 0),
    ('TX-PRE-M', 'TX-PRE-M02', 1),
    ('TX-PRE-M', 'TX-PRE-M03', 2),
    ('TX-PRE-M', 'TX-PRE-M04', 3),
    ('TX-PRE-M', 'TX-PRE-M05', 4),
    ('TX-PRE-M', 'TX-PRE-M06', 5),
    ('TX-PRE-A', 'TX-PRE-A01', 0),
    ('TX-PRE-A', 'TX-PRE-A02', 1),
    ('TX-PRE-A', 'TX-PRE-A03', 2),
    ('TX-PRE-A', 'TX-PRE-A04', 3),
    ('TX-PRE-A', 'TX-PRE-A05', 4),
    ('TX-PRE-A', 'TX-PRE-A06', 5),
    ('TX-CNF-M', 'TX-CNF-M01', 0),
    ('TX-CNF-M', 'TX-CNF-M02', 1),
    ('TX-CNF-M', 'TX-CNF-M03', 2),
    ('TX-CNF-M', 'TX-CNF-M04', 3),
    ('TX-CNF-M', 'TX-CNF-M05', 4),
    ('TX-CNF-M', 'TX-CNF-M06', 5),
    ('TX-CNF-M', 'TX-CNF-M07', 6),
    ('TX-CNF-M', 'TX-CNF-M08', 7),
    ('TX-CNF-M', 'TX-CNF-M09', 8),
    ('TX-CNF-M', 'TX-CNF-M10', 9),
    ('TX-CNF-M', 'TX-CNF-M11', 10),
    ('TX-CNF-M', 'TX-CNF-M12', 11),
    ('TX-CNF-M', 'TX-CNF-M13', 12),
    ('TX-CNF-M', 'TX-CNF-M14', 13),
    ('TX-CNF-M', 'TX-CNF-M15', 14),
    ('TX-CNF-M', 'TX-CNF-M16', 15),
    ('TX-CNF-A', 'TX-CNF-A01', 0),
    ('TX-CNF-A', 'TX-CNF-A02', 1),
    ('TX-CNF-A', 'TX-CNF-A03', 2),
    ('TX-CNF-A', 'TX-CNF-A04', 3),
    ('TX-CNF-A', 'TX-CNF-A05', 4),
    ('TX-CNF-A', 'TX-CNF-A06', 5),
    ('TX-CNF-A', 'TX-CNF-A07', 6),
    ('TX-CNF-A', 'TX-CNF-A08', 7),
    ('TX-CNF-A', 'TX-CNF-A09', 8),
    ('TX-CNF-A', 'TX-CNF-A10', 9),
    ('TX-CNF-A', 'TX-CNF-A11', 10),
    ('TX-CNF-A', 'TX-CNF-A12', 11),
    ('TX-CNF-A', 'TX-CNF-A13', 12),
    ('TX-CNF-A', 'TX-CNF-A14', 13),
    ('TX-CNF-A', 'TX-CNF-A15', 14),
    ('TX-CNF-A', 'TX-CNF-A16', 15),
    ('TX-CNF-N', 'TX-CNF-N01', 0),
    ('TX-CNF-N', 'TX-CNF-N02', 1),
    ('TX-CNF-N', 'TX-CNF-N03', 2),
    ('TX-CNF-N', 'TX-CNF-N04', 3),
    ('TX-CNF-N', 'TX-CNF-N05', 4),
    ('TX-CNF-N', 'TX-CNF-N06', 5),
    ('TX-CNF-N', 'TX-CNF-N07', 6),
    ('TX-CNF-N', 'TX-CNF-N08', 7),
    ('TX-CNF-N', 'TX-CNF-N09', 8),
    ('TX-CNF-N', 'TX-CNF-N10', 9),
    ('TX-CNF-N', 'TX-CNF-N11', 10),
    ('TX-CNF-N', 'TX-CNF-N12', 11),
    ('TX-CNF-N', 'TX-CNF-N13', 12),
    ('TX-CNF-N', 'TX-CNF-N14', 13),
    ('TX-CNF-N', 'TX-CNF-N15', 14),
    ('TX-CNF-N', 'TX-CNF-N16', 15),
    ('TX-FIN-M', 'TX-FIN-M01', 0),
    ('TX-FIN-M', 'TX-FIN-M02', 1),
    ('TX-FIN-M', 'TX-FIN-M03', 2),
    ('TX-FIN-M', 'TX-FIN-M04', 3),
    ('TX-FIN-M', 'TX-FIN-M05', 4),
    ('TX-FIN-M', 'TX-FIN-M06', 5),
    ('TX-FIN-M', 'TX-FIN-M07', 6),
    ('TX-FIN-M', 'TX-FIN-M08', 7),
    ('TX-FIN-A', 'TX-FIN-A01', 0),
    ('TX-FIN-A', 'TX-FIN-A02', 1),
    ('TX-FIN-A', 'TX-FIN-A03', 2),
    ('TX-FIN-A', 'TX-FIN-A04', 3),
    ('TX-FIN-A', 'TX-FIN-A05', 4),
    ('TX-FIN-A', 'TX-FIN-A06', 5),
    ('TX-FIN-A', 'TX-FIN-A07', 6),
    ('TX-FIN-A', 'TX-FIN-A08', 7),
    ('TX-QUA-M', 'TX-QUA-M01', 0),
    ('TX-QUA-M', 'TX-QUA-M02', 1),
    ('TX-QUA-M', 'TX-QUA-M03', 2),
    ('TX-QUA-M', 'TX-QUA-M04', 3),
    ('TX-QUA-M', 'TX-QUA-M05', 4),
    ('TX-QUA-M', 'TX-QUA-M06', 5),
    ('TX-QUA-M', 'TX-QUA-M07', 6),
    ('TX-QUA-A', 'TX-QUA-A01', 0),
    ('TX-QUA-A', 'TX-QUA-A02', 1),
    ('TX-QUA-A', 'TX-QUA-A03', 2),
    ('TX-QUA-A', 'TX-QUA-A04', 3),
    ('TX-QUA-A', 'TX-QUA-A05', 4),
    ('TX-QUA-A', 'TX-QUA-A06', 5),
    ('TX-QUA-A', 'TX-QUA-A07', 6),
    ('TX-EMB-M', 'TX-EMB-M01', 0),
    ('TX-EMB-M', 'TX-EMB-M02', 1),
    ('TX-EMB-M', 'TX-EMB-M03', 2),
    ('TX-EMB-M', 'TX-EMB-M04', 3),
    ('TX-EMB-M', 'TX-EMB-M05', 4),
    ('TX-EMB-M', 'TX-EMB-M06', 5),
    ('TX-EMB-M', 'TX-EMB-M07', 6),
    ('TX-EMB-A', 'TX-EMB-A01', 0),
    ('TX-EMB-A', 'TX-EMB-A02', 1),
    ('TX-EMB-A', 'TX-EMB-A03', 2),
    ('TX-EMB-A', 'TX-EMB-A04', 3),
    ('TX-EMB-A', 'TX-EMB-A05', 4),
    ('TX-EMB-A', 'TX-EMB-A06', 5),
    ('TX-EMB-A', 'TX-EMB-A07', 6)
) AS member(team_code, employee_code, order_index)
JOIN "plan-workforce".t_team team ON team.tenant = 'super-tenant' AND team.code = member.team_code
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = member.employee_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_team_member existing
    WHERE existing.team_id = team.id AND existing.employee_id = employee.id
);

INSERT INTO "plan-workforce".t_machine
    (id, tenant, code, name, category, site_id, capacity, hourly_rate, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_sequence'), 'super-tenant', machine.code, machine.name, machine.category, site.id, machine.capacity, machine.hourly_rate, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('CUT-AUTO-01', 'Table de coupe automatique', 'COUPE', 1, 85),
    ('CUT-TABLE-01', 'Table de coupe 1', 'COUPE', 1, 40),
    ('CUT-TABLE-02', 'Table de coupe 2', 'COUPE', 1, 40),
    ('CUT-TABLE-03', 'Table de coupe 3', 'COUPE', 1, 40),
    ('PREP-01', 'Poste de préparation 1', 'PREPARATION', 1, 35),
    ('PREP-02', 'Poste de préparation 2', 'PREPARATION', 1, 35),
    ('PREP-03', 'Poste de préparation 3', 'PREPARATION', 1, 35),
    ('SEW-LINE-01', 'Ligne de confection 1', 'CONFECTION', 1, 55),
    ('SEW-LINE-02', 'Ligne de confection 2', 'CONFECTION', 1, 55),
    ('SEW-LINE-03', 'Ligne de confection 3', 'CONFECTION', 1, 55),
    ('SEW-LINE-04', 'Ligne de confection 4', 'CONFECTION', 1, 55),
    ('SEW-LINE-05', 'Ligne de confection 5', 'CONFECTION', 1, 55),
    ('SEW-LINE-06', 'Ligne de confection 6', 'CONFECTION', 1, 55),
    ('WASH-01', 'Machine de lavage 1', 'LAVAGE', 1, 60),
    ('WASH-02', 'Machine de lavage 2', 'LAVAGE', 1, 60),
    ('IRON-01', 'Ligne de repassage 1', 'FINITION', 1, 30),
    ('IRON-02', 'Ligne de repassage 2', 'FINITION', 1, 30),
    ('IRON-03', 'Ligne de repassage 3', 'FINITION', 1, 30),
    ('QC-TABLE-01', 'Table de contrôle 1', 'QUALITE', 1, 25),
    ('QC-TABLE-02', 'Table de contrôle 2', 'QUALITE', 1, 25),
    ('QC-TABLE-03', 'Table de contrôle 3', 'QUALITE', 1, 25),
    ('PACK-01', 'Ligne d’emballage 1', 'EXPEDITION', 1, 30),
    ('PACK-02', 'Ligne d’emballage 2', 'EXPEDITION', 1, 30),
    ('PACK-03', 'Ligne d’emballage 3', 'EXPEDITION', 1, 30),
    ('EMBROID-01', 'Station de broderie', 'PERSONNALISATION', 1, 45)
) AS machine(code, name, category, capacity, hourly_rate)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine existing WHERE existing.tenant = 'super-tenant' AND existing.code = machine.code
);

CREATE TEMPORARY TABLE tmp_machine_need (
    machine_code varchar NOT NULL, shift_name varchar NOT NULL, operators integer NOT NULL,
    skill_code varchar NOT NULL, min_level integer NOT NULL, qualification_code varchar
) ON COMMIT DROP;

INSERT INTO tmp_machine_need VALUES
    ('CUT-AUTO-01', 'Matin', 1, 'TX-CUT', 2, NULL),
    ('CUT-AUTO-01', 'Après-midi', 1, 'TX-CUT', 2, NULL),
    ('CUT-AUTO-01', 'Nuit', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-01', 'Matin', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-01', 'Après-midi', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-01', 'Nuit', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-02', 'Matin', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-02', 'Après-midi', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-03', 'Matin', 1, 'TX-CUT', 2, NULL),
    ('CUT-TABLE-03', 'Après-midi', 1, 'TX-CUT', 2, NULL),
    ('PREP-01', 'Matin', 2, 'TX-PREP', 2, NULL),
    ('PREP-01', 'Après-midi', 2, 'TX-PREP', 2, NULL),
    ('PREP-02', 'Matin', 2, 'TX-PREP', 2, NULL),
    ('PREP-02', 'Après-midi', 2, 'TX-PREP', 2, NULL),
    ('PREP-03', 'Matin', 2, 'TX-PREP', 2, NULL),
    ('PREP-03', 'Après-midi', 2, 'TX-PREP', 2, NULL),
    ('SEW-LINE-01', 'Matin', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-01', 'Après-midi', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-01', 'Nuit', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-02', 'Matin', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-02', 'Après-midi', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-02', 'Nuit', 2, 'TX-SEW-TECH', 2, NULL),
    ('SEW-LINE-03', 'Matin', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-03', 'Après-midi', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-03', 'Nuit', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-04', 'Matin', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-04', 'Après-midi', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-04', 'Nuit', 2, 'TX-DENIM', 2, NULL),
    ('SEW-LINE-05', 'Matin', 2, 'TX-SEW', 2, NULL),
    ('SEW-LINE-05', 'Après-midi', 2, 'TX-SEW', 2, NULL),
    ('SEW-LINE-05', 'Nuit', 2, 'TX-SEW', 2, NULL),
    ('SEW-LINE-06', 'Matin', 2, 'TX-SEW', 2, NULL),
    ('SEW-LINE-06', 'Après-midi', 2, 'TX-SEW', 2, NULL),
    ('SEW-LINE-06', 'Nuit', 2, 'TX-SEW', 2, NULL),
    ('WASH-01', 'Matin', 1, 'TX-WASH', 2, 'TX-CHEM'),
    ('WASH-01', 'Après-midi', 1, 'TX-WASH', 2, 'TX-CHEM'),
    ('WASH-01', 'Nuit', 1, 'TX-WASH', 2, 'TX-CHEM'),
    ('WASH-02', 'Matin', 1, 'TX-WASH', 2, 'TX-CHEM'),
    ('WASH-02', 'Après-midi', 1, 'TX-WASH', 2, 'TX-CHEM'),
    ('IRON-01', 'Matin', 2, 'TX-IRON', 2, NULL),
    ('IRON-01', 'Après-midi', 2, 'TX-IRON', 2, NULL),
    ('IRON-02', 'Matin', 2, 'TX-IRON', 2, NULL),
    ('IRON-02', 'Après-midi', 2, 'TX-IRON', 2, NULL),
    ('IRON-03', 'Matin', 2, 'TX-IRON', 2, NULL),
    ('IRON-03', 'Après-midi', 2, 'TX-IRON', 2, NULL),
    ('QC-TABLE-01', 'Matin', 2, 'TX-QC', 2, NULL),
    ('QC-TABLE-01', 'Après-midi', 2, 'TX-QC', 2, NULL),
    ('QC-TABLE-02', 'Matin', 2, 'TX-QC', 2, NULL),
    ('QC-TABLE-02', 'Après-midi', 2, 'TX-QC', 2, NULL),
    ('QC-TABLE-03', 'Matin', 2, 'TX-QC', 2, NULL),
    ('QC-TABLE-03', 'Après-midi', 2, 'TX-QC', 2, NULL),
    ('PACK-01', 'Matin', 2, 'TX-PACK', 2, NULL),
    ('PACK-01', 'Après-midi', 2, 'TX-PACK', 2, NULL),
    ('PACK-02', 'Matin', 2, 'TX-PACK', 2, NULL),
    ('PACK-02', 'Après-midi', 2, 'TX-PACK', 2, NULL),
    ('PACK-03', 'Matin', 2, 'TX-PACK', 2, NULL),
    ('PACK-03', 'Après-midi', 2, 'TX-PACK', 2, NULL),
    ('EMBROID-01', 'Matin', 1, 'TX-EMBROID', 2, NULL),
    ('EMBROID-01', 'Après-midi', 1, 'TX-EMBROID', 2, NULL);

INSERT INTO "plan-workforce".t_machine_shift_requirement
    (id, tenant, machine_id, shift_template_id, day_type, start_date, end_date, operator_count, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_shift_requirement_sequence'), 'super-tenant', machine.id, shift.id, 'WEEKDAY', week.week_start, week.week_start + 13,
       need.operators, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_machine_need need
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = need.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine_shift_requirement existing
    WHERE existing.tenant = 'super-tenant' AND existing.machine_id = machine.id
      AND existing.shift_template_id = shift.id AND existing.day_type = 'WEEKDAY' AND existing.start_date = week.week_start
);

INSERT INTO "plan-workforce".t_machine_shift_skill_need (machine_shift_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, need.min_level
FROM tmp_machine_need need
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = need.shift_name
JOIN "plan-workforce".t_machine_shift_requirement requirement ON requirement.tenant = 'super-tenant' AND requirement.machine_id = machine.id
     AND requirement.shift_template_id = shift.id AND requirement.day_type = 'WEEKDAY' AND requirement.start_date = week.week_start
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = need.skill_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine_shift_skill_need existing
    WHERE existing.machine_shift_requirement_id = requirement.id AND existing.skill_id = skill.id
);

INSERT INTO "plan-workforce".t_machine_shift_qualification_need (machine_shift_requirement_id, qualification_id)
SELECT requirement.id, qualification.id
FROM tmp_machine_need need
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = need.machine_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = need.shift_name
JOIN "plan-workforce".t_machine_shift_requirement requirement ON requirement.tenant = 'super-tenant' AND requirement.machine_id = machine.id
     AND requirement.shift_template_id = shift.id AND requirement.day_type = 'WEEKDAY' AND requirement.start_date = week.week_start
JOIN "plan-workforce".t_qualification qualification ON qualification.tenant = 'super-tenant' AND qualification.code = need.qualification_code
WHERE need.qualification_code IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine_shift_qualification_need existing
    WHERE existing.machine_shift_requirement_id = requirement.id AND existing.qualification_id = qualification.id
);

INSERT INTO "plan-workforce".t_workforce_machine_unavailability
    (id, tenant, machine_id, starts_at, ends_at, unavailability_type, comment, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_unavailability_sequence'), 'super-tenant', machine.id,
       week.week_start + stop.day_offset + stop.start_time,
       week.week_start + stop.day_offset + stop.start_time + stop.duration_hours * INTERVAL '1 hour',
       stop.unavailability_type, stop.comment, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('CUT-AUTO-01', 2, TIME '06:00', 4, 'MAINTENANCE', 'Maintenance préventive de la table automatique'),
    ('WASH-01', 3, TIME '14:00', 6, 'MAINTENANCE', 'Détartrage de la machine de lavage'),
    ('IRON-02', 4, TIME '06:00', 4, 'MAINTENANCE', 'Révision de la presse de finition')
) AS stop(machine_code, day_offset, start_time, duration_hours, unavailability_type, comment)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = stop.machine_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_machine_unavailability existing
    WHERE existing.tenant = 'super-tenant' AND existing.machine_id = machine.id
      AND existing.starts_at = week.week_start + stop.day_offset + stop.start_time
);

INSERT INTO "plan-workforce".t_employee_availability_block
    (id, tenant, employee_id, starts_at, ends_at, kind, mandatory, note, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".availability_block_sequence'), 'super-tenant', employee.id,
       week.week_start + absence.day_offset + absence.start_time,
       week.week_start + absence.day_offset + absence.start_time + absence.duration_days * INTERVAL '1 day',
       'UNAVAILABLE', true, absence.note, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-CNF-M03', 1, TIME '06:00', 3, 'Congé annuel'),
    ('TX-CNF-A05', 2, TIME '14:00', 2, 'Absence maladie'),
    ('TX-CUP-N02', 0, TIME '22:00', 2, 'Formation'),
    ('TX-FIN-M04', 7, TIME '06:00', 5, 'Congé annuel')
) AS absence(employee_code, day_offset, start_time, duration_days, note)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = absence.employee_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_availability_block existing
    WHERE existing.tenant = 'super-tenant' AND existing.employee_id = employee.id
      AND existing.starts_at = week.week_start + absence.day_offset + absence.start_time
);

INSERT INTO "plan-workforce".t_workforce_schedule
    (id, tenant, code, site_id, rule_set_id, start_date, end_date, status, engine,
     max_time_seconds, seed, generation_attempt, allow_uncovered_needs, include_production,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_schedule_sequence'), 'super-tenant', plan.prefix || '-' || to_char(week.week_start, 'YYYYMMDD'), site.id, rule_set.id,
       week.week_start, week.week_start + plan.days - 1, 'DRAFT', 'cp_sat', plan.max_time_seconds, 0, 0,
       plan.allow_uncovered, plan.include_production, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('TX-STAFF', false, true, 14, 120),
    ('TX-PROD', true, true, 7, 180)
) AS plan(prefix, include_production, allow_uncovered, days, max_time_seconds)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'TX-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_schedule existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = plan.prefix || '-' || to_char(week.week_start, 'YYYYMMDD')
);

SELECT 'TEXTILE-FACTORY' AS site,
       (SELECT count(*) FROM "plan-workforce".t_employee e JOIN "plan-workforce".t_site s ON s.id = e.site_id WHERE s.code = 'TEXTILE-FACTORY') AS employees,
       (SELECT count(*) FROM "plan-workforce".t_machine m JOIN "plan-workforce".t_site s ON s.id = m.site_id WHERE s.code = 'TEXTILE-FACTORY') AS machines;

COMMIT;
