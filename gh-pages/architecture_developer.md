# Architecture & Developer Guide

**Evolution** is architected around strict separation of concerns in pure **GDScript 4** (**Godot `4.7.2-stable`**, `Forward Plus` Vulkan renderer, `1600×960` `canvas_items`/`expand` viewport): core domain schemas and math have zero scene-node dependencies, simulation subsystems run headlessly without a GPU, and the native 3D tabletop diorama renderer + Obsidian Atlas HUD operate purely as reactive views over `EvoTypes.WorldState`.

---

## 1. Layered Subsystem Topology & Scene Tree

```mermaid
flowchart LR
    Core["Core Domain (7)<br/>types, catalog, thermodynamics, hex_math, presets, user_settings, i18n"]
    Engine["Simulation Engine (5)<br/>turn_engine, env_phase, biophys_phase, milestone_phase, decision_model"]
    Sub["Engine Subsystems (14)<br/>agency/* (4) &bull; biophys/* (9) &bull; cognitive/ollama_client"]
    World["3D Tabletop Diorama (12 + 5 Shaders)<br/>world_renderer, world_coords, world_mesh_kit, hex_terrain_3d, flora_props_3d,<br/>settlements_3d, interactions_3d, world_atmosphere_3d, world_labels_overlay,<br/>camera_rig_3d, camera_controller, shaders/* (5), legacy pixel_art_gen &amp; sprites/*"]
    UI["Obsidian Atlas HUD &amp; Modals (16)<br/>main_hud, ui_style, ui_widgets, hud/* (7), lab/* (2),<br/>diplomacy_modal, lab_modal, notebook_modal, tree_modal"]
    Main["EvoMainController (src/main.gd)"]

    Engine --> Core
    Sub --> Core
    Engine --> Sub
    World --> Core
    UI --> Core
    UI --> Engine
    Main --> Engine
    Main --> World
    Main --> UI
```

### Runtime Scene Tree (`scenes/main.tscn`)

```text
Main (Node — EvoMainController, src/main.gd)
├── WorldRenderer (Node3D — EvoWorldRenderer, src/world/world_renderer.gd)
│   ├── WorldAtmosphere3D (EvoWorldAtmosphere3D)
│   ├── HexTerrain3D (EvoHexTerrain3D)
│   ├── FloraProps3D (EvoFloraProps3D)
│   ├── Settlements3D (EvoSettlements3D)
│   └── Interactions3D (EvoInteractions3D)
├── CameraController (Node3D — EvoCameraController : EvoCameraRig3D)
│   └── DioramaCamera3D (Camera3D, FOV 34°)
└── HudLayer (CanvasLayer, layer = 10)
    ├── WorldLabelsOverlay (Control — EvoWorldLabelsOverlay, Layer 3 world badges)
    └── MainHud (Control — EvoMainHud, Obsidian Atlas HUD & 4 fullscreen modals)
```

---

## 2. Repository Directory Structure

