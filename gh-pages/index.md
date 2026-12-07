---
hide:
  - toc
---

<div class="hero-section">
  <div class="hero-eyebrow"><i class="fa-solid fa-dna"></i> 3D Bio-Cultural Evolution Sandbox</div>
  <h1>Evolution</h1>
  <p class="hero-subtitle">A native 3D tabletop diorama evolutionary sandbox built in Godot 4.7 (Forward Plus Vulkan), uniting 91-hex sculpted ecosystems, 5 spatial 3D shaders, 6-axis thermodynamic conservation, decoupled domestic/foreign agency, Obsidian Atlas UI, and dual-mode local Ollama cognition.</p>
  <div class="hero-badges">
    <img src="https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.7.2">
    <img src="https://img.shields.io/badge/Renderer-Forward%20Plus%203D-10B981" alt="Forward Plus 3D">
    <img src="https://img.shields.io/badge/Cognition-Ollama%20Dual--Mode-A855F7" alt="Ollama Dual-Mode">
    <img src="https://img.shields.io/badge/Headless%20Tests-801%20Assertions%20(23%20Tests)-38BDF8" alt="801 Assertions">
  </div>
</div>

![The Rift and the Savanna — 91-Hex 3D Tabletop Diorama](assets/img/screenshot_rift_savanna.png)

*Initial **The Rift and the Savanna** (`preset-rift-savanna`) rendered as a 91-hex 3D tabletop diorama with the Obsidian Atlas HUD: Top Command Bar, multi-faction Stats Strip, collapsible 4-Tab Right Inspector, bottom-left Live Chronicle Feed, and Bottom Hotbar Dock.*

---

<div class="section-header">
  <h2>Core Simulation Pillars</h2>
  <span>Zero heuristic scoring &bull; Native 3D diorama &bull; Pure thermodynamic &amp; LLM agency</span>
</div>

