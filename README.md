# Evolution

[![CI](https://github.com/arrase/Evolution/actions/workflows/ci.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/ci.yml)
[![CodeQL](https://github.com/arrase/Evolution/actions/workflows/codeql.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/codeql.yml)
[![Security Audit](https://github.com/arrase/Evolution/actions/workflows/security.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/security.yml)

**Evolution** is an interactive bio-cultural and evolutionary population simulator built with **Godot 4.7** (`4.7.2-stable`, **Forward Plus** Vulkan 3D renderer). It renders **91-hex (`map_radius = 5`, `EvoWorldCoords.HEX_RADIUS = 1.0`)** worlds as a tactile **3D tabletop diorama** driven by 5 custom spatial shaders (`terrain_3d.gdshader`, `water_3d.gdshader`, `foliage_wind_3d.gdshader`, `flag_wave_3d.gdshader`, `interaction_arc_3d.gdshader`), a full 360° free-orbit 3D camera, and the dark glass **Obsidian Atlas** HUD.

Rather than commanding individual units directly, you act as the **Selective Pressure** and **Evolutionary Architect**—configuring **1v1 Evolutionary Strategy Duels (`Strategy A ⚔️ Strategy B`)** or watching **4-faction multipolar geopolitics** unfold across **The Crossroads Basin**, forging custom strategies and traits, and shaping climates, terrain altitude, sea levels, and habitat carrying capacity ($K$). Meanwhile, single-deme-per-hex subpopulations (*demes*) autonomously choose a **Defense Posture**, a **Domestic Focus**, and a **Foreign Action** via local Ollama LLMs—cultivating adjacent rural hinterlands (`crops` and `pasture`), managing urban salubrity (`salubrity`), erecting 3D perimeter fortifications, waging 2-turn sieges or extracting tributary vassalage, uniting into multi-hex walled conurbations (`urban_hex_ids`, up to `3` districts), undergoing cultural schisms, or diverging into new species.

![The Rift and the Savanna — 91-Hex 3D Tabletop Diorama & Obsidian Atlas HUD](gh-pages/assets/img/screenshot_rift_savanna.png)

---

## Key Features

### 1. Evolutionary Strategies, Evolving 3-Axis Ethos & Multipolar Factions
Before launching a simulation at Generation 0, you configure which **Evolutionary Strategies** (`EvoTypes.StrategyDef`) compete across the 91-hex world—either in **1v1 Strategy Duels (`A` vs. `B`)** or in the **4-Faction Crossroads Basin (`A`, `B`, `C`, `D`)**—or forge your own in the **Strategy & Trait Forge** (persisted automatically to `user://user_catalog.json` via `OS.get_user_data_dir()`, with automatic fallback migration from `~/.config/Evolution/`). Each strategy bundles compatible biological adaptations, cultural traditions, a natural-language **Doctrine**, and an initial **3-Axis Ethos** (`martial`, `mercantile`, `communal`) that drifts organically from actions and can erupt into a **`cultural_schism`** milestone:

| Strategy ID | Emblem & Name (EN / ES) | Color | Bundled Traits (`bio-*` + `cul-*`) | Evolutionary Philosophy |
| :--- | :--- | :---: | :--- | :--- |
| `strat-cooperation` | 🤝 **Cooperative Alliance**<br>*Alianza Cooperativa* | `#10B981` | `bio-k-strategy`, `bio-social-instinct` + `cul-communal-conservation` | Fosters social cohesion, communal habitat conservation, sanitation, and formal alliance pacts. |
| `strat-expansion` | 🧭 **Expansionist Pioneers**<br>*Pioneros Expansionistas* | `#3B82F6` | `bio-r-strategy`, `bio-thermal-tolerance`, `bio-social-instinct` + `cul-fire-processing` | Fast reproduction, high mobility, and thermal tolerance to colonize new corridors and territories. |
| `strat-trade` | ⚖️ **Merchant League**<br>*Liga Mercantil* | `#F59E0B` | `bio-k-strategy`, `bio-encephalization` + `cul-interdeme-barter` | Drives inter-village barter, commercial symbiosis, trust building, and horizontal cultural diffusion. |
| `strat-war` | ⚔️ **Conquering Horde**<br>*Horda Conquistadora* | `#EF4444` | `bio-r-strategy`, `bio-social-instinct` + `cul-warrior-expansion`, `cul-extraction-tools` | Aggressive martial expansion, border raids, tributary coercion, and intensive extraction to dominate rivals. |
| `strat-innovation` | 🔬 **Innovator Technocrats**<br>*Tecnócratas Innovadores* | `#A855F7` | `bio-encephalization`, `bio-digestive-spec` + `cul-fire-processing`, `cul-extraction-tools` | High encephalization, thermal food processing, and specialized extraction toolkits to accelerate cultural innovation. |

### 2. Native 3D Tabletop Diorama, 4-Tier × 5-Style Urbanism, Rural Postures & Salubrity
Every scenario operates on a **`91`-hex (`map_radius = 5`, `EvoWorldCoords.HEX_RADIUS = 1.0`)** pointy-top axial 3D grid rendered through a dedicated 3D diorama pipeline:

- **Batched 3D Terrain, Flora & Atmosphere:** `EvoHexTerrain3D` builds the entire sculpted hex terrain in a **1-draw-call** batched mesh shaded by `terrain_3d.gdshader` alongside animated water (`water_3d.gdshader`). `EvoFloraProps3D` instances wind-animated 3D trees, foliage, crop fields, pastures, and ruins (`foliage_wind_3d.gdshader`). `EvoWorldAtmosphere3D` provides 3-point AgX lighting with PCSS soft sun shadows, SSAO + SSIL bounce light, and weather particle systems synchronized with telegraphed multi-turn weather cycles (`normal`, `wet_bloom`, `drought`, `frost`).
- **4-Tier × 5-Style 3D Settlements (`EvoSettlements3D`, `Deme.get_village_tier()`):** Each inhabited hex belongs to a single settlement (`cell.deme_ids.size() <= 1`), while unified cities can span up to **`3` contiguous urban districts (`urban_hex_ids`)** rendered in 5 distinct architectural styles with animated heraldic banners (`flag_wave_3d.gdshader`) and interior-culled 3D perimeter walls:
  - **`I · Camp / Campamento` (`tier == 1`):** Frontier camp (`population < 120`, `defense_tier == 0`) relying entirely on local hex foraging (`URBAN_FORAGE_MULT = 1.0`).
  - **`II · Village / Aldea` (`tier == 2`):** Settled village (`population >= 120` or `defense_tier >= 1`) claiming up to **`1` adjacent rural hinterland hex** (`URBAN_FORAGE_MULT = 0.90`).
  - **`III · Town / Villa` (`tier == 3`):** Urbanized town (`population >= 240`, or `>= 170` with fortifications or prior absorption); wild foraging drops (`URBAN_FORAGE_MULT = 0.65`) while rural capacity grows to **`2` adjacent hinterland hexes**.
  - **`IV · Metropolis / Metrópolis` (`tier == 4`):** Monumental walled city (`population >= 380`, or `>= 280` with `defense_tier >= 2`, `merged_count >= 1`, or multi-hex union `is_multi_hex()`); wild foraging drops to `0.40` while cultivating up to **`4` adjacent rural hinterland hexes** (`+1` bonus rural slot per extra urban district).
- **Rural Hinterlands (`crops` & `pasture`), Defense Postures & 3-Turn Ruins (`ruin_turns`):**
  - Tier II–IV settlements automatically claim adjacent uninhabited passable hexes, converting fertile biomes into wheat fields (`crops`) and arid/tundra biomes into livestock pastures (`pasture`).
  - Every turn, each settlement selects a **Defense Posture (`DEFENSE_POSTURES`)**: **`open_harvest`** (`100%` harvest, `22%` rural militia, `0%` crop shield), **`patrol_fields`** (`90%` harvest, `42%` rural militia, `50%` crop shield), or **`mobilized_garrison`** (`78%` harvest, `65%` rural militia, `80%` crop shield). Fortification tiers (`defense_tier: 1..3`) add `+35%` / `+75%` / `+125%` urban wall defense.
  - Pillaged rural parcels lose up to `26.0` biomass and are scorched into **3-turn persistent stone ruins (`ruin_turns = 3`, `has_ruins = true`)** before recovering for re-cultivation.
- **Urban Salubrity, Epidemic Contagion & Post-Epidemic Immunity (`EvoEpidemicSalubrity`):**
  - High urban crowding (`pop / eff_K + 0.12 * max(0, tier - 2)`) and warm humid climates degrade `salubrity` (`[0.05, 1.0]`), whereas `cul-communal-conservation` (`+0.20`), `bio-k-strategy` (`+0.14`), and communal ethos (`+0.08 * communal`) bolster public health.
  - When **`salubrity < 0.48` with `population >= 100`**, an **Urban Epidemic Outbreak (`"epidemic"`)** can erupt (`15%` initial mortality, `infection_turns = 2`). Infected settlements suffer `6%` mortality per turn and **spread contagion (`"epidemic_spread"`)** across active pacts and trade/raid/war contacts before recovering with **6 turns of temporary immunity (`immunity_turns = 6`)** and `+0.25` salubrity (`"epidemic_recovered"`).

![Settlement Tiers I–IV, Interior-Culled 3D Perimeter Walls & Cultivated Rural Hinterlands](gh-pages/assets/img/screenshot_settlement_tiers_hinterlands.png)

### 3. Decoupled Agency, Asymmetric Diplomacy, Tributary Vassalage & Dual Synoecism
The simulation cleanly separates **neural agency** from **biophysical consequence** (deterministic laws of energy conservation, carrying capacity $K$, metabolic cost, combat odds, and demography):

- **Decoupled 3-Part Turn Decisions (`19` Catalog Decisions):** Every turn, each settlement independently selects a **Defense Posture** (`3` options), a **Domestic Focus** (`4` options: `forage`, `intensify`, `fortify`, `innovate`), and a targeted **Foreign Action** (`15` types across the `19`-item decision catalog, including `settle`, `trade`, `aid`, `offer_pact`, `accept_pact`, `break_pact`, `demand_tribute`, `pay_tribute`, `revolt`, `raid`, `betray`, `conquer`, `unite`, `accept_union`, and `none`).
- **$r/K$ Selection Trade-offs, Baldwin Effect & Cultural Schisms:** Prolific density-dependent growth (`bio-r-strategy`, min pop `65`) vs. high-longevity carrying-capacity buffering, sanitation (`+0.14`), and `20%` fortification discounts (`bio-k-strategy`, min pop `145`; default `105`). Sustained behavioral selection (`baldwin_counters >= 8`) consolidates into heritable biological adaptations, while diverging **3-axis Ethos** (`martial`, `mercantile`, `communal`) can trigger **`cultural_schism`** milestones.
- **Asymmetric Bilateral Diplomacy, Tributary Vassalage & 2-Turn Walled Sieges:**
  - Neighboring demes forge **Alliance Pacts** (`offer_pact` / `accept_pact`, or formally dissolve them with `break_pact`), send **Surplus Aid** (`aid`), conduct complementary **Trade** (`trade`, driving horizontal cultural diffusion), and exchange narrative diplomatic **Envoys** delivered into rivals' 2-turn inboxes.
  - Coercive powers issue **Tribute Ultimatums** (`demand_tribute`): paying establishes a **4-turn tributary vassalage** (`15%` ongoing harvest tithes) from which subjects can later break free via **`revolt`**; refusing grants the aggressor a **`casus_belli`** for punitive raids or conquest.
  - Rivals launch **Plunder Raids** (including distance-2 border-field raids), **Betrayals**, **2-Turn Walled Sieges** against fortified cities (`defense_tier: 0..3`), and **Wars of Conquest** (`conquer`).
- **Dual Synoecism Architecture (`unite` / `accept_union`):**
  1. **Continuous Multi-Hex Walled Unions (`urban_hex_ids`, up to `3` districts):** Established pact allies (`pact_turns >= 3`) both at **Tier $\ge 2$** and fortified (`defense_tier >= 1`) fuse into a single multi-hex `Deme`, upgrading perimeter defenses (`defense_tier >= 2`), **culling shared internal wall edges** along their adjoining border, and pooling urban districts and rural quotas.
  2. **Asymmetric Category Absorption:** When one partner is Tier I (`max(tier) >= 2`) or combining would exceed `3` urban hexes, the lower-tier settlement is absorbed into the host city—merging population, traits, and reserves, enriching host $K$ by `+20.0`, and converting vacated adjacent hexes into cultivated hinterlands.
- **Telegraphed Weather Cycles, Colonization Corridors & Allopatric Speciation:** Multi-turn climate shifts (`normal`, `wet_bloom`, `drought`, `frost`) are telegraphed in advance in the HUD and Situation Report. Settlements expand across 2–3 hop passable colonization corridors and diverge via allopatric speciation after `>= 10` turns of isolation, spawning child clades in `lineage_tree`.

![Late-Game Multi-Hex Walled Settlements & 3-Layer 3D Interaction Arcs](gh-pages/assets/img/screenshot_late_simulation.png)

### 4. Dual Cognitive Modes via Ollama (`chat_json` & `systemone_batched`)
Evolution exclusively studies authentic neural decision-model behavior via local **[Ollama](https://ollama.com/)** (`http://127.0.0.1:11434`)—with zero heuristic scoring or fallback bots—offering two cognitive modes configurable in **Settings**:

- **Structured JSON Mode (`chat_json`, Default — `POST /api/chat`, `gemma4:e4b-it-qat`):** Uses a KV-cached static system prompt to evaluate each settlement's structured **Situation Report** (`EvoSituationReport`), quantified expected outcomes (`EvoOutcomeForecast`), incoming diplomatic envoys, and weather forecasts. Outputs structured JSON selecting posture, domestic focus, and foreign action alongside natural-language **`reason`**, **`envoy`**, and **`plan`** narratives displayed in the **Mind** inspector and Chronicle.
- **Ultra-Fast Batched Mode (`systemone_batched`, Optional — `POST /v1/systemone`, `tev1:4b`):** Batches up to **4 demes per call** on a `WorkerThreadPool` for rapid multi-generation throughput, sampling stochastically via `EvoActionPolicy`.
- **Single-Pinned Model & Opt-in Dual-Model Duel:** Runs a single pinned model by default across all factions (zero VRAM swaps), with an opt-in **Dual-Model Duel** toggle in Settings to pit two distinct Ollama models head-to-head.

### 5. Obsidian Atlas HUD, 3-Layer 3D Interactions & 5 Analytical Map Lenses
- **Obsidian Atlas Cartographic Glass UI (`EvoUiStyle`, `EvoUiWidgets`):**
  - **Top Command Bar:** 4-preset selector, matchup chip/popover, multi-faction **2–4 slot Stats Strip** + collapsible **5-metric `SparkChart`**, weather/year/generation/sea-level pill, 4 modal triggers, and Settings gear.
  - **Collapsible 4-Tab Right Inspector:** Inspect any settlement across **`Overview`**, **`Relations`**, **`Economy`**, and **`Mind`** (showing live LLM `reason`, `envoy` messages, multi-turn `plan`, and Ethos radar).
  - **Bottom-Left Live Chronicle Feed:** Real-time stream with **5 category filters** and spotlight-on-hover camera/hex emphasis.
  - **Bottom Hotbar Dock:** Playback controls (`0.5x` / `1x` / `3x`), **5 Map Lenses (`Tab`)** (`Biome`, `Food`, `Health`, `Diplomacy`, `Territory`), dynamic `?` legend, 5 interaction filters, intentions overlay toggle, Fit Map, and an expandable **10-Slot Terraform Tray**.
- **3-Layer Inter-Group Interaction System:** Combines ground/arc 3D interaction geometry (`EvoInteractions3D` + `interaction_arc_3d.gdshader`) with Layer 3 screen-space settlement badges and callouts (`EvoWorldLabelsOverlay`).

| Strategy KPI `SparkChart` | Diplomacy & Conflicts Lens | Territorial Control Lens |
| :---: | :---: | :---: |
| ![Multi-Faction KPI History SparkChart](gh-pages/assets/img/screenshot_stats_chart.png) | ![Diplomacy & Conflicts Lens](gh-pages/assets/img/screenshot_lens_diplomacy.png) | ![Territorial Control Lens](gh-pages/assets/img/screenshot_lens_territory.png) |

| Mind Inspector (`reason`, `envoy`, `plan`) | Cognitive Engine Settings Popover | Expandable 10-Slot Terraform Tray |
| :---: | :---: | :---: |
| ![4-Tab Right Inspector — Mind Tab](gh-pages/assets/img/screenshot_inspector_mind.png) | ![Settings Popover — Dual Cognitive Modes](gh-pages/assets/img/screenshot_settings_popover.png) | ![Expandable 10-Slot Terraform Tray & Food Lens](gh-pages/assets/img/screenshot_terraform_tray.png) |

### 6. Standardized 6-Axis Biophysical Vector & Thermodynamic Conservation
Every biological trait, cultural tradition, and decision maps to a bounded 6-axis vector (`metabolic_cost`, `extraction_efficiency`, `ecological_impact`, `spatial_mobility`, `social_cohesion` in $[-1, +1]$, and `transmission_threshold` in $[0, +1]$). No trait can violate thermodynamic conservation: positive advantages beyond `BASE_BUDGET = 0.60` strictly require commensurate metabolic or ecological costs ($C_{\text{curr}} \ge 0.50 \cdot (A^+ - 0.60)$).

---

## Scientific Scenarios & World Presets (`91` Hexes, `map_radius = 5`)

All 4 scenarios span a sculpted **91-hex (`map_radius = 5`)** 3D diorama with immediate **Generation-0 social contact at distance 2**:

### 1. The Rift and the Savanna (`preset-rift-savanna`)
A **1v1 (`A` vs. `B`)** tectonic valley split by a `q = 0` high mountain ridge (`8` peaks, `altitude = 0.88`) pierced by **3 savanna passes** at `(0, -2)`, `(0, 0)`, and `(0, 2)` dividing **`40` tropical forest hexes** in the west from **`29` savanna** and **`14` arid steppe** hexes in the east. **Western Forest Hominids** at `(-1, 0)` face **Eastern Savanna Hominids** at `(1, 0)` (`pop = 110` each).

### 2. The Crossroads Basin (`preset-four-realms`) *(NEW — 4-Faction Multipolar)*
A **4-faction multipolar** 3D basin (`A`, `B`, `C`, `D`, `pop = 110` each) centered around a lush savanna crossroads at `(0, 0)` where four distinct strategies collide across asymmetric biomes:
- **`A` — Verdant Canopy Clan** (`strat-cooperation`, `(-1, -1)`): Northwest tropical forest quadrant.
- **`B` — Iron Ridge Horde** (`strat-war`, `(2, -1)`): Northeast arid steppe & mountain ridge quadrant.
- **`C` — Amber Delta Guild** (`strat-trade`, `(1, 1)`): Southeast savanna & coastal delta shallows quadrant.
- **`D` — Obsidian Hearth Scholars** (`strat-innovation`, `(-2, 1)`): Southwest savanna highlands & outer tundra quadrant.

![The Crossroads Basin — 4-Faction Multipolar 3D Diorama](gh-pages/assets/img/screenshot_four_realms_3d.png)

### 3. Darwin's Archipelago (`preset-darwin-archipelago`)
A **1v1 (`A` vs. `B`)** volcanic archipelago linked by **7 tidal land bridges** that emerge and flood on an 8-generation glacial sea-level cycle (`0.12` $\leftrightarrow$ `0.25`), connecting central tropical, northern tundra, southern tropical, eastern steppe, and western savanna islands. **Western Island Founders** at `(-1, 0)` and **Eastern Island Rivals** at `(1, 0)` (`pop = 105` each) race across low-tide bridges and undergo allopatric speciation when rising seas isolate colonies.

![Darwin's Archipelago — 91-Hex Insular Dispersal & Tidal Land Bridges](gh-pages/assets/img/screenshot_darwin_archipelago.png)

### 4. The Finite Island (`preset-finite-island`)
A **1v1 (`A` vs. `B`)** geographically bounded island consisting of a **7-hex savanna core** ($d \le 1$) ringed by **12 arid steppe** ($d = 2$) and **6 coastal shallows** ($d = 3$) surrounded by **66 ocean hexes**. **Northern Quarry Clan** at `(-1, 1)` and **Southern Timber Clan** at `(1, 0)` (`pop = 110` each) must balance hinterland conservation against intensive extraction or trigger the *Tragedy of the Commons*.

![The Finite Island — Bounded Carrying Capacity & Food Lens](gh-pages/assets/img/screenshot_finite_island.png)

---

## 4 Fullscreen Analytical Modals

### 1. Diplomacy & Interactions Ledger (`G`) *(NEW)*
A **3-tab geopolitical command center** (`EvoDiplomacyModal`) exposing the live **Relations Matrix** (asymmetric trust, pacts, truces, vassalage, vendettas, and `casus_belli`), **Active Interactions** (turn-by-turn arcs, envoys, and trade/war volumes), and **11-Column Faction Standings** paired with comparative 3-axis **Ethos** bars across all 2–4 factions.

| Relations Matrix & Active Interactions | 11-Column Faction Standings & Ethos |
| :---: | :---: |
| ![Diplomacy & Interactions Ledger — Matrix](gh-pages/assets/img/screenshot_diplomacy_modal.png) | ![Diplomacy & Interactions Ledger — Standings & Ethos](gh-pages/assets/img/screenshot_diplomacy_standings.png) |

### 2. Naturalist's Notebook — Evolutionary Chronicle
Tracks every evolutionary, demographic, health, and geopolitical milestone—including **Cultural Schisms**, **Tributary Revolts**, **2-Turn Sieges**, **Alliance Pacts**, **Settlement Unifications**, **Baldwin Effect**, **Cultural Innovation**, **Allopatric Speciation**, **Urban Epidemics**, and **Tragedy of the Commons**—with **5 semantic category filters**, live full-text search, per-settlement filtering, AI `reason` quotes, and one-click 3D camera jumps to the exact hex.

![Naturalist's Notebook — Evolutionary Chronicle Modal](gh-pages/assets/img/screenshot_notebook_modal.png)

### 3. Phylo-Cultural Lineage Tree
Visualizes ancestral and diverged clades on a zoomable, pannable dot-grid **`TreeCanvas`** with auto-fit framing, `+Trait` diff pills, founding/extinction generations, inherited `strategy_id`, and interactive 3D map lineage highlighting.

![Phylo-Cultural Lineage Tree Modal](gh-pages/assets/img/screenshot_tree_modal.png)

### 4. Strategy & Trait Forge — Evolutionary Laboratory
An open **3-tab catalog editor** (`Strategies`, `Biological Traits`, and `Cultural Traditions`) featuring a live **`BipolarVectorChart`**, **`ThermoThresholdOverlay`** thermodynamic conservation gauge, editable natural-language **Strategy Doctrine**, direct trait injection into active settlements, and automatic persistence to `user://user_catalog.json`.

| Strategy Forge & Doctrine Editor | 6-Axis `BipolarVectorChart` & `ThermoThresholdOverlay` |
| :---: | :---: |
| ![Strategy & Trait Forge — Strategies Tab](gh-pages/assets/img/screenshot_lab_modal.png) | ![Strategy & Trait Forge — Thermodynamic Editor](gh-pages/assets/img/screenshot_lab_thermo.png) |

---

## Controls & 3D Camera Navigation

| Input / Shortcut | Action |
| :--- | :--- |
| **Left Click** | Select settlement or hex (`Inspect` mode) / Apply active terrain or climate brush (`1x` or `7x` radius) |
| **W / A / S / D**, **Arrows**, **Left-Drag** (`Inspect`), or **Middle-Drag** | Pan the 3D camera smoothly across the 91-hex tabletop diorama |
| **Q / E**, **Right-Drag**, or **Shift / Alt + Left-Drag** | Free **360° 3D orbit (yaw)** and **pitch tilt** ($26^\circ\text{–}74^\circ$, default $55^\circ$) |
| **Mouse Wheel** or **+ / -** | Cursor-pivoted 3D zoom (`6.0–34.0` world units, default `15.5`) |
| **F** / **R** or **Home** | **F**: fit full map in view; **R** or **Home**: reset 3D camera to scenario default |
| **Space** | Toggle Play / Pause generational simulation (`0.5x` / `1x` / `3x`) |
| **Tab** | Cycle across all **5 Map Lenses** (`Biome` $\to$ `Food` $\to$ `Health` $\to$ `Diplomacy` $\to$ `Territory`) |
| **G** | Open / toggle the **Diplomacy & Interactions Ledger** modal |
| **Keys `1` – `0`** | Equip slot from the expandable **10-Slot Terraform Tray** (`1`: Inspect, `2–5`: Biome Brushes, `6–7`: Raise/Lower Altitude, `8–9`: Enrich/Deplete $K$, `0`: Sea Level & Tidal Bar) |
| **Escape** | Layered dismiss (closes active modal/popover, exits terraform brush, or clears selection) |

---

## Installation & Getting Started

### Prerequisites
- **[Ollama](https://ollama.com/)** *(Required)* running locally on `http://127.0.0.1:11434` (or `EVO_OLLAMA_HOST`).
  - **Default mode (`chat_json`, `POST /api/chat`):** `gemma4:e4b-it-qat` (single-pinned across all factions for zero VRAM swaps; configurable to any structured-JSON capable local model in Settings).
  - **Optional batched mode (`systemone_batched`, `POST /v1/systemone`):** `tev1:4b` (or any model exposing the `"decision"` capability in `/api/tags`).
  - Because Evolution exclusively studies neural decision-model behavior, if Ollama is offline at startup, a blocking warning modal prevents the simulation from starting (or offers one-click model pull via `/api/pull` when models are missing).

### Prebuilt Release Binaries

Download the latest release for your operating system from the [**GitHub Releases**](https://github.com/arrase/Evolution/releases/latest) page:

#### Linux (`x86_64`)
1. Download `evolution-linux-x86_64.tar.gz`.
2. Extract the archive and run the executable:
   ```bash
   tar -xzf evolution-linux-x86_64.tar.gz
   chmod +x evolution-linux-x86_64
   ./evolution-linux-x86_64
   ```

#### Windows (`x86_64`)
1. Download `evolution-windows-x86_64.zip`.
2. Extract the `.zip` archive to any folder.
3. Double-click `evolution-windows-x86_64.exe` to launch the simulator (if Windows SmartScreen appears, click **More info** → **Run anyway**).

#### macOS (`Universal` — Apple Silicon & Intel)
1. Download `evolution-macos-universal.zip`.
2. Double-click the `.zip` file to extract `Evolution.app`, and optionally move it to `/Applications`.
3. Because the bundle is unsigned, remove the macOS Gatekeeper quarantine attribute before launching for the first time (or Right-Click → **Open**):
   ```bash
   xattr -dr com.apple.quarantine Evolution.app
   open Evolution.app
   ```

### Running from Source
Requires **Godot Engine 4.7+** (`4.7.2-stable`, Forward Plus Vulkan 3D):
```bash
# Import project assets and launch the simulator
godot --path .
```

### Running the Automated Test Suite
The repository includes a headless unit, cognitive, biophysical, 3D diorama, and live-SceneTree UI verification suite (`4` test modules) covering `91`-hex axial geometry, 6-axis thermodynamic conservation, dual-mode Ollama (`chat_json` & `systemone_batched`) payloads and resilience, decoupled domestic/foreign agency, tributary vassalage, 2-turn sieges, telegraphed weather, cultural schisms, epidemic contagion/immunity, multi-hex walled unions, the 3D diorama pipeline, and Obsidian Atlas HUD/modal integration:
```bash
godot --headless --path . --script res://tests/test_runner.gd
```

### Regenerating Documentation Screenshots
To regenerate all `19` documentation screenshots (`1600×960`) in `gh-pages/assets/img/`:
```bash
godot --path . --script res://tests/test_visual_capture.gd
```

---

## Project Structure

```text
├── gh-pages/               # MkDocs Material documentation & 19 shared screenshots (ignored by Godot via .gdignore)
├── scenes/main.tscn        # Root scene entry point
├── src/
│   ├── main.gd             # EvoMainController: single composition root, @onready scene bindings, turn/Ollama loop, JSON I/O
│   ├── core/               # Layer 0 (pure): EvoTypes, relations_store, world_stats, visual_palette, thermodynamics, hex_math, catalog, presets, i18n_{es,en}, user_settings
│   ├── engine/             # Layer 1 (acyclic DAG): turn_engine, env_phase, biophys_phase, milestone_phase, trait_synthesis, macro_outcomes, decision_model, biophys/* (12), agency/* (4), cognitive/* (3)
│   ├── ui/                 # Layer 2B (zero world imports): ui_style, ui_domain_meta, ui_widgets (VectorGlyph), main_hud, hud/* (incl. world_labels_overlay & 4 inspector tabs), lab/* (2 typed tabs), 4 fullscreen modals
│   └── world/              # Layer 2A (zero ui/engine imports): world_renderer, world_coords, camera_controller, world_atmosphere_3d, hex_terrain_3d, terrain_lens_encoder, flora_props_3d, settlements_3d, settlement_builder, meshes/* (4), interactions/* (4), shaders/* (5)
└── tests/                  # Live-SceneTree headless regression suite, emergence probe (sim_emergence.gd), and 19-shot visual capture script
```
