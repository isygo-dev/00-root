-- S2 - Hôpital multiservice et urgences HOSPITAL CENTER : données Workforce (insertion uniquement).
-- Source : 04-plan/docs/senario/s2-hopital-urgence.md. Schéma "plan-workforce", tenant super-tenant. Scénario Workforce uniquement : pas de côté APS.
-- Échelle réduite : 146 professionnels (545 dans le scénario), 10 équipes de service, 15 postes, 38 besoins de couverture, 8 équipements.
-- Couverture 24 h/24 et 7 j/7 : les services continus utilisent le type de jour EVERY_DAY, les consultations programmées WEEKDAY.
-- Le document source est tronqué après le parcours C des urgences : seuls l'organisation, les profils, les équipes et les gardes sont modélisés.
-- La priorité clinique des patients (P1 à P5) est déterminée par le personnel médical : Workforce Plan ne la porte pas, elle n'est donc pas insérée.
-- Compétences et qualifications obligatoires : le moteur n'affecte jamais un professionnel sans la compétence ou la qualification requise.
-- Les équipements (soins intensifs, bloc, imagerie, laboratoire, déchocage) portent les effectifs qu'ils exigent : ils ne doublonnent pas la couverture par poste.
-- Chaque ligne est un INSERT protégé par WHERE NOT EXISTS : relancer le script n'ajoute pas de doublon.
-- Événements du stress test (absences de réanimateurs, panne du scanner) : blocs commentés à la fin.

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
    (nextval('"plan-workforce".site_sequence'), 'super-tenant', 'HOSPITAL-CENTER', 'Hospital Center', 'Europe/Paris', 'Centre hospitalier multidisciplinaire (démo S2)', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed')
ON CONFLICT (tenant, code) DO NOTHING;

INSERT INTO "plan-workforce".t_skill
    (id, tenant, code, name, category, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".skill_sequence'), 'super-tenant', skill.code, skill.name, skill.category, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-EMERG', 'Médecine d’urgence', 'Hôpital'),
    ('HC-ICU', 'Réanimation', 'Hôpital'),
    ('HC-ANESTH', 'Anesthésie', 'Hôpital'),
    ('HC-CARDIO', 'Cardiologie', 'Hôpital'),
    ('HC-INTENSIVE', 'Soins intensifs', 'Hôpital'),
    ('HC-RADIO', 'Radiologie', 'Hôpital'),
    ('HC-ECHO', 'Échographie', 'Hôpital'),
    ('HC-SAMPLING', 'Prélèvements biologiques', 'Hôpital'),
    ('HC-POSTOP', 'Soins postopératoires', 'Hôpital'),
    ('HC-PEDIA', 'Pédiatrie', 'Hôpital'),
    ('HC-BIOMED', 'Gestion des équipements médicaux', 'Hôpital'),
    ('HC-TRIAGE', 'Triage infirmier', 'Hôpital'),
    ('HC-SURGERY', 'Chirurgie', 'Hôpital'),
    ('HC-OBSTET', 'Obstétrique', 'Hôpital'),
    ('HC-ADMIN', 'Admission et accueil', 'Hôpital'),
    ('HC-LAB', 'Analyses de laboratoire', 'Hôpital'),
    ('HC-GENMED', 'Médecine générale', 'Hôpital'),
    ('HC-CARE', 'Soins infirmiers', 'Hôpital'),
    ('HC-AIDE', 'Aide-soignant', 'Hôpital')
) AS skill(code, name, category)
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_skill existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = skill.code
);

INSERT INTO "plan-workforce".t_qualification
    (id, tenant, code, name, regulated, validity_days, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".qualification_sequence'), 'super-tenant', qualification.code, qualification.name, true, qualification.validity_days, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-RADIOPROT', 'Radioprotection', 1825),
    ('HC-ACLS', 'Réanimation cardiopulmonaire avancée', 730),
    ('HC-ICU-CERT', 'Certification soins intensifs', 1095),
    ('HC-BLOC', 'Habilitation bloc opératoire', 1095)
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
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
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
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = shift_break.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_shift_template_break existing
    WHERE existing.shift_template_id = shift.id AND existing.order_index = shift_break.order_index
);

INSERT INTO "plan-workforce".t_workforce_rule_set
    (id, tenant, code, name, rule_set_version, indicative, locked, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".workforce_rule_set_sequence'), 'super-tenant', 'HC-RULES', 'Hospital Center - gardes 3x8, 24h/24', 1, false, false, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule_set WHERE tenant = 'super-tenant' AND code = 'HC-RULES'
);

INSERT INTO "plan-workforce".t_workforce_rule (rule_set_id, rule_type, rule_value, order_index)
SELECT rule_set.id, rule.rule_type, rule.rule_value, rule.order_index
FROM (VALUES
    ('H05_MIN_REST_HOURS', 11, 0),
    ('H06_MAX_DAILY_HOURS', 10, 1),
    ('H06_MAX_WEEKLY_HOURS', 48, 2),
    ('H07_MAX_CONSECUTIVE_DAYS', 6, 3),
    ('H08_MIN_WEEKLY_REST_HOURS', 35, 4),
    ('MAX_NIGHT_SHIFTS_PER_WEEK', 4, 5)
) AS rule(rule_type, rule_value, order_index)
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'HC-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_rule existing
    WHERE existing.rule_set_id = rule_set.id AND existing.rule_type = rule.rule_type
);

