-- APS demo data for the industrial scenarios S1 (automotive) and S3 (textile).
-- Run after the APS application has created the "plan-aps" schema and after
-- Workforce-APS-demo-reference-seed.sql has populated site APS-DEMO, shifts and machines.
-- Each project has one production line and one dated customer order. The extra S3-P4 order
-- has a deliberately tight deadline to make a projected delay visible in the order schedule.
-- The hospital scenario S2 remains Workforce-only.

BEGIN;

DO $precheck$
DECLARE
    v_site_id bigint;
    missing_count integer;
    missing_shift_count integer;
BEGIN
    SELECT id INTO v_site_id
    FROM "plan-workforce".t_site
    WHERE tenant = 'super-tenant' AND code = 'APS-DEMO';

    IF v_site_id IS NULL THEN
        RAISE EXCEPTION 'Workforce site APS-DEMO is missing; run Workforce-APS-demo-reference-seed.sql first.';
    END IF;

    SELECT count(*) INTO missing_count
    FROM (VALUES
        ('S1-A'), ('S1-B'), ('S1-C'), ('S1-D'), ('S1-E'),
        ('S3-CUT'), ('S3-SEW'), ('S3-WASH'), ('S3-FINISH'), ('S3-PACK')
    ) AS expected(code)
    WHERE NOT EXISTS (
        SELECT 1 FROM "plan-workforce".t_machine machine
        WHERE machine.tenant = 'super-tenant' AND machine.site_id = v_site_id AND machine.code = expected.code
    );

    IF missing_count <> 0 THEN
        RAISE EXCEPTION 'APS seed needs all 10 APS-DEMO machines; % are missing.', missing_count;
    END IF;

    SELECT count(*) INTO missing_shift_count
    FROM (VALUES ('Matin'), ('Après-midi'), ('Nuit')) AS expected(name)
    WHERE NOT EXISTS (
        SELECT 1 FROM "plan-workforce".t_shift_template shift_template
        WHERE shift_template.tenant = 'super-tenant'
          AND shift_template.site_id = v_site_id
          AND shift_template.name = expected.name
    );

    IF missing_shift_count <> 0 THEN
        RAISE EXCEPTION 'APS seed needs all 3 APS-DEMO shifts; % are missing.', missing_shift_count;
    END IF;
END;
$precheck$;

