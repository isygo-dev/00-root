# Données d’entrée du service de planification des emplois du temps

## Résultat de l’analyse de `01-pilot-jpa`

Le modèle actuel couvre une partie importante des données de référence et de l’emploi du temps déjà planifié : établissement, année scolaire, périodes académiques, niveaux, classes, élèves, matières et volumes horaires par niveau, enseignants, salles et créneaux d’emploi du temps. La phase 1.1 ajoute les entités de configuration hebdomadaire et d’exceptions datées décrites plus bas; la compilation du module JPA est réussie.

Il ne couvre cependant pas encore toutes les données nécessaires pour **générer** un emploi du temps : grille hebdomadaire commune et pauses, règles de séances (nombre et durée), affectations enseignant-classe-matière, disponibilités et limites de charge des enseignants, groupes pédagogiques et leurs membres, ni contraintes/objectifs de planification. Plusieurs champs existants sont proches mais insuffisants : `InstitutionProfile.openingHours` est une chaîne, `SubjectForLevel.weeklyHours` est un nombre entier au niveau, `Staff.workSchedule` est une chaîne, et `TimeTableSlot` décrit un créneau déjà affecté plutôt qu’une demande à planifier.

La colonne **Référence (`01-pilot-jpa`)** indique le modèle existant et la couverture réelle. `Absente` signifie qu’aucun champ métier dédié n’a été identifié dans les entités examinées. `Partielle` signifie qu’un champ connexe existe, mais ne porte pas la sémantique ou la précision requise.

