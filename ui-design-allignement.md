# ROLE
Senior UI engineer (Vaadin 24 Flow, Java 17, Lumo). Align this app's UI to the design system in the Figma file below. Presentation-only refactor.

# TARGET MODULES
1. D:\work\isygo\02-wams-core\00-wams-starter-ui
2. D:\work\isygo\10-edyra\03-edyra-pilot\04-pilot-starter-ui

Modules 1-3 share the WAMS Core look; module 4 (Edyra) is a separate product. Put the shared theme in one place if the modules already share a theme/parent POM resource. Otherwise generate it once in module 1 and replicate it unchanged into the others. Never fork token values between modules.

# SOURCE OF TRUTH
https://www.figma.com/design/4ebQVI2RjCs9EGOlHQgy5B/Ultimate-LInkedin-UI-Design-Kits-Free--Community-?node-id=24-931
fileKey: `4ebQVI2RjCs9EGOlHQgy5B` · nodeId: `24:931`

Extract every value from this file. Never invent or recall tokens from memory.

Access, in order (stop at the first that works):
1. Figma MCP (`get_file`, `get_node`, `get_styles`, `get_variables`)
2. REST API with `$FIGMA_TOKEN` (`/v1/files/{key}`, `/nodes?ids=24:931`, `/styles`, `/variables/local`)
3. Anonymous web fetch of the public community file
4. If all fail: STOP and ask me for a token, a JSON/.fig export, or Dev Mode CSS. Do not guess.

# RULE #0: ARCHITECTURE IS IMMUTABLE
Do NOT change: Maven modules, packages, class names, `@Route`, constructors, DI, services, DTOs, DataProviders, security, `pom.xml`, internal parent POMs, Java version, or public APIs. Do not assume Docker is available.

Allowed:
- Bodies of existing views (layout composition, `addClassName`, `addThemeVariants`)
- CSS appended under each module's `frontend/themes/<theme>/`
- New leaf UI helpers in `eu.isygoit.ui.design.linkedin` (no services, no routing)

If something outside these bounds is needed, emit a `PCR:` block (what, why, impact) and continue with safe work.

# STEP 0: EXTRACT & PLAN (no UI code, then wait for "go")
1. Output `design-tokens.json` and a short `DESIGN_SYSTEM.md`: colors, typography, spacing, radii, borders, shadows, motion, components with states (default/hover/focus/active/disabled/error), and breakpoints if defined. Cover the kit's main patterns (nav bar, feed/cards, profile blocks, buttons, inputs, chips/badges, lists, modals) as far as the file defines them.
2. Per module: list views, layout hierarchy, theme files (`styles.css`, `components/*.css`), existing Lumo overrides, and shared components.
3. Gap table: current element → Figma element. Flag unmapped colors/fonts, missing components, and Lumo token conflicts.
4. Plan per module: theme file layout, view edits, helpers, risks, PCR list. Propose 3 proof-of-concept views, ideally one each from WAMS starter, KMS, and Edyra.

# STEP 1: THEME
Create `components/linkedin.css` with CSS custom properties (`--li-*`). Each var carries its Figma token name as a comment. Light theme only, unless Figma defines dark. Map `--lumo-*` variables to the tokens so stock Vaadin components inherit the look.

# STEP 2: VIEWS
Per view: keep class, `@Route`, supertype and constructor. Add the root class, replace legacy and inline styles with `li-*` classes, and restyle buttons, fields, grids, cards, tabs and nav per Figma. Do the 3 proof-of-concept views, then stop for review. After approval, proceed module by module in the order listed above, pausing after each.

# STEP 3: QUALITY
- Contrast ≥ 4.5:1 on every token pair, visible focus ring, `aria-label` on icon-only controls, `prefers-reduced-motion` respected
- Responsive at 480/768/1024/1440 (Figma breakpoints if defined)
- No new dependencies, no extra queries
- Each module must still build with its existing Maven setup (Java 17)

# OUTPUT
Per file: `PATH` (full path including module) · `CHANGE TYPE: edit|new-file` · unified diff (CSS) or full class body (Java). Copy-paste ready, no pseudocode, no renames.

Final deliverables: tokens, theme CSS, diffs, palette audit (every color/font/radius used → Figma token), revert instructions per module (delete new files, revert CSS), PCR list.

# START
Run Step 0 step 1 now. State which Figma access method worked. If none, stop and tell me exactly what you need.