```text
Evolution/
├── project.godot                     # Godot 4.7 project config (Forward Plus Vulkan, 1600x960 canvas_items/expand)
├── export_presets.cfg                # Desktop export targets (Linux, Windows, macOS)
├── mkdocs.yml                        # MkDocs Material documentation config (docs_dir: gh-pages)
├── .github/workflows/                # Automated verification, pages & release pipelines
│   ├── ci.yml                        # Godot 4.7.2 headless import, script check, test_runner.gd
│   ├── release.yml                   # Multiplatform desktop releases (Linux, Windows, macOS)
│   ├── deploy.yml                    # GitHub Pages MkDocs Material build & deployment
│   ├── codeql.yml                    # GitHub Actions security & quality scan
│   └── security.yml                  # PR dependency review + zizmor workflow linter
├── scenes/
│   └── main.tscn                     # Root 3D scene: Main, WorldRenderer, CameraController, HudLayer
├── gh-pages/                         # Documentation markdown pages, CSS, JS, and 19 PNG screenshots
├── src/
│   ├── main.gd                       # EvoMainController: playback loop (4.0s / 2.0s / 0.6s), tool routing, shortcuts
│   ├── core/                         # Headless domain data, constants, presets & persistence (7 scripts)
│   │   ├── types.gd                  # EvoTypes: WorldState, Deme, HexCell, Relation, LineageNode, ChronicleEntry, constants
│   │   ├── catalog.gd                # EvoCatalog: base traits, decisions, strategies, trait/strategy application
│   │   ├── thermodynamics.gd         # EvoThermodynamics: 6-axis clamping, BASE_BUDGET = 0.60 validation & balancing
│   │   ├── hex_math.gd               # HexMath: pointy-top axial math (HEX_SIZE = 240.0), spirals, brush rings, neighbors
│   │   ├── presets.gd                # EvoPresets: Rift Savanna, Darwin's Archipelago, Finite Island, Crossroads Basin (4 Realms)
│   │   ├── user_settings.gd          # EvoUserSettings: settings.json (6 keys) & user_catalog.json (custom strategies/traits)
│   │   └── i18n.gd                   # EvoI18n: ES/EN localization dictionaries & Chronicle formatters
│   ├── engine/                       # Turn orchestration, environmental cycles, cognition & evolution (19 scripts)
│   │   ├── turn_engine.gd            # EvoTurnEngine: 7-stage advance_generation & 4 god-mode brush mutations
│   │   ├── env_phase.gd              # EvoEnvPhase: seasons, 8-turn glacial cycles, flood evacuation, K recovery, ruins decay
│   │   ├── biophys_phase.gd          # EvoBiophysPhase: exact 14-step biophysical turn orchestrator
│   │   ├── milestone_phase.gd        # EvoMilestonePhase: cultural archetypes, Baldwin, speciation & macro equilibrium
│   │   ├── decision_model.gd         # EvoDecisionModel: WorkerThreadPool scheduling, chat_json/systemone routing, epochs
│   │   ├── agency/                   # Prompt construction, menu generation, forecasts & softmax sampling (4 scripts)
│   │   │   ├── action_menu.gd        # EvoActionMenu: action menu, 2-3 hop colonization BFS, border field rivals
│   │   │   ├── action_policy.gd      # EvoActionPolicy: T=0.45 sharpening, argmax preview, RNG turn sampling, directives
│   │   │   ├── outcome_forecast.gd   # EvoOutcomeForecast: quantified counterfactual pay/odds criteria for postures & actions
│   │   │   └── situation_report.gd   # EvoSituationReport: quantitative state briefing, Horizons, 12-line episodic memory
│   │   ├── biophys/                  # Specialized biophysical subphases (9 scripts)
│   │   │   ├── payoffs.gd            # EvoPayoffs: cached vector lookup, pure harvest/trade/fortify/combat/growth math
│   │   │   ├── economy_phase.gd      # EvoEconomyPhase: urban/rural harvest, trade, wall fortify, innovate, metabolize, famine
│   │   │   ├── diplomacy_phase.gd    # EvoDiplomacyPhase: aid, pacts, vassal/tribute demands & payments, unite/absorption
│   │   │   ├── conflict_phase.gd     # EvoConflictPhase: expired tributes, betrayals, border/urban raids, sieges, conquests
│   │   │   ├── settlement_phase.gd   # EvoSettlementPhase: extinction ruins, -m colonies, multi-hex unions, -w splits, isolation
│   │   │   ├── rural_hinterland.gd   # EvoRuralHinterland: tier+district quotas, crops/pasture claiming, posture yields
│   │   │   ├── epidemic_salubrity.gd # EvoEpidemicSalubrity: crowding salubrity, 15% outbreaks, pact/flow contagion, 6t immunity
│   │   │   ├── culture.gd            # EvoCulture: bilateral cultural trait diffusion on trade & proximity
│   │   │   └── relations_memory.gd   # EvoRelations: pair trust/feud/truce tracking, 0.95 trust decay, 12-item memory
│   │   └── cognitive/                # Ollama HTTP client (1 script)
│   │       └── ollama_client.gd      # EvoOllamaClient: /api/chat JSON, /v1/systemone, /api/tags & /api/pull installer
│   ├── ui/                           # Obsidian Atlas HUD modules, custom controls & 4 fullscreen modals (16 scripts)
│   │   ├── main_hud.gd               # EvoMainHud: signal hub, keyboard routing, live LLM polling & modal orchestration
│   │   ├── ui_style.gd               # EvoUiStyle: Obsidian Atlas palette, typography, interaction colors & get_pixel_icon()
│   │   ├── ui_widgets.gd             # EvoUiWidgets: BipolarBar, StatusPill, KpiCard, VectorGlyph, SparkChart, TreeCanvas, etc.
│   │   ├── diplomacy_modal.gd        # EvoDiplomacyModal: 3-tab Diplomacy & Interactions Ledger (shortcut G)
│   │   ├── lab_modal.gd              # EvoLabModal: 3-tab Strategy & Trait Forge host, injection & catalog persistence
│   │   ├── notebook_modal.gd         # EvoNotebookModal: 5-filter Naturalist's Notebook with search, settlement filter & pagination
│   │   ├── tree_modal.gd             # EvoTreeModal: zoomable Phylo-Cultural TreeCanvas & lineage highlighter
│   │   ├── hud/                      # Docked HUD panels & popovers (7 scripts)
│   │   │   ├── hud_top_bar.gd        # 4-preset selector, matchup popover, clock/weather/sea-level, thinking/mana pills, modals
│   │   │   ├── hud_stats_strip.gd    # 2–4 faction scoreboard, Diplomacy Pulse button & 200-gen 5-metric SparkChart drawer
│   │   │   ├── hud_inspector_panel.gd# Collapsible 336px 4-tab Right Inspector (Overview, Relations, Economy, Mind)
│   │   │   ├── hud_inspector_formatters.gd # KPI grids, dual trust bars, hinterland chips, ethos meters & policy distributions
│   │   │   ├── hud_banners_toasts.gd # Milestone banner (4.5s), story toast pill (3.6s) & collapsible 318px Chronicle Feed
│   │   │   ├── hud_settings_modals.gd# 4-section Settings popover (Cognitive, Rules, 3D Camera, Lang/JSON) & Ollama puller modal
│   │   │   └── hud_hotbar_dock.gd    # 4-cluster bottom dock, 5 lenses + Legend, 5 filters + Intentions, 10-slot Terraform Tray
│   │   └── lab/                      # Forge sub-editors (2 scripts)
│   │       ├── lab_strategy_editor.gd# Strategy doctrine TextEdit, BipolarVectorChart, trait toggles & matchup assignment
│   │       └── lab_thermo_form.gd    # 6-axis trait sliders, ThermoThresholdOverlay & Auto-Balance logic
│   └── world/                        # Native 3D tabletop diorama renderer, shaders & legacy sprite cache (12 + 5 + 4)
│       ├── world_renderer.gd         # EvoWorldRenderer: Node3D orchestrator, mouse hex picking & brush drag handling
│       ├── world_coords.gd           # EvoWorldCoords: HEX_RADIUS=1.0 axial↔XZ math, cell elevation & hex prism raycast
│       ├── world_mesh_kit.gd         # EvoWorldMeshKit: 34 cached low-poly vertex-colored procedural ArrayMesh generators
│       ├── hex_terrain_3d.gd         # EvoHexTerrain3D: 1-draw-call terrain mesh, count×3 RGBAF lens texture, ocean & peaks
│       ├── flora_props_3d.gd         # EvoFloraProps3D: 13 MultiMeshInstance3D foliage pools + rigid rural/ruins batch
│       ├── settlements_3d.gd         # EvoSettlements3D: Tier I–IV × 5 cultural styles, culled walls, 8 pools, <=8 hearth lights
│       ├── interactions_3d.gd        # EvoInteractions3D: Layer A roads/bridges + Layer B tactical arcs/actors & 3-beat replay
│       ├── world_atmosphere_3d.gd    # EvoWorldAtmosphere3D: 3-point lights, ACES/SSAO/Glow/Fog, 5 climates & GPUParticles3D
│       ├── world_labels_overlay.gd   # EvoWorldLabelsOverlay: Layer 3 2D nameplates, 23-slot de-overlap & off-screen pings
│       ├── camera_rig_3d.gd          # EvoCameraRig3D: FOV 34°, 360° yaw, pitch 26°–74°, distance 6–34, 6 presets
│       ├── camera_controller.gd      # EvoCameraController: scenario default yaws & right-inset map framing
│       ├── pixel_art_gen.gd          # EvoPixelArtGen: legacy v5_diorama_craft 154-key 2D sprite cache (6 HUD hotbar icons)
│       ├── shaders/                  # 5 Spatial 3D shaders
│       │   ├── terrain_3d.gdshader   # Vertex-colored hex terrain, tri-planar grain & GPU analytical lens overlay
│       │   ├── water_3d.gdshader     # Animated diorama ocean surface, depth tinting & shoreline foam
│       │   ├── foliage_wind_3d.gdshader # World-space wind sway for instanced flora MultiMeshes
│       │   ├── flag_wave_3d.gdshader # Cloth ripple shader for faction banners & settlement pennants
│       │   └── interaction_arc_3d.gdshader # 6 semantic pattern modes (non-HDR) for tactical arcs & intention vectors
│       └── sprites/                  # Legacy 2D procedural sprite generators (4 scripts + README)
│           ├── pixel_canvas.gd       # EvoPixelCanvas raster/AA & noise helpers
│           ├── terrain_sprites.gd    # EvoTerrainSprites 7 hex tiles + 27 terrain prop generators
│           ├── ui_icon_sprites.gd    # EvoUiIconSprites 37 64x64 UI/tool/status icon generators
│           ├── village_ui_sprites.gd # EvoVillageUiSprites 83 settlement/prop/villager generators
│           └── README.md             # Internal legacy sprite package notes
└── tests/                            # Automated headless tests, stress benchmark & visual capture (7 scripts)
    ├── test_runner.gd                # Headless master SceneTree suite (4 modules, 23 test methods)
    ├── test_core_domain.gd           # 4 tests: thermodynamics, catalog/presets, strategy duel/forge, serialization
    ├── test_cognitive_ollama.gd      # 3 tests: decision model/systemone payload, slot routing/sampling, async/panning
    ├── test_engine_biophys.gd        # 11 tests: payoffs, R/K, postures/ruins, commons, diplomacy, conflict, unions, epidemics, wave2
    ├── test_ui_and_world.gd          # 5 tests: wave1 telemetry, 3D world pipeline, Obsidian Atlas HUD/modals, regressions, stability
    ├── sim_emergence.gd              # Standalone multi-generation comparative emergence stress harness
    └── test_visual_capture.gd        # Windowed 1600×960 capture script generating 19 gh-pages/assets/img/*.png screenshots
```

