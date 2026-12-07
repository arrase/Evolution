# Architecture & Developer Guide

**Evolution** (`v1.0.1`) is architected around a strict acyclic layered topology in pure **GDScript 4** (**Godot `4.7.2-stable`**, `Forward Plus` Vulkan renderer, `1600×960` `canvas_items`/`expand` viewport): Layer 0 core schemas and palettes have zero engine/scene dependencies, Layer 1 simulation subsystems form an acyclic headless DAG, Layer 2A (3D Diorama) and Layer 2B (2D Obsidian Atlas HUD) have **zero cross-imports (`0 world ↔ ui`)**, and Layer 3 (`src/main.gd`) acts as the single composition root owning `WorldState`, JSON persistence, Ollama polling, and single-pass refreshes.

---

## 1. Layered Subsystem Topology & Scene Tree

```mermaid
flowchart TD
    Core["Layer 0: src/core/ (12)<br/>types, relations_store, world_stats, visual_palette, hex_math,<br/>thermodynamics, catalog, presets, user_settings, i18n, i18n_es, i18n_en"]
    Bio["Layer 1A-B: src/engine/biophys/ (12)<br/>spatial_reach, biophys_helpers, payoffs, rural_hinterland, relations_memory,<br/>economy_phase, diplomacy_phase, conflict_phase, settlement_phase, union_merge, epidemic_salubrity, culture"]
    Agency["Layer 1C: src/engine/agency/ (4)<br/>action_menu, outcome_forecast, situation_report, action_policy"]
    Cog["Layer 1D: src/engine/cognitive/ (3)<br/>ollama_http, ollama_registry, ollama_client"]
    Orch["Layer 1E: src/engine/ (7)<br/>turn_engine, env_phase, biophys_phase, trait_synthesis, macro_outcomes, milestone_phase, decision_model"]
    World["Layer 2A: src/world/ (18 + 5 Shaders)<br/>world_renderer, world_coords, camera_controller, atmosphere, hex_terrain_3d,<br/>terrain_lens_encoder, flora_props_3d, settlements_3d, settlement_builder, meshes/*, interactions/*"]
    UI["Layer 2B: src/ui/ (22)<br/>ui_style, ui_domain_meta, ui_widgets, main_hud, hud/* (incl. world_labels_overlay &amp; 4 inspector tabs),<br/>lab/* (2 typed tabs), diplomacy_modal, lab_modal, notebook_modal, tree_modal"]
    Main["Layer 3: EvoMainController (src/main.gd)"]

    Bio --> Core
    Agency --> Bio
    Agency --> Core
    Cog --> Core
    Cog --> Agency
    Orch --> Bio
    Orch --> Agency
    Orch --> Cog
    Orch --> Core
    World --> Core
    UI --> Core
    UI -. "read-only queries" .-> Bio
    Main --> Orch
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
├── CameraController (Node3D — EvoCameraController, src/world/camera_controller.gd)
│   └── DioramaCamera3D (Camera3D, FOV 34°)
└── HudLayer (CanvasLayer, layer = 10)
    ├── WorldLabelsOverlay (Control — EvoWorldLabelsOverlay, src/ui/hud/world_labels_overlay.gd)
    └── MainHud (Control — EvoMainHud, Obsidian Atlas HUD & 4 fullscreen modals)
```

---

## 2. Repository Directory Structure