| Objet | Champ | Req. | Type / valeurs | Exemple | Référence (`01-pilot-jpa`) | Règle / utilité |
|---|---|:---:|---|---|---|---|
| **META — demande Plan** | `meta.clientRef` | R | String | `school-2026-27-run-01` | Absente — identifiant de requête Plan, pas une entité métier pilote | Clé d’idempotence. Le `jobId` est attribué par Plan, pas fourni par l’appelant. |
| | `meta.domainName` | R | String | `school-timetable` | Absente — champ de `PlanningMeta` côté Plan | Routage / identification du domaine. |
| | `meta.version` | R | String, valeur `2.0` | `2.0` | Absente — contrat de requête Plan | La version acceptée par l’implémentation Plan est `"2.0"`. |
| | `meta.locale` | O | Code BCP 47 | `fr-TN` | Partielle — `InstitutionProfile.defaultLanguage` | Indication de langue pour l’affichage. |
| | `meta.timezone` | R | Identifiant IANA | `Africa/Tunis` | `TimeTableConfiguration.timeZone` (ajouté), avec valeurs de référence dans `InstitutionProfile.timezone` / `SchoolSite.timeZone` | Référentiel de temps local; choisir la source de vérité (site ou établissement). |
| **ÉTABLISSEMENT** | `institution.id` | R | Identifiant métier | `ECOLE_001` | `Institution.id`, `Institution.code` | Utilisé pour la traçabilité et le périmètre de la planification. |
| | `institution.name` | O | String | `Collège Jean Moulin` | `Institution.institutionProfile.displayName` / `legalName` | Affichage. |
| | `institution.timezone` | R | Identifiant IANA | `Africa/Tunis` | Partielle — `InstitutionProfile.timezone`, `SchoolSite.timeZone` | À harmoniser avec `meta.timezone`. |
| **PÉRIODE DE PLANIFICATION** | `planningPeriod.schoolYearId` | R | Référence | `SY2026` | `SchoolYear.code` | Identifie l’année scolaire visée. |
| | `planningPeriod.startDate` / `endDate` | R | Date ISO 8601 | `2026-09-01` / `2027-06-30` | `SchoolYear.startDate` / `endDate` | Bornes de validité de l’emploi du temps. |
| | `planningPeriod.academicPeriodId` | O | Référence | `TERM_1` | `AcademicPeriod.code`, dates et lien `schoolYear` | Permet de planifier un trimestre/semestre si nécessaire. |
| | `planningPeriod.exceptions` | O | Liste de dates/plages | `{ "date":"2026-11-11", "type":"holiday" }` | `SchoolCalendarException` (ajouté); `CalendarEvent` reste un calendrier d’événements généraux | Jours fériés, fermetures ou journées atypiques à exclure ou traiter séparément. |
| **SEMAINE TYPE / GRILLE** | `configuration` | R | Une configuration par année scolaire et site | `SY2026` + `SITE_01` (ou site absent pour la configuration globale) | `TimeTableConfiguration` (ajouté), unicité tenant + année + portée du site | Une configuration globale sans site est aussi limitée à une par année scolaire. |
| | `weekPatternId` | C | String | `A` | `TimeTableDaySchedule.weekPattern` (défaut `DEFAULT`) | Nécessaire pour une alternance A/B; sinon une grille hebdomadaire suffit. |
| | `slotDurationMinutes` | R | Entier positif | `55` | `TimeTableConfiguration.slotDurationMinutes` (ajouté) | Durée de base de génération des créneaux. |
| | `days` | R | Liste des 7 jours sans date | `sunday`…`saturday` | `TimeTableDaySchedule.dayOfWeek`, sans champ date; ordre exposé par `getDayOrder()` | Configurer les jours récurrents du dimanche au samedi; fermer un jour avec `active=false`. |
| | `breaks` | O | Liste de plages par jour | `12:00–13:30` | `TimeTableDaySchedule.breaks` / `TimeTableBreak` (ajoutés) | Pauses récurrentes sans date; empêche de placer des cours pendant ces plages. |
| **JOUR TYPE** | `dayOfWeek` | R | Enum `DayOfWeek` | `SUNDAY` | `TimeTableDaySchedule.dayOfWeek` (ajouté) | Une entrée par jour du dimanche au samedi; aucune date n’est stockée dans la semaine type. |
| | `active` | R | Boolean | `true` | `TimeTableDaySchedule.active` (ajouté) | Un jour fermé est conservé avec `active=false` et sans horaires ni pauses. |
| | `startTime` / `endTime` | C | Heure locale `HH:mm` | `08:00` / `17:00` | `TimeTableDaySchedule.startTime` / `endTime` (ajoutés) | Obligatoires si le jour est actif; fin strictement après début. |
| | `breaks` | O | Liste de plages/type | `[{ "startTime":"12:00", "endTime":"13:30", "type":"LUNCH" }]` | `TimeTableDaySchedule.breaks` / `TimeTableBreak` (ajoutés) | Pauses sans date, contenues dans les horaires du jour et non chevauchantes. |
| **CRÉNEAU** | `id` | R | String stable | `MON_01` | Partielle — `TimeTableSlot.id` existe pour les séances enregistrées, pas pour un catalogue de créneaux disponibles | Identifiant réutilisé par les affectations et disponibilités. |
| | `day` | R | Enum | `sunday` | `TimeTableDaySchedule.dayOfWeek` / `TimeTableSlot.dayOfWeek` | Jour de la semaine; ordre conventionnel du dimanche au samedi. |
| | `startTime` / `endTime` | R | Heure locale `HH:mm` | `08:00` / `08:55` | `TimeTableSlot.startTime` / `endTime` | Créneau de l’emploi du temps; doit être positif et hors pauses. |
| | `weekPatternId` | C | String | `A` | `TimeTableDaySchedule.weekPattern` (ajouté) | Requis pour distinguer les grilles alternées. |
| | `period` | O | Enum | `morning` / `afternoon` | Absente | Permet des préférences ou contraintes de période. |
| **NIVEAU** | `id` | R | String | `6e` | `SchoolLevel.code` | Identifiant métier stable. |
| | `name` | O | String | `Sixième` | `SchoolLevel.name` | Affichage. |
| | `cycle` | O | Enum / String | `college` | `SchoolLevel.cycle` | Règles communes par cycle. |
| | `order` | O | Entier | `1` | `SchoolLevel.orderIndex` | Tri et affichage. |
| **CLASSE / COHORTE** | `id` | R | String | `6A` | `SchoolClass.code` | Identifiant métier stable. |
| | `name` | R | String | `Sixième A` | `SchoolClass.name` | Affichage. |
| | `levelId` | R | Référence | `6e` | `SchoolClass.schoolLevel` / `schoolLevelRef` | Niveau de la classe. |
| | `schoolYearId` | R | Référence | `SY2026` | `SchoolClass.schoolYear` / `schoolYearRef` | Année scolaire de la classe. |
| | `size` | R | Entier positif | `28` | Partielle — `SchoolClass.maxStudents` est une capacité cible; effectif calculable depuis `Student.classes` | L’effectif réel est requis pour vérifier la capacité des salles. |
| | `studentIds` | C | Liste de références | `["EL001","EL002"]` | Partielle — association `Student.classes`; aucune liste de membres directement portée par `SchoolClass` | Requis pour garantir l’absence de conflits individuels entre options/groupes. |
| | `homeRoomId` | O | Référence | `ROOM_A101` | `SchoolClass.homeRoom` → `Room.code` (ajouté en 1.4) | Préférence de salle principale, non garantie par la validation stricte. |
| | `options` | O | Liste de références | `["latin"]` | Absente | Options suivies par la classe; doit être reliée à des groupes d’enseignement. |
| | `languages` | O | Liste structurée | `[{ "code":"en", "rank":1 }]` | Partielle — `Student.languages`; pas de langues/rangs LV par classe ou programme | Requis seulement si les langues restreignent les groupes ou affectations. |
| | `accessibilityNeeds` | — | — | — | Non exposé — l’exigence opérationnelle est portée par `TeachingRequirement.requiresAccessibleRoom`; aucun besoin individuel d’élève n’est déduit ni recopié | Évite de recopier ou d’inférer des données sensibles dans les classes, groupes ou demandes. |
| **MATIÈRE** | `id` | R | String | `MATH` | `Subject.code` | Identifiant métier stable. |
| | `name` | R | String | `Mathématiques` | `Subject.name` | Affichage. |
| | `category` | O | String / enum | `scientific` | `Subject.category` | Règles partagées par catégorie. |
| | `required` | O | Boolean | `true` | Partielle — `Subject.status` indique l’état de la matière, pas son caractère obligatoire dans un cursus | Ne pas confondre matière active et matière obligatoire. |
| | `requiredRoomFeatures` | O | Liste de valeurs | `["projector"]` | `TeachingRequirement.requiredRoomFeatures`; caractéristiques comparées avec `Room.equipment`, `hasProjector`, `hasWhiteboard`, `hasWiFi` | Compatibilité salle/demande. |
| | `language` | O | Code de langue | `fr` | Partielle — langues de `Staff` et `Student`, pas de langue d’enseignement sur `Subject` | Restriction d’affectation si nécessaire. |
| | `color` | O | Couleur hexadécimale | `#FF5733` | Absente sur `Subject` | Affichage uniquement. |
| **GROUPE PÉDAGOGIQUE** | `id` | C | String | `TGR000001` | `TeachingGroup.code` (généré par le serveur); `SchoolSection` reste une section administrative | Identifiant métier stable du groupe. |
| | `name` | R | String | `Latin 6A` | `TeachingGroup.name` | Libellé du groupe. |
| | `type` | R | Enum | `OPTION` / `SPLIT` | `TeachingGroup.type` | Distingue option et dédoublement. |
| | `schoolYearId` | R | Référence | `SY2026` | `TeachingGroup.schoolYear` / `schoolYearRef` | Groupe limité à une année scolaire. |
| | `classIds` | R | Liste de codes | `["6A"]` | `TeachingGroup.schoolClasses` → `SchoolClass` | Cohortes sources, y compris groupes inter-classes; les références sont validées dans le tenant et l’année. |
| | `subjectId` | — | — | — | Porté par `TeachingRequirement.subject`, pas par le groupe | Un groupe peut recevoir plusieurs demandes/matières sans dupliquer sa définition. |
| | `size` | C | Entier positif | `12` | Calculable depuis `TeachingGroup.students` si les membres sont explicitement renseignés; aucun effectif séparé | Sans liste de membres, l’effectif et les conflits individuels ne sont pas connus. |
| | `studentIds` | C | Liste de codes | `["EL010","EL011"]` | `TeachingGroup.students` → `Student` | Références minimales (codes seulement); chaque élève doit appartenir à au moins une classe source. |
| **DEMANDE D’ENSEIGNEMENT** | `id` | R | String | `TRQ000001` | `TeachingRequirement.code` (généré par le serveur); `TimeTableSlot` reste une séance planifiée | Identifiant stable de la demande. |
| | `schoolYearId` | R | Référence | `SY2026` | `TeachingRequirement.schoolYear` / `schoolYearRef` | Année de la demande. |
| | `classId` ou `groupId` | R | Référence | `6A` ou `TGR000001` | `TeachingRequirement.schoolClass` ou `teachingGroup` | Exactement une cible; la classe/le groupe doit appartenir à l’année et au tenant. |
| | `subjectId` | R | Référence | `MATH` | `TeachingRequirement.subject`; validé contre `SubjectForLevel` pour chaque niveau cible | Matière à planifier. |
| | `teacherIds` | C | Liste de références | `["T001","T014"]` | `TeachingRequirement.candidateTeacherCodes`; l’affectation du créneau conserve aussi `TimeTableSlot.teachingRequirement` | Liste facultative des enseignants candidats; vide signifie tous les enseignants qualifiés. |
| | `sessionsPerWeek` | R | Entier positif | `4` | `TeachingRequirement.sessionsPerWeek` | Nombre exact de séances à placer. |
| | `sessionDurationMinutes` | R | Entier positif | `55` | `TeachingRequirement.sessionDurationMinutes` | Durée de chaque séance. |
| | `consecutiveSlots` | O | Entier positif | `2` | `TeachingRequirement.consecutiveSlots` | Nombre maximal de créneaux consécutifs; ne dépasse pas le nombre hebdomadaire. |
| | `preferredPeriod` | O | Enum | `MORNING` | `TeachingRequirement.preferredPeriod` | Préférence souple, sauf contrainte explicite. |
| | `maxSessionsPerDay` | O | Entier positif | `2` | `TeachingRequirement.maxSessionsPerDay` | Limite quotidienne; ne dépasse pas le nombre hebdomadaire. |
| | `requiredRoomType` / `requiredFeatures` | O | String / liste | `laboratory` | `TeachingRequirement.requiredRoomType` / `requiredRoomFeatures` | Filtre les salles compatibles. |
| | `weeklyHours` (source) | O | Nombre avec unité définie | `4` heures | Partielle — `SubjectForLevel.weeklyHours` (`Integer`), niveau uniquement | Donnée curriculaire actuelle; à convertir explicitement en séances/durées, sans supposer que les heures entières suffisent. |
| **ENSEIGNANT** | `id` | R | String | `T001` | `Teacher.code` | Identifiant métier stable. |
| | `name` | O | String | `Marie Dupont` | Partielle — `Teacher.staffRef` vers `Staff.firstName` / `lastName` | Affichage; préférer la relation Staff existante. |
| | `subjectIds` | R | Liste de références | `["MATH"]` | `Teacher.mainSubjectRef`, `Teacher.secondarySubjects` | Le profil pédagogique structuré appartient à `Teacher`; les qualifications textuelles ne remplacent pas ces références. |
| | `classIds` | C | Liste de références | `["6A","6B"]` | Absente — `Teacher.teachingLevels` limite par niveau, pas par classe | À modéliser si l’affectation est limitée à certaines classes. |
| | `maxMinutesPerWeek` | O | Entier positif | `5940` | `TeacherPlanningProfile.maxWeeklyMinutes` (minutes d’enseignement) | Plafond hebdomadaire réutilisable par année scolaire; distinct des heures contractuelles. |
| | `contractMinutesPerWeek` | O | Entier positif | `5940` | Partielle — `Staff.weeklyHours` | Distinguer heures contractuelles et heures enseignées/maximales. |
| | `maxMinutesPerDay` | O | Entier positif | `360` | `TeacherPlanningProfile.maxDailyMinutes` | Plafond journalier vérifié sur les emplois actifs de l’année. |
| | `maxDaysPerWeek` | O | Entier positif | `5` | `TeacherPlanningProfile.maxDaysPerWeek` | Limite de présence hebdomadaire. |
| | `availability.availableDays` | O | Jours par motif | `A: ["monday","tuesday"]` | `TeacherPlanningProfile.workingDays` / `TeacherWorkingDay` | Jours travaillés par motif `DEFAULT`, `A` ou `B`; un motif A/B peut reprendre les règles `DEFAULT`. |
| | `availability.unavailableSlots` | O | Plages par jour et motif | `A, monday, 10:00–11:00` | `TeacherPlanningProfile.weeklyRules` / `TeacherWeeklyTimeRule` | Indisponibilités récurrentes strictes en heures locales. |
| | `availability.datedUnavailability` | O | Périodes datées | `2026-10-12–2026-10-13` | `TeacherPlanningProfile.datedUnavailabilities` / `TeacherDatedUnavailability` | Heures facultatives; sans heures, la journée entière est indisponible. |
| | `availability.preferences` | O | Plages pondérées | `A, monday, 08:00–09:00, weight=-5` | `TeacherWeeklyTimeRule` de type `PREFERRED` | Préférence souple stockée; le validateur actuel ne l’optimise pas. |
| | `maxConsecutiveSlots` | O | Entier positif | `3` | `TeacherPlanningProfile.maxConsecutiveSessions` | Limite les séances consécutives, vérifiée par le validateur. |
| | `status` / `role` | O | Enum | `active` / `professor` | Partielle — `Teacher.status`, `Staff.role` | État/ rôle administratif; vérifier l’éligibilité à partir des deux entités. |
| **SALLE** | `id` | R | String | `ROOM_A101` | `Room.code` | Identifiant métier stable. |
| | `name` | O | String | `Salle 101` | `Room.name` | Affichage. |
| | `type` | R | Enum | `standard` / `laboratory` / `gymnasium` | `Room.type` (`IEnumRoomType`) | Doit correspondre au besoin du cours. |
| | `capacity` | R | Entier positif | `30` | `Room.capacity` (nullable) | À rendre renseignée et positive pour toute salle planifiable. |
| | `features` | O | Liste de valeurs | `["projector"]` | `Room.equipment`, `hasProjector`, `hasWhiteboard`, `hasWiFi` | Normaliser les valeurs de caractéristiques. |
| | `building` / `floor` | O | String / String | `A` / `1` | `Room.building` / `floor`; `SchoolSite` fournit le site et le fuseau | Sert à calculer/minimiser les déplacements si les règles sont ajoutées. |
| | `accessible` | O | Boolean | `true` | `Room.accessible` (ajouté en 1.4) | Indicateur opérationnel de salle accessible; aucune donnée individuelle d’élève n’est stockée ici. |
| | `availability` | O | Disponibilités et fermetures | `vendredi, 09:00–12:00` | `Room.availabilityPeriods`, `Room.closedDates` | Déjà configurées sur la salle; le validateur vérifie chaque occurrence selon le jour, l’heure et les dates de validité/fermeture. |
| **CONTRAINTE** | `id`, `type`, `enforcement` | R | ID, type catalogue, `STRICTLY_REQUIRED` / `SOFT` / autres types supportés | `C1`, `no_overlap`, `STRICTLY_REQUIRED` | Absente de `01-pilot-jpa`; portée par le contrat Plan | Les types doivent appartenir au catalogue de contraintes de l’API Plan. |
| | `scope` | R | Objet typé | `{ "kind":"tag", "value":"class-6A" }` | Absente | Cible la contrainte sur les ressources/tâches concernées. |
| | `params` | C | Objet typé par contrainte | `{ "groupByTagPrefix":"class-" }` | Absente | Paramètres validés par le type de contrainte. |
| | `weight` / `tier` | C | Nombre positif / entier | `3` / `0` | Absente | Poids et priorité des contraintes souples, selon les sémantiques Plan. |
| | `relaxation` | O | Politique | `{ "authorized":true,"priority":10 }` | Absente | Une contrainte stricte ne doit jamais être relâchée. |
| **OBJECTIF** | `id`, `type`, `weight`, `tier` | R | ID, type catalogue, nombre, entier | `O1`, `minimize_slot_cost`, `10`, `0` | Absente de `01-pilot-jpa`; catalogue côté Plan | Vérifier le type via `/capabilities`; `minimize_student_gaps` n’est pas à considérer disponible sans confirmation/implémentation. |
| **OPTIONS DU SOLVEUR** | `engine` | O | `cp_sat` / `timefold` | `cp_sat` | Absente — configuration de la requête Plan | Choix du moteur supporté. |
| | `maxTimeSeconds` | O | Entier positif | `120` | Absente — configuration de la requête Plan | Limite de calcul. |
| | `numWorkers` | O | Entier borné | `8` | Absente — configuration de la requête Plan | Parallélisme, plafonné par la configuration du service. |
| | `seed` / `logSearch` | O | Entier / Boolean | `42` / `false` | Absente — configuration de la requête Plan | Reproductibilité et diagnostic. |
| | `relaxationLevels` | O | Liste d’identifiants de contraintes | `["C1"]` | Absente — configuration de la requête Plan | Liste des contraintes relaxables autorisées; ce ne sont pas des libellés de niveaux génériques. |
| **RÉSULTAT À PERSISTER** | `timetable`, `slots`, références enseignant/matière/salle | R après résolution | Entités métier | — | Déjà présent — `TimeTable`, `TimeTableSlot` | Le modèle existant peut stocker une partie du résultat; vérifier le rattachement au job Plan et les groupes multi-classes avant d’y écrire. |