---

## 3. Core Domain Contracts & Persistence

### Key `EvoTypes` Structures (`src/core/types.gd`)

- **`HexCell`**: Tracks axial `(q, r, s)`, `biome` (`BIOMES`, 7 states), climate (`temperature`, `humidity`, `altitude`), capacity (`current_resources`, `carrying_capacity`, `carrying_capacity_max`, `seasonal_regen_rate`), `deme_ids` (`<= 1` urban occupant per tile), rural claims (`land_use` in `["wild", "crops", "pasture"]`, `owner_deme_id`), and `ruin_turns` / `has_ruins`.
- **`Deme`**: Tracks settlement identity (`id`, `name`, `lineage_id`, `strategy_id`, `faction_slot` across `"A"|"B"|"C"|"D"`, `color`, `secondary_color`), urban footprint (`hex_id` and `urban_hex_ids` capped at `MAX_URBAN_HEXES = 3`), vitals (`population`, `energy_reserves`, `last_energy_delta`, `last_food_intake`, `last_food_need`, `last_population_delta`), health (`salubrity`, `infection_turns`, `immunity_turns`), defenses (`defense_tier` `0..3`, `merged_count`, `defense_posture` in `DEFENSE_POSTURES`, `posture_probabilities`, `posture_forecasts`), genetics/culture (`biological_trait_ids`, `cultural_trait_ids`, `baldwin_counters`, `innovation_counter`, `isolation_turns`, 3-axis `ethos` dictionary `{martial, mercantile, communal}`), cognition (`decision_model_tag`, `chosen_action`, `action_probabilities`, `action_forecasts`, `last_confidence`, `current_plan`, `last_reason`, transient `pending_raw_eval`), diplomacy (`casus_belli`, `reputation` `[-1, 1]`), and `memory` (up to `12` strings).
- **`Relation`**: Stored per unordered pair via `EvoTypes.make_pair_key(a, b)` inside `WorldState.relations`, capturing bilateral trust, `pact_turns`, `feud_turns`, `truce_turns`, active proposals (`proposal_from`, `proposal_kind`, `proposal_amount`, `proposal_gen`), and `last_event`.
- **`StrategyDef`**: Combines `id`, `name`, `description`, editable `doctrine` (`String`), `icon`, `color`, `origin` (`"base"|"user"`), `biological_trait_ids`, and `cultural_trait_ids`.
- **`WorldState` Telemetry**: `record_turn_stats(state)` appends multi-faction snapshots to `stats_history` (trimmed to `STATS_HISTORY_LIMIT = 200`); `push_event(...)` populates the transient per-turn `turn_events` feed consumed by `EvoInteractions3D` and `EvoWorldLabelsOverlay`.