INSERT INTO "plan-workforce".t_employee
    (id, tenant, code, title, first_name, last_name, email, phone, status, start_date, end_date,
     site_id, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".employee_sequence'), 'super-tenant', employee.code, employee.title, employee.first_name, employee.last_name,
       lower(employee.code) || '@hospitalcenter.example.test', '+33 1 00 00 ' || right(employee.code, 2), 'ACTIVE', CURRENT_DATE - 365, NULL,
       site.id, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-URG-MD-01', 'Mr', 'Camille', 'Durand'),
    ('HC-URG-MD-02', 'Ms', 'Hugo', 'Lefevre'),
    ('HC-URG-MD-03', 'Mr', 'Lea', 'Petit'),
    ('HC-URG-MD-04', 'Ms', 'Maxime', 'Lambert'),
    ('HC-URG-MD-05', 'Mr', 'Ines', 'Mercier'),
    ('HC-URG-MD-06', 'Ms', 'Theo', 'Robert'),
    ('HC-URG-MD-07', 'Mr', 'Manon', 'Fontaine'),
    ('HC-URG-MD-08', 'Ms', 'Nathan', 'Blanc'),
    ('HC-CARD-MD-01', 'Mr', 'Chloe', 'Richard'),
    ('HC-CARD-MD-02', 'Ms', 'Louis', 'Roux'),
    ('HC-CARD-MD-03', 'Mr', 'Jade', 'Guerin'),
    ('HC-CHIR-MD-01', 'Ms', 'Arthur', 'Moreau'),
    ('HC-CHIR-MD-02', 'Mr', 'Emma', 'Girard'),
    ('HC-CHIR-MD-03', 'Ms', 'Lucas', 'Muller'),
    ('HC-CHIR-MD-04', 'Mr', 'Sarah', 'Simon'),
    ('HC-CHIR-MD-05', 'Ms', 'Adam', 'Bonnet'),
    ('HC-ANES-MD-01', 'Mr', 'Alice', 'Martin'),
    ('HC-ANES-MD-02', 'Ms', 'Noah', 'Laurent'),
    ('HC-ANES-MD-03', 'Mr', 'Zoe', 'Dupuis'),
    ('HC-ANES-MD-04', 'Ms', 'Paul', 'Bernard'),
    ('HC-ANES-MD-05', 'Mr', 'Camille', 'Lambert'),
    ('HC-RADIO-MD-01', 'Ms', 'Hugo', 'Mercier'),
    ('HC-RADIO-MD-02', 'Mr', 'Lea', 'Robert'),
    ('HC-RADIO-MD-03', 'Ms', 'Maxime', 'Fontaine'),
    ('HC-RADIO-MD-04', 'Mr', 'Ines', 'Blanc'),
    ('HC-RADIO-MD-05', 'Ms', 'Theo', 'Richard'),
    ('HC-PEDIA-MD-01', 'Mr', 'Manon', 'Roux'),
    ('HC-PEDIA-MD-02', 'Ms', 'Nathan', 'Guerin'),
    ('HC-PEDIA-MD-03', 'Mr', 'Chloe', 'Moreau'),
    ('HC-PEDIA-MD-04', 'Ms', 'Louis', 'Girard'),
    ('HC-PEDIA-MD-05', 'Mr', 'Jade', 'Muller'),
    ('HC-GEN-MD-01', 'Ms', 'Arthur', 'Simon'),
    ('HC-GEN-MD-02', 'Mr', 'Emma', 'Bonnet'),
    ('HC-GEN-MD-03', 'Ms', 'Lucas', 'Martin'),
    ('HC-REA-MD-01', 'Mr', 'Sarah', 'Laurent'),
    ('HC-REA-MD-02', 'Ms', 'Adam', 'Dupuis'),
    ('HC-REA-MD-03', 'Mr', 'Alice', 'Bernard'),
    ('HC-REA-MD-04', 'Ms', 'Noah', 'Durand'),
    ('HC-REA-MD-05', 'Mr', 'Zoe', 'Lefevre'),
    ('HC-REA-MD-06', 'Ms', 'Paul', 'Petit'),
    ('HC-GYN-MD-01', 'Mr', 'Camille', 'Fontaine'),
    ('HC-GYN-MD-02', 'Ms', 'Hugo', 'Blanc'),
    ('HC-GYN-MD-03', 'Mr', 'Lea', 'Richard'),
    ('HC-GYN-MD-04', 'Ms', 'Maxime', 'Roux'),
    ('HC-URG-RN-01', 'Mr', 'Ines', 'Guerin'),
    ('HC-URG-RN-02', 'Ms', 'Theo', 'Moreau'),
    ('HC-URG-RN-03', 'Mr', 'Manon', 'Girard'),
    ('HC-URG-RN-04', 'Ms', 'Nathan', 'Muller'),
    ('HC-URG-RN-05', 'Mr', 'Chloe', 'Simon'),
    ('HC-URG-RN-06', 'Ms', 'Louis', 'Bonnet'),
    ('HC-URG-RN-07', 'Mr', 'Jade', 'Martin'),
    ('HC-URG-RN-08', 'Ms', 'Arthur', 'Laurent'),
    ('HC-URG-RN-09', 'Mr', 'Emma', 'Dupuis'),
    ('HC-URG-RN-10', 'Ms', 'Lucas', 'Bernard'),
    ('HC-URG-RN-11', 'Mr', 'Sarah', 'Durand'),
    ('HC-URG-RN-12', 'Ms', 'Adam', 'Lefevre'),
    ('HC-URG-RN-13', 'Mr', 'Alice', 'Petit'),
    ('HC-URG-RN-14', 'Ms', 'Noah', 'Lambert'),
    ('HC-TRIAGE-RN-01', 'Mr', 'Zoe', 'Mercier'),
    ('HC-TRIAGE-RN-02', 'Ms', 'Paul', 'Robert'),
    ('HC-TRIAGE-RN-03', 'Mr', 'Camille', 'Roux'),
    ('HC-TRIAGE-RN-04', 'Ms', 'Hugo', 'Guerin'),
    ('HC-TRIAGE-RN-05', 'Mr', 'Lea', 'Moreau'),
    ('HC-TRIAGE-RN-06', 'Ms', 'Maxime', 'Girard'),
    ('HC-BLOC-RN-01', 'Mr', 'Ines', 'Muller'),
    ('HC-BLOC-RN-02', 'Ms', 'Theo', 'Simon'),
    ('HC-BLOC-RN-03', 'Mr', 'Manon', 'Bonnet'),
    ('HC-BLOC-RN-04', 'Ms', 'Nathan', 'Martin'),
    ('HC-BLOC-RN-05', 'Mr', 'Chloe', 'Laurent'),
    ('HC-BLOC-RN-06', 'Ms', 'Louis', 'Dupuis'),
    ('HC-BLOC-RN-07', 'Mr', 'Jade', 'Bernard'),
    ('HC-BLOC-RN-08', 'Ms', 'Arthur', 'Durand'),
    ('HC-BLOC-RN-09', 'Mr', 'Emma', 'Lefevre'),
    ('HC-BLOC-RN-10', 'Ms', 'Lucas', 'Petit'),
    ('HC-BLOC-RN-11', 'Mr', 'Sarah', 'Lambert'),
    ('HC-BLOC-RN-12', 'Ms', 'Adam', 'Mercier'),
    ('HC-REA-RN-01', 'Mr', 'Alice', 'Robert'),
    ('HC-REA-RN-02', 'Ms', 'Noah', 'Fontaine'),
    ('HC-REA-RN-03', 'Mr', 'Zoe', 'Blanc'),
    ('HC-REA-RN-04', 'Ms', 'Paul', 'Richard'),
    ('HC-REA-RN-05', 'Mr', 'Camille', 'Girard'),
    ('HC-REA-RN-06', 'Ms', 'Hugo', 'Muller'),
    ('HC-REA-RN-07', 'Mr', 'Lea', 'Simon'),
    ('HC-REA-RN-08', 'Ms', 'Maxime', 'Bonnet'),
    ('HC-REA-RN-09', 'Mr', 'Ines', 'Martin'),
    ('HC-REA-RN-10', 'Ms', 'Theo', 'Laurent'),
    ('HC-REA-RN-11', 'Mr', 'Manon', 'Dupuis'),
    ('HC-REA-RN-12', 'Ms', 'Nathan', 'Bernard'),
    ('HC-WARD-RN-01', 'Mr', 'Chloe', 'Durand'),
    ('HC-WARD-RN-02', 'Ms', 'Louis', 'Lefevre'),
    ('HC-WARD-RN-03', 'Mr', 'Jade', 'Petit'),
    ('HC-WARD-RN-04', 'Ms', 'Arthur', 'Lambert'),
    ('HC-WARD-RN-05', 'Mr', 'Emma', 'Mercier'),
    ('HC-WARD-RN-06', 'Ms', 'Lucas', 'Robert'),
    ('HC-WARD-RN-07', 'Mr', 'Sarah', 'Fontaine'),
    ('HC-WARD-RN-08', 'Ms', 'Adam', 'Blanc'),
    ('HC-WARD-RN-09', 'Mr', 'Alice', 'Richard'),
    ('HC-WARD-RN-10', 'Ms', 'Noah', 'Roux'),
    ('HC-WARD-RN-11', 'Mr', 'Zoe', 'Guerin'),
    ('HC-WARD-RN-12', 'Ms', 'Paul', 'Moreau'),
    ('HC-WARD-RN-13', 'Mr', 'Camille', 'Bonnet'),
    ('HC-WARD-RN-14', 'Ms', 'Hugo', 'Martin'),
    ('HC-AIDE-01', 'Mr', 'Lea', 'Laurent'),
    ('HC-AIDE-02', 'Ms', 'Maxime', 'Dupuis'),
    ('HC-AIDE-03', 'Mr', 'Ines', 'Bernard'),
    ('HC-AIDE-04', 'Ms', 'Theo', 'Durand'),
    ('HC-AIDE-05', 'Mr', 'Manon', 'Lefevre'),
    ('HC-AIDE-06', 'Ms', 'Nathan', 'Petit'),
    ('HC-AIDE-07', 'Mr', 'Chloe', 'Lambert'),
    ('HC-AIDE-08', 'Ms', 'Louis', 'Mercier'),
    ('HC-AIDE-09', 'Mr', 'Jade', 'Robert'),
    ('HC-AIDE-10', 'Ms', 'Arthur', 'Fontaine'),
    ('HC-AIDE-11', 'Mr', 'Emma', 'Blanc'),
    ('HC-AIDE-12', 'Ms', 'Lucas', 'Richard'),
    ('HC-AIDE-13', 'Mr', 'Sarah', 'Roux'),
    ('HC-AIDE-14', 'Ms', 'Adam', 'Guerin'),
    ('HC-AIDE-15', 'Mr', 'Alice', 'Moreau'),
    ('HC-AIDE-16', 'Ms', 'Noah', 'Girard'),
    ('HC-AIDE-17', 'Mr', 'Zoe', 'Muller'),
    ('HC-AIDE-18', 'Ms', 'Paul', 'Simon'),
    ('HC-AIDE-19', 'Mr', 'Camille', 'Dupuis'),
    ('HC-AIDE-20', 'Ms', 'Hugo', 'Bernard'),
    ('HC-AIDE-21', 'Mr', 'Lea', 'Durand'),
    ('HC-AIDE-22', 'Ms', 'Maxime', 'Lefevre'),
    ('HC-RADIO-TECH-01', 'Mr', 'Ines', 'Petit'),
    ('HC-RADIO-TECH-02', 'Ms', 'Theo', 'Lambert'),
    ('HC-RADIO-TECH-03', 'Mr', 'Manon', 'Mercier'),
    ('HC-RADIO-TECH-04', 'Ms', 'Nathan', 'Robert'),
    ('HC-RADIO-TECH-05', 'Mr', 'Chloe', 'Fontaine'),
    ('HC-RADIO-TECH-06', 'Ms', 'Louis', 'Blanc'),
    ('HC-LAB-TECH-01', 'Mr', 'Jade', 'Richard'),
    ('HC-LAB-TECH-02', 'Ms', 'Arthur', 'Roux'),
    ('HC-LAB-TECH-03', 'Mr', 'Emma', 'Guerin'),
    ('HC-LAB-TECH-04', 'Ms', 'Lucas', 'Moreau'),
    ('HC-BIOMED-01', 'Mr', 'Sarah', 'Girard'),
    ('HC-BIOMED-02', 'Ms', 'Adam', 'Muller'),
    ('HC-ADMIN-01', 'Mr', 'Alice', 'Simon'),
    ('HC-ADMIN-02', 'Ms', 'Noah', 'Bonnet'),
    ('HC-ADMIN-03', 'Mr', 'Zoe', 'Martin'),
    ('HC-ADMIN-04', 'Ms', 'Paul', 'Laurent'),
    ('HC-ADMIN-05', 'Mr', 'Camille', 'Lefevre'),
    ('HC-ADMIN-06', 'Ms', 'Hugo', 'Petit'),
    ('HC-ADMIN-07', 'Mr', 'Lea', 'Lambert'),
    ('HC-ADMIN-08', 'Ms', 'Maxime', 'Mercier'),
    ('HC-ADMIN-09', 'Mr', 'Ines', 'Robert'),
    ('HC-ADMIN-10', 'Ms', 'Theo', 'Fontaine')
) AS employee(code, title, first_name, last_name)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = employee.code
);