```text
Evolution/
├── project.godot                     # Godot 4.7 project config (v1.0.1, Forward Plus Vulkan, GDScript warnings, 1600x960)
├── export_presets.cfg                # Desktop export targets (Linux x86_64, Windows x86_64, macOS Universal)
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
│   ├── main.gd                       # EvoMainController: @onready bindings, turn/Ollama loop, JSON I/O, single-pass refresh
│   ├── core/                         # Layer 0 — Pure domain data, palettes, presets & persistence (12 scripts)
│   │   ├── types.gd                  # EvoTypes: WorldState (string rngState, traits_catalog_version), Deme, HexCell, Relation, LineageNode, ChronicleEntry
│   │   ├── relations_store.gd        # EvoRelationsStore: pair keys, get_relation, pact/vendetta queries, erase
│   │   ├── world_stats.gd            # EvoWorldStats: single-pass compute_world_stats & record_turn_stats
│   │   ├── visual_palette.gd         # EvoVisualPalette: SSOT BIOME_COLORS, FACTION_SLOT_COLORS, LENS_COLORS, unified INTERACTION_META
│   │   ├── catalog.gd                # EvoCatalog: base traits, decisions, strategies, trait mutual exclusion & lineage sync
│   │   ├── thermodynamics.gd         # EvoThermodynamics: 6-axis clamping, BASE_BUDGET = 0.60 validation & balancing
│   │   ├── hex_math.gd               # HexMath: pointy-top axial math, spirals, brush rings, safe neighbor lookup
│   │   ├── presets.gd                # EvoPresets: pure geometry/deme builders for all 4 scenarios (zero engine calls)
│   │   ├── user_settings.gd          # EvoUserSettings: OS.get_user_data_dir() persistence (with ~/.config/Evolution/ read fallback)
│   │   ├── i18n.gd                   # EvoI18n: localization lookup, localize_world_state, short_deme_name
│   │   ├── i18n_es.gd                # EvoI18nEs: Spanish dictionary
│   │   └── i18n_en.gd                # EvoI18nEn: English dictionary
│   ├── engine/                       # Layer 1 — Acyclic simulation engine (26 scripts)
│   │   ├── turn_engine.gd            # EvoTurnEngine: start_world(), 9-stage advance_generation() & 4 god-mode brush mutations
│   │   ├── env_phase.gd              # EvoEnvPhase: mean-reverting climate, 8-turn glacial cycles, safe flood evacuation, K recovery, ruins decay
│   │   ├── biophys_phase.gd          # EvoBiophysPhase: pre-pass timer/pop snapshot + exact 13-step biophysical turn orchestrator
│   │   ├── trait_synthesis.gd        # EvoTraitSynthesis: cultural archetypes & emergent milestone trait synthesis
│   │   ├── macro_outcomes.gd         # EvoMacroOutcomes: O(1) hegemony, extinction & ecological equilibrium evaluation
│   │   ├── milestone_phase.gd        # EvoMilestonePhase: Baldwin assimilation, cultural innovation, schisms & allopatric speciation
│   │   ├── decision_model.gd         # EvoDecisionModel: WorkerThreadPool scheduling, chat_json/systemone routing, epochs
│   │   ├── agency/                   # Prompt construction, menu generation, forecasts & softmax sampling (4 scripts)
│   │   │   ├── action_menu.gd        # EvoActionMenu: pure menu builder ("none" first, relations-scanned responses)
│   │   │   ├── action_policy.gd      # EvoActionPolicy: T=0.45 sharpening, argmax preview, RNG turn sampling, solitaire policy
│   │   │   ├── outcome_forecast.gd   # EvoOutcomeForecast: quantified counterfactual pay/odds criteria for postures & actions
│   │   │   └── situation_report.gd   # EvoSituationReport: quantitative state briefing, Horizons, chunked shared state, 12-line memory
│   │   ├── biophys/                  # Specialized biophysical rules & subphases (12 scripts)
│   │   │   ├── spatial_reach.gd      # EvoSpatial: habitable vs traversable passability, social contact, conquest reach, settle corridors
│   │   │   ├── biophys_helpers.gd    # EvoBiophysHelpers: push_flow, chronicle helpers, closest urban hex
│   │   │   ├── payoffs.gd            # EvoPayoffs: cached vector lookup (versioned), pure harvest/trade/fortify/combat/growth math
│   │   │   ├── rural_hinterland.gd   # EvoRuralHinterland: tier+district quotas, crops/pasture claiming, canonical rural_yield_for_owned
│   │   │   ├── relations_memory.gd   # EvoRelations: asymmetric trust/feud/truce tracking, split tick_timers & expire_proposals
│   │   │   ├── economy_phase.gd      # EvoEconomyPhase: pre-harvest trade volume, symmetric mutual trade trust, fortify, innovate, metabolize
│   │   │   ├── diplomacy_phase.gd    # EvoDiplomacyPhase: aid, pacts, vassal/tribute demands & payments, union proposals
│   │   │   ├── conflict_phase.gd     # EvoConflictPhase: expired tributes, betrayals, border/urban raids, 2-turn sieges, conquests
│   │   │   ├── settlement_phase.gd   # EvoSettlementPhase: colonization, occupation, extinction (clears sieges), isolation
│   │   │   ├── union_merge.gd        # EvoUnionMerge: walled unions (defense_tier >= 1), asymmetric absorption (K_max boost), revalidation
│   │   │   ├── epidemic_salubrity.gd # EvoEpidemicSalubrity: crowding salubrity (0.48/0.70 thresholds), outbreaks, contagion, 6t immunity
│   │   │   └── culture.gd            # EvoCulture: horizontal cultural trait diffusion, lineage sync & ethos drift
│   │   └── cognitive/                # Ollama HTTP client & model registry (3 scripts)
│   │       ├── ollama_http.gd        # EvoOllamaHttp: shared HTTPClient GET/POST JSON & NDJSON stream framing
│   │       ├── ollama_registry.gd    # EvoOllamaRegistry: atomic /api/tags probe (monotonic revision) & /api/pull with saw_success verification
│   │       └── ollama_client.gd      # EvoOllamaClient: atomic WorkerThreadPool queue, monotonic completed revision & validated JSON parsers
│   ├── ui/                           # Layer 2B — Pure Obsidian Atlas HUD & Modals, zero world imports (22 scripts)
│   │   ├── ui_style.gd               # EvoUiStyle: Obsidian Atlas palette, typography, Theme, cached StyleBoxes & clear_cache()
│   │   ├── ui_domain_meta.gd         # EvoUiDomainMeta: UI domain label formatters over EvoVisualPalette & EvoTypes
│   │   ├── ui_widgets.gd             # EvoUiWidgets: BipolarBar, StatusPill, KpiCard, 30-icon VectorGlyph, SparkChart, build_modal_shell
│   │   ├── main_hud.gd               # EvoMainHud: layout shell, keyboard routing, popovers/modals & direct signal forwarding
│   │   ├── diplomacy_modal.gd        # EvoDiplomacyModal: 3-tab Diplomacy & Interactions Ledger (lazy tabs, shortcut G)
│   │   ├── lab_modal.gd              # EvoLabModal: 3-tab Strategy & Trait Forge shell hosting 2 typed tab Controls
│   │   ├── notebook_modal.gd         # EvoNotebookModal: 5-filter Naturalist's Notebook with 120ms debounced search & pagination
│   │   ├── tree_modal.gd             # EvoTreeModal: zoomable Phylo-Cultural TreeCanvas (cached dot-grid texture, +N diff badges)
│   │   ├── hud/                      # Docked HUD panels, inspector tabs & Layer 3 screen-space overlay (12 scripts)
│   │   │   ├── world_labels_overlay.gd # EvoWorldLabelsOverlay: dirty-gated 2D nameplates, cached HarfBuzz measurements, off-screen pings
│   │   │   ├── hud_top_bar.gd        # 4-preset selector, matchup popover, clock/weather/sea-level, thinking/mana pills, modals
│   │   │   ├── hud_stats_strip.gd    # 2–4 faction scoreboard, Diplomacy Pulse button & 200-gen 5-metric SparkChart drawer
│   │   │   ├── hud_inspector_panel.gd# Collapsible 336px 4-tab Right Inspector host & in-place village selector
│   │   │   ├── hud_inspector_formatters.gd # Pure KPI, trust, hinterland, salubrity (0.48/0.70) & ethos formatters
│   │   │   ├── inspector_overview_tab.gd  # Typed Overview tab Control
│   │   │   ├── inspector_relations_tab.gd # Typed Relations tab Control (pooled cards & 8-pill overflow)
│   │   │   ├── inspector_economy_tab.gd   # Typed Economy & Hinterland tab Control
│   │   │   ├── inspector_mind_tab.gd      # Typed Mind & Agency tab Control
│   │   │   ├── hud_banners_toasts.gd # Collapsed early-return Chronicle Feed (30 pooled rows), milestone banner & static turn toast formatter
│   │   │   ├── hud_settings_modals.gd# Pure view Settings popover & Ollama modal driven by status_revision/probe_running snapshots
│   │   │   └── hud_hotbar_dock.gd    # 4-cluster bottom dock, 5 lenses + cached Legend, 5 filters, 10-slot VectorGlyph Terraform Tray
│   │   └── lab/                      # Typed Forge sub-editor Controls (2 scripts)
│   │       ├── lab_strategy_tab.gd   # EvoLabStrategyTab: doctrine editor, BipolarVectorChart, EN-safe dirty check, Four Realms guard
│   │       └── lab_trait_tab.gd      # EvoLabTraitTab: 6-axis trait sliders, ThermoThresholdOverlay & Auto-Balance logic
│   └── world/                        # Layer 2A — Pure 3D tabletop diorama renderer, zero ui/engine imports (18 scripts + 5 shaders)
│       ├── world_renderer.gd         # EvoWorldRenderer: Node3D orchestrator, injected is_input_blocked, lightweight refresh_selection()
│       ├── world_coords.gd           # EvoWorldCoords: HEX_RADIUS=1.0 axial↔XZ math, canonical bidirectional lanes, hex prism raycast
│       ├── world_mesh_kit.gd         # EvoWorldMeshKit: compatibility facade delegating to meshes/*
│       ├── hex_terrain_3d.gd         # EvoHexTerrain3D: geometry-hashed 1-draw-call terrain, culled interior skirts, 48x48 ocean & peaks
│       ├── terrain_lens_encoder.gd   # EvoTerrainLensEncoder: pure count×3 RGBAF analytical lens texture encoder
│       ├── flora_props_3d.gd         # EvoFloraProps3D: instanced foliage, consolidated rock clusters, rural farms & ruins
│       ├── settlements_3d.gd         # EvoSettlements3D: Tier I–IV × 5 styles, 1-MultiMesh banners, update_highlights(), <=8 hearth lights
│       ├── settlement_builder.gd     # EvoSettlementBuilder: pure static architecture, interior-culled walls & grounded siege catapults
│       ├── world_atmosphere_3d.gd    # EvoWorldAtmosphere3D: 3-point lights, AgX/PCSS/SSAO/SSIL/Glow/Fog, 5 climates & GPUParticles3D
│       ├── camera_controller.gd      # EvoCameraController: FOV 34°, 360° yaw, pitch 26°–74°, distance 6–34, F fit preset, is_input_blocked
│       ├── meshes/                   # Procedural low-poly ArrayMesh generators & central cache (4 scripts)
│       │   ├── mesh_primitives.gd    # EvoMeshPrimitives: SurfaceTool primitives, ring/MultiMesh factories, water normal map, clear_cache()
│       │   ├── nature_meshes.gd      # EvoNatureMeshes: mountains, rocks, trees, crops, pastures, ruins, watchtowers
│       │   ├── settlement_meshes.gd  # EvoSettlementMeshes: Tier I–IV buildings, walls, gates, banners, villagers
│       │   └── interaction_meshes.gd # EvoInteractionMeshes: carts, warbands, catapults, bridges, arches, FX
│       ├── interactions/             # Layered 3D geopolitical choreography (4 scripts)
│       │   ├── interaction_specs.gd  # EvoInteractionSpecs: data-driven visual spec table over EvoVisualPalette
│       │   ├── route_geometry.gd     # EvoRouteGeometry: allocation-free ground/bridge polyline sampling & beveled ribbons
│       │   ├── ground_infrastructure_3d.gd # EvoGroundInfrastructure3D: Layer A roads, bridges, MultiMesh vassal plinths/crowns
│       │   └── interactions_3d.gd    # EvoInteractions3D: Layer B ribbons, kinetics, 3-beat replay, update_selection(), reset_world_state()
│       └── shaders/                  # 5 Spatial 3D shaders
│           ├── terrain_3d.gdshader   # Branch-gated cliff/biome detail & GPU analytical lens overlay
│           ├── water_3d.gdshader     # Analytical vertex swell slope, 2-tap scrolling normal map & branch-gated deep-ocean caustics/foam
│           ├── foliage_wind_3d.gdshader # World-space wind sway for instanced flora MultiMeshes
│           ├── flag_wave_3d.gdshader # MultiMesh-batched cloth ripple shader (COLOR + INSTANCE_CUSTOM)
│           └── interaction_arc_3d.gdshader # 6 semantic pattern modes (non-HDR) for tactical arcs & intention vectors
└── tests/                            # Automated headless live-SceneTree tests, stress benchmark & visual capture (7 scripts)
    ├── test_runner.gd                # Live-SceneTree headless master suite (call_deferred inside active SceneTree)
    ├── test_core_domain.gd           # Core domain: thermodynamics, catalog/presets, strategy duel/forge, serialization
    ├── test_cognitive_ollama.gd      # Cognitive/Ollama: payloads, NDJSON pull resilience, malformed JSON, async/panning
    ├── test_engine_biophys.gd        # Biophysical engine: payoffs, R/K, postures/ruins, diplomacy, conflict, unions, epidemics
    ├── test_ui_and_world.gd          # 3D world pipeline, Obsidian Atlas HUD/modals, VectorGlyph hotbar, v1.0 regressions
    ├── sim_emergence.gd              # Standalone multi-generation comparative emergence stress harness
    └── test_visual_capture.gd        # Windowed 1600×960 capture script generating 19 gh-pages/assets/img/*.png screenshots
```