### User Configuration & Custom Catalog (`EvoUserSettings`)

Unless overridden via `EvoUserSettings.config_path_override` (used by tests to stay hermetic inside `/tmp`), configuration writes to `~/.config/Evolution/` (falling back to `OS.get_user_data_dir()` when `HOME` is unset):

- **`settings.json`**: Persists exactly **6 keys**:
  ```json
  {
  	"cognitive_mode": "chat_json",
  	"primary_model": "gemma4:e4b-it-qat",
  	"systemone_model": "tev1:4b",
  	"secondary_model": "tev1:4b",
  	"dual_model_duel": false,
  	"show_intentions_overlay": false
  }
  ```
- **`user_catalog.json`**: Persists `{"strategies": [...], "traits": [...]}` authored in the 3-tab Forge.

---

## 4. 3D Tabletop Diorama Pipeline, Shaders & Legacy Sprite Cache

### Native 3D World Pipeline (`src/world/`)

Every frame is rendered in Godot 4.7 Forward Plus using procedural vertex-colored geometry, GPU instancing, and a layered visual hierarchy:

1. **Orchestration & Picking (`EvoWorldRenderer`, `EvoWorldCoords`)**:
   - `EvoWorldRenderer` (`world_renderer.gd`) owns the 5 3D child nodes (`WorldAtmosphere3D`, `HexTerrain3D`, `FloraProps3D`, `Settlements3D`, `Interactions3D`), synchronizes wind strength and turn replay timing, and converts pointer events into hex clicks/drags.
   - `EvoWorldCoords` (`world_coords.gd`) defines `HEX_RADIUS = 1.0` pointy-top axial↔XZ projection, per-biome elevation curves, and analytical **hex prism slab raycasting** for crisp mouse picking across cliff edges.
