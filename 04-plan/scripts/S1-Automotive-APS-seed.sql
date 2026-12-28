-- S1 - Usine automobile AutoFactory : données APS (insertion uniquement).
-- Source : 04-plan/docs/senario/s1-usine automobile.md. Schéma "plan-aps", tenant super-tenant.
-- Prérequis : S1-Automotive-Workforce-seed.sql (site AUTOFACTORY, postes, machines, compétences).
-- 5 projets x 7 chaînes (emboutissage, carrosserie, peinture, mécanique, électrique, montage final, contrôle qualité) = 35 chaînes
-- qui se partagent les machines Workforce ; chaque dépendance de quantité repose sur un flux de composant (panneaux, module électronique) ; dépendances AND (montage final), quantité, temporelle (séchage), qualité (conditionnelle) et inter-projets (P5 sur P2).
-- Taux par poste : cadence journalière, majorée sur la carrosserie et l'assemblage électrique pour absorber les 40 min de changement de série
-- (cadence nette = taux x 440 / 480) : un poste suffit pour tenir la cible du jour, le solveur choisit lequel.
-- Deux bancs de calibration et deux lignes de finition : assez de postes pour que chaque chaîne tourne une fois par jour.
-- Stock initial de panneaux et de modules = une journée, pour démarrer les chaînes aval dès le lundi.
-- La commande S1-CMD-URG-100 est insérée inactive (événement C) : l'activer dans APS pour évaluer son intégration.
-- Livraisons : une livraison de batteries en retard de 48 h et une de calculateurs en retard de 72 h (événements §8 et E).

BEGIN;