---

## 3. Core Domain Contracts & Persistence

### Key `EvoTypes` Structures (`src/core/types.gd`)

- **`HexCell`**: Tracks axial `(q, r, s)`, `biome` (`BIOMES`, 7 states), climate (`temperature`, `humidity`, `altitude`), capacity (`current_resources`, `carrying_capacity`, `carrying_capacity_max`, `seasonal_regen_rate`), `deme_ids` (`<= 1` urban occupant per tile), rural claims (`land_use` in `["wild", "crops", "pasture"]`, `owner_deme_id`), and `ruin_turns` / `has_ruins`.
- **`Deme`**: Tracks settlement identity (`id`, `name`, `lineage_id`, `strategy_id`, `faction_slot` across `"A"|"B"|"C"|"D"`, `color`, `secondary_color`), urban footprint (`hex_id` and `urban_hex_ids` capped at `MAX_URBAN_HEXES = 3`), vitals (`population`, `energy_reserves`, `last_energy_delta`, `last_food_intake`, `last_food_need`, `last_population_delta`), health (`salubrity`, `infection_turns`, `immunity_turns`), defenses (`defense_tier` `0..3` adding `+35%/+75%/+125%`, `merged_count`, `defense_posture` in `DEFENSE_POSTURES` with `22%/42%/65%` rural militia and `0%/50%/80%` crop shield), genetics/culture (`biological_trait_ids`, `cultural_trait_ids`, `baldwin_counters`, `innovation_counter`, `isolation_turns`, 3-axis `ethos` dictionary `{martial, mercantile, communal}`), cognition (`decision_model_tag`, `chosen_action`, `action_probabilities`, `action_forecasts`, `last_confidence`, `current_plan`, `last_reason`, transient `pending_raw_eval`), diplomacy (`casus_belli`, `reputation` `[-1, 1]`), and `memory` (up to `12` strings).
- **`Relation`**: Stored per unordered pair via `EvoRelationsStore.make_pair_key(a, b)` inside `WorldState.relations`, capturing asymmetric bilateral opinions (`opinion_a_to_b`, `opinion_b_to_a`), grievances/favors, `pact_turns`, `feud_turns`, `truce_turns`, `vassal_of`/`vassal_turns`, active proposals, and `last_event`.
- **`StrategyDef`**: Combines `id`, `name`, `description`, editable `doctrine` (`String`), `icon`, `color`, `origin` (`"base"|"user"`), `biological_trait_ids`, and `cultural_trait_ids`.
- **`WorldState` Telemetry**: `EvoWorldStats.record_turn_stats(state)` appends multi-faction snapshots to `stats_history` (trimmed to `STATS_HISTORY_LIMIT = 200`); `rng.state` serializes as a lossless 64-bit decimal string (`"rngState"`); `traits_catalog_version` invalidates `EvoPayoffs` vector caches on live Forge edits; `state.chronicle` retains full evolutionary history intact.

