# UI, Tools & Controls

**Evolution** presents the **Obsidian Atlas** dark cartographic HUD (`1600×960` reference desktop layout) paired with a native 3D tabletop hex diorama, 5 analytical map lenses, a collapsible 4-tab settlement inspector, a multi-faction live telemetry drawer, a bottom-left chronicle feed, a 10-slot god-mode terraform tray, and four fullscreen analytical modals.

![Rift Savanna 3D Overview & Obsidian Atlas HUD](assets/img/screenshot_rift_savanna.png)

---

## 1. Obsidian Atlas Design System (`EvoUiStyle`, `EvoUiWidgets`)

Every HUD bar, inspector card, popover, and fullscreen modal is built around a unified dark cartographic aesthetic and zero-churn widget architecture:

- **Obsidian Glass Palette & Typography**: Translucent obsidian panels (`BG_GLASS_BASE #0C1118E0`), elevated slate cards (`BG_SURFACE_CARD #131B26F0`), and warm brass accents (`ACCENT_BRASS #D4A959`) paired with **IBM Plex Serif**, **IBM Plex Sans**, and **IBM Plex Mono** typography stacks.
- **Zero-Churn Pre-Allocated Widget Pools**: High-frequency panels (inspector neighbor cards, chronicle entries, stat columns, crisis chips) pre-allocate and recycle Control pools rather than freeing and recreating nodes every turn.
- **Single Source of Truth Interaction Palette**: Semantic colors for Conflict, Diplomacy, Economy, and Ecology are defined once in `EvoUiStyle` and shared directly with 3D world arcs, landmarks, and floating map callouts so HUD badges and 3D cues always agree.
- **Custom Anti-Aliased Controls (`EvoUiWidgets`)**: Procedural `_draw()` controls including `BipolarBar` (centered signed meters for trust and ethos), `StatusPill`, `KpiCard`, a 24-icon crisp `VectorGlyph` renderer, `SparkChart`, `BipolarVectorChart`, `ThermoThresholdOverlay`, and `TreeCanvas`.

---

## 2. Top Command Bar & Multi-Faction Telemetry

### Top Command Bar (`EvoHudTopBar`)

- **Left Cluster — Scenario & Matchup**:
  - **4-Preset Selector**: Instant world generation across **`The Rift and the Savanna`**, **`Darwin's Archipelago`**, **`The Finite Island`**, and **`The Crossroads Basin`** (4 Realms).
  - **Matchup Chip & Popover**: Displays **`StratA vs StratB ▾`** in two-faction scenarios or **`4 Realms ▾`** in `The Crossroads Basin`. Opening the popover lets you reassign faction strategies, inspect active Ollama model labels per slot, and trigger **`Reset Duel (Gen 0)`**.
- **Center Cluster — Multi-Faction Stats Strip (`EvoHudStatsStrip`)**:
  - Supports **2 to 4 faction slots** (`[A] [C] [Diplomacy Pulse] [Chart Toggle] [D] [B]`), automatically switching to an adaptive compact layout for 4-Realm worlds.
  - **Diplomacy Pulse Button**: Live counter of active **Pacts / Conflicts / Vassals**; clicking jumps straight into the **Diplomacy & Interactions Ledger (`G`)**.
  - **Collapsible 5-Metric `SparkChart` Drawer**: Toggling the chart button expands a live multi-faction time-series drawer plotting **`Population`**, **`Food %`**, **`Salubrity %`**, **`Territory`**, and **`Diplomacy`** across a rolling window of up to **`STATS_HISTORY_LIMIT = 200`** generations.