SELECT setval('"plan-aps".project_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".project_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_project), 1)), true);
SELECT setval('"plan-aps".production_line_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".production_line_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_production_line), 1)), true);
SELECT setval('"plan-aps".production_order_sequence',
              GREATEST((SELECT last_value FROM "plan-aps".production_order_sequence),
                       COALESCE((SELECT MAX(id) FROM "plan-aps".t_production_order), 1)), true);

CREATE TEMPORARY TABLE tmp_aps_demo_order (
    project_code varchar NOT NULL,
    project_name varchar NOT NULL,
    description varchar NOT NULL,
    project_priority varchar NOT NULL,
    color varchar NOT NULL,
    project_due_days integer NOT NULL,
    line_code varchar NOT NULL,
    line_name varchar NOT NULL,
    output_label varchar NOT NULL,
    unit varchar NOT NULL,
    rate_per_shift integer NOT NULL,
    target_quantity bigint NOT NULL,
    target_period varchar NOT NULL,
    machine_code varchar NOT NULL,
    order_reference varchar NOT NULL,
    order_quantity bigint NOT NULL,
    order_due_days integer NOT NULL,
    order_priority varchar NOT NULL
) ON COMMIT DROP;

INSERT INTO tmp_aps_demo_order VALUES
    ('DEMO-S1-P1', 'S1 - Véhicule thermique V1', 'Automotive project P1 from the S1 scenario.',
     'HIGH', '#1F77B4', 30, 'DEMO-S1-L1', 'S1 - Montage thermique', 'véhicule', 'vehicle',
     100, 2000, 'DAY', 'S1-A', 'DEMO-S1-CMD-001', 2000, 30, 'HIGH'),
    ('DEMO-S1-P2', 'S1 - Véhicule électrique EV2', 'Automotive project P2 from the S1 scenario.',
     'HIGH', '#FF7F0E', 35, 'DEMO-S1-L2', 'S1 - Assemblage électrique', 'véhicule', 'vehicle',
     75, 1500, 'DAY', 'S1-B', 'DEMO-S1-CMD-002', 1500, 35, 'HIGH'),
    ('DEMO-S1-P3', 'S1 - SUV hybride H3', 'Automotive project P3 from the S1 scenario.',
     'NORMAL', '#2CA02C', 40, 'DEMO-S1-L3', 'S1 - Assemblage hybride', 'véhicule', 'vehicle',
     60, 1200, 'DAY', 'S1-C', 'DEMO-S1-CMD-003', 1200, 40, 'NORMAL'),
    ('DEMO-S1-P4', 'S1 - Véhicule utilitaire U4', 'Automotive project P4 from the S1 scenario.',
     'HIGH', '#D62728', 45, 'DEMO-S1-L4', 'S1 - Ligne utilitaire', 'véhicule', 'vehicle',
     45, 900, 'DAY', 'S1-D', 'DEMO-S1-CMD-004', 900, 45, 'HIGH'),
    ('DEMO-S1-P5', 'S1 - Série spéciale S5', 'Automotive project P5 from the S1 scenario.',
     'CRITICAL', '#9467BD', 20, 'DEMO-S1-L5', 'S1 - Série spéciale', 'véhicule', 'vehicle',
     30, 300, 'DAY', 'S1-E', 'DEMO-S1-CMD-005', 300, 20, 'CRITICAL'),
    ('DEMO-S3-P1', 'S3 - Collection Sport', 'Textile project P1: technical sportswear.',
     'HIGH', '#1F77B4', 25, 'DEMO-S3-L1', 'S3 - Coupe et préparation sport', 'pièce', 'piece',
     1800, 30000, 'DAY', 'S3-CUT', 'DEMO-S3-CMD-001', 30000, 25, 'HIGH'),
    ('DEMO-S3-P2', 'S3 - Collection Denim', 'Textile project P2: denim garments and washing.',
     'HIGH', '#FF7F0E', 30, 'DEMO-S3-L2', 'S3 - Confection denim', 'pièce', 'piece',
     1200, 18000, 'DAY', 'S3-SEW', 'DEMO-S3-CMD-002', 18000, 30, 'HIGH'),
    ('DEMO-S3-P3', 'S3 - Collection Casual', 'Textile project P3: shirts and polos.',
     'NORMAL', '#2CA02C', 35, 'DEMO-S3-L3', 'S3 - Finition casual', 'pièce', 'piece',
     1500, 25000, 'DAY', 'S3-FINISH', 'DEMO-S3-CMD-003', 25000, 35, 'NORMAL'),
    ('DEMO-S3-P4', 'S3 - Vêtements professionnels', 'Textile project P4: workwear with a critical deadline.',
     'CRITICAL', '#D62728', 20, 'DEMO-S3-L4', 'S3 - Confection professionnelle', 'pièce', 'piece',
     900, 12000, 'DAY', 'S3-SEW', 'DEMO-S3-CMD-004', 12000, 20, 'CRITICAL');

INSERT INTO "plan-aps".t_project
    (id, tenant, code, name, description, priority, due_date, color, site_id, site_code, site_name,
     active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".project_sequence'), 'super-tenant', demo.project_code, demo.project_name,
       demo.description, demo.project_priority, CURRENT_DATE + demo.project_due_days,
       demo.color, site.id, site.code, site.name, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_aps_demo_order demo
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
ON CONFLICT (tenant, code) DO UPDATE
SET name = EXCLUDED.name,
    description = EXCLUDED.description,
    priority = EXCLUDED.priority,
    due_date = EXCLUDED.due_date,
    color = EXCLUDED.color,
    site_id = EXCLUDED.site_id,
    site_code = EXCLUDED.site_code,
    site_name = EXCLUDED.site_name,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

INSERT INTO "plan-aps".t_production_line
    (id, tenant, code, project_id, site_id, site_code, site_name, name, output_label, unit,
     rate_per_shift, target_quantity, target_period, yield_percent, quality_control, active,
     create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".production_line_sequence'), 'super-tenant', demo.line_code,
       project.id, site.id, site.code, site.name, demo.line_name, demo.output_label, demo.unit,
       demo.rate_per_shift, demo.target_quantity, demo.target_period, 100, true, true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_aps_demo_order demo
JOIN "plan-aps".t_project project
    ON project.tenant = 'super-tenant' AND project.code = demo.project_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
ON CONFLICT (tenant, code) DO UPDATE
SET project_id = EXCLUDED.project_id,
    site_id = EXCLUDED.site_id,
    site_code = EXCLUDED.site_code,
    site_name = EXCLUDED.site_name,
    name = EXCLUDED.name,
    output_label = EXCLUDED.output_label,
    unit = EXCLUDED.unit,
    rate_per_shift = EXCLUDED.rate_per_shift,
    target_quantity = EXCLUDED.target_quantity,
    target_period = EXCLUDED.target_period,
    yield_percent = EXCLUDED.yield_percent,
    quality_control = EXCLUDED.quality_control,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

INSERT INTO "plan-aps".t_production_line_shift
    (line_id, order_index, shift_template_id, shift_name)
SELECT line.id, shift.order_index, shift_template.id, shift_template.name
FROM tmp_aps_demo_order demo
JOIN "plan-aps".t_production_line line
    ON line.tenant = 'super-tenant' AND line.code = demo.line_code
JOIN "plan-workforce".t_shift_template shift_template
    ON shift_template.tenant = 'super-tenant' AND shift_template.name IN ('Matin', 'Après-midi', 'Nuit')
JOIN "plan-workforce".t_site site
    ON site.id = shift_template.site_id AND site.code = 'APS-DEMO'
JOIN (VALUES ('Matin', 0), ('Après-midi', 1), ('Nuit', 2)) AS shift(name, order_index)
    ON shift.name = shift_template.name
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_shift existing
    WHERE existing.line_id = line.id AND existing.shift_template_id = shift_template.id
);

INSERT INTO "plan-aps".t_production_line_machine_need (line_id, order_index, label, machine_count)
SELECT line.id, 0, 'Machine', 1
FROM tmp_aps_demo_order demo
JOIN "plan-aps".t_production_line line
    ON line.tenant = 'super-tenant' AND line.code = demo.line_code
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_machine_need existing
    WHERE existing.line_id = line.id AND existing.label = 'Machine'
);

INSERT INTO "plan-aps".t_production_line_need_machine
    (line_id, order_index, need_label, machine_id, machine_code, machine_name, speed_percent)
SELECT line.id, 0, 'Machine', machine.id, machine.code, machine.name, 100
FROM tmp_aps_demo_order demo
JOIN "plan-aps".t_production_line line
    ON line.tenant = 'super-tenant' AND line.code = demo.line_code
JOIN "plan-workforce".t_machine machine
    ON machine.tenant = 'super-tenant' AND machine.code = demo.machine_code
JOIN "plan-workforce".t_site site
    ON site.id = machine.site_id AND site.code = 'APS-DEMO'
WHERE NOT EXISTS (
    SELECT 1 FROM "plan-aps".t_production_line_need_machine existing
    WHERE existing.line_id = line.id AND existing.need_label = 'Machine'
      AND existing.machine_id = machine.id
);

INSERT INTO "plan-aps".t_production_order
    (id, tenant, code, reference, project_id, line_id, site_id, quantity, due_date, priority,
     split_allowed, min_lot_size, status, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".production_order_sequence'), 'super-tenant',
       'DEMO-' || demo.order_reference, demo.order_reference, project.id, line.id, site.id,
       demo.order_quantity, CURRENT_DATE + demo.order_due_days, demo.order_priority,
       true, 1, 'PLANNED', true, CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM tmp_aps_demo_order demo
JOIN "plan-aps".t_project project
    ON project.tenant = 'super-tenant' AND project.code = demo.project_code
JOIN "plan-aps".t_production_line line
    ON line.tenant = 'super-tenant' AND line.code = demo.line_code
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
ON CONFLICT (tenant, site_id, reference) DO UPDATE
SET project_id = EXCLUDED.project_id,
    line_id = EXCLUDED.line_id,
    quantity = EXCLUDED.quantity,
    due_date = EXCLUDED.due_date,
    priority = EXCLUDED.priority,
    split_allowed = EXCLUDED.split_allowed,
    min_lot_size = EXCLUDED.min_lot_size,
    status = EXCLUDED.status,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

-- Deliberately overloaded order: 12,000 pieces due in three days against the P4 workwear line.
INSERT INTO "plan-aps".t_production_order
    (id, tenant, code, reference, project_id, line_id, site_id, quantity, due_date, priority,
     split_allowed, min_lot_size, status, active, create_date, created_by, update_date, updated_by)
SELECT nextval('"plan-aps".production_order_sequence'), 'super-tenant',
       'DEMO-DEMO-S3-RETARD-001', 'DEMO-S3-RETARD-001', project.id, line.id, site.id,
       12000, CURRENT_DATE + 3, 'CRITICAL', true, 1, 'PLANNED', true,
       CURRENT_TIMESTAMP, 'demo.seed', CURRENT_TIMESTAMP, 'demo.seed'
FROM "plan-aps".t_project project
JOIN "plan-aps".t_production_line line
    ON line.tenant = 'super-tenant' AND line.code = 'DEMO-S3-L4'
JOIN "plan-workforce".t_site site ON site.tenant = 'super-tenant' AND site.code = 'APS-DEMO'
WHERE project.tenant = 'super-tenant' AND project.code = 'DEMO-S3-P4'
ON CONFLICT (tenant, site_id, reference) DO UPDATE
SET project_id = EXCLUDED.project_id,
    line_id = EXCLUDED.line_id,
    quantity = EXCLUDED.quantity,
    due_date = EXCLUDED.due_date,
    priority = EXCLUDED.priority,
    split_allowed = EXCLUDED.split_allowed,
    min_lot_size = EXCLUDED.min_lot_size,
    status = EXCLUDED.status,
    active = EXCLUDED.active,
    update_date = CURRENT_TIMESTAMP,
    updated_by = 'demo.seed';

SELECT project.code AS project,
       production_order.reference AS order_reference,
       production_order.quantity,
       production_order.due_date,
       production_order.priority,
       production_line.name AS production_line
FROM "plan-aps".t_production_order production_order
JOIN "plan-aps".t_project project ON project.id = production_order.project_id
JOIN "plan-aps".t_production_line production_line ON production_line.id = production_order.line_id
JOIN "plan-workforce".t_site site ON site.id = production_order.site_id
WHERE production_order.tenant = 'super-tenant'
  AND site.code = 'APS-DEMO'
  AND production_order.reference LIKE 'DEMO-S%'
ORDER BY production_order.due_date, production_order.reference;

COMMIT;