## Plan de mise à jour des modèles

L’objectif est d’ajouter les données métier manquantes sans transformer les entités JPA en copie du DTO générique Plan. Les options du solveur, contraintes et objectifs restent des éléments de la requête Plan, sauf besoin explicite de sauvegarder des profils réutilisables. Les entités existantes `TimeTable` / `TimeTableSlot` restent le modèle de résultat, pas le modèle de demande. Dans la colonne `done`, `[x]` signifie que les modèles de l’étape sont ajoutés et compilent; `[ ]` signifie que l’étape n’a pas été réalisée.

| Étape | Modèles concernés | Mise à jour planifiée | Critère d’acceptation | done |
|---|---|---|---|:---:|
| **1.1 — Période et calendrier scolaire** | `SchoolYear`, `AcademicPeriod`, `InstitutionProfile`, `SchoolSite`; `TimeTableConfiguration`, `TimeTableDaySchedule`, `TimeTableBreak`, `SchoolCalendarException` | Définir la source de vérité des dates et du fuseau. Ajouter une configuration structurée de semaine type (jours sans date, dimanche à samedi, heures d’ouverture, pauses, durée de grille, semaines A/B) liée à l’année/site. Prévoir des exceptions datées. Ne pas utiliser `openingHours` comme source machine tant qu’il reste libre. | Les modèles stockent la grille hebdomadaire sans date (dimanche à samedi), les pauses et les exceptions datées. | [x] |
| **1.2 — Demandes et groupes pédagogiques** | `SubjectForLevel`, `SchoolClass`, `Student`; `TeachingRequirement`, `TeachingGroup` et relations classe/membres | Conserver `SubjectForLevel.weeklyHours` comme donnée curriculaire. Les demandes explicites portent exactement une classe ou un groupe, une matière, un nombre hebdomadaire de séances, leur durée et des préférences/besoins de salle. Les groupes génériques portent l’année, le type et une ou plusieurs classes sources; leurs membres élèves sont optionnels et exposés par codes uniquement. Ajouter CRUD tenant-aware, validation des références et clients Feign. L’effectif est dérivé de la liste de membres quand elle existe; les enseignants candidats sont renseignés en 1.3. | Chaque demande exprime des séances individuelles; les références classe/groupe/matière sont validées. Les conflits individuels sont calculables uniquement pour les groupes dont les membres sont renseignés. | [x] |
| **1.3 — Affectations et disponibilités des enseignants** | `Teacher` (matières et niveaux), `TeachingRequirement.candidateTeacherCodes`, `TimeTableSlot.teachingRequirement` / `weekPattern`; `TeacherPlanningProfile`, `TeacherWorkingDay`, `TeacherWeeklyTimeRule`, `TeacherDatedUnavailability` | Profil pédagogique déplacé vers `Teacher`; candidats validés dans le tenant contre matière et niveaux cibles. Profils annuels CRUD avec jours par motif, indisponibilités récurrentes/datées, préférences pondérées et limites de charge. Le validateur applique candidats, disponibilités et plafonds aux emplois et remplacements. Le transfert des anciennes associations persistées Staff→Teacher reste manuel; les classes éligibles découlent de la demande, sans liste d’affectations enseignant-classe autonome. | Le validateur vérifie les enseignants candidats, leurs disponibilités récurrentes/datées et leurs limites sans interpréter une chaîne libre; les préférences restent stockées mais ne sont pas optimisées faute de solveur intégré. | [x] |
| **1.4 — Salles et accessibilité** | `Room`, `RoomAvailabilityPeriod`, `TeachingRequirement`, `SchoolClass` | Réutiliser la salle existante et ses disponibilités; ajouter `Room.accessible`, `TeachingRequirement.requiresAccessibleRoom` et le lien facultatif `SchoolClass.homeRoom`. Ne pas recopier l’effectif : dériver les classes depuis leurs membres/capacité et les groupes depuis leurs membres (ou, à défaut, la somme des classes sources). Valider type, équipements, accessibilité, capacité, fermetures/plages et collisions de salle. | Le validateur refuse toute salle incompatible ou indisponible; l’interface de configuration expose le besoin d’accessibilité et l’indicateur de salle sur une seule page, sans créer de données médicales individuelles. | [x] |
| **1.5 — Adaptateur vers Plan et sauvegarde du résultat** | `TimeTablePlanRun`; `TimeTable.planningRun`; service de mapping hors JPA; `TimeTable`, `TimeTableSlot` | Construire une requête Plan IR 2.0 avec une tâche par séance, les ressources enseignant/salle/classe, la grille hebdomadaire et les indisponibilités. Soumettre le job de façon idempotente, permettre son actualisation asynchrone, puis créer un brouillon par classe active après vérification complète du résultat. La portée actuelle est une semaine récurrente `DEFAULT` pour toutes les classes actives de l’année; une portée site et les horaires ponctuels `SPECIAL_HOURS` sont refusés. Les règles non prises en charge (préférences, période préférée, séances/jours consécutifs, plafond de jours) sont refusées plutôt qu’ignorées. | Le job est traçable et actualisable; un résultat complet et valide crée des brouillons `DEFAULT` pour toutes les classes sans modifier les emplois publiés. | [x] |
| **1.6 — Migration et tests** | Migrations de schéma, repositories, services, DTO/mappers et tests du module pilote | Ajouter les colonnes/tables et relations avec compatibilité des données existantes; définir les règles de suppression/archivage et les indexes. Tester migrations, validation de références, conversion des fuseaux/ticks, disponibilités, groupes, capacité et persistance d’un résultat. | Migration sur base existante sans perte; cas nominal et cas d’infaisabilité couverts par tests. | [ ] |

