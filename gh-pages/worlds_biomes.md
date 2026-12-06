# Worlds, Biomes & Geography

In **Evolution**, every simulation unfolds on a native **3D tabletop hex diorama** rendered in Godot Forward+ (`EvoWorldCoords`, [`src/world/world_coords.gd`](https://github.com/arrase/Evolution/blob/main/src/world/world_coords.gd)). Geography is never decorative: stratified column elevation, telegraphed multi-turn weather cycles, glacial sea-level oscillation, carrying capacity, and biome boundaries act as continuous selective filters over migration corridors, rural agriculture, diplomacy, and disease.

---

## 1. 3D Diorama Projection, Axial Topology & Ownership

Spatial geometry combines **pointy-top axial coordinates** $(q, r)$ (with implicit cubic axis $s = -q - r$ in [`HexMath`](https://github.com/arrase/Evolution/blob/main/src/core/hex_math.gd)) with the 3D tabletop projection in [`EvoWorldCoords`](https://github.com/arrase/Evolution/blob/main/src/world/world_coords.gd) (`HEX_RADIUS = 1.0`, `WATER_Y = 0.0`, `SEA_FLOOR_Y = -0.85`):

$$\begin{aligned}
x_{\text{world}} &= \text{HEX\_RADIUS} \cdot \sqrt{3} \cdot \left(q + \frac{r}{2}\right) \\
z_{\text{world}} &= \text{HEX\_RADIUS} \cdot \frac{3}{2} \cdot r
\end{aligned}$$

Discrete step distance between any two hexes is exact on the axial grid:

$$d\big((q_1, r_1), (q_2, r_2)\big) = \frac{|q_1 - q_2| + |r_1 - r_2| + |s_1 - s_2|}{2}$$

*(Legacy constant `HexMath.HEX_SIZE = 240.0` remains only for legacy 2D axial math utilities.)*

### Stratified 3D Terrain, Flora & Atmospheric Pipeline

Each hex renders as a vertical 3D prism whose top elevation `cell_top_y(cell, sea_level)` is stratified by biome and relative altitude:

- **Terrain & Water**: [`EvoHexTerrain3D`](https://github.com/arrase/Evolution/blob/main/src/world/hex_terrain_3d.gd) batches all hex columns into a **single draw call** shaded by [`terrain_3d.gdshader`](https://github.com/arrase/Evolution/blob/main/src/world/shaders/terrain_3d.gdshader), paired with a depth-aware Forward+ water surface ([`water_3d.gdshader`](https://github.com/arrase/Evolution/blob/main/src/world/shaders/water_3d.gdshader)) anchored at `WATER_Y = 0.0` above `SEA_FLOOR_Y = -0.85`.
- **Instanced Biome Flora**: [`EvoFloraProps3D`](https://github.com/arrase/Evolution/blob/main/src/world/flora_props_3d.gd) scatters instanced trees, shrubs, and alpine outcrops animated by wind sway in [`foliage_wind_3d.gdshader`](https://github.com/arrase/Evolution/blob/main/src/world/shaders/foliage_wind_3d.gdshader).
- **Dynamic Atmosphere & Weather Particles**: [`EvoWorldAtmosphere3D`](https://github.com/arrase/Evolution/blob/main/src/world/world_atmosphere_3d.gd) smoothly blends **5 climate lighting presets** (`normal_wet_warm`, `normal_dry_cold`, `wet_bloom`, `drought`, `frost`) and drives weather `GPUParticles3D` across the diorama—rainfall during `wet_bloom`, wind-borne dust motes during `drought`, and drifting snow during `frost`.

### Exclusive Settlement Occupancy, Multi-Hex Districts & Rural Hinterlands

The engine enforces **strict territorial exclusivity** across both urban centers and surrounding farmlands:

- **Urban cap per hex**: Each `HexCell` stores `deme_ids: Array[String]` capped at **`<= 1` urban occupant** (one settlement or urban district center per tile). Adjacent demes never share a tile unless one conquers or absorbs it.
- **Multi-hex urban districts (`urban_hex_ids`)**: A deme's primary coordinate is `deme.hex_id`, while `deme.urban_hex_ids` lists all urban hexes belonging to that settlement (up to `EvoTypes.MAX_URBAN_HEXES = 3`, formed through peaceful **Walled Unions**). Each inhabited `urban_hex_ids` entry binds back to that deme in `cell.deme_ids`.
- **Rural Hinterlands**: Outside urban centers, settled demes claim surrounding passable, unowned hexes as agricultural (`crops`) or pastoral (`pasture`) rural hinterlands tagged with `cell.owner_deme_id`. `EvoTypes.urban_perimeter_hex_ids(deme, state)` computes the set of distinct exterior neighbor hexes bordering `deme.urban_hex_ids` for raids, fortification perimeters, and expansion checks.

![Settlement Tiers & Rural Hinterlands](assets/img/screenshot_settlement_tiers_hinterlands.png)

---

## 2. The Seven Biome Regimes

`EvoTypes.BIOME_CLIMATE_DEFAULTS` defines the baseline physical parameters for all 7 biomes in [`src/core/types.gd`](https://github.com/arrase/Evolution/blob/main/src/core/types.gd), while `EvoWorldCoords.cell_top_y()` maps each biome onto a distinct 3D diorama relief band:

| Biome ID | Temp `T` | Hum `H` | Altitude `[min, max]` | 3D Column `Y` | Max `K_max` | Base Regen | Biome Character & Strategic Impact |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **`tropical_forest`** | `+0.45` | `0.85` | `[0.28, 0.65]` | `[0.36, 0.70]` | `600.0` | `0.28` | Dense jungle with highest regenerative biomass; favors arboreal, foraging, and social lineages, while warm moisture increases epidemic susceptibility if overcrowded. |
| **`savanna`** | `+0.50` | `0.40` | `[0.28, 0.65]` | `[0.34, 0.74]` | `420.0` | `0.18` | Sun-drenched woodland grassland balanced between forage, pasture, and mobile movement; the classic adaptive frontier. |
| **`arid_steppe`** | `+0.65` | `0.20` | `[0.30, 0.70]` | `[0.55, 0.90]` | `280.0` | `0.12` | Sparse semi-desert plateau; induces climate metabolic stress on unadapted groups unless buffered by thermal tolerance or dispersal. |
| **`tundra`** | `-0.55` | `0.35` | `[0.35, 0.74]` | `[0.58, 0.95]` | `240.0` | `0.10` | Cryogenic highland plains; harsh cold stress and slower organic turnover reward `bio-thermal-tolerance` and `cul-fire-processing`. |
| **`high_mountain`** | `-0.40` | `0.25` | `[0.78, 0.98]` | `[0.68, 0.88]` | `140.0` | `0.08` | Alpine ridge barrier; **impassable** unless a deme possesses `spatial_mobility >= 0.45`. Serves as a natural continental rift isolating clades. |
| **`coastal_shallows`** | `+0.20` | `0.70` | `[0.14, 0.24]` | `[0.14, 0.28]` | `260.0` | `0.20` | Low-lying tidal flats and land bridges (`altitude < 0.25`). Vulnerable to drowning whenever `sea_level` rises during interglacial phases. |
| **`ocean`** | `+0.10` | `0.90` | `[0.02, 0.08]` | `[-0.78, -0.34]` | `50.0` | `0.02` | Impassable marine sink (`current_resources = 0.0`) submerged below `WATER_Y = 0.0`. Blocks all overland expansion and logistics. |

### Passability Gate

Movement, settling, raiding, conquest, and rural claiming evaluate `EvoActionMenu.is_passable_for(cell, mobility)` ([`src/engine/agency/action_menu.gd`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/action_menu.gd)):

```gdscript
var max_alt := 0.88 if mobility >= 0.45 else 0.85
return cell.biome != "ocean" and (cell.biome != "high_mountain" or mobility >= 0.45) and cell.altitude <= max_alt
```

Notice that `high_mountain` tiles strictly block both movement and sight-line adjacency until biological or cultural mobility pushes `spatial_mobility >= 0.45`, making ridge passes decisive biogeographic bottlenecks.

---

## 3. Telegraphed Weather Cycles, Sea Level & Recovery

Every generation enters `EvoEnvPhase.run_environmental_phase()` ([`src/engine/env_phase.gd`](https://github.com/arrase/Evolution/blob/main/src/engine/env_phase.gd)) before biophysical production and conflict resolve.

### Telegraphed Multi-Turn Weather Phases

Instead of alternating strictly between wet and dry turns, the planetary climate transitions across **4 multi-turn weather phases** (`EvoTypes.WEATHER_PHASES`), always telegraphing the upcoming `state.next_weather_phase` and remaining `state.weather_turns_left` in the HUD and decision prompts:

| Weather Phase | Duration | Regen Mult $\gamma_{\text{weather}}$ | Temp / Hum Shift per Turn | Derived `season` | Gameplay & 3D Atmospheric Effect |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **`normal`** | `3` turns *(starts at `2`)* | `1.00×` | `±0.02` / `±0.03` | `wet_warm` | Baseline calm skies (`normal_wet_warm` / `normal_dry_cold` lighting presets). |
| **`wet_bloom`** | `3` turns | `1.25×` | `+0.03` / `+0.08` | `wet_warm` | Lush resource surge accompanied by 3D rain `GPUParticles3D`. |
| **`drought`** | `2` turns | `0.65×` | `+0.07` / `-0.09` | `dry_cold` | Arid dust `GPUParticles3D` and **`+0.12` climate stress** in `food_need()` whenever `cell.humidity < 0.45`. |
| **`frost`** | `2` turns | `0.75×` | `-0.09` / `-0.03` | `dry_cold` | Snow `GPUParticles3D` and **`1.18×` metabolic food need** multiplier across all settlements. |

- **Transition Bias**: On **The Finite Island**, `normal` transitions to `drought` with **`55%` probability** (vs. `25%` `wet_bloom`, `20%` `frost`), and the scenario opens with `next_weather_phase = "drought"` (all other presets open with `next_weather_phase = "wet_bloom"`).
- **Biome-Specific Seasonal Factors (`_seasonal_gamma`)**: The derived `state.season` (`"wet_warm"` during `normal`/`wet_bloom`, `"dry_cold"` during `drought`/`frost`) multiplies with a biome-specific seasonal sensitivity:
  - **`tropical_forest`**, **`coastal_shallows`**: `1.12` (wet) / `0.92` (dry)
  - **`savanna`**, **`arid_steppe`**, **`tundra`**: `1.30` (wet) / `0.52` (dry)
  - **`high_mountain`**: `1.10` (wet) / `0.60` (dry)
- **Selective Pressure Regeneration**: Every generation starts with `30` Selective Pressure points (mana) on Turn 0 and restores **`+15` per turn** (`selective_pressure_regen_per_turn = 15`) so the observer can sculpt terrain via the bottom terraforming tray.

### Glacial Sea-Level Oscillation

When `glacial_sea_level_cycle` is enabled (as in **Darwin's Archipelago**), every 8 generations (`state.generation % 8 == 0`) alternates planetary sea level between glacial regression (`0.12`) and interglacial flooding (`0.25`). Whenever `cell.altitude < state.sea_level`, a terrestrial hex submerges into `ocean`; conversely, submerged seafloor rising above `state.sea_level` emerges as:

- `coastal_shallows` (`altitude < 0.25`)
- `savanna` (`0.25 <= altitude < 0.55`)
- `arid_steppe` (`0.55 <= altitude < 0.78`)
- `high_mountain` (`altitude >= 0.78`)

#### Submersion & Evacuation Rules (`resolve_submerged_demes`)

Whenever an active settlement stands on a tile that becomes `ocean`, is uplifted into `high_mountain`, or exceeds `altitude > 0.85`, `EvoEnvPhase.resolve_submerged_demes()` resolves evacuation automatically:

1. **Multi-hex partial loss**: If the deme spans multiple `urban_hex_ids` and at least one district remains habitable, only the flooded or uplifted district detaches (updating `deme.hex_id` if needed and purging its rural claim).
2. **Full refugee relocation**: If all urban districts become uninhabitable, the deme flees to an adjacent passable empty hex (not owned by a rival), absorbs a **`0.80×` (`-20%`) penalty to `energy_reserves`**, clears prior urban districts onto the refuge tile, emits both a **`"refugee_flight"`** turn event and a **`"migration"`** flow (`intensity = 0.65`), and carries **no population percentage toll**.
3. **Drowning extinction**: If no passable empty escape hex exists, the entire deme perishes (`population = 0`), releases owned rural hexes, and logs an `"extinction"` event.

### Carrying Capacity Degradation, Ruin Decay & Path Aging

On every non-ocean tile (not undergoing a biome transition that turn), carrying capacity $K$ regenerates toward $K_{\max}$, while harvestable stock $R$ recovers proportionally to the combined seasonal-and-weather factor $\gamma_{\text{cell}} = \gamma_{\text{biome}}(\text{season}) \cdot \gamma_{\text{weather}}$:

$$K_{t+1} = \text{clamp}\!\big(K_t + r_{\text{rec}} (K_{\max} - K_t),\ 10.0,\ K_{\max}\big)$$

$$R_{t+1} = \min\!\big(K_{t+1},\ R_t + K_{t+1} \cdot \text{regen\_rate} \cdot \gamma_{\text{cell}}\big)$$

Crucially, **$r_{\text{rec}}$ drops from `0.05` (`5%`) in healthy land to `0.008` (`0.8%`) whenever `suffered_collapse` is true or $K_t < 0.60 \cdot K_{\max}$**, locking overexploited valleys into slow ecological hysteresis. At the same time:

- **Ruins decay**: Any `cell.ruin_turns > 0` decrements by `1` per turn (`cell.has_ruins = cell.ruin_turns > 0`), remaining visible on scorched fields or fallen settlements for up to `3` generations.
- **Disused trade/pact trails**: `state.disused_connections` increment `age += 1` each turn and are pruned once `age > 2`.

---

## 4. Four Scientific World Presets

All four scenarios live in [`src/core/presets.gd`](https://github.com/arrase/Evolution/blob/main/src/core/presets.gd) (`EvoCatalog.PRESET_IDS`) and generate a **`map_radius = 5` (`91`-hex)** diorama seeded deterministically from `preset_id | strategy_a_id | strategy_b_id`. Every preset opens at `generation = 0`, `season = "wet_warm"`, `weather_phase = "normal"`, `weather_turns_left = 2`, `selective_pressure_points = 30`, and `selective_pressure_regen_per_turn = 15`, claiming initial rural hinterlands and priming Turn-0 evaluations immediately.

!!! tip "Immediate Generation-0 Social Contact"
    In all four scenarios, every founding deme begins at **passable hex distance `2`** from at least one rival settlement—unlocking bilateral trade, diplomacy, envoys, and border tensions right from Turn 0 instead of spending early generations isolated in empty fog.

### 1. The Rift and the Savanna (`preset-rift-savanna`)

![The Rift and the Savanna 3D Opening View](assets/img/screenshot_rift_savanna.png)

- **Format & Sea Level**: 1v1 (`Slot A` vs. `Slot B`), static `sea_level = 0.12`, `next_weather_phase = "wet_bloom"`.
- **91-Hex Biome Composition**: `tropical_forest` (**40** hexes in the western basin, $q \le -1$), `savanna` (**29** hexes across the eastern margin and passes), `arid_steppe` (**14** alternating eastern dryland hexes), and `high_mountain` (**8** alpine peaks along the $q = 0$ continental divide, pierced by **3 savanna mountain passes** at `(0, -2)`, `(0, 0)`, and `(0, 2)`).
- **Founding Demes** *(distance `2` across the central pass)*:
  - `deme-rift-west` — **Western Forest Hominids** (Slot A, `(-1, 0)`, `pop = 110`, `E = 90.0`, `Δ = 10.0`)
  - `deme-rift-east` — **Eastern Savanna Hominids** (Slot B, `(1, 0)`, `pop = 110`, `E = 90.0`, `Δ = 8.0`)
- **Evolutionary Dynamic**: Contrasts humid jungle abundance against open savanna-steppe frontiers, funneling trade caravans, raids, and military campaigns through the three mountain passes until `spatial_mobility >= 0.45` opens the high ridge itself.

### 2. Darwin's Archipelago (`preset-darwin-archipelago`)

![Darwin's Archipelago 3D View](assets/img/screenshot_darwin_archipelago.png)

- **Format & Sea Level**: 1v1 (`Slot A` vs. `Slot B`), **dynamic glacial cycle enabled** (`sea_level = 0.12 ↔ 0.25` every `8` generations, `glacial_sea_level_cycle = true`), `next_weather_phase = "wet_bloom"`.
- **91-Hex Biome Composition**: `ocean` (**60**), `tropical_forest` (**12**: center `(0, 0)` + `6` central duel tiles + `5` southern island tiles), `coastal_shallows` (**7** low-lying tidal land bridges at `altitude = 0.18`), `tundra` (**5** northern island tiles), `arid_steppe` (**4** eastern island tiles), and `savanna` (**3** western island tiles).
- **Founding Demes** *(distance `2` on the central forested island)*:
  - `deme-darwin-founder` — **Western Island Founders** (Slot A, `(-1, 0)`, `pop = 105`, `E = 90.0`, `Δ = 10.0`)
  - `deme-darwin-rival` — **Eastern Island Rivals** (Slot B, `(1, 0)`, `pop = 105`, `E = 90.0`, `Δ = 10.0`)
- **Evolutionary Dynamic**: Every 8 generations, interglacial rising water submerges the `7` coastal land bridges (`altitude = 0.18 < 0.25`), severing colonies on peripheral islands into geographic isolation and driving **allopatric speciation** before glacial drawdowns reconnect rival clades.

### 3. The Finite Island (`preset-finite-island`)

![The Finite Island under the Salubrity & Epidemics Health Lens](assets/img/screenshot_finite_island.png)

*Shown above under the **Salubrity & Epidemics (Health) Lens** with the dynamic legend open, highlighting settlement sanitation and infection pressure on the cramped plateau.*

- **Format & Sea Level**: 1v1 (`Slot A` vs. `Slot B`), static `sea_level = 0.20`, `next_weather_phase = "drought"` (with a `55%` `normal → drought` recurrence bias).
- **91-Hex Biome Composition**: `ocean` (**66** surrounding deep sea), `arid_steppe` (**12** outer ring at `dist == 2`, `K_max = 240`, `regen = 0.11`), `savanna` (**7** fertile inner plateau at `dist <= 1`, `K_max = 330`, `regen = 0.14`), and `coastal_shallows` (**6** perimeter reefs at `dist == 3` where $|q - r| \bmod 2 == 0$).
- **Founding Demes** *(distance `2` across the plateau)*:
  - `deme-island-1` — **Northern Quarry Clan** (Slot A, `(-1, 1)`, `pop = 110`, `E = 90.0`, `Δ = 8.0`)
  - `deme-island-2` — **Southern Timber Clan** (Slot B, `(1, 0)`, `pop = 110`, `E = 90.0`, `Δ = 8.0`)
- **Evolutionary Dynamic**: A hard ecological pressure cooker where recurrent droughts and runaway extraction collapse carrying capacity into the `0.8%` degraded recovery trap—rewarding conservation, sanitation, or decisive conquest.

### 4. The Crossroads Basin (`preset-four-realms`)

![The Crossroads Basin — Four-Faction 3D Multipolar Diorama](assets/img/screenshot_four_realms_3d.png)

- **Format & Sea Level**: **4-Faction Multipolar Scenario** (Slots `A`, `B`, `C`, `D`), static `sea_level = 0.12`, `next_weather_phase = "wet_bloom"`.
- **91-Hex Biome Composition**: `arid_steppe` (**25**), `savanna` (**21**, anchored by the fertile central basin `(0, 0)` with `K_max = 400`, `regen = 0.22`), `tundra` (**18**), `tropical_forest` (**14**), `coastal_shallows` (**6**), `ocean` (**4** along the southeastern coast), and `high_mountain` (**3** northeastern ridge peaks at `(3, -3)`, `(4, -3)`, and `(3, -2)`).
- **Four Founding Realms** *(all start at `pop = 110`, `E = 90.0`, `Δ = 10.0`)*:

| Deme ID | Settlement Name | Slot | Hex `(q, r)` | Starting Strategy |
| :--- | :--- | :---: | :---: | :--- |
| `deme-realm-forest` | **Verdant Canopy Clan** | `A` | `(-1, -1)` | `strat-cooperation` |
| `deme-realm-steppe` | **Iron Ridge Horde** | `B` | `(2, -1)` | `strat-war` |
| `deme-realm-delta` | **Amber Delta Guild** | `C` | `(1, 1)` | `strat-trade` |
| `deme-realm-hills` | **Obsidian Hearth Scholars** | `D` | `(-2, 1)` | `strat-innovation` |

- **Inter-Realm Geometry & Dynamic**: Pairwise founding distances form a tight diplomatic lattice—distance **`2`** (`forest ↔ hills`, `steppe ↔ delta`), distance **`3`** (`forest ↔ steppe`, `delta ↔ hills`), and distance **`4`** (`forest ↔ delta`, `hills ↔ steppe`)—sparking multipolar alliances, third-party flanking support, vassalage networks, and contested control of the central `(0, 0)` basin from the very first generation.