INSERT INTO "plan-workforce".t_employee_skill (employee_id, skill_id, level, valid_from, valid_to)
SELECT employee.id, skill.id, assignment.level, CURRENT_DATE - 365, NULL
FROM (VALUES
    ('HC-URG-MD-01', 'HC-EMERG', 4),
    ('HC-URG-MD-02', 'HC-EMERG', 3),
    ('HC-URG-MD-03', 'HC-EMERG', 4),
    ('HC-URG-MD-04', 'HC-EMERG', 3),
    ('HC-URG-MD-05', 'HC-EMERG', 4),
    ('HC-URG-MD-06', 'HC-EMERG', 3),
    ('HC-URG-MD-07', 'HC-EMERG', 4),
    ('HC-URG-MD-08', 'HC-EMERG', 3),
    ('HC-CARD-MD-01', 'HC-CARDIO', 4),
    ('HC-CARD-MD-01', 'HC-ECHO', 2),
    ('HC-CARD-MD-02', 'HC-CARDIO', 3),
    ('HC-CARD-MD-02', 'HC-ECHO', 2),
    ('HC-CARD-MD-03', 'HC-CARDIO', 4),
    ('HC-CARD-MD-03', 'HC-ECHO', 2),
    ('HC-CHIR-MD-01', 'HC-SURGERY', 3),
    ('HC-CHIR-MD-01', 'HC-POSTOP', 2),
    ('HC-CHIR-MD-02', 'HC-SURGERY', 4),
    ('HC-CHIR-MD-02', 'HC-POSTOP', 2),
    ('HC-CHIR-MD-03', 'HC-SURGERY', 3),
    ('HC-CHIR-MD-03', 'HC-POSTOP', 2),
    ('HC-CHIR-MD-04', 'HC-SURGERY', 4),
    ('HC-CHIR-MD-04', 'HC-POSTOP', 2),
    ('HC-CHIR-MD-05', 'HC-SURGERY', 3),
    ('HC-CHIR-MD-05', 'HC-POSTOP', 2),
    ('HC-ANES-MD-01', 'HC-ANESTH', 4),
    ('HC-ANES-MD-01', 'HC-ICU', 2),
    ('HC-ANES-MD-02', 'HC-ANESTH', 3),
    ('HC-ANES-MD-02', 'HC-ICU', 2),
    ('HC-ANES-MD-03', 'HC-ANESTH', 4),
    ('HC-ANES-MD-03', 'HC-ICU', 2),
    ('HC-ANES-MD-04', 'HC-ANESTH', 3),
    ('HC-ANES-MD-04', 'HC-ICU', 2),
    ('HC-ANES-MD-05', 'HC-ANESTH', 4),
    ('HC-ANES-MD-05', 'HC-ICU', 2),
    ('HC-RADIO-MD-01', 'HC-RADIO', 3),
    ('HC-RADIO-MD-01', 'HC-ECHO', 3),
    ('HC-RADIO-MD-02', 'HC-RADIO', 4),
    ('HC-RADIO-MD-02', 'HC-ECHO', 3),
    ('HC-RADIO-MD-03', 'HC-RADIO', 3),
    ('HC-RADIO-MD-03', 'HC-ECHO', 3),
    ('HC-RADIO-MD-04', 'HC-RADIO', 4),
    ('HC-RADIO-MD-04', 'HC-ECHO', 3),
    ('HC-RADIO-MD-05', 'HC-RADIO', 3),
    ('HC-RADIO-MD-05', 'HC-ECHO', 3),
    ('HC-PEDIA-MD-01', 'HC-PEDIA', 4),
    ('HC-PEDIA-MD-02', 'HC-PEDIA', 3),
    ('HC-PEDIA-MD-03', 'HC-PEDIA', 4),
    ('HC-PEDIA-MD-04', 'HC-PEDIA', 3),
    ('HC-PEDIA-MD-05', 'HC-PEDIA', 4),
    ('HC-GEN-MD-01', 'HC-GENMED', 3),
    ('HC-GEN-MD-02', 'HC-GENMED', 4),
    ('HC-GEN-MD-03', 'HC-GENMED', 3),
    ('HC-REA-MD-01', 'HC-ICU', 4),
    ('HC-REA-MD-01', 'HC-INTENSIVE', 3),
    ('HC-REA-MD-02', 'HC-ICU', 3),
    ('HC-REA-MD-02', 'HC-INTENSIVE', 3),
    ('HC-REA-MD-03', 'HC-ICU', 4),
    ('HC-REA-MD-03', 'HC-INTENSIVE', 3),
    ('HC-REA-MD-04', 'HC-ICU', 3),
    ('HC-REA-MD-04', 'HC-INTENSIVE', 3),
    ('HC-REA-MD-05', 'HC-ICU', 4),
    ('HC-REA-MD-05', 'HC-INTENSIVE', 3),
    ('HC-REA-MD-06', 'HC-ICU', 3),
    ('HC-REA-MD-06', 'HC-INTENSIVE', 3),
    ('HC-GYN-MD-01', 'HC-OBSTET', 4),
    ('HC-GYN-MD-02', 'HC-OBSTET', 3),
    ('HC-GYN-MD-03', 'HC-OBSTET', 4),
    ('HC-GYN-MD-04', 'HC-OBSTET', 3),
    ('HC-URG-RN-01', 'HC-CARE', 4),
    ('HC-URG-RN-01', 'HC-EMERG', 1),
    ('HC-URG-RN-02', 'HC-CARE', 3),
    ('HC-URG-RN-02', 'HC-EMERG', 1),
    ('HC-URG-RN-03', 'HC-CARE', 4),
    ('HC-URG-RN-03', 'HC-EMERG', 1),
    ('HC-URG-RN-04', 'HC-CARE', 3),
    ('HC-URG-RN-04', 'HC-EMERG', 1),
    ('HC-URG-RN-05', 'HC-CARE', 4),
    ('HC-URG-RN-05', 'HC-EMERG', 1),
    ('HC-URG-RN-06', 'HC-CARE', 3),
    ('HC-URG-RN-06', 'HC-EMERG', 1),
    ('HC-URG-RN-07', 'HC-CARE', 4),
    ('HC-URG-RN-07', 'HC-EMERG', 1),
    ('HC-URG-RN-08', 'HC-CARE', 3),
    ('HC-URG-RN-08', 'HC-EMERG', 1),
    ('HC-URG-RN-09', 'HC-CARE', 4),
    ('HC-URG-RN-09', 'HC-EMERG', 1),
    ('HC-URG-RN-10', 'HC-CARE', 3),
    ('HC-URG-RN-10', 'HC-EMERG', 1),
    ('HC-URG-RN-11', 'HC-CARE', 4),
    ('HC-URG-RN-11', 'HC-EMERG', 1),
    ('HC-URG-RN-12', 'HC-CARE', 3),
    ('HC-URG-RN-12', 'HC-EMERG', 1),
    ('HC-URG-RN-13', 'HC-CARE', 4),
    ('HC-URG-RN-13', 'HC-EMERG', 1),
    ('HC-URG-RN-14', 'HC-CARE', 3),
    ('HC-URG-RN-14', 'HC-EMERG', 1),
    ('HC-TRIAGE-RN-01', 'HC-TRIAGE', 4),
    ('HC-TRIAGE-RN-01', 'HC-CARE', 3),
    ('HC-TRIAGE-RN-02', 'HC-TRIAGE', 3),
    ('HC-TRIAGE-RN-02', 'HC-CARE', 3),
    ('HC-TRIAGE-RN-03', 'HC-TRIAGE', 4),
    ('HC-TRIAGE-RN-03', 'HC-CARE', 3),
    ('HC-TRIAGE-RN-04', 'HC-TRIAGE', 3),
    ('HC-TRIAGE-RN-04', 'HC-CARE', 3),
    ('HC-TRIAGE-RN-05', 'HC-TRIAGE', 4),
    ('HC-TRIAGE-RN-05', 'HC-CARE', 3),
    ('HC-TRIAGE-RN-06', 'HC-TRIAGE', 3),
    ('HC-TRIAGE-RN-06', 'HC-CARE', 3),
    ('HC-BLOC-RN-01', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-01', 'HC-CARE', 3),
    ('HC-BLOC-RN-02', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-02', 'HC-CARE', 3),
    ('HC-BLOC-RN-03', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-03', 'HC-CARE', 3),
    ('HC-BLOC-RN-04', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-04', 'HC-CARE', 3),
    ('HC-BLOC-RN-05', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-05', 'HC-CARE', 3),
    ('HC-BLOC-RN-06', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-06', 'HC-CARE', 3),
    ('HC-BLOC-RN-07', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-07', 'HC-CARE', 3),
    ('HC-BLOC-RN-08', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-08', 'HC-CARE', 3),
    ('HC-BLOC-RN-09', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-09', 'HC-CARE', 3),
    ('HC-BLOC-RN-10', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-10', 'HC-CARE', 3),
    ('HC-BLOC-RN-11', 'HC-POSTOP', 4),
    ('HC-BLOC-RN-11', 'HC-CARE', 3),
    ('HC-BLOC-RN-12', 'HC-POSTOP', 3),
    ('HC-BLOC-RN-12', 'HC-CARE', 3),
    ('HC-REA-RN-01', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-01', 'HC-CARE', 3),
    ('HC-REA-RN-02', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-02', 'HC-CARE', 3),
    ('HC-REA-RN-03', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-03', 'HC-CARE', 3),
    ('HC-REA-RN-04', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-04', 'HC-CARE', 3),
    ('HC-REA-RN-05', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-05', 'HC-CARE', 3),
    ('HC-REA-RN-06', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-06', 'HC-CARE', 3),
    ('HC-REA-RN-07', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-07', 'HC-CARE', 3),
    ('HC-REA-RN-08', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-08', 'HC-CARE', 3),
    ('HC-REA-RN-09', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-09', 'HC-CARE', 3),
    ('HC-REA-RN-10', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-10', 'HC-CARE', 3),
    ('HC-REA-RN-11', 'HC-INTENSIVE', 4),
    ('HC-REA-RN-11', 'HC-CARE', 3),
    ('HC-REA-RN-12', 'HC-INTENSIVE', 3),
    ('HC-REA-RN-12', 'HC-CARE', 3),
    ('HC-WARD-RN-01', 'HC-CARE', 4),
    ('HC-WARD-RN-01', 'HC-PEDIA', 1),
    ('HC-WARD-RN-02', 'HC-CARE', 3),
    ('HC-WARD-RN-02', 'HC-PEDIA', 1),
    ('HC-WARD-RN-03', 'HC-CARE', 4),
    ('HC-WARD-RN-03', 'HC-PEDIA', 1),
    ('HC-WARD-RN-04', 'HC-CARE', 3),
    ('HC-WARD-RN-04', 'HC-PEDIA', 1),
    ('HC-WARD-RN-05', 'HC-CARE', 4),
    ('HC-WARD-RN-05', 'HC-PEDIA', 1),
    ('HC-WARD-RN-06', 'HC-CARE', 3),
    ('HC-WARD-RN-06', 'HC-PEDIA', 1),
    ('HC-WARD-RN-07', 'HC-CARE', 4),
    ('HC-WARD-RN-07', 'HC-PEDIA', 1),
    ('HC-WARD-RN-08', 'HC-CARE', 3),
    ('HC-WARD-RN-08', 'HC-PEDIA', 1),
    ('HC-WARD-RN-09', 'HC-CARE', 4),
    ('HC-WARD-RN-09', 'HC-PEDIA', 1),
    ('HC-WARD-RN-10', 'HC-CARE', 3),
    ('HC-WARD-RN-10', 'HC-PEDIA', 1),
    ('HC-WARD-RN-11', 'HC-CARE', 4),
    ('HC-WARD-RN-11', 'HC-PEDIA', 1),
    ('HC-WARD-RN-12', 'HC-CARE', 3),
    ('HC-WARD-RN-12', 'HC-PEDIA', 1),
    ('HC-WARD-RN-13', 'HC-CARE', 4),
    ('HC-WARD-RN-13', 'HC-PEDIA', 1),
    ('HC-WARD-RN-14', 'HC-CARE', 3),
    ('HC-WARD-RN-14', 'HC-PEDIA', 1),
    ('HC-AIDE-01', 'HC-AIDE', 4),
    ('HC-AIDE-02', 'HC-AIDE', 3),
    ('HC-AIDE-03', 'HC-AIDE', 4),
    ('HC-AIDE-04', 'HC-AIDE', 3),
    ('HC-AIDE-05', 'HC-AIDE', 4),
    ('HC-AIDE-06', 'HC-AIDE', 3),
    ('HC-AIDE-07', 'HC-AIDE', 4),
    ('HC-AIDE-08', 'HC-AIDE', 3),
    ('HC-AIDE-09', 'HC-AIDE', 4),
    ('HC-AIDE-10', 'HC-AIDE', 3),
    ('HC-AIDE-11', 'HC-AIDE', 4),
    ('HC-AIDE-12', 'HC-AIDE', 3),
    ('HC-AIDE-13', 'HC-AIDE', 4),
    ('HC-AIDE-14', 'HC-AIDE', 3),
    ('HC-AIDE-15', 'HC-AIDE', 4),
    ('HC-AIDE-16', 'HC-AIDE', 3),
    ('HC-AIDE-17', 'HC-AIDE', 4),
    ('HC-AIDE-18', 'HC-AIDE', 3),
    ('HC-AIDE-19', 'HC-AIDE', 4),
    ('HC-AIDE-20', 'HC-AIDE', 3),
    ('HC-AIDE-21', 'HC-AIDE', 4),
    ('HC-AIDE-22', 'HC-AIDE', 3),
    ('HC-RADIO-TECH-01', 'HC-RADIO', 3),
    ('HC-RADIO-TECH-02', 'HC-RADIO', 2),
    ('HC-RADIO-TECH-03', 'HC-RADIO', 3),
    ('HC-RADIO-TECH-04', 'HC-RADIO', 2),
    ('HC-RADIO-TECH-05', 'HC-RADIO', 3),
    ('HC-RADIO-TECH-06', 'HC-RADIO', 2),
    ('HC-LAB-TECH-01', 'HC-LAB', 4),
    ('HC-LAB-TECH-01', 'HC-SAMPLING', 3),
    ('HC-LAB-TECH-02', 'HC-LAB', 3),
    ('HC-LAB-TECH-02', 'HC-SAMPLING', 3),
    ('HC-LAB-TECH-03', 'HC-LAB', 4),
    ('HC-LAB-TECH-03', 'HC-SAMPLING', 3),
    ('HC-LAB-TECH-04', 'HC-LAB', 3),
    ('HC-LAB-TECH-04', 'HC-SAMPLING', 3),
    ('HC-BIOMED-01', 'HC-BIOMED', 4),
    ('HC-BIOMED-02', 'HC-BIOMED', 3),
    ('HC-ADMIN-01', 'HC-ADMIN', 4),
    ('HC-ADMIN-02', 'HC-ADMIN', 3),
    ('HC-ADMIN-03', 'HC-ADMIN', 4),
    ('HC-ADMIN-04', 'HC-ADMIN', 3),
    ('HC-ADMIN-05', 'HC-ADMIN', 4),
    ('HC-ADMIN-06', 'HC-ADMIN', 3),
    ('HC-ADMIN-07', 'HC-ADMIN', 4),
    ('HC-ADMIN-08', 'HC-ADMIN', 3),
    ('HC-ADMIN-09', 'HC-ADMIN', 4),
    ('HC-ADMIN-10', 'HC-ADMIN', 3)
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
    ('HC-URG-MD-01', 'HC-ACLS', 250, 121),
    ('HC-URG-MD-02', 'HC-ACLS', 250, 122),
    ('HC-URG-MD-03', 'HC-ACLS', 250, 123),
    ('HC-URG-MD-04', 'HC-ACLS', 250, 124),
    ('HC-URG-MD-05', 'HC-ACLS', 250, 125),
    ('HC-URG-MD-06', 'HC-ACLS', 250, 126),
    ('HC-URG-MD-07', 'HC-ACLS', 250, 127),
    ('HC-URG-MD-08', 'HC-ACLS', 250, 128),
    ('HC-CHIR-MD-01', 'HC-BLOC', 250, 132),
    ('HC-CHIR-MD-02', 'HC-BLOC', 250, 133),
    ('HC-CHIR-MD-03', 'HC-BLOC', 250, 134),
    ('HC-CHIR-MD-04', 'HC-BLOC', 250, 135),
    ('HC-CHIR-MD-05', 'HC-BLOC', 250, 136),
    ('HC-ANES-MD-01', 'HC-BLOC', 250, 137),
    ('HC-ANES-MD-02', 'HC-BLOC', 250, 138),
    ('HC-ANES-MD-03', 'HC-BLOC', 250, 139),
    ('HC-ANES-MD-04', 'HC-BLOC', 250, 140),
    ('HC-ANES-MD-05', 'HC-BLOC', 250, 141),
    ('HC-RADIO-MD-01', 'HC-RADIOPROT', 250, 142),
    ('HC-RADIO-MD-02', 'HC-RADIOPROT', 250, 143),
    ('HC-RADIO-MD-03', 'HC-RADIOPROT', 250, 144),
    ('HC-RADIO-MD-04', 'HC-RADIOPROT', 250, 145),
    ('HC-RADIO-MD-05', 'HC-RADIOPROT', 250, 146),
    ('HC-REA-MD-01', 'HC-ICU-CERT', 250, 155),
    ('HC-REA-MD-02', 'HC-ICU-CERT', 250, 156),
    ('HC-REA-MD-03', 'HC-ICU-CERT', 250, 157),
    ('HC-REA-MD-04', 'HC-ICU-CERT', 250, 158),
    ('HC-REA-MD-05', 'HC-ICU-CERT', 250, 159),
    ('HC-REA-MD-06', 'HC-ICU-CERT', 250, 160),
    ('HC-URG-RN-01', 'HC-ACLS', 250, 165),
    ('HC-URG-RN-02', 'HC-ACLS', 250, 166),
    ('HC-URG-RN-03', 'HC-ACLS', 250, 167),
    ('HC-URG-RN-04', 'HC-ACLS', 250, 168),
    ('HC-URG-RN-05', 'HC-ACLS', 250, 169),
    ('HC-URG-RN-06', 'HC-ACLS', 250, 170),
    ('HC-URG-RN-07', 'HC-ACLS', 250, 171),
    ('HC-URG-RN-08', 'HC-ACLS', 250, 172),
    ('HC-URG-RN-09', 'HC-ACLS', 250, 173),
    ('HC-URG-RN-10', 'HC-ACLS', 250, 174),
    ('HC-URG-RN-11', 'HC-ACLS', 250, 175),
    ('HC-URG-RN-12', 'HC-ACLS', 250, 176),
    ('HC-URG-RN-13', 'HC-ACLS', 250, 177),
    ('HC-URG-RN-14', 'HC-ACLS', 250, 178),
    ('HC-BLOC-RN-01', 'HC-BLOC', 250, 185),
    ('HC-BLOC-RN-02', 'HC-BLOC', 250, 186),
    ('HC-BLOC-RN-03', 'HC-BLOC', 250, 187),
    ('HC-BLOC-RN-04', 'HC-BLOC', 250, 188),
    ('HC-BLOC-RN-05', 'HC-BLOC', 250, 189),
    ('HC-BLOC-RN-06', 'HC-BLOC', 250, 190),
    ('HC-BLOC-RN-07', 'HC-BLOC', 250, 191),
    ('HC-BLOC-RN-08', 'HC-BLOC', 250, 192),
    ('HC-BLOC-RN-09', 'HC-BLOC', 250, 193),
    ('HC-BLOC-RN-10', 'HC-BLOC', 250, 194),
    ('HC-BLOC-RN-11', 'HC-BLOC', 250, 195),
    ('HC-BLOC-RN-12', 'HC-BLOC', 250, 196),
    ('HC-REA-RN-01', 'HC-ICU-CERT', 250, 197),
    ('HC-REA-RN-02', 'HC-ICU-CERT', 250, 198),
    ('HC-REA-RN-03', 'HC-ICU-CERT', 250, 199),
    ('HC-REA-RN-04', 'HC-ICU-CERT', 250, 200),
    ('HC-REA-RN-05', 'HC-ICU-CERT', 250, 201),
    ('HC-REA-RN-06', 'HC-ICU-CERT', 250, 202),
    ('HC-REA-RN-07', 'HC-ICU-CERT', 250, 203),
    ('HC-REA-RN-08', 'HC-ICU-CERT', 250, 204),
    ('HC-REA-RN-09', 'HC-ICU-CERT', 250, 205),
    ('HC-REA-RN-10', 'HC-ICU-CERT', 250, 206),
    ('HC-REA-RN-11', 'HC-ICU-CERT', 250, 207),
    ('HC-REA-RN-12', 'HC-ICU-CERT', 250, 208),
    ('HC-RADIO-TECH-01', 'HC-RADIOPROT', 250, 245),
    ('HC-RADIO-TECH-02', 'HC-RADIOPROT', 250, 246),
    ('HC-RADIO-TECH-03', 'HC-RADIOPROT', 250, 247),
    ('HC-RADIO-TECH-04', 'HC-RADIOPROT', 250, 248),
    ('HC-RADIO-TECH-05', 'HC-RADIOPROT', 250, 249),
    ('HC-RADIO-TECH-06', 'HC-RADIOPROT', 250, 250)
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
    ('HC-URG-MD-01', 1, 35, 48, 55),
    ('HC-URG-MD-02', 1, 35, 48, 55),
    ('HC-URG-MD-03', 1, 35, 48, 55),
    ('HC-URG-MD-04', 1, 35, 48, 55),
    ('HC-URG-MD-05', 1, 35, 48, 55),
    ('HC-URG-MD-06', 1, 35, 48, 55),
    ('HC-URG-MD-07', 1, 35, 48, 55),
    ('HC-URG-MD-08', 1, 35, 48, 55),
    ('HC-CARD-MD-01', 1, 35, 48, 58),
    ('HC-CARD-MD-02', 1, 35, 48, 58),
    ('HC-CARD-MD-03', 1, 35, 48, 58),
    ('HC-CHIR-MD-01', 1, 35, 48, 62),
    ('HC-CHIR-MD-02', 1, 35, 48, 62),
    ('HC-CHIR-MD-03', 1, 35, 48, 62),
    ('HC-CHIR-MD-04', 1, 35, 48, 62),
    ('HC-CHIR-MD-05', 1, 35, 48, 62),
    ('HC-ANES-MD-01', 1, 35, 48, 60),
    ('HC-ANES-MD-02', 1, 35, 48, 60),
    ('HC-ANES-MD-03', 1, 35, 48, 60),
    ('HC-ANES-MD-04', 1, 35, 48, 60),
    ('HC-ANES-MD-05', 1, 35, 48, 60),
    ('HC-RADIO-MD-01', 1, 35, 48, 58),
    ('HC-RADIO-MD-02', 1, 35, 48, 58),
    ('HC-RADIO-MD-03', 1, 35, 48, 58),
    ('HC-RADIO-MD-04', 1, 35, 48, 58),
    ('HC-RADIO-MD-05', 1, 35, 48, 58),
    ('HC-PEDIA-MD-01', 1, 35, 48, 52),
    ('HC-PEDIA-MD-02', 1, 35, 48, 52),
    ('HC-PEDIA-MD-03', 1, 35, 48, 52),
    ('HC-PEDIA-MD-04', 1, 35, 48, 52),
    ('HC-PEDIA-MD-05', 1, 35, 48, 52),
    ('HC-GEN-MD-01', 1, 35, 48, 48),
    ('HC-GEN-MD-02', 1, 35, 48, 48),
    ('HC-GEN-MD-03', 1, 35, 48, 48),
    ('HC-REA-MD-01', 1, 35, 48, 60),
    ('HC-REA-MD-02', 1, 35, 48, 60),
    ('HC-REA-MD-03', 1, 35, 48, 60),
    ('HC-REA-MD-04', 1, 35, 48, 60),
    ('HC-REA-MD-05', 1, 35, 48, 60),
    ('HC-REA-MD-06', 1, 35, 48, 60),
    ('HC-GYN-MD-01', 1, 35, 48, 56),
    ('HC-GYN-MD-02', 1, 35, 48, 56),
    ('HC-GYN-MD-03', 1, 35, 48, 56),
    ('HC-GYN-MD-04', 1, 35, 48, 56),
    ('HC-URG-RN-01', 1, 35, 48, 26),
    ('HC-URG-RN-02', 1, 35, 48, 26),
    ('HC-URG-RN-03', 1, 35, 48, 26),
    ('HC-URG-RN-04', 1, 35, 48, 26),
    ('HC-URG-RN-05', 1, 35, 48, 26),
    ('HC-URG-RN-06', 1, 35, 48, 26),
    ('HC-URG-RN-07', 1, 35, 48, 26),
    ('HC-URG-RN-08', 1, 35, 48, 26),
    ('HC-URG-RN-09', 1, 35, 48, 26),
    ('HC-URG-RN-10', 1, 35, 48, 26),
    ('HC-URG-RN-11', 1, 35, 48, 26),
    ('HC-URG-RN-12', 1, 35, 48, 26),
    ('HC-URG-RN-13', 1, 35, 48, 26),
    ('HC-URG-RN-14', 1, 35, 48, 26),
    ('HC-TRIAGE-RN-01', 1, 35, 48, 27),
    ('HC-TRIAGE-RN-02', 1, 35, 48, 27),
    ('HC-TRIAGE-RN-03', 1, 35, 48, 27),
    ('HC-TRIAGE-RN-04', 1, 35, 48, 27),
    ('HC-TRIAGE-RN-05', 1, 35, 48, 27),
    ('HC-TRIAGE-RN-06', 1, 35, 48, 27),
    ('HC-BLOC-RN-01', 1, 35, 48, 28),
    ('HC-BLOC-RN-02', 1, 35, 48, 28),
    ('HC-BLOC-RN-03', 1, 35, 48, 28),
    ('HC-BLOC-RN-04', 1, 35, 48, 28),
    ('HC-BLOC-RN-05', 1, 35, 48, 28),
    ('HC-BLOC-RN-06', 1, 35, 48, 28),
    ('HC-BLOC-RN-07', 1, 35, 48, 28),
    ('HC-BLOC-RN-08', 1, 35, 48, 28),
    ('HC-BLOC-RN-09', 1, 35, 48, 28),
    ('HC-BLOC-RN-10', 1, 35, 48, 28),
    ('HC-BLOC-RN-11', 1, 35, 48, 28),
    ('HC-BLOC-RN-12', 1, 35, 48, 28),
    ('HC-REA-RN-01', 1, 35, 48, 29),
    ('HC-REA-RN-02', 1, 35, 48, 29),
    ('HC-REA-RN-03', 1, 35, 48, 29),
    ('HC-REA-RN-04', 1, 35, 48, 29),
    ('HC-REA-RN-05', 1, 35, 48, 29),
    ('HC-REA-RN-06', 1, 35, 48, 29),
    ('HC-REA-RN-07', 1, 35, 48, 29),
    ('HC-REA-RN-08', 1, 35, 48, 29),
    ('HC-REA-RN-09', 1, 35, 48, 29),
    ('HC-REA-RN-10', 1, 35, 48, 29),
    ('HC-REA-RN-11', 1, 35, 48, 29),
    ('HC-REA-RN-12', 1, 35, 48, 29),
    ('HC-WARD-RN-01', 1, 35, 48, 25),
    ('HC-WARD-RN-02', 1, 35, 48, 25),
    ('HC-WARD-RN-03', 1, 35, 48, 25),
    ('HC-WARD-RN-04', 1, 35, 48, 25),
    ('HC-WARD-RN-05', 1, 35, 48, 25),
    ('HC-WARD-RN-06', 1, 35, 48, 25),
    ('HC-WARD-RN-07', 1, 35, 48, 25),
    ('HC-WARD-RN-08', 1, 35, 48, 25),
    ('HC-WARD-RN-09', 1, 35, 48, 25),
    ('HC-WARD-RN-10', 1, 35, 48, 25),
    ('HC-WARD-RN-11', 1, 35, 48, 25),
    ('HC-WARD-RN-12', 1, 35, 48, 25),
    ('HC-WARD-RN-13', 1, 35, 48, 25),
    ('HC-WARD-RN-14', 1, 35, 48, 25),
    ('HC-AIDE-01', 1, 35, 48, 19),
    ('HC-AIDE-02', 1, 35, 48, 19),
    ('HC-AIDE-03', 1, 35, 48, 19),
    ('HC-AIDE-04', 1, 35, 48, 19),
    ('HC-AIDE-05', 1, 35, 48, 19),
    ('HC-AIDE-06', 1, 35, 48, 19),
    ('HC-AIDE-07', 1, 35, 48, 19),
    ('HC-AIDE-08', 1, 35, 48, 19),
    ('HC-AIDE-09', 1, 35, 48, 19),
    ('HC-AIDE-10', 1, 35, 48, 19),
    ('HC-AIDE-11', 1, 35, 48, 19),
    ('HC-AIDE-12', 1, 35, 48, 19),
    ('HC-AIDE-13', 1, 35, 48, 19),
    ('HC-AIDE-14', 1, 35, 48, 19),
    ('HC-AIDE-15', 1, 35, 48, 19),
    ('HC-AIDE-16', 1, 35, 48, 19),
    ('HC-AIDE-17', 1, 35, 48, 19),
    ('HC-AIDE-18', 1, 35, 48, 19),
    ('HC-AIDE-19', 1, 35, 48, 19),
    ('HC-AIDE-20', 1, 35, 48, 19),
    ('HC-AIDE-21', 1, 35, 48, 19),
    ('HC-AIDE-22', 1, 35, 48, 19),
    ('HC-RADIO-TECH-01', 1, 35, 48, 27),
    ('HC-RADIO-TECH-02', 1, 35, 48, 27),
    ('HC-RADIO-TECH-03', 1, 35, 48, 27),
    ('HC-RADIO-TECH-04', 1, 35, 48, 27),
    ('HC-RADIO-TECH-05', 1, 35, 48, 27),
    ('HC-RADIO-TECH-06', 1, 35, 48, 27),
    ('HC-LAB-TECH-01', 1, 35, 48, 26),
    ('HC-LAB-TECH-02', 1, 35, 48, 26),
    ('HC-LAB-TECH-03', 1, 35, 48, 26),
    ('HC-LAB-TECH-04', 1, 35, 48, 26),
    ('HC-BIOMED-01', 1, 35, 48, 30),
    ('HC-BIOMED-02', 1, 35, 48, 30),
    ('HC-ADMIN-01', 1, 35, 48, 21),
    ('HC-ADMIN-02', 1, 35, 48, 21),
    ('HC-ADMIN-03', 1, 35, 48, 21),
    ('HC-ADMIN-04', 1, 35, 48, 21),
    ('HC-ADMIN-05', 1, 35, 48, 21),
    ('HC-ADMIN-06', 1, 35, 48, 21),
    ('HC-ADMIN-07', 1, 35, 48, 21),
    ('HC-ADMIN-08', 1, 35, 48, 21),
    ('HC-ADMIN-09', 1, 35, 48, 21),
    ('HC-ADMIN-10', 1, 35, 48, 21)
) AS contract(employee_code, fte, min_hours, max_hours, hourly_rate)
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = contract.employee_code
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'HC-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_employee_contract existing
    WHERE existing.tenant = 'super-tenant' AND existing.employee_id = employee.id
);

INSERT INTO "plan-workforce".t_team
    (id, tenant, code, name, site_id, manager_id, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".team_sequence'), 'super-tenant', team.code, team.name, site.id, manager.id, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-URG', 'Urgences', 'HC-URG-MD-01'),
    ('HC-CARD', 'Cardiologie', 'HC-CARD-MD-01'),
    ('HC-CHIR', 'Chirurgie et bloc', 'HC-CHIR-MD-01'),
    ('HC-REA', 'Réanimation et anesthésie', 'HC-ANES-MD-01'),
    ('HC-RAD', 'Radiologie', 'HC-RADIO-MD-01'),
    ('HC-PED', 'Pédiatrie', 'HC-PEDIA-MD-01'),
    ('HC-MEDG', 'Médecine générale et hospitalisation', 'HC-GEN-MD-01'),
    ('HC-MAT', 'Maternité', 'HC-GYN-MD-01'),
    ('HC-LAB', 'Laboratoire et biomédical', 'HC-LAB-TECH-01'),
    ('HC-ADM', 'Administration et accueil', 'HC-ADMIN-01')
) AS team(code, name, manager_code)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
JOIN "plan-workforce".t_employee manager ON manager.tenant = 'super-tenant' AND manager.code = team.manager_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_team existing WHERE existing.tenant = 'super-tenant' AND existing.code = team.code
);

INSERT INTO "plan-workforce".t_team_member (team_id, employee_id, start_date, end_date, order_index)
SELECT team.id, employee.id, CURRENT_DATE - 365, NULL, member.order_index
FROM (VALUES
    ('HC-URG', 'HC-URG-MD-01', 0),
    ('HC-URG', 'HC-URG-MD-02', 1),
    ('HC-URG', 'HC-URG-MD-03', 2),
    ('HC-URG', 'HC-URG-MD-04', 3),
    ('HC-URG', 'HC-URG-MD-05', 4),
    ('HC-URG', 'HC-URG-MD-06', 5),
    ('HC-URG', 'HC-URG-MD-07', 6),
    ('HC-URG', 'HC-URG-MD-08', 7),
    ('HC-CARD', 'HC-CARD-MD-01', 0),
    ('HC-CARD', 'HC-CARD-MD-02', 1),
    ('HC-CARD', 'HC-CARD-MD-03', 2),
    ('HC-CHIR', 'HC-CHIR-MD-01', 0),
    ('HC-CHIR', 'HC-CHIR-MD-02', 1),
    ('HC-CHIR', 'HC-CHIR-MD-03', 2),
    ('HC-CHIR', 'HC-CHIR-MD-04', 3),
    ('HC-CHIR', 'HC-CHIR-MD-05', 4),
    ('HC-REA', 'HC-ANES-MD-01', 0),
    ('HC-REA', 'HC-ANES-MD-02', 1),
    ('HC-REA', 'HC-ANES-MD-03', 2),
    ('HC-REA', 'HC-ANES-MD-04', 3),
    ('HC-REA', 'HC-ANES-MD-05', 4),
    ('HC-RAD', 'HC-RADIO-MD-01', 0),
    ('HC-RAD', 'HC-RADIO-MD-02', 1),
    ('HC-RAD', 'HC-RADIO-MD-03', 2),
    ('HC-RAD', 'HC-RADIO-MD-04', 3),
    ('HC-RAD', 'HC-RADIO-MD-05', 4),
    ('HC-PED', 'HC-PEDIA-MD-01', 0),
    ('HC-PED', 'HC-PEDIA-MD-02', 1),
    ('HC-PED', 'HC-PEDIA-MD-03', 2),
    ('HC-PED', 'HC-PEDIA-MD-04', 3),
    ('HC-PED', 'HC-PEDIA-MD-05', 4),
    ('HC-MEDG', 'HC-GEN-MD-01', 0),
    ('HC-MEDG', 'HC-GEN-MD-02', 1),
    ('HC-MEDG', 'HC-GEN-MD-03', 2),
    ('HC-REA', 'HC-REA-MD-01', 5),
    ('HC-REA', 'HC-REA-MD-02', 6),
    ('HC-REA', 'HC-REA-MD-03', 7),
    ('HC-REA', 'HC-REA-MD-04', 8),
    ('HC-REA', 'HC-REA-MD-05', 9),
    ('HC-REA', 'HC-REA-MD-06', 10),
    ('HC-MAT', 'HC-GYN-MD-01', 0),
    ('HC-MAT', 'HC-GYN-MD-02', 1),
    ('HC-MAT', 'HC-GYN-MD-03', 2),
    ('HC-MAT', 'HC-GYN-MD-04', 3),
    ('HC-URG', 'HC-URG-RN-01', 8),
    ('HC-URG', 'HC-URG-RN-02', 9),
    ('HC-URG', 'HC-URG-RN-03', 10),
    ('HC-URG', 'HC-URG-RN-04', 11),
    ('HC-URG', 'HC-URG-RN-05', 12),
    ('HC-URG', 'HC-URG-RN-06', 13),
    ('HC-URG', 'HC-URG-RN-07', 14),
    ('HC-URG', 'HC-URG-RN-08', 15),
    ('HC-URG', 'HC-URG-RN-09', 16),
    ('HC-URG', 'HC-URG-RN-10', 17),
    ('HC-URG', 'HC-URG-RN-11', 18),
    ('HC-URG', 'HC-URG-RN-12', 19),
    ('HC-URG', 'HC-URG-RN-13', 20),
    ('HC-URG', 'HC-URG-RN-14', 21),
    ('HC-URG', 'HC-TRIAGE-RN-01', 22),
    ('HC-URG', 'HC-TRIAGE-RN-02', 23),
    ('HC-URG', 'HC-TRIAGE-RN-03', 24),
    ('HC-URG', 'HC-TRIAGE-RN-04', 25),
    ('HC-URG', 'HC-TRIAGE-RN-05', 26),
    ('HC-URG', 'HC-TRIAGE-RN-06', 27),
    ('HC-CHIR', 'HC-BLOC-RN-01', 5),
    ('HC-CHIR', 'HC-BLOC-RN-02', 6),
    ('HC-CHIR', 'HC-BLOC-RN-03', 7),
    ('HC-CHIR', 'HC-BLOC-RN-04', 8),
    ('HC-CHIR', 'HC-BLOC-RN-05', 9),
    ('HC-CHIR', 'HC-BLOC-RN-06', 10),
    ('HC-CHIR', 'HC-BLOC-RN-07', 11),
    ('HC-CHIR', 'HC-BLOC-RN-08', 12),
    ('HC-CHIR', 'HC-BLOC-RN-09', 13),
    ('HC-CHIR', 'HC-BLOC-RN-10', 14),
    ('HC-CHIR', 'HC-BLOC-RN-11', 15),
    ('HC-CHIR', 'HC-BLOC-RN-12', 16),
    ('HC-REA', 'HC-REA-RN-01', 11),
    ('HC-REA', 'HC-REA-RN-02', 12),
    ('HC-REA', 'HC-REA-RN-03', 13),
    ('HC-REA', 'HC-REA-RN-04', 14),
    ('HC-REA', 'HC-REA-RN-05', 15),
    ('HC-REA', 'HC-REA-RN-06', 16),
    ('HC-REA', 'HC-REA-RN-07', 17),
    ('HC-REA', 'HC-REA-RN-08', 18),
    ('HC-REA', 'HC-REA-RN-09', 19),
    ('HC-REA', 'HC-REA-RN-10', 20),
    ('HC-REA', 'HC-REA-RN-11', 21),
    ('HC-REA', 'HC-REA-RN-12', 22),
    ('HC-MEDG', 'HC-WARD-RN-01', 3),
    ('HC-MEDG', 'HC-WARD-RN-02', 4),
    ('HC-MEDG', 'HC-WARD-RN-03', 5),
    ('HC-MEDG', 'HC-WARD-RN-04', 6),
    ('HC-MEDG', 'HC-WARD-RN-05', 7),
    ('HC-MEDG', 'HC-WARD-RN-06', 8),
    ('HC-MEDG', 'HC-WARD-RN-07', 9),
    ('HC-MEDG', 'HC-WARD-RN-08', 10),
    ('HC-MEDG', 'HC-WARD-RN-09', 11),
    ('HC-MEDG', 'HC-WARD-RN-10', 12),
    ('HC-MEDG', 'HC-WARD-RN-11', 13),
    ('HC-MEDG', 'HC-WARD-RN-12', 14),
    ('HC-MEDG', 'HC-WARD-RN-13', 15),
    ('HC-MEDG', 'HC-WARD-RN-14', 16),
    ('HC-MEDG', 'HC-AIDE-01', 17),
    ('HC-MEDG', 'HC-AIDE-02', 18),
    ('HC-MEDG', 'HC-AIDE-03', 19),
    ('HC-MEDG', 'HC-AIDE-04', 20),
    ('HC-MEDG', 'HC-AIDE-05', 21),
    ('HC-MEDG', 'HC-AIDE-06', 22),
    ('HC-MEDG', 'HC-AIDE-07', 23),
    ('HC-MEDG', 'HC-AIDE-08', 24),
    ('HC-MEDG', 'HC-AIDE-09', 25),
    ('HC-MEDG', 'HC-AIDE-10', 26),
    ('HC-MEDG', 'HC-AIDE-11', 27),
    ('HC-MEDG', 'HC-AIDE-12', 28),
    ('HC-MEDG', 'HC-AIDE-13', 29),
    ('HC-MEDG', 'HC-AIDE-14', 30),
    ('HC-MEDG', 'HC-AIDE-15', 31),
    ('HC-MEDG', 'HC-AIDE-16', 32),
    ('HC-MEDG', 'HC-AIDE-17', 33),
    ('HC-MEDG', 'HC-AIDE-18', 34),
    ('HC-MEDG', 'HC-AIDE-19', 35),
    ('HC-MEDG', 'HC-AIDE-20', 36),
    ('HC-MEDG', 'HC-AIDE-21', 37),
    ('HC-MEDG', 'HC-AIDE-22', 38),
    ('HC-RAD', 'HC-RADIO-TECH-01', 5),
    ('HC-RAD', 'HC-RADIO-TECH-02', 6),
    ('HC-RAD', 'HC-RADIO-TECH-03', 7),
    ('HC-RAD', 'HC-RADIO-TECH-04', 8),
    ('HC-RAD', 'HC-RADIO-TECH-05', 9),
    ('HC-RAD', 'HC-RADIO-TECH-06', 10),
    ('HC-LAB', 'HC-LAB-TECH-01', 0),
    ('HC-LAB', 'HC-LAB-TECH-02', 1),
    ('HC-LAB', 'HC-LAB-TECH-03', 2),
    ('HC-LAB', 'HC-LAB-TECH-04', 3),
    ('HC-LAB', 'HC-BIOMED-01', 4),
    ('HC-LAB', 'HC-BIOMED-02', 5),
    ('HC-ADM', 'HC-ADMIN-01', 0),
    ('HC-ADM', 'HC-ADMIN-02', 1),
    ('HC-ADM', 'HC-ADMIN-03', 2),
    ('HC-ADM', 'HC-ADMIN-04', 3),
    ('HC-ADM', 'HC-ADMIN-05', 4),
    ('HC-ADM', 'HC-ADMIN-06', 5),
    ('HC-ADM', 'HC-ADMIN-07', 6),
    ('HC-ADM', 'HC-ADMIN-08', 7),
    ('HC-ADM', 'HC-ADMIN-09', 8),
    ('HC-ADM', 'HC-ADMIN-10', 9)
) AS member(team_code, employee_code, order_index)
JOIN "plan-workforce".t_team team ON team.tenant = 'super-tenant' AND team.code = member.team_code
JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = member.employee_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_team_member existing
    WHERE existing.team_id = team.id AND existing.employee_id = employee.id
);

INSERT INTO "plan-workforce".t_position (id, tenant, code, name, site_id, color, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".position_sequence'), 'super-tenant', pos.code, pos.name, site.id, pos.color, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-POS-URG-MD', 'Médecin urgentiste', '#d62728'),
    ('HC-POS-TRIAGE', 'Infirmier de triage', '#ff7f0e'),
    ('HC-POS-URG-RN', 'Infirmier des urgences', '#e377c2'),
    ('HC-POS-ICU-MD', 'Réanimateur', '#9467bd'),
    ('HC-POS-ANESTH', 'Anesthésiste', '#8c564b'),
    ('HC-POS-SURGEON', 'Chirurgien', '#1f77b4'),
    ('HC-POS-CARDIO', 'Cardiologue', '#17becf'),
    ('HC-POS-RADIO-MD', 'Radiologue', '#7f7f7f'),
    ('HC-POS-PEDIA', 'Pédiatre', '#2ca02c'),
    ('HC-POS-GENMED', 'Médecin généraliste', '#bcbd22'),
    ('HC-POS-OBSTET', 'Gynécologue-obstétricien', '#ff9896'),
    ('HC-POS-WARD-RN', 'Infirmier d’hospitalisation', '#98df8a'),
    ('HC-POS-AIDE', 'Aide-soignant', '#aec7e8'),
    ('HC-POS-BIOMED', 'Technicien biomédical', '#c5b0d5'),
    ('HC-POS-ADMIN', 'Agent d’accueil et d’admission', '#c49c94')
) AS pos(code, name, color)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_position existing WHERE existing.tenant = 'super-tenant' AND existing.code = pos.code
);

INSERT INTO "plan-workforce".t_position_skill (position_id, skill_id)
SELECT pos.id, skill.id
FROM (VALUES
    ('HC-POS-URG-MD', 'HC-EMERG'),
    ('HC-POS-TRIAGE', 'HC-TRIAGE'),
    ('HC-POS-URG-RN', 'HC-CARE'),
    ('HC-POS-ICU-MD', 'HC-ICU'),
    ('HC-POS-ANESTH', 'HC-ANESTH'),
    ('HC-POS-SURGEON', 'HC-SURGERY'),
    ('HC-POS-CARDIO', 'HC-CARDIO'),
    ('HC-POS-RADIO-MD', 'HC-RADIO'),
    ('HC-POS-PEDIA', 'HC-PEDIA'),
    ('HC-POS-GENMED', 'HC-GENMED'),
    ('HC-POS-OBSTET', 'HC-OBSTET'),
    ('HC-POS-WARD-RN', 'HC-CARE'),
    ('HC-POS-AIDE', 'HC-AIDE'),
    ('HC-POS-BIOMED', 'HC-BIOMED'),
    ('HC-POS-ADMIN', 'HC-ADMIN')
) AS link(position_code, skill_code)
JOIN "plan-workforce".t_position pos ON pos.tenant = 'super-tenant' AND pos.code = link.position_code
JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = link.skill_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_position_skill existing WHERE existing.position_id = pos.id AND existing.skill_id = skill.id
);

INSERT INTO "plan-workforce".t_coverage_requirement
    (id, tenant, site_id, position_id, shift_template_id, day_type, start_date, end_date, minimum_count, target_count, maximum_count, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".coverage_requirement_sequence'), 'super-tenant', site.id, pos.id, shift.id, need.day_type, week.week_start, week.week_start + 13,
       need.minimum_count, need.target_count, need.maximum_count, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('HC-POS-URG-MD', 'Matin', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-URG-MD', 'Après-midi', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-URG-MD', 'Nuit', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-TRIAGE', 'Matin', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-TRIAGE', 'Après-midi', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-TRIAGE', 'Nuit', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-URG-RN', 'Matin', 'EVERY_DAY', 3, 4, 5),
    ('HC-POS-URG-RN', 'Après-midi', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-URG-RN', 'Nuit', 'EVERY_DAY', 2, 3, 3),
    ('HC-POS-ICU-MD', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-ICU-MD', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-ICU-MD', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-ANESTH', 'Matin', 'WEEKDAY', 1, 2, 2),
    ('HC-POS-ANESTH', 'Après-midi', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-ANESTH', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-SURGEON', 'Matin', 'WEEKDAY', 1, 2, 3),
    ('HC-POS-SURGEON', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-CARDIO', 'Matin', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-CARDIO', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-RADIO-MD', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-RADIO-MD', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-RADIO-MD', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-PEDIA', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-PEDIA', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-PEDIA', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-GENMED', 'Matin', 'WEEKDAY', 1, 2, 2),
    ('HC-POS-GENMED', 'Après-midi', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-OBSTET', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-OBSTET', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-WARD-RN', 'Matin', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-WARD-RN', 'Après-midi', 'EVERY_DAY', 2, 3, 3),
    ('HC-POS-WARD-RN', 'Nuit', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-AIDE', 'Matin', 'EVERY_DAY', 3, 4, 5),
    ('HC-POS-AIDE', 'Après-midi', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-AIDE', 'Nuit', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-BIOMED', 'Matin', 'WEEKDAY', 1, 1, 1),
    ('HC-POS-ADMIN', 'Matin', 'EVERY_DAY', 2, 3, 4),
    ('HC-POS-ADMIN', 'Après-midi', 'EVERY_DAY', 2, 2, 3)
) AS need(position_code, shift_name, day_type, minimum_count, target_count, maximum_count)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
JOIN "plan-workforce".t_position pos ON pos.tenant = 'super-tenant' AND pos.code = need.position_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = need.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_coverage_requirement existing
    WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.position_id = pos.id
      AND existing.shift_template_id = shift.id AND existing.day_type = need.day_type AND existing.start_date = week.week_start
);

INSERT INTO "plan-workforce".t_coverage_skill_need (coverage_requirement_id, skill_id, minimum_skill_level)
SELECT requirement.id, skill.id, 2
FROM (VALUES
    ('HC-POS-URG-MD', 'Matin', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-URG-MD', 'Après-midi', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-URG-MD', 'Nuit', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-TRIAGE', 'Matin', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-TRIAGE', 'Après-midi', 'EVERY_DAY', 1, 2, 3),
    ('HC-POS-TRIAGE', 'Nuit', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-URG-RN', 'Matin', 'EVERY_DAY', 3, 4, 5),
    ('HC-POS-URG-RN', 'Après-midi', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-URG-RN', 'Nuit', 'EVERY_DAY', 2, 3, 3),
    ('HC-POS-ICU-MD', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-ICU-MD', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-ICU-MD', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-ANESTH', 'Matin', 'WEEKDAY', 1, 2, 2),
    ('HC-POS-ANESTH', 'Après-midi', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-ANESTH', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-SURGEON', 'Matin', 'WEEKDAY', 1, 2, 3),
    ('HC-POS-SURGEON', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-CARDIO', 'Matin', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-CARDIO', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-RADIO-MD', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-RADIO-MD', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-RADIO-MD', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-PEDIA', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-PEDIA', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-PEDIA', 'Nuit', 'EVERY_DAY', 1, 1, 1),
    ('HC-POS-GENMED', 'Matin', 'WEEKDAY', 1, 2, 2),
    ('HC-POS-GENMED', 'Après-midi', 'WEEKDAY', 1, 1, 2),
    ('HC-POS-OBSTET', 'Matin', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-OBSTET', 'Après-midi', 'EVERY_DAY', 1, 1, 2),
    ('HC-POS-WARD-RN', 'Matin', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-WARD-RN', 'Après-midi', 'EVERY_DAY', 2, 3, 3),
    ('HC-POS-WARD-RN', 'Nuit', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-AIDE', 'Matin', 'EVERY_DAY', 3, 4, 5),
    ('HC-POS-AIDE', 'Après-midi', 'EVERY_DAY', 3, 3, 4),
    ('HC-POS-AIDE', 'Nuit', 'EVERY_DAY', 2, 2, 3),
    ('HC-POS-BIOMED', 'Matin', 'WEEKDAY', 1, 1, 1),
    ('HC-POS-ADMIN', 'Matin', 'EVERY_DAY', 2, 3, 4),
    ('HC-POS-ADMIN', 'Après-midi', 'EVERY_DAY', 2, 2, 3)
) AS need(position_code, shift_name, day_type, minimum_count, target_count, maximum_count)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
JOIN "plan-workforce".t_position pos ON pos.tenant = 'super-tenant' AND pos.code = need.position_code
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = need.shift_name
JOIN "plan-workforce".t_coverage_requirement requirement ON requirement.tenant = 'super-tenant' AND requirement.site_id = site.id AND requirement.position_id = pos.id
     AND requirement.shift_template_id = shift.id AND requirement.day_type = need.day_type AND requirement.start_date = week.week_start
JOIN "plan-workforce".t_position_skill position_skill ON position_skill.position_id = pos.id
JOIN "plan-workforce".t_skill skill ON skill.id = position_skill.skill_id
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_coverage_skill_need existing WHERE existing.coverage_requirement_id = requirement.id AND existing.skill_id = skill.id
);

INSERT INTO "plan-workforce".t_machine
    (id, tenant, code, name, category, site_id, capacity, hourly_rate, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_sequence'), 'super-tenant', machine.code, machine.name, machine.category, site.id, machine.capacity, machine.hourly_rate, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('SCAN-01', 'Scanner', 'IMAGERIE', 1, 150),
    ('IRM-01', 'IRM', 'IMAGERIE', 1, 200),
    ('ECHO-01', 'Échographe', 'IMAGERIE', 1, 60),
    ('LAB-AUTO-01', 'Automate de laboratoire', 'LABORATOIRE', 1, 80),
    ('OR-01', 'Salle opératoire 1', 'BLOC', 1, 300),
    ('OR-02', 'Salle opératoire 2', 'BLOC', 1, 300),
    ('ICU-UNIT', 'Unité de soins intensifs', 'REANIMATION', 10, 250),
    ('ER-SHOCK', 'Salle de déchocage', 'URGENCES', 1, 180)
) AS machine(code, name, category, capacity, hourly_rate)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_machine existing WHERE existing.tenant = 'super-tenant' AND existing.code = machine.code
);

CREATE TEMPORARY TABLE tmp_machine_need (
    machine_code varchar NOT NULL, shift_name varchar NOT NULL, operators integer NOT NULL,
    skill_code varchar NOT NULL, min_level integer NOT NULL, qualification_code varchar
) ON COMMIT DROP;

INSERT INTO tmp_machine_need VALUES
    ('SCAN-01', 'Matin', 1, 'HC-RADIO', 2, 'HC-RADIOPROT'),
    ('SCAN-01', 'Après-midi', 1, 'HC-RADIO', 2, 'HC-RADIOPROT'),
    ('SCAN-01', 'Nuit', 1, 'HC-RADIO', 2, 'HC-RADIOPROT'),
    ('IRM-01', 'Matin', 1, 'HC-RADIO', 2, 'HC-RADIOPROT'),
    ('IRM-01', 'Après-midi', 1, 'HC-RADIO', 2, 'HC-RADIOPROT'),
    ('ECHO-01', 'Matin', 1, 'HC-ECHO', 2, NULL),
    ('ECHO-01', 'Après-midi', 1, 'HC-ECHO', 2, NULL),
    ('LAB-AUTO-01', 'Matin', 1, 'HC-LAB', 2, NULL),
    ('LAB-AUTO-01', 'Après-midi', 1, 'HC-LAB', 2, NULL),
    ('LAB-AUTO-01', 'Nuit', 1, 'HC-LAB', 2, NULL),
    ('OR-01', 'Matin', 2, 'HC-POSTOP', 2, 'HC-BLOC'),
    ('OR-01', 'Après-midi', 2, 'HC-POSTOP', 2, 'HC-BLOC'),
    ('OR-01', 'Nuit', 2, 'HC-POSTOP', 2, 'HC-BLOC'),
    ('OR-02', 'Matin', 2, 'HC-POSTOP', 2, 'HC-BLOC'),
    ('OR-02', 'Après-midi', 2, 'HC-POSTOP', 2, 'HC-BLOC'),
    ('ICU-UNIT', 'Matin', 3, 'HC-INTENSIVE', 2, 'HC-ICU-CERT'),
    ('ICU-UNIT', 'Après-midi', 3, 'HC-INTENSIVE', 2, 'HC-ICU-CERT'),
    ('ICU-UNIT', 'Nuit', 3, 'HC-INTENSIVE', 2, 'HC-ICU-CERT'),
    ('ER-SHOCK', 'Matin', 2, 'HC-CARE', 3, 'HC-ACLS'),
    ('ER-SHOCK', 'Après-midi', 2, 'HC-CARE', 3, 'HC-ACLS'),
    ('ER-SHOCK', 'Nuit', 2, 'HC-CARE', 3, 'HC-ACLS');

INSERT INTO "plan-workforce".t_machine_shift_requirement
    (id, tenant, machine_id, shift_template_id, day_type, start_date, end_date, operator_count, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-workforce".machine_shift_requirement_sequence'), 'super-tenant', machine.id, shift.id, 'WEEKDAY', week.week_start, week.week_start + 13,
       need.operators, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_machine_need need
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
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
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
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
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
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
    ('IRM-01', 2, TIME '14:00', 4, 'MAINTENANCE', 'Maintenance préventive de l’IRM'),
    ('OR-01', 5, TIME '06:00', 6, 'MAINTENANCE', 'Désinfection et contrôle de la salle opératoire 1')
) AS stop(machine_code, day_offset, start_time, duration_hours, unavailability_type, comment)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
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
    ('HC-URG-MD-03', 1, TIME '06:00', 3, 'Congé annuel'),
    ('HC-URG-RN-05', 2, TIME '06:00', 2, 'Absence maladie'),
    ('HC-REA-RN-04', 3, TIME '22:00', 1, 'Formation'),
    ('HC-WARD-RN-07', 7, TIME '06:00', 5, 'Congé annuel'),
    ('HC-AIDE-09', 8, TIME '14:00', 3, 'Congé annuel'),
    ('HC-RADIO-MD-02', 4, TIME '06:00', 2, 'Congrès médical')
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
    ('HC-STAFF', false, true, 14, 180)
) AS plan(prefix, include_production, allow_uncovered, days, max_time_seconds)
CROSS JOIN tmp_week week
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
JOIN "plan-workforce".t_workforce_rule_set rule_set ON rule_set.tenant = 'super-tenant' AND rule_set.code = 'HC-RULES'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-workforce".t_workforce_schedule existing
    WHERE existing.tenant = 'super-tenant' AND existing.code = plan.prefix || '-' || to_char(week.week_start, 'YYYYMMDD')
);

-- ===== Stress test (événements à jouer), décommenter au besoin =====
-- INSERT INTO "plan-workforce".t_workforce_machine_unavailability
--     (id, tenant, machine_id, starts_at, ends_at, unavailability_type, comment, create_date, created_by, update_date, updated_by)
-- SELECT nextval('"plan-workforce".machine_unavailability_sequence'), 'super-tenant', machine.id,
--        week.week_start + stop.day_offset + stop.start_time,
--        week.week_start + stop.day_offset + stop.start_time + stop.duration_hours * INTERVAL '1 hour',
--        stop.unavailability_type, stop.comment, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
-- FROM (VALUES
--     ('SCAN-01', 1, TIME '08:00', 12, 'BREAKDOWN', 'ÉVÉNEMENT - panne du scanner (12 h)')
-- ) AS stop(machine_code, day_offset, start_time, duration_hours, unavailability_type, comment)
-- CROSS JOIN tmp_week week
-- JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'HOSPITAL-CENTER'
-- JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = stop.machine_code
-- WHERE NOT EXISTS (
--     SELECT 1 FROM "plan-workforce".t_workforce_machine_unavailability existing
--     WHERE existing.tenant = 'super-tenant' AND existing.machine_id = machine.id
--       AND existing.starts_at = week.week_start + stop.day_offset + stop.start_time
-- );

-- INSERT INTO "plan-workforce".t_employee_availability_block
--     (id, tenant, employee_id, starts_at, ends_at, kind, mandatory, note, create_date, created_by, update_date, updated_by)
-- SELECT nextval('"plan-workforce".availability_block_sequence'), 'super-tenant', employee.id,
--        week.week_start + absence.day_offset + absence.start_time,
--        week.week_start + absence.day_offset + absence.start_time + absence.duration_days * INTERVAL '1 day',
--        'UNAVAILABLE', true, absence.note, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
-- FROM (VALUES
--     ('HC-REA-MD-01', 1, TIME '06:00', 3, 'ÉVÉNEMENT - réanimateur absent'),
--     ('HC-REA-MD-02', 1, TIME '06:00', 3, 'ÉVÉNEMENT - réanimateur absent'),
--     ('HC-URG-MD-01', 1, TIME '14:00', 2, 'ÉVÉNEMENT - urgentiste absent')
-- ) AS absence(employee_code, day_offset, start_time, duration_days, note)
-- CROSS JOIN tmp_week week
-- JOIN "plan-workforce".t_employee employee ON employee.tenant = 'super-tenant' AND employee.code = absence.employee_code
-- WHERE NOT EXISTS (
--     SELECT 1 FROM "plan-workforce".t_employee_availability_block existing
--     WHERE existing.tenant = 'super-tenant' AND existing.employee_id = employee.id
--       AND existing.starts_at = week.week_start + absence.day_offset + absence.start_time
-- );

SELECT 'HOSPITAL-CENTER' AS site,
       (SELECT count(*) FROM "plan-workforce".t_employee e JOIN "plan-workforce".t_site s ON s.id = e.site_id WHERE s.code = 'HOSPITAL-CENTER') AS professionals,
       (SELECT count(*) FROM "plan-workforce".t_coverage_requirement c JOIN "plan-workforce".t_site s ON s.id = c.site_id WHERE s.code = 'HOSPITAL-CENTER') AS coverage_requirements;

COMMIT;