### User Configuration & Custom Catalog (`EvoUserSettings`)

Unless overridden via `EvoUserSettings.config_path_override` (used by tests to stay hermetic inside `/tmp`), configuration writes to `OS.get_user_data_dir()` (`user://`) with automatic read fallback migration from legacy `~/.config/Evolution/`:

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
- **`user_catalog.json`**: Persists `{"strategies": [...], "traits": [...]}` authored in the 3-tab Forge (saved exclusively via `src/main.gd`).

---

## 4. 3D Tabletop Diorama Pipeline & Shaders

### Native 3D World Pipeline (`src/world/`)

Every frame is rendered in Godot 4.7 Forward Plus using procedural vertex-colored geometry, GPU instancing, and a layered visual hierarchy with **zero external `.glb`/`.obj` or legacy 2D sprite dependencies**:

1. **Orchestration & Picking (`EvoWorldRenderer`, `EvoWorldCoords`)**:
   - `EvoWorldRenderer` (`world_renderer.gd`) owns the 5 3D child nodes, receives `is_input_blocked: Callable` from `main.gd`, suppresses hover picking while `camera.is_dragging()`, separates full `refresh()` from lightweight `refresh_selection()` / `refresh_tool_preview()` (preserving Layer A roads on hex clicks), and tracks `visual_revision` for dirty-gated overlay updates.
   - `EvoWorldCoords` (`world_coords.gd`) defines `HEX_RADIUS = 1.0` pointy-top axial↔XZ projection, order-invariant bidirectional traffic lanes (`_canonical_perp_xz`), per-biome elevation curves, and analytical **hex prism slab raycasting**.
