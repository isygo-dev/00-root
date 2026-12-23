-- S3 - Usine textile TextileFactory : données APS (insertion uniquement).
-- Source : 04-plan/docs/senario/s3-textile.md. Schéma "plan-aps", tenant super-tenant.
-- Prérequis : S3-Textile-Workforce-seed.sql (site TEXTILE-FACTORY, postes, machines, compétences).
-- 6 projets, 8 à 9 chaînes chacun (coupe, préparation, confection, [lavage denim], [broderie personnalisés], finition, contrôle, emballage).
-- P5 (vestes) et P6 (personnalisés) sont des HYPOTHÈSES : le document source s'arrête au projet P4.
-- Taux par poste = cadence journalière du projet : un poste suffit pour tenir la cadence cible.
-- La commande S3-CMD-P4-URGENT (6 000 pièces dans 5 jours, critique) est volontairement trop serrée : elle fait apparaître un retard projeté.
-- La livraison de denim de la semaine 1 est en retard de 48 h.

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
    SELECT id INTO v_site_id FROM "plan-workforce".t_site WHERE tenant = 'super-tenant' AND code = 'TEXTILE-FACTORY';
    IF v_site_id IS NULL THEN
        RAISE EXCEPTION 'Workforce site TEXTILE-FACTORY is missing; run S3-Textile-Workforce-seed.sql first.';
    END IF;

    SELECT count(*) INTO missing FROM (VALUES ('CUT-AUTO-01'), ('CUT-TABLE-01'), ('CUT-TABLE-02'), ('CUT-TABLE-03'), ('PREP-01'), ('PREP-02'), ('PREP-03'), ('SEW-LINE-01'), ('SEW-LINE-02'), ('IRON-01'), ('IRON-02'), ('IRON-03'), ('QC-TABLE-01'), ('QC-TABLE-02'), ('QC-TABLE-03'), ('PACK-01'), ('PACK-02'), ('PACK-03'), ('SEW-LINE-03'), ('SEW-LINE-04'), ('WASH-01'), ('WASH-02'), ('SEW-LINE-05'), ('SEW-LINE-06'), ('EMBROID-01')) AS expected(code)
    WHERE NOT EXISTS (SELECT 1 FROM "plan-workforce".t_machine m WHERE m.tenant = 'super-tenant' AND m.site_id = v_site_id AND m.code = expected.code);
    IF missing <> 0 THEN RAISE EXCEPTION 'APS seed needs 25 Workforce machines of site TEXTILE-FACTORY; % are missing.', missing; END IF;

    SELECT count(*) INTO missing FROM (VALUES ('Matin'), ('Après-midi'), ('Nuit')) AS expected(name)
    WHERE NOT EXISTS (SELECT 1 FROM "plan-workforce".t_shift_template s WHERE s.tenant = 'super-tenant' AND s.site_id = v_site_id AND s.name = expected.name);
    IF missing <> 0 THEN RAISE EXCEPTION 'APS seed needs 3 Workforce shifts of site TEXTILE-FACTORY; % are missing.', missing; END IF;

    SELECT count(*) INTO missing FROM (VALUES ('TX-SUPERVISION')) AS expected(code)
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
    ('S3-P1', 'S3 - Collection Sport', 'Client SportBrand : T-shirts techniques et shorts, polyester technique, couture spécialisée et contrôle d’élasticité.', 'HIGH', 25, '#1F77B4'),
    ('S3-P2', 'S3 - Collection Denim', 'Client DenimStyle : jeans et pantalons, lavage, délavage et accessoires métalliques.', 'HIGH', 30, '#FF7F0E'),
    ('S3-P3', 'S3 - Collection Casual', 'Client FashionGroup : chemises et polos, coton et mélanges, nombreuses variantes de couleurs et de tailles.', 'NORMAL', 35, '#2CA02C'),
    ('S3-P4', 'S3 - Vêtements professionnels', 'Client IndustrialWear : combinaisons et vestes professionnelles, tissu résistant.', 'CRITICAL', 20, '#D62728'),
    ('S3-P5', 'S3 - Collection Vestes', 'HYPOTHÈSE (document source tronqué) : vestes, coton et mélanges, accessoires métalliques.', 'NORMAL', 32, '#9467BD'),
    ('S3-P6', 'S3 - Vêtements personnalisés', 'HYPOTHÈSE (document source tronqué) : vêtements personnalisés avec broderie.', 'NORMAL', 28, '#8C564B')
) AS project(code, name, description, priority, due_days, color)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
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
    ('S3-P1-CUT', 'S3-P1', 'S3 P1 - Coupe', 'pièce', 'pièce', 1200, 1200, 'SPORT', NULL, NULL, false),
    ('S3-P1-PREP', 'S3-P1', 'S3 P1 - Préparation', 'pièce', 'pièce', 1200, 1200, NULL, NULL, NULL, false),
    ('S3-P1-SEW', 'S3-P1', 'S3 P1 - Confection', 'pièce', 'pièce', 1200, 1200, 'SPORT', 'TX-SUPERVISION', 3, false),
    ('S3-P1-FINISH', 'S3-P1', 'S3 P1 - Finition', 'pièce', 'pièce', 1200, 1200, NULL, NULL, NULL, false),
    ('S3-P1-QC', 'S3-P1', 'S3 P1 - Contrôle qualité', 'pièce', 'pièce', 1200, 1200, NULL, NULL, NULL, true),
    ('S3-P1-PACK', 'S3-P1', 'S3 P1 - Emballage', 'pièce', 'pièce', 1200, 1200, NULL, NULL, NULL, false),
    ('S3-P2-CUT', 'S3-P2', 'S3 P2 - Coupe', 'pièce', 'pièce', 600, 600, 'DENIM', NULL, NULL, false),
    ('S3-P2-PREP', 'S3-P2', 'S3 P2 - Préparation', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P2-SEW', 'S3-P2', 'S3 P2 - Confection', 'pièce', 'pièce', 600, 600, 'DENIM', 'TX-SUPERVISION', 3, false),
    ('S3-P2-WASH', 'S3-P2', 'S3 P2 - Lavage', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P2-FINISH', 'S3-P2', 'S3 P2 - Finition', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P2-QC', 'S3-P2', 'S3 P2 - Contrôle qualité', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, true),
    ('S3-P2-PACK', 'S3-P2', 'S3 P2 - Emballage', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P3-CUT', 'S3-P3', 'S3 P3 - Coupe', 'pièce', 'pièce', 715, 715, 'CASUAL', NULL, NULL, false),
    ('S3-P3-PREP', 'S3-P3', 'S3 P3 - Préparation', 'pièce', 'pièce', 715, 715, NULL, NULL, NULL, false),
    ('S3-P3-SEW', 'S3-P3', 'S3 P3 - Confection', 'pièce', 'pièce', 715, 715, 'CASUAL', 'TX-SUPERVISION', 3, false),
    ('S3-P3-FINISH', 'S3-P3', 'S3 P3 - Finition', 'pièce', 'pièce', 715, 715, NULL, NULL, NULL, false),
    ('S3-P3-QC', 'S3-P3', 'S3 P3 - Contrôle qualité', 'pièce', 'pièce', 715, 715, NULL, NULL, NULL, true),
    ('S3-P3-PACK', 'S3-P3', 'S3 P3 - Emballage', 'pièce', 'pièce', 715, 715, NULL, NULL, NULL, false),
    ('S3-P4-CUT', 'S3-P4', 'S3 P4 - Coupe', 'pièce', 'pièce', 600, 600, 'WORK', NULL, NULL, false),
    ('S3-P4-PREP', 'S3-P4', 'S3 P4 - Préparation', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P4-SEW', 'S3-P4', 'S3 P4 - Confection', 'pièce', 'pièce', 600, 600, 'WORK', 'TX-SUPERVISION', 3, false),
    ('S3-P4-FINISH', 'S3-P4', 'S3 P4 - Finition', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P4-QC', 'S3-P4', 'S3 P4 - Contrôle qualité', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, true),
    ('S3-P4-PACK', 'S3-P4', 'S3 P4 - Emballage', 'pièce', 'pièce', 600, 600, NULL, NULL, NULL, false),
    ('S3-P5-CUT', 'S3-P5', 'S3 P5 - Coupe', 'pièce', 'pièce', 250, 250, 'JACKET', NULL, NULL, false),
    ('S3-P5-PREP', 'S3-P5', 'S3 P5 - Préparation', 'pièce', 'pièce', 250, 250, NULL, NULL, NULL, false),
    ('S3-P5-SEW', 'S3-P5', 'S3 P5 - Confection', 'pièce', 'pièce', 250, 250, 'JACKET', 'TX-SUPERVISION', 3, false),
    ('S3-P5-FINISH', 'S3-P5', 'S3 P5 - Finition', 'pièce', 'pièce', 250, 250, NULL, NULL, NULL, false),
    ('S3-P5-QC', 'S3-P5', 'S3 P5 - Contrôle qualité', 'pièce', 'pièce', 250, 250, NULL, NULL, NULL, true),
    ('S3-P5-PACK', 'S3-P5', 'S3 P5 - Emballage', 'pièce', 'pièce', 250, 250, NULL, NULL, NULL, false),
    ('S3-P6-CUT', 'S3-P6', 'S3 P6 - Coupe', 'pièce', 'pièce', 180, 180, 'CUSTOM', NULL, NULL, false),
    ('S3-P6-PREP', 'S3-P6', 'S3 P6 - Préparation', 'pièce', 'pièce', 180, 180, NULL, NULL, NULL, false),
    ('S3-P6-SEW', 'S3-P6', 'S3 P6 - Confection', 'pièce', 'pièce', 180, 180, 'CUSTOM', 'TX-SUPERVISION', 3, false),
    ('S3-P6-EMBROID', 'S3-P6', 'S3 P6 - Broderie', 'pièce', 'pièce', 180, 180, NULL, NULL, NULL, false),
    ('S3-P6-FINISH', 'S3-P6', 'S3 P6 - Finition', 'pièce', 'pièce', 180, 180, NULL, NULL, NULL, false),
    ('S3-P6-QC', 'S3-P6', 'S3 P6 - Contrôle qualité', 'pièce', 'pièce', 180, 180, NULL, NULL, NULL, true),
    ('S3-P6-PACK', 'S3-P6', 'S3 P6 - Emballage', 'pièce', 'pièce', 180, 180, NULL, NULL, NULL, false)
) AS line(code, project_code, name, output_label, unit, rate, target, setup_class, supervisor_code, supervisor_level, quality_control)
JOIN "plan-aps".t_project project ON project.tenant = 'super-tenant' AND project.code = line.project_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
LEFT JOIN "plan-workforce".t_skill skill ON skill.tenant = 'super-tenant' AND skill.code = line.supervisor_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line existing WHERE existing.tenant = 'super-tenant' AND existing.code = line.code
);

INSERT INTO "plan-aps".t_production_line_shift (line_id, order_index, shift_template_id, shift_name)
SELECT line.id, allowed.order_index, shift.id, shift.name
FROM (VALUES
    ('S3-P1-CUT', 0, 'Matin'),
    ('S3-P1-CUT', 1, 'Après-midi'),
    ('S3-P1-CUT', 2, 'Nuit'),
    ('S3-P1-PREP', 0, 'Matin'),
    ('S3-P1-PREP', 1, 'Après-midi'),
    ('S3-P1-SEW', 0, 'Matin'),
    ('S3-P1-SEW', 1, 'Après-midi'),
    ('S3-P1-SEW', 2, 'Nuit'),
    ('S3-P1-FINISH', 0, 'Matin'),
    ('S3-P1-FINISH', 1, 'Après-midi'),
    ('S3-P1-QC', 0, 'Matin'),
    ('S3-P1-QC', 1, 'Après-midi'),
    ('S3-P1-PACK', 0, 'Matin'),
    ('S3-P1-PACK', 1, 'Après-midi'),
    ('S3-P2-CUT', 0, 'Matin'),
    ('S3-P2-CUT', 1, 'Après-midi'),
    ('S3-P2-CUT', 2, 'Nuit'),
    ('S3-P2-PREP', 0, 'Matin'),
    ('S3-P2-PREP', 1, 'Après-midi'),
    ('S3-P2-SEW', 0, 'Matin'),
    ('S3-P2-SEW', 1, 'Après-midi'),
    ('S3-P2-SEW', 2, 'Nuit'),
    ('S3-P2-WASH', 0, 'Matin'),
    ('S3-P2-WASH', 1, 'Après-midi'),
    ('S3-P2-WASH', 2, 'Nuit'),
    ('S3-P2-FINISH', 0, 'Matin'),
    ('S3-P2-FINISH', 1, 'Après-midi'),
    ('S3-P2-QC', 0, 'Matin'),
    ('S3-P2-QC', 1, 'Après-midi'),
    ('S3-P2-PACK', 0, 'Matin'),
    ('S3-P2-PACK', 1, 'Après-midi'),
    ('S3-P3-CUT', 0, 'Matin'),
    ('S3-P3-CUT', 1, 'Après-midi'),
    ('S3-P3-CUT', 2, 'Nuit'),
    ('S3-P3-PREP', 0, 'Matin'),
    ('S3-P3-PREP', 1, 'Après-midi'),
    ('S3-P3-SEW', 0, 'Matin'),
    ('S3-P3-SEW', 1, 'Après-midi'),
    ('S3-P3-SEW', 2, 'Nuit'),
    ('S3-P3-FINISH', 0, 'Matin'),
    ('S3-P3-FINISH', 1, 'Après-midi'),
    ('S3-P3-QC', 0, 'Matin'),
    ('S3-P3-QC', 1, 'Après-midi'),
    ('S3-P3-PACK', 0, 'Matin'),
    ('S3-P3-PACK', 1, 'Après-midi'),
    ('S3-P4-CUT', 0, 'Matin'),
    ('S3-P4-CUT', 1, 'Après-midi'),
    ('S3-P4-CUT', 2, 'Nuit'),
    ('S3-P4-PREP', 0, 'Matin'),
    ('S3-P4-PREP', 1, 'Après-midi'),
    ('S3-P4-SEW', 0, 'Matin'),
    ('S3-P4-SEW', 1, 'Après-midi'),
    ('S3-P4-SEW', 2, 'Nuit'),
    ('S3-P4-FINISH', 0, 'Matin'),
    ('S3-P4-FINISH', 1, 'Après-midi'),
    ('S3-P4-QC', 0, 'Matin'),
    ('S3-P4-QC', 1, 'Après-midi'),
    ('S3-P4-PACK', 0, 'Matin'),
    ('S3-P4-PACK', 1, 'Après-midi'),
    ('S3-P5-CUT', 0, 'Matin'),
    ('S3-P5-CUT', 1, 'Après-midi'),
    ('S3-P5-CUT', 2, 'Nuit'),
    ('S3-P5-PREP', 0, 'Matin'),
    ('S3-P5-PREP', 1, 'Après-midi'),
    ('S3-P5-SEW', 0, 'Matin'),
    ('S3-P5-SEW', 1, 'Après-midi'),
    ('S3-P5-SEW', 2, 'Nuit'),
    ('S3-P5-FINISH', 0, 'Matin'),
    ('S3-P5-FINISH', 1, 'Après-midi'),
    ('S3-P5-QC', 0, 'Matin'),
    ('S3-P5-QC', 1, 'Après-midi'),
    ('S3-P5-PACK', 0, 'Matin'),
    ('S3-P5-PACK', 1, 'Après-midi'),
    ('S3-P6-CUT', 0, 'Matin'),
    ('S3-P6-CUT', 1, 'Après-midi'),
    ('S3-P6-CUT', 2, 'Nuit'),
    ('S3-P6-PREP', 0, 'Matin'),
    ('S3-P6-PREP', 1, 'Après-midi'),
    ('S3-P6-SEW', 0, 'Matin'),
    ('S3-P6-SEW', 1, 'Après-midi'),
    ('S3-P6-SEW', 2, 'Nuit'),
    ('S3-P6-EMBROID', 0, 'Matin'),
    ('S3-P6-EMBROID', 1, 'Après-midi'),
    ('S3-P6-FINISH', 0, 'Matin'),
    ('S3-P6-FINISH', 1, 'Après-midi'),
    ('S3-P6-QC', 0, 'Matin'),
    ('S3-P6-QC', 1, 'Après-midi'),
    ('S3-P6-PACK', 0, 'Matin'),
    ('S3-P6-PACK', 1, 'Après-midi')
) AS allowed(line_code, order_index, shift_name)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = allowed.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = allowed.shift_name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_shift existing WHERE existing.line_id = line.id AND existing.shift_template_id = shift.id
);

INSERT INTO "plan-aps".t_production_line_machine_need (line_id, order_index, label, machine_count)
SELECT line.id, need.order_index, need.label, need.machine_count
FROM (VALUES
    ('S3-P1-CUT', 0, 'Coupe', 1),
    ('S3-P1-PREP', 0, 'Préparation', 1),
    ('S3-P1-SEW', 0, 'Confection', 1),
    ('S3-P1-FINISH', 0, 'Repassage', 1),
    ('S3-P1-QC', 0, 'Contrôle', 1),
    ('S3-P1-PACK', 0, 'Emballage', 1),
    ('S3-P2-CUT', 0, 'Coupe', 1),
    ('S3-P2-PREP', 0, 'Préparation', 1),
    ('S3-P2-SEW', 0, 'Confection', 1),
    ('S3-P2-WASH', 0, 'Lavage', 1),
    ('S3-P2-FINISH', 0, 'Repassage', 1),
    ('S3-P2-QC', 0, 'Contrôle', 1),
    ('S3-P2-PACK', 0, 'Emballage', 1),
    ('S3-P3-CUT', 0, 'Coupe', 1),
    ('S3-P3-PREP', 0, 'Préparation', 1),
    ('S3-P3-SEW', 0, 'Confection', 1),
    ('S3-P3-FINISH', 0, 'Repassage', 1),
    ('S3-P3-QC', 0, 'Contrôle', 1),
    ('S3-P3-PACK', 0, 'Emballage', 1),
    ('S3-P4-CUT', 0, 'Coupe', 1),
    ('S3-P4-PREP', 0, 'Préparation', 1),
    ('S3-P4-SEW', 0, 'Confection', 1),
    ('S3-P4-FINISH', 0, 'Repassage', 1),
    ('S3-P4-QC', 0, 'Contrôle', 1),
    ('S3-P4-PACK', 0, 'Emballage', 1),
    ('S3-P5-CUT', 0, 'Coupe', 1),
    ('S3-P5-PREP', 0, 'Préparation', 1),
    ('S3-P5-SEW', 0, 'Confection', 1),
    ('S3-P5-FINISH', 0, 'Repassage', 1),
    ('S3-P5-QC', 0, 'Contrôle', 1),
    ('S3-P5-PACK', 0, 'Emballage', 1),
    ('S3-P6-CUT', 0, 'Coupe', 1),
    ('S3-P6-PREP', 0, 'Préparation', 1),
    ('S3-P6-SEW', 0, 'Confection', 1),
    ('S3-P6-EMBROID', 0, 'Broderie', 1),
    ('S3-P6-FINISH', 0, 'Repassage', 1),
    ('S3-P6-QC', 0, 'Contrôle', 1),
    ('S3-P6-PACK', 0, 'Emballage', 1)
) AS need(line_code, order_index, label, machine_count)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = need.line_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_machine_need existing WHERE existing.line_id = line.id AND existing.label = need.label
);