<div class="projects-grid">

  <div class="feature-card">
    <i class="fa-solid fa-cubes feature-icon"></i>
    <h3>Native 3D Tabletop Diorama</h3>
    <p>Every <code>91</code>-hex (<code>map_radius = 5</code>, <code>HEX_RADIUS = 1.0</code>) world renders with 1-draw-call batched hex terrain (<code>EvoHexTerrain3D</code>), 5 spatial 3D shaders, instanced wind-animated flora, Tier <code>I&ndash;IV</code> &times; 5-style 3D settlements with interior-culled walls, AgX/SSIL/PCSS weather atmosphere with MSAA + SMAA, and a full 360&deg; free-orbit tilt-shift 3D camera.</p>
    <div class="card-tags">
      <span class="card-tag">5 Spatial Shaders</span>
      <span class="card-tag">360&deg; Free Orbit</span>
      <span class="card-tag">3-Layer Interactions</span>
    </div>
  </div>

  <div class="feature-card">
    <i class="fa-solid fa-brain feature-icon"></i>
    <h3>Dual-Mode Ollama Cognition</h3>
    <p>Defaults to Structured JSON (<code>chat_json</code>, <code>POST /api/chat</code>, <code>gemma4:e4b-it-qat</code>) with a KV-cached system prompt and narrative <code>reason</code> / <code>envoy</code> / <code>plan</code> outputs—or switches to Ultra-Fast Batched (<code>systemone_batched</code>, <code>POST /v1/systemone</code>, <code>tev1:4b</code>) batching up to 4 demes per call. Single-pinned by default with opt-in Dual-Model Duel.</p>
    <div class="card-tags">
      <span class="card-tag">chat_json (Default)</span>
      <span class="card-tag">systemone_batched</span>
      <span class="card-tag">Zero Fallbacks</span>
    </div>
  </div>

  <div class="feature-card">
    <i class="fa-solid fa-handshake feature-icon"></i>
    <h3>Decoupled Agency &amp; Geopolitics</h3>
    <p>Each turn every deme independently selects a <strong>Defense Posture</strong> (3), <strong>Domestic Focus</strong> (4: <code>forage</code>, <code>intensify</code>, <code>fortify</code>, <code>innovate</code>), and targeted <strong>Foreign Action</strong> (15 types across 19 catalog decisions), driving asymmetric bilateral diplomacy, 4-turn tributary vassalage (15% tithes + <code>revolt</code>), 2-turn walled sieges, and <code>casus_belli</code>.</p>
    <div class="card-tags">
      <span class="card-tag">19 Decisions</span>
      <span class="card-tag">Vassalage &amp; Revolt</span>
      <span class="card-tag">2-Turn Sieges</span>
    </div>
  </div>

  <div class="feature-card">
    <i class="fa-solid fa-city feature-icon"></i>
    <h3>Tiers, Hinterlands &amp; Epidemics</h3>
    <p>Settlements grow from Tier <code>I</code> camps to Tier <code>IV</code> metropolises, claim adjacent <code>crops</code> and <code>pasture</code> hinterlands, fuse into 3-hex <strong>Walled Unions</strong> (<code>urban_hex_ids</code>), endure telegraphed multi-turn weather cycles, and face salubrity-driven outbreaks (<code>salubrity &lt; 0.48</code> &amp; <code>pop &ge; 100</code>) with contagion and 6-turn immunity.</p>
    <div class="card-tags">
      <span class="card-tag">urban_hex_ids</span>
      <span class="card-tag">Weather Cycles</span>
      <span class="card-tag">EvoEpidemicSalubrity</span>
    </div>
  </div>

  <div class="feature-card">
    <i class="fa-solid fa-scale-balanced feature-icon"></i>
    <h3>6-Axis Thermodynamics &amp; Ethos</h3>
    <p>Biological and cultural traits project onto a clamped 6-axis biophysical vector (<code>EvoCatalog.compute_deme_vector()</code>) enforcing conservation above <code>BASE_BUDGET = 0.60</code>. Meanwhile, each society's 3-axis <strong>Ethos</strong> (<code>martial</code>, <code>mercantile</code>, <code>communal</code>) drifts from behavior and can spark <code>cultural_schism</code> milestones.</p>
    <div class="card-tags">
      <span class="card-tag">BASE_BUDGET 0.60</span>
      <span class="card-tag">3-Axis Ethos</span>
      <span class="card-tag">cultural_schism</span>
    </div>
  </div>

  <div class="feature-card">
    <i class="fa-solid fa-compass-drafting feature-icon"></i>
    <h3>Obsidian Atlas HUD &amp; 4 Modals</h3>
    <p>Dark cartographic glass UI featuring 2&ndash;4 faction telemetry and a 5-metric <code>SparkChart</code>, a collapsible <strong>4-Tab Inspector</strong> (<code>Overview</code>, <code>Relations</code>, <code>Economy</code>, <code>Mind</code>), <strong>5 Map Lenses</strong>, an expandable <strong>10-Slot Terraform Tray</strong>, and 4 fullscreen modals including the new <strong>Diplomacy Ledger</strong> (<code>G</code>).</p>
    <div class="card-tags">
      <span class="card-tag">4-Tab Inspector</span>
      <span class="card-tag">Diplomacy Ledger</span>
      <span class="card-tag">5 Map Lenses</span>
    </div>
  </div>

</div>

---

## 3D Diorama, Multipolar Scenarios & Analytical Showcase