2. **Procedural Mesh Library (`EvoWorldMeshKit`)**:
   - `world_mesh_kit.gd` builds and caches **34 low-poly vertex-colored procedural `ArrayMesh` generators** (trees, rocks, crops, barns, Tier I–IV buildings across cultural styles, walls, watchtowers, caravans, warships, totems, and banners) with zero external `.glb`/`.obj` dependencies.
3. **Terrain & GPU Lenses (`EvoHexTerrain3D`)**:
   - `hex_terrain_3d.gd` bakes the entire hex island into a **1-draw-call** chamfered prism `ArrayMesh`, streams per-hex lens colors and hover/selection highlights via a compact **`count×3` `RGBAF` lens texture** sampled in `terrain_3d.gdshader`, renders an animated `120×120` subdivided ocean plane (`water_3d.gdshader`), and instances mountain peaks and coastal boulders.
4. **Flora & Rural Props (`EvoFloraProps3D`)**:
   - `flora_props_3d.gd` scatters deterministic biome vegetation across **13 `MultiMeshInstance3D` pools** animated by `foliage_wind_3d.gdshader`, plus a rigid batch for rural crop plots, pasture pens, windmills, defensive watchtowers, and decaying stone ruins.
5. **Settlements & Fortifications (`EvoSettlements3D`)**:
   - `settlements_3d.gd` renders **Tier I–IV settlements across 5 cultural styles**, generates **interior-culled perimeter walls** around contiguous multi-hex urban unions (`urban_hex_ids`), batches architectural elements into **8 MultiMesh pools** (with `flag_wave_3d.gdshader` faction banners), and budgets up to **`MAX_HEARTH_LIGHTS = 8`** warm `OmniLight3D` hearths to keep Forward Plus lighting crisp and fast.