## Gestion de la configuration dans EDYRA

La configuration se gère depuis une seule page, ouverte par **Configure time table** dans la vue des emplois du temps. L’année scolaire sélectionnée est transmise à la page; **Back to time table** la restaure. La page édite le fuseau, la durée de créneau, les sept jours récurrents (dimanche à samedi), leurs pauses et les exceptions datées. Le site est sélectionnable; une portée sans site représente la configuration globale de l’année. La section **Données pédagogiques de planification** permet aussi de gérer, dans cette même page, les groupes, demandes, enseignants candidats et profils annuels d’affectation/disponibilité, ainsi que l’indicateur d’accessibilité des salles. Les disponibilités hebdomadaires et fermetures restent dans la fiche CRUD de la salle existante.

L'API privée `/api/v1/private/timetable-configuration` expose l'agrégat `TimeTableConfigurationDto` pour charger et sauvegarder ensemble la configuration, les jours, les pauses et les exceptions. Les jours et exceptions ne sont pas exposés comme écrans CRUD séparés.

Les phases 1.2 et 1.3 exposent les CRUD tenant-aware `/api/v1/private/teaching-group`, `/api/v1/private/teaching-requirement` et `/api/v1/private/teacher-planning-profile`, avec DTO, mapper, service, contrôleur et client Feign. Les DTO de groupe transportent les codes des classes et élèves, sans recopier les données personnelles des élèves. À la création, les codes sont attribués par le serveur; les services vérifient le tenant, l’année scolaire, les classes sources, l’appartenance des élèves et la compatibilité matière/niveau. En phase 1.4, l’API Room existante transporte le nouvel indicateur accessible et l’API de classe le code facultatif de salle principale, validé dans le tenant. La phase 1.5 expose les opérations de soumission/actualisation du job Plan; `TimeTablePlanRun` conserve le lien idempotent entre tenant, année, référence client et job, et les résultats applicables sont enregistrés comme brouillons par classe.