INSERT INTO "plan-aps".t_production_line_need_machine
    (line_id, order_index, need_label, machine_id, machine_code, machine_name, speed_percent)
SELECT line.id, candidate.order_index, candidate.need_label, machine.id, machine.code, machine.name, candidate.speed_percent
FROM (VALUES
    ('S3-P1-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P1-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P1-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P1-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P1-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P1-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P1-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P1-SEW', 0, 'Confection', 'SEW-LINE-01', 100),
    ('S3-P1-SEW', 1, 'Confection', 'SEW-LINE-02', 100),
    ('S3-P1-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P1-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P1-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P1-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P1-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P1-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P1-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P1-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P1-PACK', 2, 'Emballage', 'PACK-03', 100),
    ('S3-P2-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P2-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P2-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P2-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P2-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P2-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P2-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P2-SEW', 0, 'Confection', 'SEW-LINE-03', 100),
    ('S3-P2-SEW', 1, 'Confection', 'SEW-LINE-04', 100),
    ('S3-P2-WASH', 0, 'Lavage', 'WASH-01', 100),
    ('S3-P2-WASH', 1, 'Lavage', 'WASH-02', 100),
    ('S3-P2-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P2-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P2-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P2-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P2-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P2-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P2-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P2-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P2-PACK', 2, 'Emballage', 'PACK-03', 100),
    ('S3-P3-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P3-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P3-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P3-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P3-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P3-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P3-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P3-SEW', 0, 'Confection', 'SEW-LINE-05', 100),
    ('S3-P3-SEW', 1, 'Confection', 'SEW-LINE-06', 100),
    ('S3-P3-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P3-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P3-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P3-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P3-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P3-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P3-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P3-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P3-PACK', 2, 'Emballage', 'PACK-03', 100),
    ('S3-P4-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P4-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P4-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P4-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P4-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P4-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P4-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P4-SEW', 0, 'Confection', 'SEW-LINE-05', 100),
    ('S3-P4-SEW', 1, 'Confection', 'SEW-LINE-06', 100),
    ('S3-P4-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P4-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P4-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P4-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P4-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P4-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P4-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P4-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P4-PACK', 2, 'Emballage', 'PACK-03', 100),
    ('S3-P5-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P5-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P5-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P5-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P5-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P5-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P5-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P5-SEW', 0, 'Confection', 'SEW-LINE-05', 100),
    ('S3-P5-SEW', 1, 'Confection', 'SEW-LINE-06', 100),
    ('S3-P5-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P5-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P5-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P5-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P5-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P5-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P5-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P5-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P5-PACK', 2, 'Emballage', 'PACK-03', 100),
    ('S3-P6-CUT', 0, 'Coupe', 'CUT-AUTO-01', 100),
    ('S3-P6-CUT', 1, 'Coupe', 'CUT-TABLE-01', 100),
    ('S3-P6-CUT', 2, 'Coupe', 'CUT-TABLE-02', 100),
    ('S3-P6-CUT', 3, 'Coupe', 'CUT-TABLE-03', 100),
    ('S3-P6-PREP', 0, 'Préparation', 'PREP-01', 100),
    ('S3-P6-PREP', 1, 'Préparation', 'PREP-02', 100),
    ('S3-P6-PREP', 2, 'Préparation', 'PREP-03', 100),
    ('S3-P6-SEW', 0, 'Confection', 'SEW-LINE-05', 100),
    ('S3-P6-SEW', 1, 'Confection', 'SEW-LINE-06', 100),
    ('S3-P6-EMBROID', 0, 'Broderie', 'EMBROID-01', 100),
    ('S3-P6-FINISH', 0, 'Repassage', 'IRON-01', 100),
    ('S3-P6-FINISH', 1, 'Repassage', 'IRON-02', 100),
    ('S3-P6-FINISH', 2, 'Repassage', 'IRON-03', 100),
    ('S3-P6-QC', 0, 'Contrôle', 'QC-TABLE-01', 100),
    ('S3-P6-QC', 1, 'Contrôle', 'QC-TABLE-02', 100),
    ('S3-P6-QC', 2, 'Contrôle', 'QC-TABLE-03', 100),
    ('S3-P6-PACK', 0, 'Emballage', 'PACK-01', 100),
    ('S3-P6-PACK', 1, 'Emballage', 'PACK-02', 100),
    ('S3-P6-PACK', 2, 'Emballage', 'PACK-03', 100)
) AS candidate(line_code, order_index, need_label, machine_code, speed_percent)
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = candidate.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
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
    ('S3-P1-PREP', 0, 'S3-P1-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P1-SEW', 0, 'S3-P1-PREP', 'QUANTITY', CAST(NULL AS integer), 600, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P1-FINISH', 0, 'S3-P1-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P1-QC', 0, 'S3-P1-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P1-PACK', 0, 'S3-P1-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-PREP', 0, 'S3-P2-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-SEW', 0, 'S3-P2-PREP', 'QUANTITY', CAST(NULL AS integer), 300, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-WASH', 0, 'S3-P2-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-FINISH', 0, 'S3-P2-WASH', 'TEMPORAL', 1, CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-QC', 0, 'S3-P2-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P2-PACK', 0, 'S3-P2-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P3-PREP', 0, 'S3-P3-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P3-SEW', 0, 'S3-P3-PREP', 'QUANTITY', CAST(NULL AS integer), 358, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P3-FINISH', 0, 'S3-P3-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P3-QC', 0, 'S3-P3-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P3-PACK', 0, 'S3-P3-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P4-PREP', 0, 'S3-P4-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P4-SEW', 0, 'S3-P4-PREP', 'QUANTITY', CAST(NULL AS integer), 300, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P4-FINISH', 0, 'S3-P4-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P4-QC', 0, 'S3-P4-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P4-PACK', 0, 'S3-P4-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P5-PREP', 0, 'S3-P5-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P5-SEW', 0, 'S3-P5-PREP', 'QUANTITY', CAST(NULL AS integer), 125, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P5-FINISH', 0, 'S3-P5-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P5-QC', 0, 'S3-P5-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P5-PACK', 0, 'S3-P5-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-PREP', 0, 'S3-P6-CUT', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-SEW', 0, 'S3-P6-PREP', 'QUANTITY', CAST(NULL AS integer), 90, CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-EMBROID', 0, 'S3-P6-SEW', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-FINISH', 0, 'S3-P6-EMBROID', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-QC', 0, 'S3-P6-FINISH', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean)),
    ('S3-P6-PACK', 0, 'S3-P6-QC', 'SEQUENTIAL', CAST(NULL AS integer), CAST(NULL AS bigint), CAST(NULL AS varchar), CAST(NULL AS boolean))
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
    ('S3-M-POLY', 'Polyester technique', 'RAW', 'mètre', 4.2, 7921, 720, 21600, 3),
    ('S3-M-DENIM', 'Denim', 'RAW', 'mètre', 5.5, 5941, 540, 16200, 3),
    ('S3-M-COTTON', 'Coton et mélanges', 'RAW', 'mètre', 3.8, 9447, 859, 25764, 3),
    ('S3-M-WORKWEAR', 'Tissu résistant', 'RAW', 'mètre', 6.1, 7261, 660, 19800, 3),
    ('S3-M-THREAD', 'Fil à coudre', 'CONSUMABLE', 'bobine', 2.5, 391, 36, 1065, 0),
    ('S3-M-ACCESS', 'Accessoires métalliques', 'COMPONENT', 'pièce', 0.35, 23926, 2175, 65250, 1),
    ('S3-M-DYE', 'Produits de lavage', 'CONSUMABLE', 'litre', 1.8, 1651, 150, 4500, 0),
    ('S3-M-LABEL', 'Étiquettes', 'COMPONENT', 'pièce', 0.05, 38995, 3545, 106350, 1),
    ('S3-M-BOX', 'Cartons d’expédition', 'CONSUMABLE', 'carton', 0.9, 976, 89, 2661, 0),
    ('S3-M-KIT-P1', 'Kit de composants préparés P1', 'COMPONENT', 'kit', 0.5, 0, 0, 7200, 0),
    ('S3-M-KIT-P2', 'Kit de composants préparés P2', 'COMPONENT', 'kit', 0.5, 0, 0, 3600, 0),
    ('S3-M-KIT-P3', 'Kit de composants préparés P3', 'COMPONENT', 'kit', 0.5, 0, 0, 4290, 0),
    ('S3-M-KIT-P4', 'Kit de composants préparés P4', 'COMPONENT', 'kit', 0.5, 0, 0, 3600, 0),
    ('S3-M-KIT-P5', 'Kit de composants préparés P5', 'COMPONENT', 'kit', 0.5, 0, 0, 1500, 0),
    ('S3-M-KIT-P6', 'Kit de composants préparés P6', 'COMPONENT', 'kit', 0.5, 0, 0, 1080, 0)
) AS material(code, name, kind, unit, unit_price, initial_stock, min_stock, max_stock, loss_percent)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_material existing WHERE existing.tenant = 'super-tenant' AND existing.code = material.code
);

