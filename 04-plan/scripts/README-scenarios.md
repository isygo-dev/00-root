# Scripts d'initiation des scénarios S1, S2 et S3

Scripts **d'insertion uniquement** (aucun `DELETE`, aucun `UPDATE`), un par scénario et par module. Source des scénarios :
`04-plan/docs/senario/`. Tenant `super-tenant`, schéma `plan-workforce` pour Workforce, `plan-aps` pour APS.

| Scénario | Workforce | APS |
|---|---|---|
| S1 — usine automobile AutoFactory | `S1-Automotive-Workforce-seed.sql` | `S1-Automotive-APS-seed.sql` |
| S2 — hôpital et urgences HOSPITAL CENTER | `S2-Hospital-Workforce-seed.sql` | *(aucun : scénario Workforce uniquement)* |
| S3 — usine textile TextileFactory | `S3-Textile-Workforce-seed.sql` | `S3-Textile-APS-seed.sql` |

## Ordre d'exécution
1. Démarrer les applications Workforce et APS une fois (elles créent tables et séquences).
2. Pour chaque scénario : **Workforce d'abord**, puis APS (l'APS lit le site, les postes, les machines et les compétences de Workforce ;
   un contrôle préalable arrête le script avec un message clair s'il manque quelque chose).
3. Chaque script s'exécute dans une transaction (`BEGIN` / `COMMIT`) : en cas d'erreur, rien n'est inséré.

Avec **pgAdmin** : *Query Tool* sur la base de l'application, ouvrir chaque fichier et l'exécuter en entier (F5), dans cet ordre :

1. `S1-Automotive-Workforce-seed.sql`, puis `S1-Automotive-APS-seed.sql`
2. `S2-Hospital-Workforce-seed.sql`
3. `S3-Textile-Workforce-seed.sql`, puis `S3-Textile-APS-seed.sql`

Après une erreur, exécuter `ROLLBACK;` avant de relancer. Pour jouer un événement, décommenter le bloc et **réexécuter le fichier entier** (les blocs utilisent une table temporaire créée en début de script). Les fiches de test sont à la fin de chaque document de scénario.

Les trois scénarios ont chacun leur **site** (`AUTOFACTORY`, `HOSPITAL-CENTER`, `TEXTILE-FACTORY`) et leurs propres codes
(préfixes `AF-`, `HC-`, `TX-`, `S1-`, `S3-`) : ils cohabitent avec les anciens exemples (`PLANT-LYON`, `NORTH-CLINIC`, `APS-DEMO`).

## Relancer un script
Chaque ligne est protégée par `WHERE NOT EXISTS` : relancer un script n'ajoute pas de doublon. Les données datées (besoins machine,
couverture, absences, plannings, livraisons) sont calculées **à partir du premier lundi après la date du jour** ; relancer la semaine
suivante ajoute donc une nouvelle fenêtre de deux semaines. Pour repartir de zéro il faut supprimer les données du site à la main
(ce que ces scripts ne font volontairement pas).

## Ce que contient chaque script

### S1 — AutoFactory
- **Workforce :** 192 employés (24 équipes : 8 départements × 3 postes), 11 compétences `AF-*`, 3 qualifications (haute tension,
  chariot, soudage), 3 postes (06-14, 14-22, 22-06, avec pauses), règles 3×8 sur 6 jours, 36 machines (presses, robots de soudage
  dont `RBT-014`, cabines de peinture et four à capacité > 1, bancs moteur, batterie, calibration, diagnostic, lignes de montage,
  bancs de contrôle), besoins machine par poste avec compétences et habilitations, maintenances, absences, 2 plannings brouillons
  (`AF-STAFF-…` sans production, `AF-PROD-…` avec production).
- **APS :** 5 projets (P1 à P5), 35 chaînes (7 phases par projet) qui se partagent les machines, dépendances ET (montage final),
  quantité, temporelle (séchage), qualité (conditionnelle) et inter-projets (P5 sur P2), 9 matières avec flux par chaîne, 27 livraisons
  dont un retard de batteries (48 h) et de calculateurs (72 h), matrice de changement de série, 5 commandes + une commande urgente de
  100 véhicules **inactive** (événement C).