SELECT setval('"plan-aps".project_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".project_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_project), 1)), true);
SELECT setval('"plan-aps".production_line_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".production_line_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_production_line), 1)), true);
SELECT setval('"plan-aps".material_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".material_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_material), 1)), true);
SELECT setval('"plan-aps".material_delivery_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".material_delivery_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_material_delivery), 1)), true);
SELECT setval('"plan-aps".setup_matrix_entry_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".setup_matrix_entry_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_aps_setup_matrix_entry), 1)), true);
SELECT setval('"plan-aps".production_order_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".production_order_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_production_order), 1)), true);

-- First Monday after today: every dated row (needs, absences, maintenance, schedules) is relative to it.
CREATE TEMPORARY TABLE tmp_week ON COMMIT DROP AS
SELECT (date_trunc('week', CURRENT_DATE)::date + 7) AS week_start;

DO $precheck$
DECLARE
    v_site_id bigint;
    missing integer;
BEGIN
    SELECT id INTO v_site_id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'AUTOFACTORY';
    IF v_site_id IS NULL THEN
        RAISE EXCEPTION 'Workforce site AUTOFACTORY is missing; run S1-Automotive-Workforce-seed.sql first.';
    END IF;

    SELECT count(*) INTO missing FROM (VALUES ('PRESS-HYD-01'), ('PRESS-MEC-01'), ('PRESS-MEC-02'), ('ROBOT-HANDLING-01'), ('ROBOT-HANDLING-02'), ('RBT-011'), ('RBT-012'), ('RBT-013'), ('RBT-014'), ('QC-DIM-01'), ('QC-DIM-02'), ('PAINT-BOOTH-01'), ('PAINT-BOOTH-02'), ('OVEN-01'), ('OVEN-02'), ('ENGINE-BENCH-01'), ('ENGINE-BENCH-02'), ('LIFT-01'), ('LIFT-02'), ('TRANSMISSION-01'), ('TRANSMISSION-02'), ('WIRING-01'), ('WIRING-02'), ('CALIB-BENCH-01'), ('CALIB-BENCH-02'), ('DIAG-BENCH-01'), ('DIAG-BENCH-02'), ('FINAL-ASSY-01'), ('FINAL-ASSY-02'), ('FINISH-01'), ('FINISH-02'), ('QC-DYN-01'), ('QC-DYN-02'), ('BRAKE-TEST-01'), ('BRAKE-TEST-02'), ('BATTERY-BENCH-01')) AS expected(code)
    WHERE NOT EXISTS (SELECT 1 FROM "plan-workforce".t_machine m WHERE m.tenant = 'super-tenant' AND m.site_id = v_site_id AND m.code = expected.code);
    IF missing <> 0 THEN RAISE EXCEPTION 'APS seed needs 36 Workforce machines of site AUTOFACTORY; % are missing.', missing; END IF;

    SELECT count(*) INTO missing FROM (VALUES ('Matin'), ('Après-midi'), ('Nuit')) AS expected(name)
    WHERE NOT EXISTS (SELECT 1 FROM "plan-workforce".t_shift_template s WHERE s.tenant = 'super-tenant' AND s.site_id = v_site_id AND s.name = expected.name);
    IF missing <> 0 THEN RAISE EXCEPTION 'APS seed needs 3 Workforce shifts of site AUTOFACTORY; % are missing.', missing; END IF;

    SELECT count(*) INTO missing FROM (VALUES ('AF-SUPERVISION')) AS expected(code)
    WHERE NOT EXISTS (SELECT 1 FROM "plan-workforce".t_skill k WHERE k.tenant = 'super-tenant' AND k.code = expected.code);
    IF missing <> 0 THEN RAISE EXCEPTION 'APS seed needs 1 Workforce skills; % are missing.', missing; END IF;
END;
$precheck$;

INSERT INTO "plan-aps".t_project
    (id, tenant, code, name, description, priority, due_date, color, site_id, site_code, site_name,
     active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".project_sequence'), 'super-tenant', project.code, project.name, project.description, project.priority,
       CURRENT_DATE + project.due_days, project.color, site.id, site.code, site.name, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-P1', 'S1 - Véhicule thermique V1', 'Moteur thermique, transmission mécanique, carrosserie standard.', 'HIGH', 30, '#1F77B4'),
    ('S1-P2', 'S1 - Véhicule électrique EV2', 'Batterie haute tension, moteur électrique, contrôles électriques renforcés (priorité très haute dans le scénario).', 'HIGH', 35, '#FF7F0E'),
    ('S1-P3', 'S1 - SUV hybride H3', 'Groupe motopropulseur hybride, calibration électronique particulière.', 'NORMAL', 40, '#2CA02C'),
    ('S1-P4', 'S1 - Véhicule utilitaire U4', 'Structure renforcée, ligne de montage adaptée.', 'HIGH', 45, '#D62728'),
    ('S1-P5', 'S1 - Série spéciale S5', 'Configuration personnalisée, composants spécialisés, contrôle qualité supplémentaire.', 'CRITICAL', 20, '#9467BD')
) AS project(code, name, description, priority, due_days, color)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_project existing WHERE existing.tenant = 'super-tenant' AND existing.code = project.code
);

INSERT INTO "plan-aps".t_production_line
    (id, tenant, code, project_id, site_id, site_code, site_name, name, output_label, unit,
     rate_per_shift, target_quantity, target_period, yield_percent, setup_class,
     supervisor_skill_id, supervisor_skill_name, supervisor_min_level, quality_control, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".production_line_sequence'), 'super-tenant', line.code, project.id, site.id, site.code, site.name, line.name, line.output_label, line.unit,
       line.rate, line.target, 'DAY', 100, line.setup_class, skill.id, skill.name, line.supervisor_level, line.quality_control, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-P1-STAMP', 'S1-P1', 'S1 P1 - Emboutissage', 'véhicule', 'véhicule', 100, 100, NULL, NULL, NULL, false),
    ('S1-P1-BODY', 'S1-P1', 'S1 P1 - Carrosserie', 'véhicule', 'véhicule', 110, 100, 'V1', NULL, NULL, true),
    ('S1-P1-PAINT', 'S1-P1', 'S1 P1 - Peinture', 'véhicule', 'véhicule', 100, 100, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P1-MECH', 'S1-P1', 'S1 P1 - Assemblage mécanique', 'véhicule', 'véhicule', 100, 100, NULL, NULL, NULL, false),
    ('S1-P1-ELEC', 'S1-P1', 'S1 P1 - Assemblage électrique', 'véhicule', 'véhicule', 110, 100, 'V1', NULL, NULL, false),
    ('S1-P1-FINAL', 'S1-P1', 'S1 P1 - Montage final', 'véhicule', 'véhicule', 100, 100, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P1-QC', 'S1-P1', 'S1 P1 - Contrôle qualité', 'véhicule validé', 'véhicule', 100, 100, NULL, NULL, NULL, true),
    ('S1-P2-STAMP', 'S1-P2', 'S1 P2 - Emboutissage', 'véhicule', 'véhicule', 75, 75, NULL, NULL, NULL, false),
    ('S1-P2-BODY', 'S1-P2', 'S1 P2 - Carrosserie', 'véhicule', 'véhicule', 82, 75, 'EV2', NULL, NULL, true),
    ('S1-P2-PAINT', 'S1-P2', 'S1 P2 - Peinture', 'véhicule', 'véhicule', 75, 75, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P2-MECH', 'S1-P2', 'S1 P2 - Assemblage mécanique', 'véhicule', 'véhicule', 75, 75, NULL, NULL, NULL, false),
    ('S1-P2-ELEC', 'S1-P2', 'S1 P2 - Assemblage électrique', 'véhicule', 'véhicule', 82, 75, 'EV2', NULL, NULL, false),
    ('S1-P2-FINAL', 'S1-P2', 'S1 P2 - Montage final', 'véhicule', 'véhicule', 75, 75, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P2-QC', 'S1-P2', 'S1 P2 - Contrôle qualité', 'véhicule validé', 'véhicule', 75, 75, NULL, NULL, NULL, true),
    ('S1-P3-STAMP', 'S1-P3', 'S1 P3 - Emboutissage', 'véhicule', 'véhicule', 60, 60, NULL, NULL, NULL, false),
    ('S1-P3-BODY', 'S1-P3', 'S1 P3 - Carrosserie', 'véhicule', 'véhicule', 66, 60, 'H3', NULL, NULL, true),
    ('S1-P3-PAINT', 'S1-P3', 'S1 P3 - Peinture', 'véhicule', 'véhicule', 60, 60, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P3-MECH', 'S1-P3', 'S1 P3 - Assemblage mécanique', 'véhicule', 'véhicule', 60, 60, NULL, NULL, NULL, false),
    ('S1-P3-ELEC', 'S1-P3', 'S1 P3 - Assemblage électrique', 'véhicule', 'véhicule', 66, 60, 'H3', NULL, NULL, false),
    ('S1-P3-FINAL', 'S1-P3', 'S1 P3 - Montage final', 'véhicule', 'véhicule', 60, 60, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P3-QC', 'S1-P3', 'S1 P3 - Contrôle qualité', 'véhicule validé', 'véhicule', 60, 60, NULL, NULL, NULL, true),
    ('S1-P4-STAMP', 'S1-P4', 'S1 P4 - Emboutissage', 'véhicule', 'véhicule', 45, 45, NULL, NULL, NULL, false),
    ('S1-P4-BODY', 'S1-P4', 'S1 P4 - Carrosserie', 'véhicule', 'véhicule', 50, 45, 'U4', NULL, NULL, true),
    ('S1-P4-PAINT', 'S1-P4', 'S1 P4 - Peinture', 'véhicule', 'véhicule', 45, 45, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P4-MECH', 'S1-P4', 'S1 P4 - Assemblage mécanique', 'véhicule', 'véhicule', 45, 45, NULL, NULL, NULL, false),
    ('S1-P4-ELEC', 'S1-P4', 'S1 P4 - Assemblage électrique', 'véhicule', 'véhicule', 50, 45, 'U4', NULL, NULL, false),
    ('S1-P4-FINAL', 'S1-P4', 'S1 P4 - Montage final', 'véhicule', 'véhicule', 45, 45, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P4-QC', 'S1-P4', 'S1 P4 - Contrôle qualité', 'véhicule validé', 'véhicule', 45, 45, NULL, NULL, NULL, true),
    ('S1-P5-STAMP', 'S1-P5', 'S1 P5 - Emboutissage', 'véhicule', 'véhicule', 30, 30, NULL, NULL, NULL, false),
    ('S1-P5-BODY', 'S1-P5', 'S1 P5 - Carrosserie', 'véhicule', 'véhicule', 33, 30, 'S5', NULL, NULL, true),
    ('S1-P5-PAINT', 'S1-P5', 'S1 P5 - Peinture', 'véhicule', 'véhicule', 30, 30, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P5-MECH', 'S1-P5', 'S1 P5 - Assemblage mécanique', 'véhicule', 'véhicule', 30, 30, NULL, NULL, NULL, false),
    ('S1-P5-ELEC', 'S1-P5', 'S1 P5 - Assemblage électrique', 'véhicule', 'véhicule', 33, 30, 'S5', NULL, NULL, false),
    ('S1-P5-FINAL', 'S1-P5', 'S1 P5 - Montage final', 'véhicule', 'véhicule', 30, 30, NULL, 'AF-SUPERVISION', 3, false),
    ('S1-P5-QC', 'S1-P5', 'S1 P5 - Contrôle qualité', 'véhicule validé', 'véhicule', 30, 30, NULL, NULL, NULL, true)
) AS line(code, project_code, name, output_label, unit, rate, target, setup_class, supervisor_code, supervisor_level, quality_control)
JOIN "plan-aps".t_project project ON project.tenant = 'super-tenant' AND project.code = line.project_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
LEFT JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = line.supervisor_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line existing WHERE existing.tenant = 'super-tenant' AND existing.code = line.code
);

INSERT INTO "plan-aps".t_production_line_shift (line_id, order_index, shift_template_id, shift_name)
SELECT line.id, allowed.order_index, shift.id, shift.name
FROM (VALUES
    ('S1-P1-STAMP', 0, 'Matin'),
    ('S1-P1-STAMP', 1, 'Après-midi'),
    ('S1-P1-STAMP', 2, 'Nuit'),
    ('S1-P1-BODY', 0, 'Matin'),
    ('S1-P1-BODY', 1, 'Après-midi'),
    ('S1-P1-BODY', 2, 'Nuit'),
    ('S1-P1-PAINT', 0, 'Matin'),
    ('S1-P1-PAINT', 1, 'Après-midi'),
    ('S1-P1-PAINT', 2, 'Nuit'),
    ('S1-P1-MECH', 0, 'Matin'),
    ('S1-P1-MECH', 1, 'Après-midi'),
    ('S1-P1-MECH', 2, 'Nuit'),
    ('S1-P1-ELEC', 0, 'Matin'),
    ('S1-P1-ELEC', 1, 'Après-midi'),
    ('S1-P1-ELEC', 2, 'Nuit'),
    ('S1-P1-FINAL', 0, 'Matin'),
    ('S1-P1-FINAL', 1, 'Après-midi'),
    ('S1-P1-FINAL', 2, 'Nuit'),
    ('S1-P1-QC', 0, 'Matin'),
    ('S1-P1-QC', 1, 'Après-midi'),
    ('S1-P1-QC', 2, 'Nuit'),
    ('S1-P2-STAMP', 0, 'Matin'),
    ('S1-P2-STAMP', 1, 'Après-midi'),
    ('S1-P2-STAMP', 2, 'Nuit'),
    ('S1-P2-BODY', 0, 'Matin'),
    ('S1-P2-BODY', 1, 'Après-midi'),
    ('S1-P2-BODY', 2, 'Nuit'),
    ('S1-P2-PAINT', 0, 'Matin'),
    ('S1-P2-PAINT', 1, 'Après-midi'),
    ('S1-P2-PAINT', 2, 'Nuit'),
    ('S1-P2-MECH', 0, 'Matin'),
    ('S1-P2-MECH', 1, 'Après-midi'),
    ('S1-P2-MECH', 2, 'Nuit'),
    ('S1-P2-ELEC', 0, 'Matin'),
    ('S1-P2-ELEC', 1, 'Après-midi'),
    ('S1-P2-ELEC', 2, 'Nuit'),
    ('S1-P2-FINAL', 0, 'Matin'),
    ('S1-P2-FINAL', 1, 'Après-midi'),
    ('S1-P2-FINAL', 2, 'Nuit'),
    ('S1-P2-QC', 0, 'Matin'),
    ('S1-P2-QC', 1, 'Après-midi'),
    ('S1-P2-QC', 2, 'Nuit'),
    ('S1-P3-STAMP', 0, 'Matin'),
    ('S1-P3-STAMP', 1, 'Après-midi'),
    ('S1-P3-STAMP', 2, 'Nuit'),
    ('S1-P3-BODY', 0, 'Matin'),
    ('S1-P3-BODY', 1, 'Après-midi'),
    ('S1-P3-BODY', 2, 'Nuit'),
    ('S1-P3-PAINT', 0, 'Matin'),
    ('S1-P3-PAINT', 1, 'Après-midi'),
    ('S1-P3-PAINT', 2, 'Nuit'),
    ('S1-P3-MECH', 0, 'Matin'),
    ('S1-P3-MECH', 1, 'Après-midi'),
    ('S1-P3-MECH', 2, 'Nuit'),
    ('S1-P3-ELEC', 0, 'Matin'),
    ('S1-P3-ELEC', 1, 'Après-midi'),
    ('S1-P3-ELEC', 2, 'Nuit'),
    ('S1-P3-FINAL', 0, 'Matin'),
    ('S1-P3-FINAL', 1, 'Après-midi'),
    ('S1-P3-FINAL', 2, 'Nuit'),
    ('S1-P3-QC', 0, 'Matin'),
    ('S1-P3-QC', 1, 'Après-midi'),
    ('S1-P3-QC', 2, 'Nuit'),
    ('S1-P4-STAMP', 0, 'Matin'),
    ('S1-P4-STAMP', 1, 'Après-midi'),
    ('S1-P4-STAMP', 2, 'Nuit'),
    ('S1-P4-BODY', 0, 'Matin'),
    ('S1-P4-BODY', 1, 'Après-midi'),
    ('S1-P4-BODY', 2, 'Nuit'),
    ('S1-P4-PAINT', 0, 'Matin'),
    ('S1-P4-PAINT', 1, 'Après-midi'),
    ('S1-P4-PAINT', 2, 'Nuit'),
    ('S1-P4-MECH', 0, 'Matin'),
    ('S1-P4-MECH', 1, 'Après-midi'),
    ('S1-P4-MECH', 2, 'Nuit'),
    ('S1-P4-ELEC', 0, 'Matin'),
    ('S1-P4-ELEC', 1, 'Après-midi'),
    ('S1-P4-ELEC', 2, 'Nuit'),
    ('S1-P4-FINAL', 0, 'Matin'),
    ('S1-P4-FINAL', 1, 'Après-midi'),
    ('S1-P4-FINAL', 2, 'Nuit'),
    ('S1-P4-QC', 0, 'Matin'),
    ('S1-P4-QC', 1, 'Après-midi'),
    ('S1-P4-QC', 2, 'Nuit'),
    ('S1-P5-STAMP', 0, 'Matin'),
    ('S1-P5-STAMP', 1, 'Après-midi'),
    ('S1-P5-STAMP', 2, 'Nuit'),
    ('S1-P5-BODY', 0, 'Matin'),
    ('S1-P5-BODY', 1, 'Après-midi'),
    ('S1-P5-BODY', 2, 'Nuit'),
    ('S1-P5-PAINT', 0, 'Matin'),
    ('S1-P5-PAINT', 1, 'Après-midi'),
    ('S1-P5-PAINT', 2, 'Nuit'),
    ('S1-P5-MECH', 0, 'Matin'),
    ('S1-P5-MECH', 1, 'Après-midi'),
    ('S1-P5-MECH', 2, 'Nuit'),
    ('S1-P5-ELEC', 0, 'Matin'),
    ('S1-P5-ELEC', 1, 'Après-midi'),
    ('S1-P5-ELEC', 2, 'Nuit'),
    ('S1-P5-FINAL', 0, 'Matin'),
    ('S1-P5-FINAL', 1, 'Après-midi'),
    ('S1-P5-FINAL', 2, 'Nuit'),
    ('S1-P5-QC', 0, 'Matin'),
    ('S1-P5-QC', 1, 'Après-midi'),
    ('S1-P5-QC', 2, 'Nuit')
) AS allowed(line_code, order_index, shift_name)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = allowed.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = allowed.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_shift existing WHERE existing.line_id = line.id AND existing.shift_template_id = shift.id
);

INSERT INTO "plan-aps".t_production_line_machine_need (line_id, order_index, label, machine_count)
SELECT line.id, need.order_index, need.label, need.machine_count
FROM (VALUES
    ('S1-P1-STAMP', 0, 'Presse', 1),
    ('S1-P1-STAMP', 1, 'Manutention', 1),
    ('S1-P1-BODY', 0, 'Soudage', 1),
    ('S1-P1-BODY', 1, 'Contrôle géométrique', 1),
    ('S1-P1-PAINT', 0, 'Cabine', 1),
    ('S1-P1-PAINT', 1, 'Four de séchage', 1),
    ('S1-P1-MECH', 0, 'Banc moteur', 1),
    ('S1-P1-MECH', 1, 'Pont élévateur', 1),
    ('S1-P1-MECH', 2, 'Transmission et suspension', 1),
    ('S1-P1-ELEC', 0, 'Câblage', 1),
    ('S1-P1-ELEC', 1, 'Calibration', 1),
    ('S1-P1-ELEC', 2, 'Diagnostic', 1),
    ('S1-P1-FINAL', 0, 'Montage', 1),
    ('S1-P1-FINAL', 1, 'Finition', 1),
    ('S1-P1-QC', 0, 'Essai dynamique', 1),
    ('S1-P1-QC', 1, 'Freinage', 1),
    ('S1-P2-STAMP', 0, 'Presse', 1),
    ('S1-P2-STAMP', 1, 'Manutention', 1),
    ('S1-P2-BODY', 0, 'Soudage', 1),
    ('S1-P2-BODY', 1, 'Contrôle géométrique', 1),
    ('S1-P2-PAINT', 0, 'Cabine', 1),
    ('S1-P2-PAINT', 1, 'Four de séchage', 1),
    ('S1-P2-MECH', 0, 'Banc batterie', 1),
    ('S1-P2-MECH', 1, 'Pont élévateur', 1),
    ('S1-P2-MECH', 2, 'Transmission et suspension', 1),
    ('S1-P2-ELEC', 0, 'Câblage', 1),
    ('S1-P2-ELEC', 1, 'Calibration', 1),
    ('S1-P2-ELEC', 2, 'Diagnostic', 1),
    ('S1-P2-FINAL', 0, 'Montage', 1),
    ('S1-P2-FINAL', 1, 'Finition', 1),
    ('S1-P2-QC', 0, 'Essai dynamique', 1),
    ('S1-P2-QC', 1, 'Freinage', 1),
    ('S1-P3-STAMP', 0, 'Presse', 1),
    ('S1-P3-STAMP', 1, 'Manutention', 1),
    ('S1-P3-BODY', 0, 'Soudage', 1),
    ('S1-P3-BODY', 1, 'Contrôle géométrique', 1),
    ('S1-P3-PAINT', 0, 'Cabine', 1),
    ('S1-P3-PAINT', 1, 'Four de séchage', 1),
    ('S1-P3-MECH', 0, 'Banc moteur', 1),
    ('S1-P3-MECH', 1, 'Banc batterie', 1),
    ('S1-P3-MECH', 2, 'Pont élévateur', 1),
    ('S1-P3-MECH', 3, 'Transmission et suspension', 1),
    ('S1-P3-ELEC', 0, 'Câblage', 1),
    ('S1-P3-ELEC', 1, 'Calibration', 1),
    ('S1-P3-ELEC', 2, 'Diagnostic', 1),
    ('S1-P3-FINAL', 0, 'Montage', 1),
    ('S1-P3-FINAL', 1, 'Finition', 1),
    ('S1-P3-QC', 0, 'Essai dynamique', 1),
    ('S1-P3-QC', 1, 'Freinage', 1),
    ('S1-P4-STAMP', 0, 'Presse', 1),
    ('S1-P4-STAMP', 1, 'Manutention', 1),
    ('S1-P4-BODY', 0, 'Soudage', 1),
    ('S1-P4-BODY', 1, 'Contrôle géométrique', 1),
    ('S1-P4-PAINT', 0, 'Cabine', 1),
    ('S1-P4-PAINT', 1, 'Four de séchage', 1),
    ('S1-P4-MECH', 0, 'Banc moteur', 1),
    ('S1-P4-MECH', 1, 'Pont élévateur', 1),
    ('S1-P4-MECH', 2, 'Transmission et suspension', 1),
    ('S1-P4-ELEC', 0, 'Câblage', 1),
    ('S1-P4-ELEC', 1, 'Diagnostic', 1),
    ('S1-P4-FINAL', 0, 'Montage', 1),
    ('S1-P4-FINAL', 1, 'Finition', 1),
    ('S1-P4-QC', 0, 'Essai dynamique', 1),
    ('S1-P4-QC', 1, 'Freinage', 1),
    ('S1-P5-STAMP', 0, 'Presse', 1),
    ('S1-P5-STAMP', 1, 'Manutention', 1),
    ('S1-P5-BODY', 0, 'Soudage', 1),
    ('S1-P5-BODY', 1, 'Contrôle géométrique', 1),
    ('S1-P5-PAINT', 0, 'Cabine', 1),
    ('S1-P5-PAINT', 1, 'Four de séchage', 1),
    ('S1-P5-MECH', 0, 'Banc moteur', 1),
    ('S1-P5-MECH', 1, 'Pont élévateur', 1),
    ('S1-P5-MECH', 2, 'Transmission et suspension', 1),
    ('S1-P5-ELEC', 0, 'Câblage', 1),
    ('S1-P5-ELEC', 1, 'Diagnostic', 1),
    ('S1-P5-FINAL', 0, 'Montage', 1),
    ('S1-P5-FINAL', 1, 'Finition', 1),
    ('S1-P5-QC', 0, 'Essai dynamique', 1),
    ('S1-P5-QC', 1, 'Freinage', 1)
) AS need(line_code, order_index, label, machine_count)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = need.line_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_machine_need existing WHERE existing.line_id = line.id AND existing.label = need.label
);

INSERT INTO "plan-aps".t_production_line_need_machine
    (line_id, order_index, need_label, machine_id, machine_code, machine_name, speed_percent)
SELECT line.id, candidate.order_index, candidate.need_label, machine.id, machine.code, machine.name, candidate.speed_percent
FROM (VALUES
    ('S1-P1-STAMP', 0, 'Presse', 'PRESS-HYD-01', 100),
    ('S1-P1-STAMP', 1, 'Presse', 'PRESS-MEC-01', 100),
    ('S1-P1-STAMP', 2, 'Presse', 'PRESS-MEC-02', 100),
    ('S1-P1-STAMP', 3, 'Manutention', 'ROBOT-HANDLING-01', 100),
    ('S1-P1-STAMP', 4, 'Manutention', 'ROBOT-HANDLING-02', 100),
    ('S1-P1-BODY', 0, 'Soudage', 'RBT-011', 100),
    ('S1-P1-BODY', 1, 'Soudage', 'RBT-012', 100),
    ('S1-P1-BODY', 2, 'Soudage', 'RBT-013', 100),
    ('S1-P1-BODY', 3, 'Soudage', 'RBT-014', 100),
    ('S1-P1-BODY', 4, 'Contrôle géométrique', 'QC-DIM-01', 100),
    ('S1-P1-BODY', 5, 'Contrôle géométrique', 'QC-DIM-02', 100),
    ('S1-P1-PAINT', 0, 'Cabine', 'PAINT-BOOTH-01', 100),
    ('S1-P1-PAINT', 1, 'Cabine', 'PAINT-BOOTH-02', 100),
    ('S1-P1-PAINT', 2, 'Four de séchage', 'OVEN-01', 100),
    ('S1-P1-PAINT', 3, 'Four de séchage', 'OVEN-02', 100),
    ('S1-P1-MECH', 0, 'Banc moteur', 'ENGINE-BENCH-01', 100),
    ('S1-P1-MECH', 1, 'Banc moteur', 'ENGINE-BENCH-02', 100),
    ('S1-P1-MECH', 2, 'Pont élévateur', 'LIFT-01', 100),
    ('S1-P1-MECH', 3, 'Pont élévateur', 'LIFT-02', 100),
    ('S1-P1-MECH', 4, 'Transmission et suspension', 'TRANSMISSION-01', 100),
    ('S1-P1-MECH', 5, 'Transmission et suspension', 'TRANSMISSION-02', 100),
    ('S1-P1-ELEC', 0, 'Câblage', 'WIRING-01', 100),
    ('S1-P1-ELEC', 1, 'Câblage', 'WIRING-02', 100),
    ('S1-P1-ELEC', 2, 'Calibration', 'CALIB-BENCH-01', 100),
    ('S1-P1-ELEC', 3, 'Diagnostic', 'DIAG-BENCH-01', 100),
    ('S1-P1-ELEC', 4, 'Diagnostic', 'DIAG-BENCH-02', 100),
    ('S1-P1-ELEC', 5, 'Calibration', 'CALIB-BENCH-02', 100),
    ('S1-P1-FINAL', 0, 'Montage', 'FINAL-ASSY-01', 100),
    ('S1-P1-FINAL', 1, 'Montage', 'FINAL-ASSY-02', 100),
    ('S1-P1-FINAL', 2, 'Finition', 'FINISH-01', 100),
    ('S1-P1-FINAL', 3, 'Finition', 'FINISH-02', 100),
    ('S1-P1-QC', 0, 'Essai dynamique', 'QC-DYN-01', 100),
    ('S1-P1-QC', 1, 'Essai dynamique', 'QC-DYN-02', 100),
    ('S1-P1-QC', 2, 'Freinage', 'BRAKE-TEST-01', 100),
    ('S1-P1-QC', 3, 'Freinage', 'BRAKE-TEST-02', 100),
    ('S1-P2-STAMP', 0, 'Presse', 'PRESS-HYD-01', 100),
    ('S1-P2-STAMP', 1, 'Presse', 'PRESS-MEC-01', 100),
    ('S1-P2-STAMP', 2, 'Presse', 'PRESS-MEC-02', 100),
    ('S1-P2-STAMP', 3, 'Manutention', 'ROBOT-HANDLING-01', 100),
    ('S1-P2-STAMP', 4, 'Manutention', 'ROBOT-HANDLING-02', 100),
    ('S1-P2-BODY', 0, 'Soudage', 'RBT-011', 100),
    ('S1-P2-BODY', 1, 'Soudage', 'RBT-012', 100),
    ('S1-P2-BODY', 2, 'Soudage', 'RBT-013', 100),
    ('S1-P2-BODY', 3, 'Soudage', 'RBT-014', 100),
    ('S1-P2-BODY', 4, 'Contrôle géométrique', 'QC-DIM-01', 100),
    ('S1-P2-BODY', 5, 'Contrôle géométrique', 'QC-DIM-02', 100),
    ('S1-P2-PAINT', 0, 'Cabine', 'PAINT-BOOTH-01', 100),
    ('S1-P2-PAINT', 1, 'Cabine', 'PAINT-BOOTH-02', 100),
    ('S1-P2-PAINT', 2, 'Four de séchage', 'OVEN-01', 100),
    ('S1-P2-PAINT', 3, 'Four de séchage', 'OVEN-02', 100),
    ('S1-P2-MECH', 0, 'Banc batterie', 'BATTERY-BENCH-01', 100),
    ('S1-P2-MECH', 1, 'Pont élévateur', 'LIFT-01', 100),
    ('S1-P2-MECH', 2, 'Pont élévateur', 'LIFT-02', 100),
    ('S1-P2-MECH', 3, 'Transmission et suspension', 'TRANSMISSION-01', 100),
    ('S1-P2-MECH', 4, 'Transmission et suspension', 'TRANSMISSION-02', 100),
    ('S1-P2-ELEC', 0, 'Câblage', 'WIRING-01', 100),
    ('S1-P2-ELEC', 1, 'Câblage', 'WIRING-02', 100),
    ('S1-P2-ELEC', 2, 'Calibration', 'CALIB-BENCH-01', 100),
    ('S1-P2-ELEC', 3, 'Diagnostic', 'DIAG-BENCH-01', 100),
    ('S1-P2-ELEC', 4, 'Diagnostic', 'DIAG-BENCH-02', 100),
    ('S1-P2-ELEC', 5, 'Calibration', 'CALIB-BENCH-02', 100),
    ('S1-P2-FINAL', 0, 'Montage', 'FINAL-ASSY-01', 100),
    ('S1-P2-FINAL', 1, 'Montage', 'FINAL-ASSY-02', 100),
    ('S1-P2-FINAL', 2, 'Finition', 'FINISH-01', 100),
    ('S1-P2-FINAL', 3, 'Finition', 'FINISH-02', 100),
    ('S1-P2-QC', 0, 'Essai dynamique', 'QC-DYN-01', 100),
    ('S1-P2-QC', 1, 'Essai dynamique', 'QC-DYN-02', 100),
    ('S1-P2-QC', 2, 'Freinage', 'BRAKE-TEST-01', 100),
    ('S1-P2-QC', 3, 'Freinage', 'BRAKE-TEST-02', 100),
    ('S1-P3-STAMP', 0, 'Presse', 'PRESS-HYD-01', 100),
    ('S1-P3-STAMP', 1, 'Presse', 'PRESS-MEC-01', 100),
    ('S1-P3-STAMP', 2, 'Presse', 'PRESS-MEC-02', 100),
    ('S1-P3-STAMP', 3, 'Manutention', 'ROBOT-HANDLING-01', 100),
    ('S1-P3-STAMP', 4, 'Manutention', 'ROBOT-HANDLING-02', 100),
    ('S1-P3-BODY', 0, 'Soudage', 'RBT-011', 100),
    ('S1-P3-BODY', 1, 'Soudage', 'RBT-012', 100),
    ('S1-P3-BODY', 2, 'Soudage', 'RBT-013', 100),
    ('S1-P3-BODY', 3, 'Soudage', 'RBT-014', 100),
    ('S1-P3-BODY', 4, 'Contrôle géométrique', 'QC-DIM-01', 100),
    ('S1-P3-BODY', 5, 'Contrôle géométrique', 'QC-DIM-02', 100),
    ('S1-P3-PAINT', 0, 'Cabine', 'PAINT-BOOTH-01', 100),
    ('S1-P3-PAINT', 1, 'Cabine', 'PAINT-BOOTH-02', 100),
    ('S1-P3-PAINT', 2, 'Four de séchage', 'OVEN-01', 100),
    ('S1-P3-PAINT', 3, 'Four de séchage', 'OVEN-02', 100),
    ('S1-P3-MECH', 0, 'Banc moteur', 'ENGINE-BENCH-01', 100),
    ('S1-P3-MECH', 1, 'Banc moteur', 'ENGINE-BENCH-02', 100),
    ('S1-P3-MECH', 2, 'Banc batterie', 'BATTERY-BENCH-01', 100),
    ('S1-P3-MECH', 3, 'Pont élévateur', 'LIFT-01', 100),
    ('S1-P3-MECH', 4, 'Pont élévateur', 'LIFT-02', 100),
    ('S1-P3-MECH', 5, 'Transmission et suspension', 'TRANSMISSION-01', 100),
    ('S1-P3-MECH', 6, 'Transmission et suspension', 'TRANSMISSION-02', 100),
    ('S1-P3-ELEC', 0, 'Câblage', 'WIRING-01', 100),
    ('S1-P3-ELEC', 1, 'Câblage', 'WIRING-02', 100),
    ('S1-P3-ELEC', 2, 'Calibration', 'CALIB-BENCH-01', 100),
    ('S1-P3-ELEC', 3, 'Diagnostic', 'DIAG-BENCH-01', 100),
    ('S1-P3-ELEC', 4, 'Diagnostic', 'DIAG-BENCH-02', 100),
    ('S1-P3-ELEC', 5, 'Calibration', 'CALIB-BENCH-02', 100),
    ('S1-P3-FINAL', 0, 'Montage', 'FINAL-ASSY-01', 100),
    ('S1-P3-FINAL', 1, 'Montage', 'FINAL-ASSY-02', 100),
    ('S1-P3-FINAL', 2, 'Finition', 'FINISH-01', 100),
    ('S1-P3-FINAL', 3, 'Finition', 'FINISH-02', 100),
    ('S1-P3-QC', 0, 'Essai dynamique', 'QC-DYN-01', 100),
    ('S1-P3-QC', 1, 'Essai dynamique', 'QC-DYN-02', 100),
    ('S1-P3-QC', 2, 'Freinage', 'BRAKE-TEST-01', 100),
    ('S1-P3-QC', 3, 'Freinage', 'BRAKE-TEST-02', 100),
    ('S1-P4-STAMP', 0, 'Presse', 'PRESS-HYD-01', 100),
    ('S1-P4-STAMP', 1, 'Presse', 'PRESS-MEC-01', 100),
    ('S1-P4-STAMP', 2, 'Presse', 'PRESS-MEC-02', 100),
    ('S1-P4-STAMP', 3, 'Manutention', 'ROBOT-HANDLING-01', 100),
    ('S1-P4-STAMP', 4, 'Manutention', 'ROBOT-HANDLING-02', 100),
    ('S1-P4-BODY', 0, 'Soudage', 'RBT-011', 100),
    ('S1-P4-BODY', 1, 'Soudage', 'RBT-012', 100),
    ('S1-P4-BODY', 2, 'Soudage', 'RBT-013', 100),
    ('S1-P4-BODY', 3, 'Soudage', 'RBT-014', 100),
    ('S1-P4-BODY', 4, 'Contrôle géométrique', 'QC-DIM-01', 100),
    ('S1-P4-BODY', 5, 'Contrôle géométrique', 'QC-DIM-02', 100),
    ('S1-P4-PAINT', 0, 'Cabine', 'PAINT-BOOTH-01', 100),
    ('S1-P4-PAINT', 1, 'Cabine', 'PAINT-BOOTH-02', 100),
    ('S1-P4-PAINT', 2, 'Four de séchage', 'OVEN-01', 100),
    ('S1-P4-PAINT', 3, 'Four de séchage', 'OVEN-02', 100),
    ('S1-P4-MECH', 0, 'Banc moteur', 'ENGINE-BENCH-01', 100),
    ('S1-P4-MECH', 1, 'Banc moteur', 'ENGINE-BENCH-02', 100),
    ('S1-P4-MECH', 2, 'Pont élévateur', 'LIFT-01', 100),
    ('S1-P4-MECH', 3, 'Pont élévateur', 'LIFT-02', 100),
    ('S1-P4-MECH', 4, 'Transmission et suspension', 'TRANSMISSION-01', 100),
    ('S1-P4-MECH', 5, 'Transmission et suspension', 'TRANSMISSION-02', 100),
    ('S1-P4-ELEC', 0, 'Câblage', 'WIRING-01', 100),
    ('S1-P4-ELEC', 1, 'Câblage', 'WIRING-02', 100),
    ('S1-P4-ELEC', 2, 'Diagnostic', 'DIAG-BENCH-01', 100),
    ('S1-P4-ELEC', 3, 'Diagnostic', 'DIAG-BENCH-02', 100),
    ('S1-P4-FINAL', 0, 'Montage', 'FINAL-ASSY-01', 100),
    ('S1-P4-FINAL', 1, 'Montage', 'FINAL-ASSY-02', 100),
    ('S1-P4-FINAL', 2, 'Finition', 'FINISH-01', 100),
    ('S1-P4-FINAL', 3, 'Finition', 'FINISH-02', 100),
    ('S1-P4-QC', 0, 'Essai dynamique', 'QC-DYN-01', 100),
    ('S1-P4-QC', 1, 'Essai dynamique', 'QC-DYN-02', 100),
    ('S1-P4-QC', 2, 'Freinage', 'BRAKE-TEST-01', 100),
    ('S1-P4-QC', 3, 'Freinage', 'BRAKE-TEST-02', 100),
    ('S1-P5-STAMP', 0, 'Presse', 'PRESS-HYD-01', 100),
    ('S1-P5-STAMP', 1, 'Presse', 'PRESS-MEC-01', 100),
    ('S1-P5-STAMP', 2, 'Presse', 'PRESS-MEC-02', 100),
    ('S1-P5-STAMP', 3, 'Manutention', 'ROBOT-HANDLING-01', 100),
    ('S1-P5-STAMP', 4, 'Manutention', 'ROBOT-HANDLING-02', 100),
    ('S1-P5-BODY', 0, 'Soudage', 'RBT-011', 100),
    ('S1-P5-BODY', 1, 'Soudage', 'RBT-012', 100),
    ('S1-P5-BODY', 2, 'Soudage', 'RBT-013', 100),
    ('S1-P5-BODY', 3, 'Soudage', 'RBT-014', 100),
    ('S1-P5-BODY', 4, 'Contrôle géométrique', 'QC-DIM-01', 100),
    ('S1-P5-BODY', 5, 'Contrôle géométrique', 'QC-DIM-02', 100),
    ('S1-P5-PAINT', 0, 'Cabine', 'PAINT-BOOTH-01', 100),
    ('S1-P5-PAINT', 1, 'Cabine', 'PAINT-BOOTH-02', 100),
    ('S1-P5-PAINT', 2, 'Four de séchage', 'OVEN-01', 100),
    ('S1-P5-PAINT', 3, 'Four de séchage', 'OVEN-02', 100),
    ('S1-P5-MECH', 0, 'Banc moteur', 'ENGINE-BENCH-01', 100),
    ('S1-P5-MECH', 1, 'Banc moteur', 'ENGINE-BENCH-02', 100),
    ('S1-P5-MECH', 2, 'Pont élévateur', 'LIFT-01', 100),
    ('S1-P5-MECH', 3, 'Pont élévateur', 'LIFT-02', 100),
    ('S1-P5-MECH', 4, 'Transmission et suspension', 'TRANSMISSION-01', 100),
    ('S1-P5-MECH', 5, 'Transmission et suspension', 'TRANSMISSION-02', 100),
    ('S1-P5-ELEC', 0, 'Câblage', 'WIRING-01', 100),
    ('S1-P5-ELEC', 1, 'Câblage', 'WIRING-02', 100),
    ('S1-P5-ELEC', 2, 'Diagnostic', 'DIAG-BENCH-01', 100),
    ('S1-P5-ELEC', 3, 'Diagnostic', 'DIAG-BENCH-02', 100),
    ('S1-P5-FINAL', 0, 'Montage', 'FINAL-ASSY-01', 100),
    ('S1-P5-FINAL', 1, 'Montage', 'FINAL-ASSY-02', 100),
    ('S1-P5-FINAL', 2, 'Finition', 'FINISH-01', 100),
    ('S1-P5-FINAL', 3, 'Finition', 'FINISH-02', 100),
    ('S1-P5-QC', 0, 'Essai dynamique', 'QC-DYN-01', 100),
    ('S1-P5-QC', 1, 'Essai dynamique', 'QC-DYN-02', 100),
    ('S1-P5-QC', 2, 'Freinage', 'BRAKE-TEST-01', 100),
    ('S1-P5-QC', 3, 'Freinage', 'BRAKE-TEST-02', 100)
) AS candidate(line_code, order_index, need_label, machine_code, speed_percent)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = candidate.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
JOIN "plan-workforce".t_machine machine ON machine.tenant = 'super-tenant' AND machine.site_id = site.id AND machine.code = candidate.machine_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_need_machine existing
    WHERE existing.line_id = line.id AND existing.need_label = candidate.need_label AND existing.machine_id = machine.id
);

INSERT INTO "plan-aps".t_production_line_dependency
    (line_id, order_index, upstream_line_id, upstream_line_code, upstream_line_name, dependency_type,
     shift_offset, quantity_threshold, condition_label, condition_satisfied)
SELECT line.id, dependency.order_index, upstream.id, upstream.code, upstream.name, dependency.dependency_type,
       dependency.shift_offset, dependency.quantity_threshold, dependency.condition_label, dependency.condition_satisfied
FROM (VALUES
    ('S1-P1-BODY', 0, 'S1-P1-STAMP', 'QUANTITY', CAST(NULL AS integer), 50, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-PAINT', 0, 'S1-P1-BODY', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-FINAL', 0, 'S1-P1-PAINT', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-FINAL', 1, 'S1-P1-MECH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-FINAL', 2, 'S1-P1-ELEC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-QC', 0, 'S1-P1-FINAL', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P1-QC', 1, 'S1-P1-BODY', 'CONDITIONAL', CAST(NULL AS integer), CAST(NULL AS bigint), 'Carrosserie validée (B07)', true),
    ('S1-P2-BODY', 0, 'S1-P2-STAMP', 'QUANTITY', CAST(NULL AS integer), 38, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-PAINT', 0, 'S1-P2-BODY', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-FINAL', 0, 'S1-P2-PAINT', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-FINAL', 1, 'S1-P2-MECH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-FINAL', 2, 'S1-P2-ELEC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-QC', 0, 'S1-P2-FINAL', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P2-QC', 1, 'S1-P2-BODY', 'CONDITIONAL', CAST(NULL AS integer), CAST(NULL AS bigint), 'Carrosserie validée (B07)', true),
    ('S1-P3-BODY', 0, 'S1-P3-STAMP', 'QUANTITY', CAST(NULL AS integer), 30, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-PAINT', 0, 'S1-P3-BODY', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-FINAL', 0, 'S1-P3-PAINT', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-FINAL', 1, 'S1-P3-MECH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-FINAL', 2, 'S1-P3-ELEC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-QC', 0, 'S1-P3-FINAL', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P3-QC', 1, 'S1-P3-BODY', 'CONDITIONAL', CAST(NULL AS integer), CAST(NULL AS bigint), 'Carrosserie validée (B07)', true),
    ('S1-P4-BODY', 0, 'S1-P4-STAMP', 'QUANTITY', CAST(NULL AS integer), 23, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-PAINT', 0, 'S1-P4-BODY', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-FINAL', 0, 'S1-P4-PAINT', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-FINAL', 1, 'S1-P4-MECH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-FINAL', 2, 'S1-P4-ELEC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-QC', 0, 'S1-P4-FINAL', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P4-QC', 1, 'S1-P4-BODY', 'CONDITIONAL', CAST(NULL AS integer), CAST(NULL AS bigint), 'Carrosserie validée (B07)', true),
    ('S1-P5-BODY', 0, 'S1-P5-STAMP', 'QUANTITY', CAST(NULL AS integer), 15, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-PAINT', 0, 'S1-P5-BODY', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-FINAL', 0, 'S1-P5-PAINT', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-FINAL', 1, 'S1-P5-MECH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-FINAL', 2, 'S1-P5-ELEC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-QC', 0, 'S1-P5-FINAL', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S1-P5-QC', 1, 'S1-P5-BODY', 'CONDITIONAL', CAST(NULL AS integer), CAST(NULL AS bigint), 'Carrosserie validée (B07)', true),
    ('S1-P5-ELEC', 0, 'S1-P2-ELEC', 'QUANTITY', CAST(NULL AS integer), 10, CAST(NULL AS varchar), CAST(NULL AS boolean))
) AS dependency(line_code, order_index, upstream_code, dependency_type, shift_offset, quantity_threshold, condition_label, condition_satisfied)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = dependency.line_code
JOIN "plan-aps".t_production_line upstream ON upstream.tenant = 'super-tenant' AND upstream.code = dependency.upstream_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_dependency existing WHERE existing.line_id = line.id AND existing.upstream_line_id = upstream.id
);

INSERT INTO "plan-aps".t_material
    (id, tenant, code, site_id, site_code, site_name, name, kind, unit, unit_price, initial_stock, min_stock, max_stock, loss_percent,
     active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".material_sequence'), 'super-tenant', material.code, site.id, site.code, site.name, material.name, material.kind, material.unit, material.unit_price,
       material.initial_stock, material.min_stock, material.max_stock, material.loss_percent, true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-M-SHEET', 'Tôles', 'RAW', 'kg', 1.2, 477401, 43400, 1302000, 2),
    ('S1-M-PAINT', 'Peinture', 'RAW', 'litre', 9, 10230, 930, 27900, 5),
    ('S1-M-HARNESS', 'Faisceaux électriques', 'COMPONENT', 'jeu', 180, 1706, 155, 4650, 0),
    ('S1-M-ECU', 'Calculateurs', 'COMPONENT', 'pièce', 240, 1706, 155, 4650, 0),
    ('S1-M-ENGINE', 'Moteurs thermiques', 'COMPONENT', 'pièce', 4200, 1293, 118, 3525, 0),
    ('S1-M-BATTERY', 'Batteries', 'COMPONENT', 'pièce', 6500, 743, 68, 2025, 0),
    ('S1-M-TYRE', 'Pneumatiques', 'COMPONENT', 'pièce', 85, 6821, 620, 18600, 0),
    ('S1-M-SEAT', 'Sièges', 'COMPONENT', 'jeu', 420, 1706, 155, 4650, 0),
    ('S1-M-GLASS', 'Vitrages', 'COMPONENT', 'jeu', 310, 1706, 155, 4650, 0),
    ('S1-M-PANEL-P1', 'Panneaux de carrosserie P1', 'COMPONENT', 'jeu', 350, 100, 0, 1500, 0),
    ('S1-M-PANEL-P2', 'Panneaux de carrosserie P2', 'COMPONENT', 'jeu', 350, 75, 0, 1125, 0),
    ('S1-M-PANEL-P3', 'Panneaux de carrosserie P3', 'COMPONENT', 'jeu', 350, 60, 0, 900, 0),
    ('S1-M-PANEL-P4', 'Panneaux de carrosserie P4', 'COMPONENT', 'jeu', 350, 45, 0, 675, 0),
    ('S1-M-PANEL-P5', 'Panneaux de carrosserie P5', 'COMPONENT', 'jeu', 350, 30, 0, 450, 0),
    ('S1-M-ECUMOD', 'Module électronique partagé P2/P5', 'COMPONENT', 'pièce', 900, 30, 0, 1500, 0)
) AS material(code, name, kind, unit, unit_price, initial_stock, min_stock, max_stock, loss_percent)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_material existing WHERE existing.tenant = 'super-tenant' AND existing.code = material.code
);

INSERT INTO "plan-aps".t_production_line_material_flow
    (line_id, order_index, material_id, material_code, material_name, material_direction, quantity_per_run)
SELECT line.id, flow.order_index, material.id, material.code, material.name, flow.direction, flow.quantity_per_run
FROM (VALUES
    ('S1-P1-STAMP', 0, 'S1-M-SHEET', 'INPUT', 28000),
    ('S1-P2-STAMP', 0, 'S1-M-SHEET', 'INPUT', 21000),
    ('S1-P3-STAMP', 0, 'S1-M-SHEET', 'INPUT', 16800),
    ('S1-P4-STAMP', 0, 'S1-M-SHEET', 'INPUT', 12600),
    ('S1-P5-STAMP', 0, 'S1-M-SHEET', 'INPUT', 8400),
    ('S1-P1-PAINT', 0, 'S1-M-PAINT', 'INPUT', 600),
    ('S1-P2-PAINT', 0, 'S1-M-PAINT', 'INPUT', 450),
    ('S1-P3-PAINT', 0, 'S1-M-PAINT', 'INPUT', 360),
    ('S1-P4-PAINT', 0, 'S1-M-PAINT', 'INPUT', 270),
    ('S1-P5-PAINT', 0, 'S1-M-PAINT', 'INPUT', 180),
    ('S1-P1-ELEC', 0, 'S1-M-HARNESS', 'INPUT', 100),
    ('S1-P2-ELEC', 0, 'S1-M-HARNESS', 'INPUT', 75),
    ('S1-P3-ELEC', 0, 'S1-M-HARNESS', 'INPUT', 60),
    ('S1-P4-ELEC', 0, 'S1-M-HARNESS', 'INPUT', 45),
    ('S1-P5-ELEC', 0, 'S1-M-HARNESS', 'INPUT', 30),
    ('S1-P1-ELEC', 1, 'S1-M-ECU', 'INPUT', 100),
    ('S1-P2-ELEC', 1, 'S1-M-ECU', 'INPUT', 75),
    ('S1-P3-ELEC', 1, 'S1-M-ECU', 'INPUT', 60),
    ('S1-P4-ELEC', 1, 'S1-M-ECU', 'INPUT', 45),
    ('S1-P5-ELEC', 1, 'S1-M-ECU', 'INPUT', 30),
    ('S1-P1-MECH', 0, 'S1-M-ENGINE', 'INPUT', 100),
    ('S1-P3-MECH', 0, 'S1-M-ENGINE', 'INPUT', 60),
    ('S1-P4-MECH', 0, 'S1-M-ENGINE', 'INPUT', 45),
    ('S1-P5-MECH', 0, 'S1-M-ENGINE', 'INPUT', 30),
    ('S1-P2-MECH', 0, 'S1-M-BATTERY', 'INPUT', 75),
    ('S1-P3-MECH', 1, 'S1-M-BATTERY', 'INPUT', 60),
    ('S1-P1-FINAL', 0, 'S1-M-TYRE', 'INPUT', 400),
    ('S1-P2-FINAL', 0, 'S1-M-TYRE', 'INPUT', 300),
    ('S1-P3-FINAL', 0, 'S1-M-TYRE', 'INPUT', 240),
    ('S1-P4-FINAL', 0, 'S1-M-TYRE', 'INPUT', 180),
    ('S1-P5-FINAL', 0, 'S1-M-TYRE', 'INPUT', 120),
    ('S1-P1-FINAL', 1, 'S1-M-SEAT', 'INPUT', 100),
    ('S1-P2-FINAL', 1, 'S1-M-SEAT', 'INPUT', 75),
    ('S1-P3-FINAL', 1, 'S1-M-SEAT', 'INPUT', 60),
    ('S1-P4-FINAL', 1, 'S1-M-SEAT', 'INPUT', 45),
    ('S1-P5-FINAL', 1, 'S1-M-SEAT', 'INPUT', 30),
    ('S1-P1-FINAL', 2, 'S1-M-GLASS', 'INPUT', 100),
    ('S1-P2-FINAL', 2, 'S1-M-GLASS', 'INPUT', 75),
    ('S1-P3-FINAL', 2, 'S1-M-GLASS', 'INPUT', 60),
    ('S1-P4-FINAL', 2, 'S1-M-GLASS', 'INPUT', 45),
    ('S1-P5-FINAL', 2, 'S1-M-GLASS', 'INPUT', 30),
    ('S1-P1-STAMP', 1, 'S1-M-PANEL-P1', 'OUTPUT', 100),
    ('S1-P1-BODY', 0, 'S1-M-PANEL-P1', 'INPUT', 100),
    ('S1-P2-STAMP', 1, 'S1-M-PANEL-P2', 'OUTPUT', 75),
    ('S1-P2-BODY', 0, 'S1-M-PANEL-P2', 'INPUT', 75),
    ('S1-P3-STAMP', 1, 'S1-M-PANEL-P3', 'OUTPUT', 60),
    ('S1-P3-BODY', 0, 'S1-M-PANEL-P3', 'INPUT', 60),
    ('S1-P4-STAMP', 1, 'S1-M-PANEL-P4', 'OUTPUT', 45),
    ('S1-P4-BODY', 0, 'S1-M-PANEL-P4', 'INPUT', 45),
    ('S1-P5-STAMP', 1, 'S1-M-PANEL-P5', 'OUTPUT', 30),
    ('S1-P5-BODY', 0, 'S1-M-PANEL-P5', 'INPUT', 30),
    ('S1-P2-ELEC', 2, 'S1-M-ECUMOD', 'OUTPUT', 75),
    ('S1-P5-ELEC', 2, 'S1-M-ECUMOD', 'INPUT', 30)
) AS flow(line_code, order_index, material_code, direction, quantity_per_run)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = flow.line_code
JOIN "plan-aps".t_material material ON material.tenant = 'super-tenant' AND material.code = flow.material_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_material_flow existing WHERE existing.line_id = line.id AND existing.material_id = material.id AND existing.material_direction = flow.direction
);

INSERT INTO "plan-aps".t_material_delivery
    (id, tenant, delivery_reference, material_id, delivery_date, shift_template_id, shift_name, quantity, delivery_status, delay_hours,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".material_delivery_sequence'), 'super-tenant', delivery.reference, material.id, week.week_start + delivery.day_offset, shift.id, shift.name,
       delivery.quantity, delivery.status, delivery.delay_hours, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-DEL-SHEET-W1', 'S1-M-SHEET', 0, 434000, 'EXPECTED', 0),
    ('S1-DEL-SHEET-W2', 'S1-M-SHEET', 7, 434000, 'EXPECTED', 0),
    ('S1-DEL-SHEET-W3', 'S1-M-SHEET', 14, 434000, 'EXPECTED', 0),
    ('S1-DEL-PAINT-W1', 'S1-M-PAINT', 0, 9300, 'EXPECTED', 0),
    ('S1-DEL-PAINT-W2', 'S1-M-PAINT', 7, 9300, 'EXPECTED', 0),
    ('S1-DEL-PAINT-W3', 'S1-M-PAINT', 14, 9300, 'EXPECTED', 0),
    ('S1-DEL-HARNESS-W1', 'S1-M-HARNESS', 0, 1550, 'EXPECTED', 0),
    ('S1-DEL-HARNESS-W2', 'S1-M-HARNESS', 7, 1550, 'EXPECTED', 0),
    ('S1-DEL-HARNESS-W3', 'S1-M-HARNESS', 14, 1550, 'EXPECTED', 0),
    ('S1-DEL-ECU-W1', 'S1-M-ECU', 0, 1550, 'EXPECTED', 0),
    ('S1-DEL-ECU-W2', 'S1-M-ECU', 7, 1550, 'DELAYED', 72),
    ('S1-DEL-ECU-W3', 'S1-M-ECU', 14, 1550, 'EXPECTED', 0),
    ('S1-DEL-ENGINE-W1', 'S1-M-ENGINE', 0, 1175, 'EXPECTED', 0),
    ('S1-DEL-ENGINE-W2', 'S1-M-ENGINE', 7, 1175, 'EXPECTED', 0),
    ('S1-DEL-ENGINE-W3', 'S1-M-ENGINE', 14, 1175, 'EXPECTED', 0),
    ('S1-DEL-BATTERY-W1', 'S1-M-BATTERY', 0, 675, 'DELAYED', 48),
    ('S1-DEL-BATTERY-W2', 'S1-M-BATTERY', 7, 675, 'EXPECTED', 0),
    ('S1-DEL-BATTERY-W3', 'S1-M-BATTERY', 14, 675, 'EXPECTED', 0),
    ('S1-DEL-TYRE-W1', 'S1-M-TYRE', 0, 6200, 'EXPECTED', 0),
    ('S1-DEL-TYRE-W2', 'S1-M-TYRE', 7, 6200, 'EXPECTED', 0),
    ('S1-DEL-TYRE-W3', 'S1-M-TYRE', 14, 6200, 'EXPECTED', 0),
    ('S1-DEL-SEAT-W1', 'S1-M-SEAT', 0, 1550, 'EXPECTED', 0),
    ('S1-DEL-SEAT-W2', 'S1-M-SEAT', 7, 1550, 'EXPECTED', 0),
    ('S1-DEL-SEAT-W3', 'S1-M-SEAT', 14, 1550, 'EXPECTED', 0),
    ('S1-DEL-GLASS-W1', 'S1-M-GLASS', 0, 1550, 'EXPECTED', 0),
    ('S1-DEL-GLASS-W2', 'S1-M-GLASS', 7, 1550, 'EXPECTED', 0),
    ('S1-DEL-GLASS-W3', 'S1-M-GLASS', 14, 1550, 'EXPECTED', 0)
) AS delivery(reference, material_code, day_offset, quantity, status, delay_hours)
CROSS JOIN tmp_week week
JOIN "plan-aps".t_material material ON material.tenant = 'super-tenant' AND material.code = delivery.material_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = 'Matin'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_material_delivery existing WHERE existing.tenant = 'super-tenant' AND existing.delivery_reference = delivery.reference
);

INSERT INTO "plan-aps".t_aps_setup_matrix_entry
    (id, tenant, site_id, from_class, to_class, setup_minutes, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".setup_matrix_entry_sequence'), 'super-tenant', site.id, entry.from_class, entry.to_class, entry.setup_minutes, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('V1', 'EV2', 20),
    ('V1', 'H3', 25),
    ('V1', 'U4', 30),
    ('V1', 'S5', 40),
    ('EV2', 'V1', 20),
    ('EV2', 'H3', 25),
    ('EV2', 'U4', 30),
    ('EV2', 'S5', 40),
    ('H3', 'V1', 25),
    ('H3', 'EV2', 25),
    ('H3', 'U4', 30),
    ('H3', 'S5', 40),
    ('U4', 'V1', 30),
    ('U4', 'EV2', 30),
    ('U4', 'H3', 30),
    ('U4', 'S5', 40),
    ('S5', 'V1', 40),
    ('S5', 'EV2', 40),
    ('S5', 'H3', 40),
    ('S5', 'U4', 40)
) AS entry(from_class, to_class, setup_minutes)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_aps_setup_matrix_entry existing
    WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.from_class = entry.from_class AND existing.to_class = entry.to_class
);

INSERT INTO "plan-aps".t_production_order
    (id, tenant, code, reference, project_id, line_id, site_id, quantity, due_date, priority,
     split_allowed, min_lot_size, status, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".production_order_sequence'), 'super-tenant', 'ORD-' || ord.reference, ord.reference, project.id, line.id, site.id, ord.quantity,
       CURRENT_DATE + ord.due_days, ord.priority, ord.split_allowed, ord.min_lot_size, 'PLANNED', ord.active, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('S1-CMD-001', 'S1-P1', 'S1-P1-QC', 2000, 30, 'HIGH', true, 1, true),
    ('S1-CMD-002', 'S1-P2', 'S1-P2-QC', 1500, 35, 'HIGH', true, 1, true),
    ('S1-CMD-003', 'S1-P3', 'S1-P3-QC', 1200, 40, 'NORMAL', true, 1, true),
    ('S1-CMD-004', 'S1-P4', 'S1-P4-QC', 900, 45, 'HIGH', true, 1, true),
    ('S1-CMD-005', 'S1-P5', 'S1-P5-QC', 300, 20, 'CRITICAL', true, 1, true),
    ('S1-CMD-URG-100', 'S1-P1', 'S1-P1-QC', 100, 10, 'CRITICAL', true, 1, false)
) AS ord(reference, project_code, line_code, quantity, due_days, priority, split_allowed, min_lot_size, active)
JOIN "plan-aps".t_project project ON project.tenant = 'super-tenant' AND project.code = ord.project_code
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = ord.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'AUTOFACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_order existing WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.reference = ord.reference
);

-- Mise à niveau d'une base déjà initialisée (sans toucher aux valeurs modifiées à la main).
UPDATE "plan-aps".t_production_line line
SET rate_per_shift = fix.rate, update_date = CURRENT_TIMESTAMP, updated_by = 'demo.seed'
FROM (VALUES ('S1-P1', 110), ('S1-P2', 82), ('S1-P3', 66), ('S1-P4', 50), ('S1-P5', 33)) AS fix(project_code, rate)
WHERE line.tenant = 'super-tenant' AND line.code IN (fix.project_code || '-BODY', fix.project_code || '-ELEC')
  AND line.rate_per_shift = line.target_quantity;

UPDATE "plan-aps".t_material material
SET initial_stock = fix.stock, update_date = CURRENT_TIMESTAMP, updated_by = 'demo.seed'
FROM (VALUES ('S1-M-PANEL-P1', 100), ('S1-M-PANEL-P2', 75), ('S1-M-PANEL-P3', 60), ('S1-M-PANEL-P4', 45), ('S1-M-PANEL-P5', 30), ('S1-M-ECUMOD', 30)) AS fix(code, stock)
WHERE material.tenant = 'super-tenant' AND material.code = fix.code AND material.initial_stock = 0;

SELECT project.code AS project, production_order.reference AS order_reference, production_order.quantity, production_order.due_date, production_order.priority, production_order.active
FROM "plan-aps".t_production_order production_order
JOIN "plan-aps".t_project project ON project.id = production_order.project_id
WHERE production_order.tenant = 'super-tenant' AND production_order.reference LIKE 'S1-CMD-%'
ORDER BY production_order.due_date, production_order.reference;

COMMIT;