- **Right Cluster — World Clock, AI Telemetry & Modals**:
  - **Weather / Year / Gen / Sea-Level Pill**: Displays the active climate regime (`Bloom Nt`, `Drought Nt`, or `Frost Nt`), calendar stamp (`Y# · G#`), and global `sea_level` percentage (`%`).
  - **AI Thinking Pill (`🧠 done/total`)**: Shows live asynchronous Ollama evaluation progress across active settlements.
  - **Selective Pressure Pill (`⚡ points`)**: Tracks available god-mode terraforming mana (`+15/turn`).
  - **4 Fullscreen Modal Triggers**: **Journal** (Naturalist's Notebook), **Lineages** (Phylo-Cultural Tree), **Diplomacy (`G`)**, and **Forge** (Strategy & Trait Forge), followed by the **Settings** gear button.

![Multi-Faction Stats Strip and 5-Metric SparkChart Drawer](assets/img/screenshot_stats_chart.png)

*Expanding the top-center `SparkChart` drawer compares all active factions across `Population`, `Food %`, `Salubrity %`, `Territory`, and `Diplomacy` over up to `200` generations.*

---

## 3. Collapsible 4-Tab Right Inspector (`EvoHudInspectorPanel`)

Docking cleanly at `336px` wide on the right edge (and collapsible for unobstructed diorama framing), the inspector combines a persistent settlement header with four focused analytical tabs:

- **Persistent Header**: Settlement cycler (`◀` / `▶`), Roman settlement tier (`I`–`IV`), axial hex coordinates `(q, r)`, **Highlight Lineage** button, Strategy Pill, and up to **5 Crisis Chips** (`UNDER SIEGE`, `EPIDEMIC`, `STARVING`, `PENDING OFFER`, `CASUS BELLI`).
- **Tab 1 — Overview**:
  - **2×2 `KpiCard` Grid**: Population (with turn delta), Energy Reserves, Food Adequacy (`Intake / Need`), and Salubrity (`%` plus epidemic/immunity badges).
  - **Fortification & Standing**: Wall tier (`0`–`3`), rural defense posture, reputation score, united urban districts, and ancestral lineage summary.
  - **Active Turn Summary**: Current domestic focus, foreign action, AI decision rationale, and quick-jump buttons to **Relations** and **Mind**.
- **Tab 2 — Relations**:
  - **Priority Alert Cards**: Pending Proposals, active Sieges, and live Casus Belli claims—hovering spotlights the bilateral 3D arc on the map, and clicking focuses the camera onto the pair.
  - **Diplomatic Inbox & Sent Envoy**: Up to `4` incoming diplomatic messages alongside the settlement's own latest envoy quote.
  - **Neighbors & Bilateral Ties**: Up to `10` partner cards displaying dual `BipolarBar`s (`Us → Them` and `Them → Us`), pact/vassal/feud/truce status pills, and grievance/favor tallies with hover/click 3D spotlighting.
  - **Social Memory Timeline**: Up to `8` recent episodic memory entries shaping the settlement's future reasoning.
- **Tab 3 — Economy**:
  - **Habitat Hex Card** *(also available when inspecting uninhabited hexes)*: Temperature, Humidity, Altitude, local `R` (current biomass) and `K` (carrying capacity) bars, land use (`wild`, `crops`, `pasture`), and ruins decay status.
  - **Rural Hinterland Card**: Claimed rural tiles vs. quota, aggregate harvest yield, and clickable hex jump chips for every owned farm or pasture.
  - **Milestone Progress**: Live Baldwin assimilation progress (`/8`), Cultural Innovation gauge (`%`), and Allopatric Isolation counter (`/10`).
  - **Active Traits & Forge Link**: Biological (`●`) and Cultural (`◆`) trait pills plus a direct **`Open Forge / Inject Trait`** button.
- **Tab 4 — Mind**:
  - **Cognitive Engine Card**: Displays the active Ollama model tag and a live decision confidence meter.
  - **3-Axis Ethos `BipolarBar`s**: Emergent cultural orientation along **`Martial`**, **`Mercantile`**, and **`Communal`** axes.
  - **Why This Decision**: Full natural-language AI reasoning, **`Current Plan`**, and **`Last Outcome`**.
  - **Policy Distributions**: Probability bars for **`Domestic Focus`**, **`Foreign Action`**, and **`Defense Posture`** highlighting the chosen (`★`) branch alongside quantified counterfactual outcome forecasts.

<div class="projects-grid">

  <div class="feature-card">
    <h3>Settlement Tiers &amp; Rural Hinterlands</h3>
    <img src="assets/img/screenshot_settlement_tiers_hinterlands.png" alt="Settlement Tiers and Rural Hinterlands">
    <p>Close-up of Tier I–IV 3D settlements, culled perimeter walls, rural crop/pasture hinterlands, and persistent inspector overview.</p>
  </div>

  <div class="feature-card">
    <h3>Inspector — Mind Tab</h3>
    <img src="assets/img/screenshot_inspector_mind.png" alt="Inspector Mind Tab">
    <p>Exposes the active Ollama model tag, confidence meter, 3-axis Ethos bars, full AI rationale, and chosen policy probability distributions.</p>
  </div>

</div>

---

## 4. Five Analytical Map Lenses (`Tab` to Cycle)

| Lens | Analytical Purpose |
| :--- | :--- |
| **`Biome`** | Standard 3D tabletop diorama showing textured biome plateaus, wind-swayed flora, Tier I–IV settlements, roads, and animated tactical interactions. |
| **`Food`** | Shaded via the terrain GPU lens texture to reveal harvestable biomass $R$, carrying capacity degradation below `60%` $K_{\max}$, and agricultural/pastoral productivity. |
| **`Health`** | Highlights deme `salubrity` gradients (`[0.05..1.0]`), active epidemic contagion hotspots, and post-recovery immunity shields. |
| **`Diplom.`** | Maps bilateral trust polarity, active pacts, vassalage/tribute ties, feuds, and diplomatic corridors between urban centers. |
| **`Territ.`** | Outlines consolidated faction ownership across urban districts, multi-hex unions, and claimed `crops` / `pasture` hinterlands cleanly without internal seam clutter. |

<div class="projects-grid">

  <div class="feature-card">
    <h3>Food Lens</h3>
    <img src="assets/img/screenshot_lens_food.png" alt="Food Map Lens">
    <p>Visualizes carrying capacity bottlenecks and remaining forageable biomass across urban cores and arid plateaus.</p>
  </div>

  <div class="feature-card">
    <h3>Diplomacy Lens</h3>
    <img src="assets/img/screenshot_lens_diplomacy.png" alt="Diplomacy Map Lens">
    <p>Reveals trust polarity, pacts, active truces/feuds, and cross-frontier diplomatic &amp; trade connections.</p>
  </div>

  <div class="feature-card">
    <h3>Territory Lens</h3>
    <img src="assets/img/screenshot_lens_territory.png" alt="Territory Map Lens">
    <p>Renders continuous faction territory coloring linking fortified urban centers with rural fields and pastures.</p>
  </div>

</div>

---

## 5. Bottom Hotbar Dock, Terraform Tray & Live Chronicle Feed

### Bottom Hotbar Dock (`EvoHudHotbarDock`)

The bottom command dock organizes real-time simulation controls into **4 clusters**, with floating status banners anchored cleanly above it:

1. **Playback Cluster**: `Play/Pause` (`Space`), manual single-turn `+1`, speed cycler (`0.5×` = `4.0 s`, `1×` = `2.0 s`, `3×` = `0.6 s`), and **Follow Key Events** camera auto-framing toggle.
2. **Map Lenses & Legend**: One-click switches for all **5 Analytical Map Lenses** (`Biome`, `Food`, `Health`, `Diplom.`, `Territ.`) plus the **`?` Dynamic Legend Popover** describing the active lens's exact color scale and icons.
3. **Interaction Filters & Framing**: **5 Interaction Filter Pills** (`All`, `Conflict`, `Diplomacy`, `Economy`, `Ecology`) filtering 3D tactical arcs and callouts, **Intentions Overlay Toggle (`eye`)** to preview upcoming chosen actions before resolution, and **Fit Map (`F`)**.
4. **Terraform Tools Drawer Toggle**: Expands the **10-Slot Terraform Tray** (`1`–`9` & `0`) alongside the **`1×` / `7×` brush radius toggle**.
5. **Floating Status Banners**: Whenever an analytical lens or lineage filter is active, compact banners float above the dock showing inline color swatches + `× Biome` quick-reset or the active **Lineage Highlight Chip**.

![Expanded 10-Slot Terraform Tray & Tides Sub-Bar](assets/img/screenshot_terraform_tray.png)

### Bottom-Left Live Chronicle Feed, Milestone Banner & Story Toasts (`EvoHudBannersToasts`)

- **Collapsible `318px` Chronicle Feed**: Displays real-time turn entries filtered by **5 Category Filter Pills** (`All`, `Conflict`, `Diplomacy`, `Economy`, `Ecology`), groups repetitive same-turn ecological events (`×N`), and offers an **`Open Full`** jump to the Naturalist's Notebook. Hovering an entry spotlights its 3D world actor/arc; clicking focuses the 3D camera onto the event and replays its animation.
- **Top-Center Milestone Banner (`4.5 s`) & Story Toast Pill (`3.6 s`)**: Surface major evolutionary milestones (speciation, Baldwin assimilation, cultural innovation) and concise narrative beats (weather shifts, sea-level tides, and the top-2 turn headlines).

---

## 6. Settings & AI Engine Popover (`EvoHudSettingsModals`)

![Settings and AI Engine Popover](assets/img/screenshot_settings_popover.png)

Opening the top-right **Settings** gear reveals a 4-section configuration popover:

1. **Cognitive Engine**: Switch between **Structured JSON (`/api/chat`)** and **Ultra-Fast Batched (`/v1/systemone`)**, choose the **Single Pinned Model**, optionally enable **Dual-Model Duel** with an independent **Strategy B Model**, and click **Refresh Ollama** to re-probe local models.
2. **World Rules**: Toggle **`Pause on milestones`**, **`Unlimited selective pressure`** (free god-mode brushes), and **`Free sandbox`** (relaxes thermodynamic auto-balancing in the Forge).
3. **3D Camera Presets**: One-click viewpoints for **`Low Diorama 30°`**, **`Isometric 55°`**, **`Tactical 58°`**, **`Strategic Top 72°`**, **`Fit Map`**, and **`Reset Orbit`**.
4. **Language & World Snapshots**: Instant **`ES` / `EN`** localization toggle plus **JSON Export / Import** for sharing or resuming full world states.

!!! note "Ollama Startup Modal"
    If Ollama is unreachable or the configured model is not yet installed locally, a blocking startup modal appears with connection diagnostics and a one-click **`/api/pull` auto-downloader** to fetch the required model directly.

---

## 7. Four Fullscreen Analytical Modals

### Diplomacy & Interactions Ledger (`EvoDiplomacyModal`, shortcut `G`)

A 3-tab geopolitical war room for auditing bilateral relationships, live interactions, and multi-faction standings:

- **Relations Matrix**: Filterable across **5 pills** (`All`, `Pacts`, `Feuds`, `Vassals`, `Pending Proposals`), rendering dual `BipolarBar`s (`Us → Them` and `Them → Us`), standing badges, and **`View on Map`** buttons that jump straight to the pair in 3D.
- **Active Interactions**: Groups current-turn interactions into **4 semantic sections** (`Conflict`, `Diplomacy`, `Economy`, `Ecology`) complete with AI reasoning snippets and envoy quotes.
- **Faction Standings**: An **11-column comparative table** covering all `2`–`4` factions alongside comparative 3-axis **Ethos `BipolarBar`** cards (`Martial`, `Mercantile`, `Communal`).

<div class="projects-grid">

  <div class="feature-card">
    <h3>Diplomacy Ledger — Relations Matrix</h3>
    <img src="assets/img/screenshot_diplomacy_modal.png" alt="Diplomacy Modal Relations Matrix">
    <p>Filterable bilateral relations matrix with dual directional trust bars, active treaties, and direct map jump links.</p>
  </div>

  <div class="feature-card">
    <h3>Diplomacy Ledger — Faction Standings</h3>
    <img src="assets/img/screenshot_diplomacy_standings.png" alt="Diplomacy Modal Faction Standings">
    <p>11-column multi-faction scoreboard paired with emergent Martial, Mercantile, and Communal Ethos cards.</p>
  </div>

</div>

### Naturalist's Notebook (`EvoNotebookModal`)

![Naturalist's Notebook Modal](assets/img/screenshot_notebook_modal.png)

A longitudinal world chronicle featuring **5 semantic filter pills** (`All`, `Conflict`, `Diplomacy`, `Economy`, `Ecology`), a live text **search bar**, a **settlement dropdown**, `40`-entry pagination, direct **`View on Map`** hex jumps, and gold-bordered italic **AI reasoning quotes** explaining why settlements acted as they did.

### Phylo-Cultural Lineage Tree (`EvoTreeModal`)

![Phylo-Cultural Lineage Tree Modal](assets/img/screenshot_tree_modal.png)

Renders the full ancestral tree on a dark dot-grid **`TreeCanvas`** with `75%` / `100%` / `125%` / `Fit` toolbar controls and smooth cursor-anchored wheel zoom (`45%`–`180%`). Bezier divergence edges distinguish **`initial`**, **`allopatric_speciation`**, **`baldwin_assimilation`**, and **`cultural_schism`** splits, accompanied by `+Trait` diff pills and a detail sidebar listing clickable living settlements and **`Highlight Lineage on Map`**.

### Strategy & Trait Forge (`EvoLabModal`)

A 3-tab evolutionary workbench persisting custom creations to `~/.config/Evolution/user_catalog.json`:

- **`Strategies`**: Configure strategy emblem, clade color, compatible biological/cultural traits, natural-language **Doctrine** prompt sent to Ollama, a live **`BipolarVectorChart`** previewing the combined 6-axis phenotype, and direct faction matchup assignment.
- **`Biological Traits` & `Cultural Traditions`**: Tune 6 continuous vector sliders (`[-1.0, +1.0]`) against the **`ThermoThresholdOverlay`** thermodynamic budget (`BASE_BUDGET = 0.60`), click **`Auto-Balance Vector`** to satisfy conservation constraints automatically, save to disk, or **inject the trait directly into a live settlement** on the map.

<div class="projects-grid">

  <div class="feature-card">
    <h3>Strategy Forge &amp; BipolarVectorChart</h3>
    <img src="assets/img/screenshot_lab_modal.png" alt="Strategy Forge Modal">
    <p>Edit natural-language Strategy Doctrines, starting trait loadouts, and visualize the resulting 6-axis phenotype vector.</p>
  </div>

  <div class="feature-card">
    <h3>Thermodynamic Trait Editor</h3>
    <img src="assets/img/screenshot_lab_thermo.png" alt="Trait Editor and ThermoThresholdOverlay">
    <p>Balance biological traits and cultural traditions with 6 continuous sliders, Auto-Balance, and live ThermoThresholdOverlay feedback.</p>
  </div>

</div>

---

## 8. Terraform Tray (`1`–`9` & `0`) & Complete Controls Reference

Selecting a brush (`1×` single tile or `7×` radius-2 ring) spends Selective Pressure (`⚡` points) unless **Unlimited selective pressure** is enabled:

| Key | Tool Slot | Effect & Cost (`EvoTurnEngine`) |
| :---: | :--- | :--- |
| **`1`** | **Observe** (`inspect`) | Inspect hexes and settlements without spending mana (`⚡0`). Enables left-drag 3D camera panning. |
| **`2`–`5`** | **Biomes** (`set_biome`) | Paint `Tropical Forest`, `Savanna`, `Arid Steppe`, or `Tundra` (`⚡10`). Resets tile to healthy (`K = 90% Kmax`, `R = 85% K`) and clamps altitude to biome bounds & `>= sea_level + 0.02`. |
| **`6`** | **Raise Altitude** (`adjust_altitude`) | Raise tile elevation by **`+0.18`** (`⚡15`), forming ridges or lifting reefs out of the sea. |
| **`7`** | **Lower Altitude** (`adjust_altitude`) | Lower tile elevation by **`-0.18`** (`⚡15`), carving passes or flooding coastal land. |
| **`8`** | **Enrich Soil K** (`adjust_carrying_capacity`) | Enrich local carrying capacity $K$ by **`+25%`** (`⚡10`). |
| **`9`** | **Deplete Soil K** (`adjust_carrying_capacity`) | Deplete local carrying capacity $K$ by **`-25%`** (`⚡10`). |
| **`0`** | **Tides & Coasts** (`sea_level`) | Opens the contextual **Tides & Coasts** sub-bar (`+5%` / `-5%` global `sea_level` at `⚡25`, plus `Coastal Shallows`, `Ocean`, and `High Mountain` biome brushes) and frames the full map. |

### Complete Keyboard & Mouse Controls

| Input | Action |
| :--- | :--- |
| **`W` / `A` / `S` / `D`**, **Arrow Keys**, **Left-Drag** (in Observe), or **Middle-Drag** | Pan the 3D camera smoothly across the hex plane (`MAX_PAN_RADIUS = 14.0` world units). |
| **`Q` / `E`**, **Right-Drag**, or **`Shift` / `Alt` + Left-Drag** | Free `360°` 3D orbit (yaw) and vertical pitch tilt (`26°`–`74°`, default `55°`). |
| **Mouse Wheel** or **`+` / `=` / `-`** | Cursor-pivoted 3D zoom (`6.0`–`34.0` distance, default `15.5`, FOV `34°`). |
| **`F`** | Fit full map cleanly inside the active HUD viewport. |
| **`R`** or **`Home`** | Reset 3D camera target, orbit yaw, pitch (`55°`), and distance (`15.5`). |
| **`Space`** | Play / Pause continuous simulation playback. |
| **`G`** | Open the **Diplomacy & Interactions Ledger**. |
| **`Tab`** | Cycle through all **5 Analytical Map Lenses** (`Biome` → `Food` → `Health` → `Diplom.` → `Territ.`). |
| **`1`–`9`** & **`0`** | Select Terraform Hotbar slots (`0` opens **Tides & Coasts** and triggers camera Fit). |
| **`Escape`** | Layered dismiss: closes active fullscreen modal → closes open popover/drawer → returns active brush to **Observe** (`1`). |