<div class="projects-grid">

  <div class="feature-card">
    <h3>The Crossroads Basin (4-Faction 3D)</h3>
    <img src="assets/img/screenshot_four_realms_3d.png" alt="The Crossroads Basin 4-Faction 3D Diorama">
    <p>Multipolar 4-faction diorama (<code>preset-four-realms</code>) pitting Cooperation, War, Trade, and Innovation across tropical, arid ridge, coastal delta, and tundra quadrants.</p>
  </div>

  <div class="feature-card">
    <h3>Diplomacy &amp; Interactions Ledger (<code>G</code>)</h3>
    <img src="assets/img/screenshot_diplomacy_modal.png" alt="Diplomacy and Interactions Ledger Modal">
    <p>3-tab geopolitical command center exposing the asymmetric Relations Matrix, live interaction arcs &amp; envoys, and 11-column Faction Standings.</p>
  </div>

  <div class="feature-card">
    <h3>Faction Standings &amp; Comparative Ethos</h3>
    <img src="assets/img/screenshot_diplomacy_standings.png" alt="11-Column Faction Standings and Ethos">
    <p>Compares all 2&ndash;4 active factions side-by-side across territory, demography, food security, salubrity, diplomatic ties, and evolving 3-axis Ethos.</p>
  </div>

  <div class="feature-card">
    <h3>4-Tab Right Inspector &mdash; Mind Tab</h3>
    <img src="assets/img/screenshot_inspector_mind.png" alt="4-Tab Inspector Mind Tab">
    <p>Displays the settlement's live LLM <code>reason</code>, outgoing and incoming diplomatic <code>envoy</code> dispatches, multi-turn strategic <code>plan</code>, and Ethos profile.</p>
  </div>

  <div class="feature-card">
    <h3>Dual Cognitive Engine Settings</h3>
    <img src="assets/img/screenshot_settings_popover.png" alt="Cognitive Engine Settings Popover">
    <p>Switch seamlessly between Structured JSON (<code>gemma4:e4b-it-qat</code>) and Batched System 1 (<code>tev1:4b</code>), or enable opt-in Dual-Model Duels.</p>
  </div>

  <div class="feature-card">
    <h3>Thermodynamic Forge &amp; Vector Chart</h3>
    <img src="assets/img/screenshot_lab_thermo.png" alt="Strategy and Trait Forge Thermodynamic Chart">
    <p>Craft custom strategies and traits with live <code>BipolarVectorChart</code> and <code>ThermoThresholdOverlay</code> feedback, saved to <code>user_catalog.json</code>.</p>
  </div>

</div>

<div class="projects-grid">

  <div class="feature-card">
    <h3>Diplomacy &amp; Conflicts Lens</h3>
    <img src="assets/img/screenshot_lens_diplomacy.png" alt="Diplomacy Map Lens">
    <p>Overlays mutual trust, active pacts, tributary vassalage, vendettas, and 3-layer interaction arcs directly over the 3D terrain.</p>
  </div>

  <div class="feature-card">
    <h3>Territory Lens &amp; Walled Unions</h3>
    <img src="assets/img/screenshot_lens_territory.png" alt="Territory Map Lens">
    <p>Highlights faction borders, multi-hex walled urban districts, cultivated rural hinterlands, and frontier claims.</p>
  </div>

  <div class="feature-card">
    <h3>Multi-Faction 5-Metric SparkChart</h3>
    <img src="assets/img/screenshot_stats_chart.png" alt="Collapsible Multi-Faction 5-Metric SparkChart">
    <p>Tracks 2&ndash;4 factions over up to 200 generations across Population, Settlements, Food Adequacy, Salubrity, and Rural Territory.</p>
  </div>

</div>

---

## Generational Execution Pipeline

Each call to `EvoTurnEngine.advance_generation()` settles live Ollama results (decoupled posture, domestic focus, foreign action, and envoys), updates climate and telegraphed weather, delivers envoys, resolves the ordered biophysical phases, logs milestones and statistics, and dispatches the next generation's async inference batch:

```mermaid
flowchart LR
    A["1. Apply Live LLM<br/>Posture, Domestic &amp; Foreign"] --> B["2. Finalize Turn Decisions<br/>&amp; Environmental / Weather Phase"]
    B --> C["3. Deliver Diplomatic<br/>Envoys (2-Turn Inbox)"]
    C --> D["4. Biophysical Phase<br/>Harvest, Diplomacy, Sieges, Unions, Epidemics"]
    D --> E["5. Milestones &amp; Ethos<br/>Baldwin, Schisms, Speciation"]
    E --> F["6. Annotate Events &amp;<br/>Record 200-Gen Stats"]
    F --> G["7. Dispatch Next Batch<br/>POST /api/chat or /v1/systemone"]
    G -.-> A
```

---

## Five Base Competing Strategies

Strategies bundle starting biological traits, cultural traditions, a natural-language `Doctrine` injected into Ollama prompts, and an initial 3-axis **Ethos** (`martial`, `mercantile`, `communal`):