INSERT INTO "plan-aps".t_production_line_material_flow
    (line_id, order_index, material_id, material_code, material_name, material_direction, quantity_per_run)
SELECT line.id, flow.order_index, material.id, material.code, material.name, flow.direction, flow.quantity_per_run
FROM (VALUES
    ('S3-P1-CUT', 0, 'S3-M-POLY', 'INPUT', 1440),
    ('S3-P2-CUT', 0, 'S3-M-DENIM', 'INPUT', 1080),
    ('S3-P3-CUT', 0, 'S3-M-COTTON', 'INPUT', 1072.5),
    ('S3-P5-CUT', 0, 'S3-M-COTTON', 'INPUT', 375),
    ('S3-P6-CUT', 0, 'S3-M-COTTON', 'INPUT', 270),
    ('S3-P4-CUT', 0, 'S3-M-WORKWEAR', 'INPUT', 1320),
    ('S3-P1-SEW', 0, 'S3-M-THREAD', 'INPUT', 24),
    ('S3-P2-SEW', 0, 'S3-M-THREAD', 'INPUT', 12),
    ('S3-P3-SEW', 0, 'S3-M-THREAD', 'INPUT', 14.3),
    ('S3-P4-SEW', 0, 'S3-M-THREAD', 'INPUT', 12),
    ('S3-P5-SEW', 0, 'S3-M-THREAD', 'INPUT', 5),
    ('S3-P6-SEW', 0, 'S3-M-THREAD', 'INPUT', 3.6),
    ('S3-P2-SEW', 1, 'S3-M-ACCESS', 'INPUT', 1800),
    ('S3-P4-SEW', 1, 'S3-M-ACCESS', 'INPUT', 1800),
    ('S3-P5-SEW', 1, 'S3-M-ACCESS', 'INPUT', 750),
    ('S3-P2-WASH', 0, 'S3-M-DYE', 'INPUT', 300),
    ('S3-P1-FINISH', 0, 'S3-M-LABEL', 'INPUT', 2400),
    ('S3-P2-FINISH', 0, 'S3-M-LABEL', 'INPUT', 1200),
    ('S3-P3-FINISH', 0, 'S3-M-LABEL', 'INPUT', 1430),
    ('S3-P4-FINISH', 0, 'S3-M-LABEL', 'INPUT', 1200),
    ('S3-P5-FINISH', 0, 'S3-M-LABEL', 'INPUT', 500),
    ('S3-P6-FINISH', 0, 'S3-M-LABEL', 'INPUT', 360),
    ('S3-P1-PACK', 0, 'S3-M-BOX', 'INPUT', 60),
    ('S3-P2-PACK', 0, 'S3-M-BOX', 'INPUT', 30),
    ('S3-P3-PACK', 0, 'S3-M-BOX', 'INPUT', 35.75),
    ('S3-P4-PACK', 0, 'S3-M-BOX', 'INPUT', 30),
    ('S3-P5-PACK', 0, 'S3-M-BOX', 'INPUT', 12.5),
    ('S3-P6-PACK', 0, 'S3-M-BOX', 'INPUT', 9),
    ('S3-P1-PREP', 0, 'S3-M-KIT-P1', 'OUTPUT', 1200),
    ('S3-P1-SEW', 1, 'S3-M-KIT-P1', 'INPUT', 1200),
    ('S3-P2-PREP', 0, 'S3-M-KIT-P2', 'OUTPUT', 600),
    ('S3-P2-SEW', 2, 'S3-M-KIT-P2', 'INPUT', 600),
    ('S3-P3-PREP', 0, 'S3-M-KIT-P3', 'OUTPUT', 715),
    ('S3-P3-SEW', 1, 'S3-M-KIT-P3', 'INPUT', 715),
    ('S3-P4-PREP', 0, 'S3-M-KIT-P4', 'OUTPUT', 600),
    ('S3-P4-SEW', 2, 'S3-M-KIT-P4', 'INPUT', 600),
    ('S3-P5-PREP', 0, 'S3-M-KIT-P5', 'OUTPUT', 250),
    ('S3-P5-SEW', 2, 'S3-M-KIT-P5', 'INPUT', 250),
    ('S3-P6-PREP', 0, 'S3-M-KIT-P6', 'OUTPUT', 180),
    ('S3-P6-SEW', 1, 'S3-M-KIT-P6', 'INPUT', 180)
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
    ('S3-DEL-POLY-W1', 'S3-M-POLY', 0, 7200, 'EXPECTED', 0),
    ('S3-DEL-POLY-W2', 'S3-M-POLY', 7, 7200, 'EXPECTED', 0),
    ('S3-DEL-POLY-W3', 'S3-M-POLY', 14, 7200, 'EXPECTED', 0),
    ('S3-DEL-DENIM-W1', 'S3-M-DENIM', 0, 5400, 'DELAYED', 48),
    ('S3-DEL-DENIM-W2', 'S3-M-DENIM', 7, 5400, 'EXPECTED', 0),
    ('S3-DEL-DENIM-W3', 'S3-M-DENIM', 14, 5400, 'EXPECTED', 0),
    ('S3-DEL-COTTON-W1', 'S3-M-COTTON', 0, 8588, 'EXPECTED', 0),
    ('S3-DEL-COTTON-W2', 'S3-M-COTTON', 7, 8588, 'EXPECTED', 0),
    ('S3-DEL-COTTON-W3', 'S3-M-COTTON', 14, 8588, 'EXPECTED', 0),
    ('S3-DEL-WORKWEAR-W1', 'S3-M-WORKWEAR', 0, 6600, 'EXPECTED', 0),
    ('S3-DEL-WORKWEAR-W2', 'S3-M-WORKWEAR', 7, 6600, 'EXPECTED', 0),
    ('S3-DEL-WORKWEAR-W3', 'S3-M-WORKWEAR', 14, 6600, 'EXPECTED', 0),
    ('S3-DEL-THREAD-W1', 'S3-M-THREAD', 0, 355, 'EXPECTED', 0),
    ('S3-DEL-THREAD-W2', 'S3-M-THREAD', 7, 355, 'EXPECTED', 0),
    ('S3-DEL-THREAD-W3', 'S3-M-THREAD', 14, 355, 'EXPECTED', 0),
    ('S3-DEL-ACCESS-W1', 'S3-M-ACCESS', 0, 21750, 'EXPECTED', 0),
    ('S3-DEL-ACCESS-W2', 'S3-M-ACCESS', 7, 21750, 'EXPECTED', 0),
    ('S3-DEL-ACCESS-W3', 'S3-M-ACCESS', 14, 21750, 'EXPECTED', 0),
    ('S3-DEL-DYE-W1', 'S3-M-DYE', 0, 1500, 'EXPECTED', 0),
    ('S3-DEL-DYE-W2', 'S3-M-DYE', 7, 1500, 'EXPECTED', 0),
    ('S3-DEL-DYE-W3', 'S3-M-DYE', 14, 1500, 'EXPECTED', 0),
    ('S3-DEL-LABEL-W1', 'S3-M-LABEL', 0, 35450, 'EXPECTED', 0),
    ('S3-DEL-LABEL-W2', 'S3-M-LABEL', 7, 35450, 'EXPECTED', 0),
    ('S3-DEL-LABEL-W3', 'S3-M-LABEL', 14, 35450, 'EXPECTED', 0),
    ('S3-DEL-BOX-W1', 'S3-M-BOX', 0, 887, 'EXPECTED', 0),
    ('S3-DEL-BOX-W2', 'S3-M-BOX', 7, 887, 'EXPECTED', 0),
    ('S3-DEL-BOX-W3', 'S3-M-BOX', 14, 887, 'EXPECTED', 0)
) AS delivery(reference, material_code, day_offset, quantity, status, delay_hours)
CROSS JOIN tmp_week week
JOIN "plan-aps".t_material material ON material.tenant = 'super-tenant' AND material.code = delivery.material_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
JOIN "plan-workforce".t_shift_template shift ON shift.tenant = 'super-tenant' AND shift.site_id = site.id AND shift.name = 'Matin'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_material_delivery existing WHERE existing.tenant = 'super-tenant' AND existing.delivery_reference = delivery.reference
);