6. **Tactical Interactions & Choreography (`EvoInteractions3D`)**:
   - `interactions_3d.gd` separates **Layer A** (persistent ground roads, bridges, and diplomatic/conflict landmarks) from **Layer B** (calm tactical arrows shaded by `interaction_arc_3d.gdshader` and bold 3D mobile actors such as trade carts, settlers, and warbands).
   - Enforces a visual clutter cap (`MAX_LAYER_B_ARCS = 5`), sequences turns through a **3-beat choreography**, and responds to inspector/chronicle hover spotlighting and selection focus.
7. **Atmosphere & Weather (`EvoWorldAtmosphere3D`)**:
   - `world_atmosphere_3d.gd` manages 3-point lighting, ACES Filmic tonemapping, SSAO, Glow, depth fog, **5 climate presets**, and camera-following weather `GPUParticles3D` (blossom petals, dust, rain, snow).
8. **Layer 3 Screen-Space Overlay (`EvoWorldLabelsOverlay`)**:
   - `world_labels_overlay.gd` projects 3D settlement anchors into crisp 2D Obsidian Atlas nameplates, priority-ranked interaction badges (`MAX_VISIBLE_BADGES = 5`), **23-slot de-overlap placement** with leader lines, and edge-clamped off-screen event pings (`MAX_OFFSCREEN_PINGS = 3`).
9. **3D Camera Rig (`EvoCameraRig3D`, `EvoCameraController`)**:
   - `DioramaCamera3D` runs at **FOV `34°`** with free `360°` yaw orbit, pitch clamped `[26°, 74°]` (default `55°`), zoom distance `[6.0, 34.0]` (default `15.5`), pan radius `MAX_PAN_RADIUS = 14.0`, scenario-specific default yaws (`preset-rift-savanna`, `preset-four-realms`), right-inset map framing (`340px` for the expanded inspector), and **6 camera presets**.

### Five Spatial 3D Shaders (`src/world/shaders/`)

| Shader File | Responsibility |
| :--- | :--- |
| **`terrain_3d.gdshader`** | Vertex-colored hex tops/bevels/skirts, subtle surface grain, and live `RGBAF` lens/selection/lineage blending. |
| **`water_3d.gdshader`** | Animated wave displacement, depth-based coastal turquoise-to-abyss gradient, and shoreline foam. |
| **`foliage_wind_3d.gdshader`** | Height-weighted world-space wind sway driven by `EvoWorldAtmosphere3D.wind_strength`. |
| **`flag_wave_3d.gdshader`** | Phase-offset cloth ripple for faction flags and banners. |
| **`interaction_arc_3d.gdshader`** | **6 semantic pattern modes** (solid, dashed, pulse, double-chevron, etc.) rendered cleanly in non-HDR color space for tactical arcs and intention previews. |