2. **Procedural Mesh Library (`src/world/meshes/*`)**:
   - Modularized across `EvoMeshPrimitives` (central `_cache`, `clear_cache()`, seamless water ripple normal map, SurfaceTool & MultiMesh factories), `EvoNatureMeshes`, `EvoSettlementMeshes`, and `EvoInteractionMeshes`.
3. **Terrain & GPU Lenses (`EvoHexTerrain3D`, `EvoTerrainLensEncoder`)**:
   - `hex_terrain_3d.gd` bakes the hex island into a **1-draw-call** chamfered prism `ArrayMesh` with buried interior cliff skirt culling and `(sea_level, biome, altitude)` geometry-hash skip on unchanged turns, streams per-hex lens colors via `EvoTerrainLensEncoder`'s **`count×3` `RGBAF` lens texture**, and renders a `48×48` subdivided ocean plane (`water_3d.gdshader`).
4. **Flora & Rural Props (`EvoFloraProps3D`)**:
   - Scatters deterministic biome vegetation and consolidated rock clusters across `MultiMeshInstance3D` pools animated by `foliage_wind_3d.gdshader`, plus rigid batches for rural crops, pastures, watchtowers, and stone ruins.
5. **Settlements & Fortifications (`EvoSettlements3D`, `EvoSettlementBuilder`)**:
   - Renders **Tier I–IV settlements across 5 cultural styles** with interior-culled perimeter walls, **1-draw-call MultiMesh-batched animated banners**, lightweight `update_highlights()` on clicks, and up to `MAX_HEARTH_LIGHTS = 8` warm `OmniLight3D` hearths.
