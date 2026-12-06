# Thermodynamics & Bio-Cultural Catalog

Biological evolution, cultural traditions, and strategic doctrines in **Evolution** share a single 6-dimensional biophysical accounting system implemented in [`EvoThermodynamics`](https://github.com/arrase/Evolution/blob/main/src/core/thermodynamics.gd) and [`EvoCatalog`](https://github.com/arrase/Evolution/blob/main/src/core/catalog.gd). Every advantage requires a metabolic or ecological price—forcing lineages into genuine trade-offs rather than unrestricted stat stacking.

---

## 1. The 6-Axis Biophysical Vector & Thermodynamic Balance

Each trait, strategy, and living deme evaluates to an `EvoTypes.BiophysicalVector` storing six clamped axes (rounded to 4 decimal places via `round4`):

| Axis | Property | Bounds | Role in Simulation |
| :--- | :--- | :---: | :--- |
| **1. Metabolic Cost ($F$)** | `metabolic_cost` | `[-1.0, +1.0]` | Scales per-capita maintenance expenditure (`0.42 * pop * (1 + 0.55 * F + climate_stress) * weather_mult + wall_upkeep`). |
| **2. Extraction Efficiency ($E$)** | `extraction_efficiency` | `[-1.0, +1.0]` | Increases forage yields, agricultural (`crops`) / pastoral (`pasture`) rural harvest multipliers, and economic surplus. |
| **3. Ecological Impact ($C$)** | `ecological_impact` | `[-1.0, +1.0]` | Negative values degrade tile carrying capacity $K$; values $> 0.20$ actively regenerate local $K$. |
| **4. Spatial Mobility ($M$)** | `spatial_mobility` | `[-1.0, +1.0]` | Values $\ge 0.45$ unlock `high_mountain` passes (`altitude <= 0.88`) and extend colonization & trade corridors up to 3 hops. |
| **5. Social Cohesion ($I$)** | `social_cohesion` | `[-1.0, +1.0]` | Aids defense, diplomacy, horizontal cultural diffusion, and cooperative coordination; higher values demand cognitive upkeep. |
| **6. Cultural Threshold** | `transmission_threshold` | `[0.0, 1.0]` | Minimum `social_cohesion` required to adopt a cultural tradition via horizontal diffusion and complexity weight. |

### Zero Decision Weighting (Direct Trait Summation)

A deme's instantaneous vector (`EvoCatalog.compute_deme_vector()` and `EvoPayoffs.vector()`) is strictly the **clamped sum of its active biological traits and cultural traditions**:

$$\mathbf{v}_{\text{deme}} = \text{clamp}\!\left(\sum_{t \in \text{Bio}(d)} \mathbf{v}_t + \sum_{t \in \text{Cul}(d)} \mathbf{v}_t\right)$$

Behavioral axes clamp to `[-1.0, +1.0]`, while `transmission_threshold` clamps to `[0.0, 1.0]`. Momentary behavioral intentions never alter physical phenotype vectors directly; behavior only reshapes anatomy over evolutionary time via the **Baldwin Effect** and **Cultural Innovation** milestones.

### Thermodynamic Budget (`BASE_BUDGET = 0.60`)

Custom traits authored in the Forge (`free_sandbox_mode = false`) or synthesized as emergent milestones must satisfy `EvoThermodynamics.evaluate_thermodynamics()`:

$$A^+ = \max(0, E) + \max(0, M) + \max(0, I)$$

$$C_{\text{cur}} = F - \min(0, C)$$

$$C_{\text{req}} = 0.50 \cdot \max(0,\ A^+ - 0.60)$$

When $C_{\text{cur}} < C_{\text{req}} - 10^{-6}$, `validate_and_balance_thermodynamics()` automatically enforces balance by raising `metabolic_cost` up to `+1.0` and, if demand exceeds `+1.0`, spilling the remaining deficit negatively into `ecological_impact` down to `-1.0`. Enabling **Free Sandbox Mode** bypasses automatic coercion in the Forge.

![Bio-Cultural Forge — Biological Traits & Thermodynamic Threshold Overlay](assets/img/screenshot_lab_thermo.png)

*The Bio-Cultural Forge's **Biological Traits** tab visualizes the thermodynamic budget live via `ThermoThresholdOverlay`, marking the exact $C_{\text{req}}$ threshold tick along the metabolic cost slider.*

---

## 2. Base Trait Catalog (11 Desaturated Canonical Traits)

Base trait magnitudes in [`src/core/catalog.gd`](https://github.com/arrase/Evolution/blob/main/src/core/catalog.gd) are intentionally **desaturated** so starting strategies do not immediately hit the `±1.00` ceiling—preserving meaningful headroom for Baldwin assimilation, allopatric speciation, emergent cultural traditions, and horizontal trade diffusion.

### Biological Traits (6)

Only biological traits setting `enables_cultural_transmission = true` unlock cultural learning (`EvoCatalog.deme_has_cultural_capacity()`). If both `bio-encephalization` and `bio-social-instinct` are lost or stripped, a deme's active `cultural_trait_ids` clear immediately.

| ID | Trait Name | Vector `(F, E, C, M, I, Thresh)` | Exclusions & Mechanical Notes |
| :--- | :--- | :---: | :--- |
| `bio-r-strategy` | **r-Strategy** | `(-0.08, +0.10, -0.12, +0.18, -0.08, 0.05)` | Excludes `bio-k-strategy`. Fast `0.16` logistic growth, lower settling thresholds (`pop >= 65`, `E >= 32`). |
| `bio-k-strategy` | **K-Strategy** | `(+0.10, +0.12, +0.10, +0.04, +0.18, 0.18)` | Excludes `bio-r-strategy`. Slower `0.095` growth, `+0.14` sanitation bonus, `0.80×` wall fortify cost, higher settling bar (`pop >= 145`, `E >= 75`). |
| `bio-digestive-spec` | **Digestive Specialization** | `(+0.06, +0.18, +0.04, +0.10, 0.00, 0.08)` | Focused extraction specialization maximizing biomass conversion with minimal metabolic weight. |
| `bio-thermal-tolerance` | **Thermal Tolerance** | `(+0.08, +0.10, +0.04, +0.24, +0.06, 0.08)` | Strong mobility boost (`M = +0.24`), though **no longer clears the `0.45` `high_mountain` passability gate alone on Turn 0**; requires pairing with mobile traits or emergent adaptations. |
| `bio-encephalization` | **Encephalization** | `(+0.22, +0.14, 0.00, +0.10, +0.18, 0.28)` | `enables_cultural_transmission = true`. Accelerates `innovate` counter progress (`0.37 + 0.04 * cul_count`, capped at `0.55`, vs. `0.15` base). |
| `bio-social-instinct` | **Social Instinct** | `(+0.08, +0.08, +0.04, +0.06, +0.24, 0.20)` | `enables_cultural_transmission = true`. Highest base biological cohesion enabler for organized defense, pacts, and cultural storage. |

### Cultural Traditions (5)

| ID | Tradition Name | Vector `(F, E, C, M, I, Thresh)` | Exclusions & Structural Synergies |
| :--- | :--- | :---: | :--- |
| `cul-fire-processing` | **Fire Processing** | `(-0.06, +0.12, -0.12, +0.06, +0.08, 0.22)` | Lowers metabolic upkeep via external cooking digestion at the price of timber extraction impact (`-0.12` eco). |
| `cul-extraction-tools` | **Extraction Tools** | `(+0.14, +0.22, -0.16, +0.06, +0.08, 0.26)` | Highest single-trait extraction jump (`+0.22`), driving higher resource harvest alongside ecological pressure (`-0.16` eco). |
| `cul-communal-conservation` | **Communal Conservation** | `(+0.08, +0.12, +0.30, 0.00, +0.22, 0.28)` | **Excludes `cul-warrior-expansion`**. Grants `+0.30` ecological restoration, `+0.20` sanitation salubrity, and `0.80×` (`20%` off) wall fortification cost. |
| `cul-interdeme-barter` | **Inter-Deme Barter** | `(+0.16, +0.20, +0.08, +0.16, +0.20, 0.30)` | Boosts bilateral trade multipliers (`1.25×` if one partner holds Barter, `1.45×` if both hold Barter). |
| `cul-warrior-expansion` | **Warrior Expansion** | `(+0.18, +0.16, -0.16, +0.24, +0.18, 0.26)` | **Excludes `cul-communal-conservation`**. Adds **`+0.45` (`+45%`)** to `EvoPayoffs.attack_multiplier()` and `+0.24` mobility, with `-0.05` innovation drag when not paired with `bio-encephalization`. |

---

## 3. Five Competing Strategies, Doctrines & Dynamic Ethos

Strategies package biological inheritance, cultural traditions, a natural-language **`doctrine`** prompt, and a starting 3-axis **`initial_ethos`** (`martial`, `mercantile`, `communal`):

![Bio-Cultural Forge — Strategies Tab & Bipolar Vector Chart](assets/img/screenshot_lab_modal.png)

| ID & Emblem | Strategy Name | Starting Traits | Clamped Vector `(F, E, C, M, I, Thresh)` | `initial_ethos` `(martial, mercantile, communal)` |
| :--- | :--- | :--- | :---: | :---: |
| `strat-cooperation` `🤝` | **Cooperation** | `bio-k-strategy`, `bio-social-instinct`, `cul-communal-conservation` | `(+0.26, +0.32, +0.44, +0.10, +0.64, 0.66)` | `(-0.50, +0.20, +0.85)` |
| `strat-expansion` `🧭` | **Expansion** | `bio-r-strategy`, `bio-thermal-tolerance`, `bio-social-instinct`, `cul-fire-processing` | `(+0.02, +0.40, -0.16, +0.54, +0.30, 0.55)` | `(+0.25, +0.15, +0.35)` |
| `strat-trade` `⚖️` | **Trade** | `bio-k-strategy`, `bio-encephalization`, `cul-interdeme-barter` | `(+0.48, +0.46, +0.18, +0.30, +0.56, 0.76)` | `(-0.35, +0.90, +0.25)` |
| `strat-war` `⚔️` | **War** | `bio-r-strategy`, `bio-social-instinct`, `cul-warrior-expansion`, `cul-extraction-tools` | `(+0.32, +0.56, -0.40, +0.54, +0.42, 0.77)` | `(+0.90, -0.30, -0.45)` |
| `strat-innovation` `🔬` | **Innovation** | `bio-encephalization`, `bio-digestive-spec`, `cul-fire-processing`, `cul-extraction-tools` | `(+0.36, +0.66, -0.24, +0.32, +0.34, 0.84)` | `(-0.15, +0.45, +0.30)` |

Custom strategies created in the **3-Tab Bio-Cultural Forge** (`Strategies`, `Biological Traits`, `Cultural Traditions`)—along with custom traits and edited `Doctrine` prompts—persist between runs in `~/.config/Evolution/user_catalog.json` via `EvoUserSettings` (`user_catalog.json` stores `strategies` and `traits` only; decisions are fixed in code).

### Dynamic 3-Axis Ethos Drift & Cultural Schism

Each settlement maintains a living `deme.ethos` dictionary across three axes clamped to `[-1.0, +1.0]`:

- **`martial`**: Modulates combat morale (`1 + 0.12 * martial` in `attack_multiplier()`) and action-menu prioritization (`martial > 0.25`).
- **`mercantile`**: Scales bilateral trade output (`1 + 0.12 * mercantile` in `trade_gain()`).
- **`communal`**: Reinforces defensive cohesion (`1 + 0.10 * communal`), wall fortification discounts (`clamp(1 - 0.10 * communal, 0.90, 1.10)`), and settlement salubrity (`+0.08 * communal`).

Rather than staying frozen at `initial_ethos`, lived history continuously reshapes a settlement's ethos via `EvoCulture.evolve_ethos()` ([`src/engine/biophys/culture.gd`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys/culture.gd)):

- **Trade**: Reciprocated trade shifts `mercantile +0.04` and `martial -0.02` (unreciprocated: `mercantile +0.02`).
- **Aid & Pacts**: Sending aid pushes `communal +0.06`, `martial -0.03` (recipient `communal +0.04`); signing alliances shifts both partners `communal +0.04`.
- **Famine & Scarcity**: Starvation erodes solidarity (`communal -0.03`) and hardens militancy (`martial +0.03`).
- **Conflict, Raids, Revolts & Refused Tribute**: Raiding or conquering raises `martial` (`+0.06` to `+0.08`) while eroding `communal` (`-0.04` to `-0.05`); vassal uprisings (`+0.08 martial`, `+0.03 communal`) and repelling attacks (`+0.04..0.05 martial`, `+0.04 communal`) forge hardened civic militancy.
- **Colony Founding**: Newly settled daughter colonies inherit their parent's ethos with minor stochastic drift (`±0.06` per axis).

!!! info "Cultural Schism (`cultural_schism`)"
    From **Generation 8 onward**, `EvoMilestonePhase._find_schism_strategy()` measures the distance between a settlement's drifted `deme.ethos` and its founding strategy's `initial_ethos`. If the Euclidean distance reaches **$\ge 0.70$** or the Manhattan distance reaches **$\ge 1.15$**, and another strategy in the catalog lies at least `0.10` Euclidean distance closer, the deme undergoes a **Cultural Schism**—spawning a child `LineageNode` (`divergence_reason = "cultural_schism"`), adopting the new strategy and clade color, and recording the ideological break in the Chronicle.

---

## 4. Nineteen-Action Decision Catalog Reference

`EvoCatalog.create_base_decisions_catalog()` registers **19 concrete decisions** in [`src/core/catalog.gd`](https://github.com/arrase/Evolution/blob/main/src/core/catalog.gd), grouped across the **11 `EvoTypes.ARCHETYPES`**:

| Decision ID | Display Name | Archetype | Reference Vector `(F, E, C, M, I, Thresh)` | Role |
| :--- | :--- | :--- | :---: | :--- |
| `none` | **Keep to Ourselves** | `forage` | `(0.00, 0.00, 0.00, 0.00, 0.00, 0.00)` | No external action; executes domestic action only. |
| `forage` | **Forage** | `forage` | `(+0.10, +0.35, +0.10, 0.00, +0.05, 0.05)` | Sustainable baseline domestic harvest (`+5%` bonus). |
| `intensify` | **Overexploit** | `overexploit` | `(+0.25, +0.85, -0.65, 0.00, -0.10, 0.10)` | Heavy extraction (`+45%` demand, `-7%` carrying capacity). |
| `fortify` | **Fortify** | `cooperate` | `(+0.20, +0.10, 0.00, -0.20, +0.55, 0.20)` | Upgrades settlement walls (`defense_tier` `0 → 3`). |
| `innovate` | **Innovate** | `innovate` | `(+0.22, +0.42, +0.15, +0.40, +0.35, 0.65)` | Invests reserves (`16.0 E`) toward emergent cultural traditions. |
| `settle` | **Settle** | `migrate` | `(+0.30, +0.15, +0.15, +0.75, +0.05, 0.10)` | Founds a daughter colony on a passable empty hex (up to 2–3 hops). |
| `trade` | **Trade** | `exchange` | `(+0.30, +0.50, +0.20, +0.20, +0.60, 0.45)` | Bilateral surplus exchange and trust-gated cultural diffusion. |
| `aid` | **Aid** | `cooperate` | `(+0.15, +0.20, +0.20, 0.00, +0.70, 0.35)` | Transfers energy reserves to stabilize a neighbor and build trust. |
| `offer_pact` | **Offer Pact** | `pact` | `(+0.10, +0.20, +0.10, +0.05, +0.65, 0.35)` | Proposes a formal alliance pact. |
| `accept_pact` | **Accept Pact** | `pact` | `(+0.10, +0.20, +0.10, +0.05, +0.65, 0.35)` | Ratifies an incoming alliance proposal. |
| `break_pact` | **Break Pact** | `dispute` | `(+0.15, +0.15, 0.00, +0.10, -0.20, 0.15)` | Peaceful pact dissolution without surprise betrayal penalties. |
| `demand_tribute` | **Demand Tribute** | `dispute` | `(+0.30, +0.40, -0.10, +0.20, -0.15, 0.15)` | Coercive energy extraction demand from a weaker neighbor. |
| `pay_tribute` | **Pay Tribute** | `exchange` | `(+0.10, +0.10, +0.05, 0.00, +0.30, 0.20)` | Pays demanded tribute in exchange for a 3-turn truce. |
| `revolt` | **Revolt** | `war` | `(+0.40, +0.35, -0.15, +0.35, +0.30, 0.20)` | Vassal uprising against an overlord (`+15%` revolt morale bonus). |
| `raid` | **Raid** | `raid` | `(+0.42, +0.48, -0.22, +0.35, -0.25, 0.15)` | Plunders border fields and granaries. |
| `betray` | **Betray** | `betrayal` | `(+0.40, +0.55, -0.20, +0.25, -0.45, 0.15)` | Surprise raid against an active pact ally. |
| `conquer` | **Conquer** | `war` | `(+0.50, +0.45, -0.30, +0.55, +0.10, 0.20)` | Full military assault to capture or vassalize a rival settlement. |
| `unite` | **Propose Union** | `pact` | `(+0.15, +0.30, +0.15, 0.00, +0.75, 0.40)` | Proposes merging adjacent allied settlements into a multi-hex Walled Union. |
| `accept_union` | **Accept Union** | `pact` | `(+0.15, +0.30, +0.15, 0.00, +0.75, 0.40)` | Completes a Walled Union merger (up to `MAX_URBAN_HEXES = 3`). |

These reference vectors shape emergent biological trait synthesis during Baldwin assimilation and document behavioral archetypes; actual turn mechanics resolve deterministically in the biophysical subphases.

---

## 5. Emergent Evolution & Cultural Archetypes

Every generation, `EvoMilestonePhase.run_milestone_phase()` ([`src/engine/milestone_phase.gd`](https://github.com/arrase/Evolution/blob/main/src/engine/milestone_phase.gd)) evaluates all living demes across four evolutionary triggers sorted by priority and activates **at most 3 distinct demes per turn** (at most one highest-priority milestone per deme):

1. **Priority 0 &mdash; Allopatric Speciation (`allopatric_speciation`)**:
   - **Condition**: `isolation_turns >= 10`, `< 3` emergent biological traits owned, and the deme is spatially separated from its lineage founder hex (`founder_cell == null` or `not deme.urban_hex_ids.has(founder_cell.id)`).
   - **Result**: Synthesizes `Allopatric Divergence (<biome>)` `(0.18, 0.35, 0.10, 0.30, 0.20, 0.20)` (thermodynamically validated), spawns a new child `LineageNode`, selects an unused clade hue from the 8-color `SPECIATION_PALETTE`, and resets `isolation_turns = 0`.
2. **Priority 1 &mdash; Baldwin Assimilation (`baldwin_assimilation`)**:
   - **Condition**: Any non-`forage` action counter in `baldwin_counters` reaches `>= 8` and `< 3` emergent biological traits owned.
   - **Result**: Synthesizes `Adaptive Homeostasis (<biome>)` by scaling and clamping the dominant decision's reference vector (`0.40 * cost` in `[-0.15, 0.30]`, `0.45 * extract/mob/coh` in `[-0.30, 0.40]`, `0.45 * eco` in `[-0.35, 0.35]`, `max(0.12, 0.45 * thresh)` in `[0.10, 0.50]`), passes it through `validate_and_balance_thermodynamics`, appends the emergent biological trait, and zeroes that action's counter.
3. **Priority 1 &mdash; Cultural Schism (`cultural_schism`)**:
   - **Condition**: `state.generation >= 8`, ethos distance from the founding strategy's `initial_ethos` reaches Euclidean `>= 0.70` or Manhattan `>= 1.15`, and another catalog strategy is closer by at least `0.10` Euclidean distance.
   - **Result**: Splits off a new child `LineageNode` (`divergence_reason = "cultural_schism"`), switches `deme.strategy_id` to the matching strategy, assigns a fresh palette color, and records the ideological schism.
4. **Priority 2 &mdash; Cultural Innovation (`cultural_innovation`)**:
   - **Condition**: `innovation_counter >= 1.0`, cultural capacity enabled, emergent cultural traits `< 3` (`EvoActionMenu.MAX_EMERGENT_CULTURAL`), and `last_energy_delta >= 0.0 or energy_reserves >= 35.0`.
   - **Result**: Scores **6 `CULTURAL_ARCHETYPES`** against Baldwin history, fortification tier, traits, and biome (penalizing already-owned archetypes by `-100.0`), balances thermodynamically, grants the winning tradition (`origin = "emergent"`), and subtracts `1.0` from `innovation_counter`:

| Archetype ID | Cultural Tradition Base Name | Raw Vector `(F, E, C, M, I, Thresh)` | Primary Trigger Synergies |
| :--- | :--- | :---: | :--- |
| `agrarian` | **Agrarian Terrace Tradition** | `(+0.08, +0.34, +0.12, +0.08, +0.16, 0.32)` | `intensify`, `innovate`, `strat-innovation` |
| `wayfinder` | **Wayfinder Navigation** | `(+0.08, +0.18, +0.08, +0.38, +0.14, 0.30)` | `settle`, `strat-expansion`, `coastal_shallows` |
| `masonry` | **Fortified Masonry** | `(+0.07, +0.20, +0.16, +0.06, +0.34, 0.34)` | `fortify`, `defense_tier`, `bio-k-strategy` |
| `mercantile` | **Mercantile Guild Charter** | `(+0.06, +0.24, +0.10, +0.24, +0.28, 0.28)` | `trade`, `strat-trade`, `cul-interdeme-barter` |
| `martial` | **Martial Vanguard Code** | `(+0.14, +0.26, -0.08, +0.34, +0.22, 0.30)` | `raid`, `conquer`, `demand_tribute`, `betray`, `strat-war` |
| `agroforestry` | **Communal Agroforestry** | `(+0.05, +0.24, +0.30, +0.08, +0.28, 0.32)` | `aid`, `offer_pact`, `accept_pact`, `unite`, `strat-cooperation` |

---

## 6. Village Tiers & Vital States

Demographic strength and defenses project into four discrete architectural **Village Tiers** (`EvoTypes.Deme.get_village_tier()`):

| Tier | Roman Label | Elevation Criteria |
| :---: | :---: | :--- |
| **Tier 1** | `I` | Baseline band / hamlet (`pop < 120` and `defense_tier == 0`) |
| **Tier 2** | `II` | `pop >= 120` **or** `defense_tier >= 1` |
| **Tier 3** | `III` | `pop >= 240` **or** (`pop >= 170` **and** (`defense_tier >= 1` or `merged_count >= 1`)) |
| **Tier 4** | `IV` | `pop >= 380` **or** (`pop >= 280` **and** (`defense_tier >= 2` or `merged_count >= 1` or `urban_hex_ids.size() > 1`)) |

Simultaneously, `EvoTypes.Deme.get_vital_status()` classifies metabolic health in strict priority order:

1. **`extinct`**: `population <= 0`
2. **`starving`**: `energy_reserves < 25.0 or last_energy_delta <= -10.0`
3. **`thriving`**: `(last_energy_delta >= 10.0 and energy_reserves >= 40.0) or energy_reserves >= 120.0`
4. **`declining`**: `last_energy_delta < -5.0` *(labeled in the HUD UI as **`Struggling`** in English / **`En apuros`** in Spanish)*
5. **`stable`**: All intermediate steady states