INSERT INTO "plan-aps".t_aps_setup_matrix_entry
    (id, tenant, site_id, from_class, to_class, setup_minutes, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".setup_matrix_entry_sequence'), 'super-tenant', site.id, entry.from_class, entry.to_class, entry.setup_minutes, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM (VALUES
    ('SPORT', 'DENIM', 30),
    ('SPORT', 'CASUAL', 15),
    ('SPORT', 'WORK', 15),
    ('SPORT', 'JACKET', 15),
    ('SPORT', 'CUSTOM', 15),
    ('DENIM', 'SPORT', 30),
    ('DENIM', 'CASUAL', 30),
    ('DENIM', 'WORK', 30),
    ('DENIM', 'JACKET', 30),
    ('DENIM', 'CUSTOM', 30),
    ('CASUAL', 'SPORT', 15),
    ('CASUAL', 'DENIM', 30),
    ('CASUAL', 'WORK', 15),
    ('CASUAL', 'JACKET', 15),
    ('CASUAL', 'CUSTOM', 15),
    ('WORK', 'SPORT', 15),
    ('WORK', 'DENIM', 30),
    ('WORK', 'CASUAL', 15),
    ('WORK', 'JACKET', 15),
    ('WORK', 'CUSTOM', 15),
    ('JACKET', 'SPORT', 15),
    ('JACKET', 'DENIM', 30),
    ('JACKET', 'CASUAL', 15),
    ('JACKET', 'WORK', 15),
    ('JACKET', 'CUSTOM', 15),
    ('CUSTOM', 'SPORT', 15),
    ('CUSTOM', 'DENIM', 30),
    ('CUSTOM', 'CASUAL', 15),
    ('CUSTOM', 'WORK', 15),
    ('CUSTOM', 'JACKET', 15)
) AS entry(from_class, to_class, setup_minutes)
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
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
    ('S3-CMD-001', 'S3-P1', 'S3-P1-PACK', 30000, 25, 'HIGH', true, 1, true),
    ('S3-CMD-002', 'S3-P2', 'S3-P2-PACK', 18000, 30, 'HIGH', true, 1, true),
    ('S3-CMD-003', 'S3-P3', 'S3-P3-PACK', 25000, 35, 'NORMAL', true, 1, true),
    ('S3-CMD-004', 'S3-P4', 'S3-P4-PACK', 12000, 20, 'CRITICAL', true, 1, true),
    ('S3-CMD-005', 'S3-P5', 'S3-P5-PACK', 8000, 32, 'NORMAL', true, 1, true),
    ('S3-CMD-006', 'S3-P6', 'S3-P6-PACK', 5000, 28, 'NORMAL', true, 1, true),
    ('S3-CMD-P4-URGENT', 'S3-P4', 'S3-P4-PACK', 6000, 5, 'CRITICAL', true, 1, true)
) AS ord(reference, project_code, line_code, quantity, due_days, priority, split_allowed, min_lot_size, active)
JOIN "plan-aps".t_project project ON project.tenant = 'super-tenant' AND project.code = ord.project_code
JOIN "plan-aps".t_production_line line ON line.tenant = 'super-tenant' AND line.code = ord.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'TEXTILE-FACTORY'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_order existing WHERE existing.tenant = 'super-tenant' AND existing.site_id = site.id AND existing.reference = ord.reference
);

SELECT project.code AS project, production_order.reference AS order_reference, production_order.quantity, production_order.due_date, production_order.priority
FROM "plan-aps".t_production_order production_order
JOIN "plan-aps".t_project project ON project.id = production_order.project_id
WHERE production_order.tenant = 'super-tenant' AND production_order.reference LIKE 'S3-CMD-%'
ORDER BY production_order.due_date, production_order.reference;

COMMIT;