6. **Tactical Interactions & Choreography (`src/world/interactions/*`)**:
   - `EvoInteractionSpecs` (data-driven table over `EvoVisualPalette`), `EvoRouteGeometry` (allocation-free bridge & ribbon sampling), `EvoGroundInfrastructure3D` (Layer A roads, bridges, MultiMesh vassal plinths/crowns), and `EvoInteractions3D` (Layer B arcs/actors, clutter cap `MAX_LAYER_B_ARCS = 5`, 3-beat choreography, `update_selection()`, `reset_world_state()`, `child.free()`).
7. **Atmosphere & Weather (`EvoWorldAtmosphere3D`)**:
   - Manages 3-point lighting, AgX tonemapping, PCSS soft sun shadows, SSAO + SSIL bounce light, Glow, depth fog, **5 climate presets**, and camera-following weather `GPUParticles3D`.
8. **3D Camera Controller (`EvoCameraController`)**:
   - Single unified camera controller (`FOV 34°`, 360° yaw, pitch `26°–74°` default `55°`, distance `6.0–34.0` default `15.5`, `F` fit map shortcut, injected `is_input_blocked` Callable, stationary `_process()` early return).
9. **Layer 3 Screen-Space Overlay (`EvoWorldLabelsOverlay` in `src/ui/hud/`)**:
   - Lives cleanly in Layer 2B (`src/ui/hud/world_labels_overlay.gd`) with zero `ui → world` imports (driven by injected `Camera3D` + data/revision Callables from `main.gd`), caching settlement label payloads & HarfBuzz text measurements and gating `queue_redraw()` on camera/viewport/HUD/data/replay dirty flags for **0 idle CPU**.

### Five Spatial 3D Shaders (`src/world/shaders/`)