| Strategy | Emblem &amp; Color | Base Bio Traits | Base Cultural Traditions | Clamped 6-Axis Vector `(Cost, Extract, Eco, Mob, Coh, Thresh)` | Initial Ethos `(Mrt, Mrc, Cmn)` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Cooperation** | `🤝` `#10B981` | K-Strategy, Social Instinct | Communal Conservation | `(+0.26, +0.32, +0.44, +0.10, +0.64, 0.66)` | `(-0.50, +0.20, +0.85)` |
| **Expansion** | `🧭` `#3B82F6` | r-Strategy, Thermal Tolerance, Social Instinct | Fire Processing | `(+0.02, +0.40, -0.16, +0.54, +0.30, 0.55)` | `(+0.25, +0.15, +0.35)` |
| **Trade** | `⚖️` `#F59E0B` | K-Strategy, Encephalization | Inter-Deme Barter | `(+0.48, +0.46, +0.18, +0.30, +0.56, 0.76)` | `(-0.35, +0.90, +0.25)` |
| **War** | `⚔️` `#EF4444` | r-Strategy, Social Instinct | Warrior Expansion, Extraction Tools | `(+0.32, +0.56, -0.40, +0.54, +0.42, 0.77)` | `(+0.90, -0.30, -0.45)` |
| **Innovation** | `🔬` `#A855F7` | Encephalization, Digestive Spec. | Fire Processing, Extraction Tools | `(+0.36, +0.66, -0.24, +0.32, +0.34, 0.84)` | `(-0.15, +0.45, +0.30)` |

---

## Quick Start & Headless Testing

=== "Runtime Prerequisites"

    1. **Godot Engine 4.7+** (`4.7.2-stable`, `Forward Plus` Vulkan 3D renderer, `1600×960` default window).
    2. **Local Ollama** listening on `http://127.0.0.1:11434` (or `EVO_OLLAMA_HOST`).
    3. By default, `EvoUserSettings` runs **Structured JSON (`chat_json`, `POST /api/chat`)** with a single pinned model (**`gemma4:e4b-it-qat`**) for zero VRAM swaps. You can optionally switch to **Ultra-Fast Batched (`systemone_batched`, `POST /v1/systemone`, `tev1:4b`)** or enable **Dual-Model Duel** in Settings:

    ```bash
    ollama list
    ```

    > If the configured model is missing at launch, the startup modal offers one-click installation via `POST /api/pull` or allows reassigning models in Settings.

=== "Run & Explore"

    ```bash
    git clone https://github.com/arrase/Evolution.git
    cd Evolution
    godot --path .
    ```

    - Select any of the **4 Preset Worlds** (`The Rift and the Savanna`, `Darwin's Archipelago`, `The Finite Island`, or `The Crossroads Basin`), configure strategies from the Top Command Bar matchup chip, and toggle playback with **Space** (`0.5x` / `1x` / `3x`).
    - Open any of the **4 Fullscreen Modals**—**Diplomacy Ledger (`G`)**, **Naturalist's Notebook**, **Phylo-Cultural Lineage Tree**, or **Strategy & Trait Forge**—at any generation.

=== "Headless Verification"

    Run the complete deterministic test runner (`4` test modules, `23` test methods, `801` assertions across `test_core_domain.gd`, `test_cognitive_ollama.gd`, `test_engine_biophys.gd`, and `test_ui_and_world.gd`):

    ```bash
    godot --headless --path . --script res://tests/test_runner.gd
    ```

    Run multi-generation comparative emergence simulations or regenerate all `19` documentation screenshots (`1600×960`):

    ```bash
    godot --headless --path . --script res://tests/sim_emergence.gd
    godot --path . --script res://tests/test_visual_capture.gd
    ```

---

## Interactive 3D Camera & Controls

| Input | Action |
| :--- | :--- |
| **W / A / S / D**, **Arrows**, **Left-Drag** (`Inspect`), or **Middle-Drag** | Pan the 3D camera smoothly across the 91-hex tabletop diorama |
| **Q / E**, **Right-Drag**, or **Shift / Alt + Left-Drag** | Free **360° 3D orbit (yaw)** and **pitch tilt** (`26°–74°`, default `55°`) |
| **Mouse Wheel** or **`+` / `-`** | Cursor-pivoted 3D zoom (`6.0–34.0` world units, default `15.5`) |
| **F** (or **0**) / **R** or **Home** | Fit full map (`F` / `0`) or reset 3D camera to scenario default (`R` / `Home`) |
| **Space** | Play / Pause generational simulation (`0.5x` / `1x` / `3x`) |
| **Tab** | Cycle all **5 Map Lenses** (`Biome` → `Food` → `Health` → `Diplomacy` → `Territory`) |
| **G** | Open / toggle the **Diplomacy & Interactions Ledger** modal |
| **Keys `1` – `0`** | Select slot from the expandable **10-Slot Terraform Tray** (`1` Inspect, `2–5` Biome brushes, `6–7` Altitude, `8–9` Carrying capacity $K$, `0` Sea level) |
| **Escape** | Layered dismiss (closes active modal/popover, exits terraform brush, or clears selection) |