### Legacy 2D Sprite Cache (`src/world/pixel_art_gen.gd`, `src/world/sprites/*`)

`EvoPixelArtGen` (`ASSET_SCHEMA_VERSION = "v5_diorama_craft"`, **154 registered keys** cached in `assets/sprites/`) was retained as a lightweight procedural 2D cache after the move to native 3D rendering:

- **Active Runtime Consumer**: Used exclusively by `EvoUiStyle.get_pixel_icon()` to supply **6 HUD hotbar tool icons** in `EvoHudHotbarDock` (`tool_inspect`, `tree_tropical`, `tree_savanna`, `bush_arid`, `tree_tundra`, `tool_sealevel`).
- **Verification**: All 154 registered keys remain regression-tested by `tests/test_ui_and_world.gd`. See `src/world/sprites/README.md` for full internal API documentation.

---

## 5. Headless Tests, Visual Capture & Automated CI/CD

### Local Test & Simulation Commands

- **Core Deterministic Regression Suite (`4` modules, `23` test methods)**:

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

  Executes completely offline in an isolated temporary config directory (`/tmp/evolution_test_suite_*`):
  - `tests/test_core_domain.gd` (**4 tests**): thermodynamics, catalog & presets, strategy duel & Forge, serialization.
  - `tests/test_cognitive_ollama.gd` (**3 tests**): decision model & `/v1/systemone` payload, slot routing & deterministic turn sampling, non-blocking async evaluation & smooth panning.
  - `tests/test_engine_biophys.gd` (**11 tests**): payoffs & canonical scenarios, `R`/`K` trait divergence, rural defense postures & scorched ruins, tragedy of the commons, fortify/innovate/Baldwin/speciation, diplomacy/trade/aid/pacts/tribute, conflict/raids/betrayal/conquest/feuds, multi-hex unions & partial conquest, player interventions & multi-gen stability, epidemic contagion & immunity, Wave 2 emergent societies.
  - `tests/test_ui_and_world.gd` (**5 tests**): Wave 1 telemetry & i18n, `_test_3d_world_pipeline`, `_test_obsidian_atlas_hud_and_modals`, domain regressions & stats (including `EvoPixelArtGen` cache verification), clarity & stability regressions.

- **Comparative Emergence Stress Benchmark**:

```bash
godot --headless --path . --script res://tests/sim_emergence.gd
```

  Runs multi-generation preset comparisons (uses local Ollama when running).

- **Automated Visual Capture (`tests/test_visual_capture.gd`)**:

```bash
godot --path . --script res://tests/test_visual_capture.gd
```

  Captures all **19 documentation screenshots** at **`1600×960`** directly into `gh-pages/assets/img/` (or `$EVO_CAPTURE_DIR`) using live Ollama cognition by default, with an explicit **`EVO_CAPTURE_OFFLINE=1`** fallback mode for offline environments.

### GitHub Actions Pipelines (`.github/workflows/`)

| Workflow File | Trigger | Exact Scope |
| :--- | :--- | :--- |
| **`ci.yml`** | Push to `main`, Pull Requests | Installs Godot `4.7.2-stable`, runs `--import`, executes `--check-only` syntax verification on every `.gd` file under `src/` and `tests/`, and requires `tests/test_runner.gd` to exit `0`. |
| **`release.yml`** | Tag push (`v*`) or GitHub Release | Exports release binaries with Godot `4.7.2-stable` templates for **Linux (`x86_64`)**, **Windows (`x86_64`)**, and **macOS (`Universal`)**. |
| **`deploy.yml`** | Push to `main` touching `gh-pages/**`, `mkdocs.yml`, or workflow | Builds documentation with `mkdocs-material==9.7.7` and deploys to GitHub Pages. |
| **`codeql.yml`** | Push to `main`, PRs, weekly cron | Runs CodeQL `security-and-quality` checks on GitHub Actions workflows. |
| **`security.yml`** | PRs, Push to `main`, daily cron | Runs `dependency-review-action` on pull requests and `zizmor` security auditing on workflow files. |