| Shader File | Responsibility |
| :--- | :--- |
| **`terrain_3d.gdshader`** | Vertex-colored hex tops/bevels/skirts, branch-gated cliff strata & biome grain, and live `RGBAF` lens/selection/lineage blending. |
| **`water_3d.gdshader`** | Analytical vertex swell slope, 2-tap scrolling seamless normal/height ripple map, and branch-gated deep-ocean refraction/caustics/foam. |
| **`foliage_wind_3d.gdshader`** | Height-weighted world-space wind sway driven by `EvoWorldAtmosphere3D.wind_strength`. |
| **`flag_wave_3d.gdshader`** | MultiMesh-batched cloth ripple shader reading linear primary/secondary colors via `COLOR` + `INSTANCE_CUSTOM`. |
| **`interaction_arc_3d.gdshader`** | **6 semantic pattern modes** (solid, dashed, pulse, double-chevron, etc.) rendered cleanly in non-HDR color space for tactical arcs & intention previews. |

### Procedural Vector UI Icons (`EvoUiWidgets.VectorGlyph`)

All HUD action icons—including all **10 Terraform Hotbar slots** (`tool_inspect`, `tool_tropical`, `tool_savanna`, `tool_arid`, `tool_tundra`, `tool_raise`, `tool_lower`, `tool_enrich`, `tool_deplete`, `tool_sealevel`)—are rendered crisply via anti-aliased procedural `EvoUiWidgets.VectorGlyph` controls with zero runtime disk writes and zero legacy 2D sprite assets.

---

## 5. Headless Tests, Visual Capture & Automated CI/CD

### Local Test & Simulation Commands

- **Core Deterministic & Live-SceneTree Regression Suite (`4` modules)**:

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

  Executes completely offline inside an active live `SceneTree` (via `call_deferred`) in an isolated temporary config directory (`/tmp/evolution_test_suite_*`), verifying **0 failures, 0 script errors, 0 GDScript warnings, and 0 exit leaks**:
  - `tests/test_core_domain.gd`: thermodynamics, catalog & presets, strategy duel & Forge, lossless string `rngState` serialization, `traits_catalog_version`, `EvoVisualPalette`, `EvoWorldStats`.
  - `tests/test_cognitive_ollama.gd`: decision model & `/v1/systemone` payload, monotonic `clear_cache()`/`pop_newly_completed()`, malformed JSON & NDJSON pull resilience, `status_revision`/`probe_running`, non-blocking async evaluation & smooth panning.
  - `tests/test_engine_biophys.gd`: payoffs, `R`/`K` divergence, rural postures & scorched ruins, pre-harvest trade, mutual trust, mean-reverting climate, diplomacy, 2-turn sieges, ghost-combat guard, multi-hex walled unions, epidemic non-resurrection & contagion, Wave 2 emergent societies.
  - `tests/test_ui_and_world.gd`: Wave 1 telemetry & i18n, 3D world pipeline & bidirectional 3D lane separation, Obsidian Atlas HUD/modals, 10-slot `VectorGlyph` hotbar, EN Forge non-dirty check, Four Realms Forge guards, `TreeModal` `+N` overflow, `KEY_0` non-collision, JSON export/import round-trip & corrupt error handling, `world_labels_overlay` dirty-gating, and live-SceneTree HUD refresh latency (`< 15 ms`).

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
| **`ci.yml`** | Push to `main`, Pull Requests | Installs Godot `4.7.2-stable`, runs `--import`, executes `--check-only` syntax & warning verification on every `.gd` file under `src/` and `tests/`, and requires `tests/test_runner.gd` to exit `0`. |
| **`release.yml`** | Tag push (`v*`) or GitHub Release | Exports release binaries with Godot `4.7.2-stable` templates for **Linux (`x86_64`)**, **Windows (`x86_64`)**, and **macOS (`Universal`)**. |
| **`deploy.yml`** | Push to `main` touching `gh-pages/**`, `mkdocs.yml`, or workflow | Builds documentation with `mkdocs-material==9.7.7` and deploys to GitHub Pages. |
| **`codeql.yml`** | Push to `main`, PRs, weekly cron | Runs CodeQL `security-and-quality` checks on GitHub Actions workflows. |
| **`security.yml`** | PRs, Push to `main`, daily cron | Runs `dependency-review-action` on pull requests and `zizmor` security auditing on workflow files. |