---

<div class="section-header">
  <h2>Documentation Index</h2>
  <span>Deep-dive technical manuals</span>
</div>

<div class="projects-grid">

  <a href="worlds_biomes/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-earth-americas feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>Worlds &amp; Biomes</h3>
      <p>91-hex axial coordinate topology, 7 biome regimes, mobility-gated mountain passes, glacial &amp; telegraphed weather cycles, and all 4 world presets including The Crossroads Basin.</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">91-Hex 3D</span>
      <span class="card-tag">7 Biomes</span>
      <span class="card-tag">4 Presets</span>
    </div>
  </a>

  <a href="thermodynamics_catalog/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-atom feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>Thermodynamics &amp; Catalog</h3>
      <p>Exact 6-axis trait vectors, biological mutual exclusions, cultural traditions, 3-axis Ethos, strategy doctrines, 19-item decision catalog, emergent archetypes, and vital states.</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">19 Decisions</span>
      <span class="card-tag">3-Axis Ethos</span>
      <span class="card-tag">BASE_BUDGET 0.60</span>
    </div>
  </a>

  <a href="turn_iterations_mechanics/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-gears feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>Turn Mechanics</h3>
      <p>Decoupled posture/domestic/foreign turn loop, asymmetric diplomacy, 4-turn tributary vassalage &amp; revolts, 2-turn walled sieges, multi-hex unions, cultural schisms, and epidemics.</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">Vassalage &amp; Sieges</span>
      <span class="card-tag">Walled Unions</span>
      <span class="card-tag">Salubrity &lt; 0.48</span>
    </div>
  </a>

  <a href="cognitive_engine/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-microchip feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>Cognitive Engine</h3>
      <p>Dual-mode Ollama cognition: KV-cached Structured JSON (<code>chat_json</code>, <code>gemma4:e4b-it-qat</code>) with <code>reason</code>/<code>envoy</code>/<code>plan</code> narratives, plus batched <code>/v1/systemone</code> (<code>tev1:4b</code>).</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">chat_json</span>
      <span class="card-tag">systemone_batched</span>
      <span class="card-tag">EvoSituationReport</span>
    </div>
  </a>

  <a href="ui_tools_controls/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-gamepad feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>UI, Tools &amp; Controls</h3>
      <p>Obsidian Atlas HUD, 2&ndash;4 faction Stats Strip &amp; 5-metric <code>SparkChart</code>, 5 map lenses, 4-Tab Inspector, Diplomacy Ledger (<code>G</code>), Chronicle, Lineage Tree, Forge, and 10-slot Terraform Tray.</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">Obsidian Atlas</span>
      <span class="card-tag">4 Modals</span>
      <span class="card-tag">360&deg; 3D Camera</span>
    </div>
  </a>

  <a href="architecture_developer/" class="feature-card">
    <div>
      <div class="card-top">
        <i class="fa-solid fa-code feature-icon"></i>
        <span class="card-badge">Read &rarr;</span>
      </div>
      <h3>Architecture &amp; Dev</h3>
      <p>Modular GDScript architecture across <code>core</code>, <code>engine</code>, <code>world</code>, and <code>ui</code>, 5 spatial 3D shaders, 1-draw-call terrain, 801-assertion 23-test suite, 19-shot capture, and CI/CD.</p>
    </div>
    <div class="card-tags">
      <span class="card-tag">3D Pipeline</span>
      <span class="card-tag">5 Shaders</span>
      <span class="card-tag">801 Assertions</span>
    </div>
  </a>

</div>