## Conditions de validation avant planification

- Chaque identifiant métier et référence doit être stable et valide dans le tenant et l’année scolaire concernés.
- Les créneaux sont générés à partir d’une semaine type, puis convertis en `Slot` Plan dont les dates sont des instants ISO-8601 alignés sur `horizon.tickSeconds`. Les durées de séance doivent être des multiples de ce tick.
- Chaque demande de cours exprime un nombre exact de séances et une durée. La conversion depuis `SubjectForLevel.weeklyHours` doit définir explicitement ce que signifie une heure de cours.
- `TimeTableSlot.weekPattern` accepte `DEFAULT`, `A` ou `B`; les motifs A/B distincts ne sont pas considérés comme chevauchants. Les anciens créneaux sans valeur sont interprétés comme `DEFAULT`.
- La validation des disponibilités exige de rattacher le créneau à la demande pédagogique pour appliquer sa liste de candidats. Les préférences pondérées sont persistées mais ne sont pas appliquées par un solveur.
- Une demande liée vérifie le type et les caractéristiques de la salle, l’accessibilité explicite, la capacité calculée depuis les relations existantes, ses périodes/dates de fermeture, puis les collisions de créneaux. Le home-room de classe reste une préférence et n’impose pas l’affectation.
- Les données de groupes et d’élèves sont requises si le service doit éviter les conflits individuels liés aux options/dédoublements. Sans elles, seule l’absence de chevauchement par classe/groupe peut être garantie.
- Les contraintes et objectifs transmis doivent être reconnus par le catalogue réel de Plan; les valeurs du tableau ne créent pas à elles seules une fonctionnalité solver.
- Les résultats ne doivent être persistés en `TimeTable` / `TimeTableSlot` qu’après validation des références et du statut de résolution.
- L’adaptateur 1.5 planifie seulement la semaine récurrente `DEFAULT` sur l’ensemble des classes actives de l’année. Les configurations propres à un site et les exceptions `SPECIAL_HOURS` sont refusées; les contraintes non mappées sont également refusées pour éviter une génération qui les ignorerait silencieusement.
- Une résolution applicable crée un brouillon par classe; elle ne remplace ni ne publie un emploi existant. Les disponibilités datées des enseignants et des salles sont converties en plages récurrentes sûres communes aux occurrences de l’année.

**Conclusion :** les phases 1.1 à 1.5 fournissent le calendrier structuré, les demandes/groupes pédagogiques, les candidats enseignants et leurs profils annuels, la validation des salles, ainsi que l’adaptateur asynchrone Plan avec sauvegarde des brouillons. Le transfert Staff→Teacher des données existantes reste à exécuter sur les bases concernées. Certaines règles de planification ne sont pas encore représentables par l’adaptateur et bloquent donc la génération; les préférences ne sont pas optimisées et les conflits individuels ne peuvent être garantis que lorsque les membres des groupes sont renseignés.