- Deux bancs de calibration (P1, P2, P3) et deux lignes de finition : chaque chaîne peut tourner une fois par jour. La cadence
  de la carrosserie et de l'assemblage électrique absorbe les 40 min de changement de série ; `AF-PROD-…` couvre 5 jours ouvrés.

### S2 — Hospital Center
- 146 professionnels (médecins, infirmiers, aides-soignants, techniciens, administratifs), 10 équipes de service, 19 compétences,
  4 qualifications (radioprotection, réanimation, soins intensifs, bloc), 15 postes, 38 besoins de couverture sur 3 gardes
  (24 h/24, 7 j/7 pour les services continus), 8 équipements portant leurs effectifs (soins intensifs, bloc, imagerie, laboratoire,
  déchocage), absences, maintenances et un planning brouillon `HC-STAFF-…` qui autorise les besoins non couverts.
- La priorité clinique des patients (P1 à P5) est décidée par le personnel médical : elle n'est pas modélisée dans Workforce Plan.

### S3 — TextileFactory
- **Workforce :** 142 employés (9 départements), 13 compétences `TX-*`, 2 qualifications, 25 machines (coupe, préparation,
  6 lignes de confection, lavage, repassage, contrôle, emballage, broderie), nuits limitées à la coupe, la confection et le lavage.
- **APS :** 6 projets, 38 chaînes, 9 matières (dont un retard de denim de 48 h), dépendances de quantité et temporelle (séchage du
  denim), 7 commandes dont `S3-CMD-P4-URGENT` (6 000 pièces dans 5 jours, critique) **volontairement trop serrée** pour faire
  apparaître un retard projeté.

## Hypothèses et limites (à connaître)
- **Échelle réduite** (effectifs et machines) pour garder des problèmes résolubles ; les chiffres complets figurent dans les scénarios.
- **Documents sources :** les scripts ont été écrits quand les scénarios S2 et S3 étaient incomplets. Les projets S3-P5 (vestes) et S3-P6
  (personnalisés) sont des **hypothèses**, signalées comme telles dans leur description.
- **Production sur 5 jours** (lundi à vendredi) : le type de jour `WEEKDAY` ne couvre pas le samedi des scénarios à 6 jours.
- **Chaînes et lignes :** le scénario S1 décrit 15 lignes physiques partagées ; APS modélise une chaîne par projet et par phase,
  reliées aux mêmes machines Workforce. Le taux par poste d'une chaîne est la cadence journalière du projet (un poste suffit).
- **Priorités :** APS ne connaît que `CRITICAL`, `HIGH`, `NORMAL`, `LOW` ; « très haute » (S1-P2) est rendue par `HIGH`.
- **Événements du stress test** (panne du robot `RBT-014`, absences de techniciens haute tension, panne du scanner) : blocs
  **commentés** à la fin des scripts Workforce, à décommenter pour les jouer. Les événements APS (commande urgente, livraison en
  retard) sont déjà présents : la commande urgente est inactive, les livraisons en retard sont marquées `DELAYED`.
- **Capacité des machines :** avec une matrice de changement de série, Plan Core exige des machines de capacité 1 (sinon `CORE_SETUP_RESOURCE_NOT_UNARY`) : S1 et S3 n'utilisent donc que des machines unaires, avec des machines alternatives en nombre suffisant (deux fours, trois postes de préparation).
- **Règles du contrôle préalable respectées :** les machines alternatives d'un même besoin ont le même profil d'opérateurs (nombre, compétences et niveaux, qualifications) ; chaque dépendance de quantité s'appuie sur un flux de composant en sortie de la chaîne amont ; tous les plannings de démonstration autorisent les besoins non couverts.
- **Équipes d'origine :** ces scripts ne renseignent pas `home_project_id` des équipes (cela demanderait une mise à jour) ;
  l'affecter depuis l'écran des équipes pour voir les transferts entre projets.

## Anciens exemples
`Factory-Workforce-demo-seed.sql`, `Clinical-Care-demo-seed.sql`, `Workforce-APS-demo-reference-seed.sql` et `APS-S1-S3-demo-seed.sql`
restent disponibles. Deux erreurs de ces deux derniers ont été corrigées : guillemets manquants dans `nextval('…')` (deux endroits de
`Workforce-APS-demo-reference-seed.sql`) et variable `site_id` ambiguë avec la colonne du même nom dans le bloc `DO` d'`APS-S1-S3-demo-seed.sql`.
