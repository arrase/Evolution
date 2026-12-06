# Turn Execution & Generational Mechanics

Each click of **Step Generation** or simulation playback tick executes one atomic generation through [`EvoTurnEngine.advance_generation()`](https://github.com/arrase/Evolution/blob/main/src/engine/turn_engine.gd). All four presets (`preset-rift-savanna`, `preset-darwin-archipelago`, `preset-finite-island`, `preset-four-realms`) use **`map_radius = 5` (`91` cells)** and a **`19`-action `decisions_catalog`**. The three duel presets initialize 1v1 (`1` founding community per strategy across Slots `A`/`B`, `105`–`110` population and `90.0` food reserves each), while `preset-four-realms` initializes a 4-way clash across Slots `A`/`B`/`C`/`D` (`110` population and `90.0` food reserves each).

!!! info "Immediate Generation-0 Social Contact"
    All four presets spawn founding settlements at **passable distance `2`**, establishing immediate social contact from Turn 0 (`EvoActionMenu.has_social_contact` checks `passable_hop_distance <= 2 or has_territorial_contact`). Trade, diplomacy, envoys, and rivalries are active from the very first generation rather than gated behind an isolation warm-up.

All randomness routes through `state.rng` for deterministic, reproducible histories.

---

## 1. Nine-Stage Turn Loop

`EvoTurnEngine.advance_generation(state, lang)` runs **nine** sequential stages every generation:

```mermaid
flowchart TD
    S1["1. Apply Completed Live Results<br/>EvoDecisionModel.apply_completed_live_results"] --> S2["2. Finalize Turn Decisions<br/>EvoDecisionModel.finalize_turn_decisions"]
    S2 --> S3["3. Environmental Phase<br/>EvoEnvPhase.run_environmental_phase"]
    S3 --> S4["4. Deliver Diplomatic Envoys<br/>EvoTurnEngine._deliver_envoys"]
    S4 --> S5["5. Biophysical Phase (Pre-Pass + 13 Sub-Steps)<br/>EvoBiophysPhase.run_biophysical_phase"]
    S5 --> S6["6. Milestones, Schisms &amp; Speciation<br/>EvoMilestonePhase.run_milestone_phase"]
    S6 --> S7["7. Annotate Events &amp; Snapshot Flows<br/>EvoTurnEngine._annotate_turn_events_and_snapshot"]
    S7 --> S8["8. Record Macro Telemetry<br/>EvoTypes.record_turn_stats (200-Gen Window)"]
    S8 --> S9["9. Dispatch Next Async Evaluation<br/>EvoDecisionModel.evaluate_all_demes"]
```

1. **Apply Completed Live Results (`apply_completed_live_results(state, lang, -1)`)**: Drains completed HTTP responses from `EvoOllamaClient` before turn math runs so cached decisions and probability distributions are up to date.
2. **Finalize Turn Decisions (`finalize_turn_decisions(state)`)**: Locks in each living deme's `defense_posture`, `domestic_action`, and external `chosen_action` in sorted `deme_id` order (`chat_json` preserves its coherent JSON choice directly; `systemone_batched` samples deterministically via `state.rng` with $T = 0.45$).
3. **Environmental Phase (`run_environmental_phase(state, lang)`)**: Prunes stale relations, increments `state.generation`, ages/prunes `disused_connections` (`age > 2`), advances the telegraphed multi-turn weather cycle (`normal`, `wet_bloom`, `drought`, `frost`; setting `season` to `dry_cold` during `drought`/`frost` and `wet_warm` otherwise), runs 8-turn glacial sea-level transitions and submersion/mountain evacuations (`"refugee_flight"`, `-20%` reserves), regenerates tile $K$ and resources $R$ with seasonal and weather multipliers (`drought: 0.65x`, `frost: 0.75x`, `normal: 1.00x`, `wet_bloom: 1.25x`), decays `ruin_turns`, and grants **`+15` selective pressure mana**.
4. **Deliver Envoys (`_deliver_envoys(state)`)**: Expires `inbox` messages older than `2` turns (`generation - turn > 2`) and delivers each settlement's `last_envoy_sent` into its target settlement's `inbox` (capped at `4` entries, deduplicated against the latest entry).
5. **Biophysical Phase (`run_biophysical_phase(state, lang)`)**: Runs the Baldwin counter pre-pass and `_collect_hostile_pairs()`, then executes all `13` deterministic economic, diplomatic, military, demographic, health, and boundary sub-steps.
6. **Milestone Phase (`run_milestone_phase(state, lang)`)**: Evaluates all `4` milestone categories (`allopatric_speciation`, `baldwin_assimilation`, `cultural_schism`, `cultural_innovation`) up to **3 distinct demes per turn** (max `1` per deme), then checks macro outcomes (`single_survivor`, `total_extinction`, `ecological_equilibrium`).
7. **Annotate Turn Events & Snapshot (`_annotate_turn_events_and_snapshot(state, delivered_envoys)`)**: Attaches actor `reason` and `envoy` metadata onto `state.turn_events`, emits standalone `"envoy"` events when no action event already carried that pair's dispatch, and snapshots `last_turn_events` and `last_turn_flows` for UI inspection.
8. **Record Macro Telemetry (`EvoTypes.record_turn_stats(state)`)**: Appends per-slot (`by_slot` across 2–4 faction slots `A`/`B`/`C`/`D`, plus legacy `a`/`b` views) population, food ratio, average salubrity, rural hexes, pacts, vendettas, unions, and war counts into `state.stats_history` (capped at `STATS_HISTORY_LIMIT = 200`).
9. **Evaluate Next Demes (`evaluate_all_demes(state, lang, true)`)**: Builds fresh `EvoSituationReport` briefs, resolves isolated solitaire settlements locally, and dispatches async `/api/chat` (default) or batched `/v1/systemone` jobs for the upcoming generation.

---

## 2. Biophysical Phase: Pre-Pass & Exact 13-Step Order

[`EvoBiophysPhase.run_biophysical_phase()`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys_phase.gd) first executes a **two-part pre-pass**:

- **Baldwin Counters**: Increments `deme.baldwin_counters` by `+1` for `domestic_action != "forage"` and for external `chosen_action["type"]` (when not `"none"`, `"forage"`, or equal to `domestic_action`).
- **Hostile-Pair Detection (`_collect_hostile_pairs`)**: Indexes every pair where either settlement declared `raid`, `betray`, `conquer`, or `revolt`, so `EvoEconomyPhase.harvest()` can block simultaneous trade before combat executes.

It then executes `13` sequential sub-steps:

| Step | System Call | Effect |
| :---: | :--- | :--- |
| **1** | `EvoEconomyPhase.harvest` | Claims rural hinterlands, harvests urban + rural biomass with posture, pact, and external labor escort multipliers, applies ecological impact/degradation, cancels trade on `hostile_pairs` or low trust (`< -0.15`), resolves mutual/unilateral `trade` + passive tariffs + ethos drift + `EvoCulture.diffuse()`, and returns `income_by_deme`. |
| **2** | `EvoDiplomacyPhase.resolve` | Collects automatic `15%` vassal tithes, then resolves `aid`, `offer_pact`/`accept_pact`, `break_pact`, `demand_tribute`/`pay_tribute`, and `unite`/`accept_union`, and emits active pact flows. |
| **3** | `EvoEconomyPhase.invest` | Executes `fortify` upgrades (Tier `0` $\to$ `3`) and paid `innovate` counter progress (`16.0` food). |
| **4** | `EvoConflictPhase.resolve` | Resolves expired tribute demands (granting `casus_belli`), then resolves `betray`, `revolt`, `raid`, and `conquer` (including 2-turn walled sieges) in strict order. |
| **5** | `EvoSettlementPhase.remove_extinct` | Clears demes below `MIN_VIABLE_POP = 10`, releases rural tiles, and marks urban tiles with `3`-turn ruins (`ruin_turns = 3`). |
| **6** | `EvoSettlementPhase.resolve_settling` | Founds daughter colonies (`-m<gen>`) with slight `±0.06` random ethos drift when a `settle` action clears strategy-scaled population and reserve gates. |
| **7** | `EvoEconomyPhase.metabolize` | Deducts weather-scaled maintenance + wall upkeep, updates salubrity, runs logistic births or `_famine`, applies `12%` surplus spoilage above `1.6 * food_need`, and caps storage at `80 * districts + population`. |
| **8** | `EvoEpidemicSalubrity._run_epidemic_phase` | Propagates contagion across active pacts/contact flows, advances infections (`2` turns) and immunity (`6` turns), and triggers outbreaks below `salubrity < 0.48` with `population >= 100`. |
| **9** | `EvoSettlementPhase.remove_extinct` | Purges any deme felled by famine or epidemic attrition. |
| **10** | `EvoSettlementPhase.revalidate_walled_unions` | Runs BFS across multi-hex unions; splits disconnected urban districts into allied sister settlements (`-m<gen>`). |
| **11** | `EvoRuralHinterland.enforce_rural_hinterland_quotas` | Releases ruined, flooded, disconnected, or over-quota rural tiles according to updated village tiers. |
| **12** | `EvoSettlementPhase.update_isolation` | Tracks geographic isolation turns (`isolation_turns`) for future allopatric speciation. |
| **13** | `EvoRelations.tick` | Advances `pact_turns`, decrements `feud_turns`, `truce_turns`, `vassal_turns`, `under_siege_turns`, and `casus_belli`, decays directed opinions (`0.025`/turn), `grievance` (`0.03`/turn), and `favor` (`0.03`/turn), logs `"proposal_rejected"` on expired offers, and ages `disused_connections`. |

---

## 3. Decoupled Decisions, Economy, Trade & Fortification

Every generation, each settlement chooses a coordinated three-part bundle drawn from **`19` catalog decisions** plus `3` defense postures:

- **Defense Posture (`3`)**: `open_harvest`, `patrol_fields`, `mobilized_garrison`.
- **Domestic Focus (`4`)**: `forage`, `intensify`, `fortify`, `innovate`.
- **Foreign Action (`15`)**: `none`, `settle`, `trade`, `aid`, `offer_pact`, `accept_pact`, `break_pact`, `demand_tribute`, `pay_tribute`, `revolt`, `raid`, `betray`, `conquer`, `unite`, `accept_union`.

### Rural Defense Postures

| Posture | Harvest Yield Multiplier | Rural Defense Mobilization | Crop Burn Shield | Field Rendering |
| :--- | :---: | :---: | :---: | :--- |
| **`open_harvest`** | `100%` (`1.00`) | `22%` (`0.22`) | `0%` (`0.00`) | Standard crops / pasture |
| **`patrol_fields`** | `90%` (`0.90`) | `42%` (`0.42`) | `50%` (`0.50`) | Crops / pasture + **rural watchtowers** |
| **`mobilized_garrison`** | `78%` (`0.78`) | `65%` (`0.65`) | `80%` (`0.80`) | Crops / pasture + **rural watchtowers** |

### Urban & Rural Harvest, Escort Costs & Ecology

- **Urban Congestion Curve**: Urban extraction scales with Village Tier (`I`–`IV`) via `URBAN_FORAGE_MULT = [1.0, 1.0, 0.90, 0.65, 0.40]`. Larger cities increasingly rely on rural hinterlands and trade for surplus.
- **Domestic Focus Modifiers**: `forage` grants `FORAGE_BONUS = +5%` (`0.05`) and `+1%` urban $K$ recovery; `intensify` yields `INTENSIFY_BONUS = +45%` (`0.45`) while degrading urban district tiles by `INTENSIFY_K_LOSS = 7%` (`0.07`).
- **Rural Hinterland Quota & Yield** (`EvoRuralHinterland`): Demes claim highest-resource passable unowned neighbors around their urban perimeter up to tier quota `[0, 0, 1, 2, 4] + max(0, districts - 1)`. Each field contributes up to:
  $$\text{pop} \cdot \text{clamp}(0.24 + 0.16 \cdot \max(0, E),\ 0.24,\ 0.42) \cdot \text{biome\_mult} \cdot \text{posture\_mult}$$
  where `biome_mult = 0.85` when land use (`crops` / `pasture`) matches biome terrain, else `0.72`.
- **External Labor Escort Penalty (`EvoPayoffs.external_labor_multiplier`)**: Sending troops or distant caravans reduces combined harvest yield:
  - **`0.90x` (`-10%` harvest)** when executing `raid`, `conquer`, or `revolt`.
  - **`0.95x` (`-5%` harvest)** when executing `trade` at urban distance `>= 2`.
- **Pact & Eco Modifiers**: Combined `(urban + rural)` harvest multiplies by `1.0 + 0.04 * min(active_pacts, 3)` (`+4%` per active pact, capped at 3) and `external_labor_multiplier`. When `ecological_impact < -0.10` on non-`forage` turns, exploited tiles erode by `0.015 * |eco|` (logging **Tragedy of the Commons** if $K < 0.60 K_{\max}$); `ecological_impact > 0.20` restores `0.02 * eco * K_max`.

### Trade, Trust Scaling & Horizontal Cultural Diffusion

- **Trade Cancellation Gates** ([`EvoEconomyPhase`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys/economy_phase.gd)):
  - **Hostile-before-trade**: If either partner launches `raid`, `betray`, `conquer`, or `revolt` against the other on the same turn (`hostile_pairs`), trade collapses and emits `"trade_blocked"` (`cause = "hostilities"`).
  - **Low-trust rejection**: Unreciprocated trade fails when `rel.trust < -0.15` (`UNILATERAL_TRADE_MIN_TRUST`), emitting `"trade_blocked"` (`cause = "low_trust"`).
- **Trade Gain Formula** ([`EvoPayoffs.trade_gain`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys/payoffs.gd)):
  $$\text{gain} = 0.28 \cdot \min(\text{inc}_A, \text{inc}_B) \cdot \text{comp} \cdot \text{barter} \cdot \text{pact} \cdot \text{hop} \cdot \text{ethos\_mult} \cdot \text{trust\_mult}$$
  - **Complementarity (`comp`)**: Base `0.35` for same-lineage + same-biome partners (else `1.0`), plus `+0.35` different biome, `+0.20` different cultural traits, and `+0.20` if $|E_A - E_B| \ge 45$.
  - **Barter, Pact & Hop**: `1.45x` if both hold `cul-interdeme-barter` (`1.25x` if one holds it), `1.30x` active pact bonus, and `hop_efficiency` (`1.0` at hop $\le 1$, `0.88` at `2`, `0.78` at $\ge 3$).
  - **Ethos & Trust/Reputation Scaling**: `ethos_mult = 1.0 + 0.12 * ethos["mercantile"]`, and:
    $$\text{trust\_trade\_multiplier} = \text{clamp}\!\Big(\text{clamp}(0.85 + 0.45 \cdot \text{trust},\ 0.40,\ 1.30) \cdot \text{clamp}(1.0 + 0.20 \cdot \min(\text{rep}_A, \text{rep}_B),\ 0.70,\ 1.15),\ 0.40,\ 1.30\Big)$$
  - **Mutual vs. Unilateral**: Mutual trade pays `100%` to both (`+0.12` opinion, `+0.03` rep, `mercantile +0.04`, `martial -0.02`). Unreciprocated trade pays `80%` (allied) or `65%` (unallied) to the initiator (`+0.08` opinion, `+0.02` rep, `mercantile +0.02`) and grants the passive partner **`passive_trade_tariff(gain) = round(gain * 0.25)`**. Every completed trade increments `rel.trade_count` once per pair per turn.
- **Horizontal Cultural Diffusion** ([`EvoCulture.diffuse`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys/culture.gd)): Transfers the first compatible donor cultural trait to the receiver only when the receiver has cultural capacity, **`rel.trust >= 0.35` AND `rel.trade_count >= 3`**, `social_cohesion >= tdef.vector.transmission_threshold`, and `can_acquire_trait()` confirms no mutual exclusion.

### Fortification Walls & Paid Innovation

- **Fortifying (`fortify`)**: Requires `FORTIFY_MIN_POP = [35, 65, 100]` and spends `FORTIFY_COST_RESERVES = [20, 40, 65]` plus `FORTIFY_COST_HEX = [12, 22, 32]` local resources. Total cost discount multiplies `0.80x` (`-20%` with `bio-k-strategy` or `cul-communal-conservation`) by `clamp(1.0 - 0.10 * ethos["communal"], 0.90, 1.10)`. Advancing Tier `0` $\to$ `3` (`Palisade` $\to$ `Stone Wall` $\to$ `Castle`) applies the exact engine constants in `EvoPayoffs`:
  - `WALL_DEFENSE = [0.0, 0.35, 0.75, 1.25]` (`+35%`, `+75%`, `+125%` combat defense multiplier in `defense_power()`, scaled `0.5x` on city raids and `1.0x` on conquests; inspector UI badges display flavor labels `+45% / +95% / +155%`).
  - `WALL_LOOT_SHIELD = [0.0, 0.25, 0.50, 0.75]` and `WALL_UPKEEP = [0.0, 1.5, 3.0, 5.0]`.
- **Paid Innovation (`innovate`)**: `EvoPayoffs.can_innovate()` requires cultural capacity, `< 3` emergent cultural traits (`MAX_EMERGENT_CULTURAL = 3`), and `energy_reserves >= INNOVATE_COST_RESERVES = 16.0`. Investing deducts **`16.0`** food reserves and advances `innovation_counter` (capped at `2.0`) by:
  - With `bio-encephalization`: step $= \min(0.55,\ 0.37 + 0.04 \cdot |\text{CulturalTraits}|)$.
  - Without `bio-encephalization`: step $= \text{clamp}(0.15 - (0.05 \text{ if } \texttt{cul-warrior-expansion}) + 0.03 \cdot |\text{CulturalTraits}|,\ 0.12,\ 0.30)$.

---

## 4. Asymmetric Directed Diplomacy, Vassalage & War

![Diplomacy & Relations Modal](assets/img/screenshot_diplomacy_modal.png)

### Directed Bilateral Relations (`EvoTypes.Relation` & `EvoRelations`)

Every pair of settlements tracks asymmetric directed state rather than a single symmetric score:

- **Directed Opinion & Synced Trust**: `opinion_a_to_b` and `opinion_b_to_a` (`[-1, 1]`), with `trust = 0.5 * (opinion_a_to_b + opinion_b_to_a)`.
- **Grievances & Favors**: `grievance_a`/`grievance_b` (`[0, 1]`, resentment from raids, sieges, vassal tithes, and ultimatums) and `favor_a`/`favor_b` (`[0, 1]`, gratitude owed after food aid).
- **Treaties & Ledger**: `pact_turns`, `feud_turns`, `truce_turns`, `vassal_of`, `vassal_turns`, `trade_count`, and pending `proposal_*` metadata.
- **End-of-Turn Decay (`EvoRelations.tick`)**: Outside active pacts and feuds, both directed opinions decay toward `0.0` by **`0.025`/turn**; `grievance` and `favor` decay by **`0.03`/turn**; `vassal_turns`, `under_siege_turns`, and `casus_belli` timers decrement; and unanswered non-tribute proposals expire while logging `"proposal_rejected"` (`-0.08` proposer opinion).

### Aid, Pacts, Peaceful Dissolution, Vassalage & Unions

All diplomatic and military actions require `has_social_contact`: **`passable_hop_distance <= 2` OR `has_territorial_contact`** (urban perimeter touching a rival's rural field, or cultivated fields touching).

- **Aid (`aid`)**: Transfers `clamp(0.20 * E, 5, 20)` from donors with `reserves >= 35.0` to non-feuding contacts (`trust >= -0.15`) below `85%` storage cap. Grants asymmetric opinion (`+0.12` donor / **`+0.35`** rescue or **`+0.28`** normal recipient), recipient gratitude favor (`+0.45` rescue / `+0.35` normal), donor reputation (`+0.08` rescue / `+0.05` normal), and ethos shifts (`communal +0.06` donor / `+0.04` recipient, `martial -0.03` donor). Aid does **not** auto-seal open pact proposals.
- **2-Turn Pacts (`offer_pact` / `accept_pact`)**: Requires `trust >= 0.0` (`PACT_MIN_TRUST`) when not feuding (and remains legal during active feuds as a peace treaty offer). Single-sided `offer_pact` posts a 2-turn proposal (`+0.08` opinion); `accept_pact` or mutual `offer_pact` seals the alliance (`+0.20` opinion, clears `feud_turns = 0`, `+0.04` communal ethos).
- **Peaceful Dissolution (`break_pact`)**: Formally ends an active alliance without betrayal stigma, enforcing `truce_turns >= 2`, asymmetric cooling (`-0.10` actor / `-0.15` former ally opinion), and **`0` reputation penalty**.
- **Tribute, Vassalage & Tithes (`demand_tribute` / `pay_tribute`)**:
  - `demand_tribute` demands `clamp(0.25 * target_E, 8, 40)` (`-0.12` target opinion).
  - Paying (`pay_tribute`) transfers the demand and creates **`VASSAL_TURNS = 4`** tributary vassalage (`vassal_of = overlord`, `truce_turns = 3`, `+0.35` vassal grievance, `-0.20` vassal / `+0.05` overlord opinion; emits both `"tribute"` and `"vassal"` events).
  - Each turn, active non-revolting vassals pay an automatic **`15%` tithe** (`clamp(reserves * 0.15, 5, 25)`), adding `+0.08` grievance per turn.
  - **Refused/Expired Tributes**: No longer launch automatic punitive raids. Instead, `EvoRelations._refuse_tribute()` sets `feud_turns >= 2`, asymmetric opinion `-0.25` (demander) / `-0.20` (target), `+0.15` target grievance, grants **`casus_belli` (`2` turns, `+20%` raid attack bonus, `0` reputation penalty)**, and logs `"proposal_rejected"`.
- **Walled Unions vs. Absorption (`unite` / `accept_union`)**: Adjacent allies (`min_urban_distance == 1`) with `pact_turns >= 3`, **`trust >= 0.35` (`UNION_MIN_TRUST`)**, and no pending proposal can ratify union (`EvoSettlementPhase.unite`):
  - **Walled Union**: If **both** demes are Village Tier $\ge 2$ and combined districts $\le 3$ (`MAX_URBAN_HEXES`), they fuse into one multi-hex city (`defense_tier = max(2, tier_A, tier_B)`).
  - **Absorption**: Otherwise, the smaller partner is absorbed into the host (`+20.0` $K$ restoration up to `1.25 * K_max`), converting the vacated hex to rural territory if within quota.

### Combat: Betrayals, Revolts, Raids & 2-Turn Walled Sieges

[`EvoConflictPhase.resolve()`](https://github.com/arrase/Evolution/blob/main/src/engine/biophys/conflict_phase.gd) resolves hostile orders strictly in order **`["betray", "revolt", "raid", "conquer"]`** using Lanchester exponent **`COMBAT_EXPONENT = 1.60`**:

- **Combat Power Multipliers (`EvoPayoffs`)**:
  - **Attack**: $\text{attack\_mult} = \big(1.0 + 0.6 \max(0, M) + 0.2 \max(0, E) + (0.45 \text{ if } \texttt{cul-warrior-expansion})\big) \cdot (1.0 + 0.12 \cdot \text{ethos}[\text{"martial"}])$.
  - **Cohesion**: $\text{cohesion\_mult} = \big(1.0 + 0.6 \max(0, C)\big) \cdot (1.0 + 0.10 \cdot \text{ethos}[\text{"communal"}])$.
  - **Dynamic Allied Support (`ally_support_share`)**: Allies within `min_urban_distance <= 2` of the defender contribute `share * hop_efficiency(dist) * pop * cohesion_mult`, emitting `"ally_support"` events (`role = "flank"` / `"defend"`), where `share = 0.25` for overlord/vassal bonds and `clamp(0.10 + 0.25 * trust, 0.10, 0.35)` for active pacts with `trust >= 0.0`.
- **Betrayal (`betray`)**: Legal against an active pact ally (`pact_turns > 0`, `truce_turns == 0`, `pop >= 35`). Uses `SURPRISE_MOBILIZATION = 0.20`, `0.25x` wall loot shield, and `0` crop shield; sets `feud_turns = 8`, `-0.50/-1.00` opinion, `+0.55` grievance, **`-0.50` reputation**, warns neighbors, and severs connections into `disused_connections`.
- **Vassal Revolt (`revolt`)**: Legal for a vassal (`pop >= 30`) against its overlord. Computes $p_{\text{win}} = \text{clamp}(p_{\text{raid}} + 0.15 \cdot (0.5 + 0.5 \cdot \text{grievance}),\ 0.05,\ 0.95)$, breaks vassalage immediately (`feud_turns = 6`, `-0.40/-0.60` opinion), loots **`25%`** of overlord reserves on victory, and shifts vassal ethos (`martial +0.08`, `communal +0.03`).
- **Raid (`raid`)**: Commits `RAID_TROOP_SHARE = 50%` (`-10%` harvest escort cost) against `POSTURE_RURAL_MOBILIZATION` (`0.22 / 0.42 / 0.65`) with `+20%` `casus_belli` attack multiplier if held (`FEUD_AFTER_RAID = 4`). Raids within `dist <= 2` against walls `< 3` loot granaries (`0.75x` at `dist == 2`) and pillage/scorch fields; distance `> 2` territorial raids or Tier 3 castles restrict raids to `border_only` field pillage (`granary_loot = 0`).
- **Conquest & 2-Turn Walled Sieges (`conquer`)**: Requires `can_reach_for_conquest` (`min_urban_distance <= 1` and passable, OR `has_territorial_contact` and `passable_hop_distance <= 2`). Commits `CONQUEST_TROOP_SHARE = 55%` against `CONQUEST_MOBILIZATION = 0.58` (`FEUD_AFTER_WAR = 6`):
  - **Turn 1 — Siege Start**: The first `conquer` against a fortified settlement (`defense_tier >= 1`, `under_siege_turns == 0`) initiates a **2-turn siege** (`under_siege_turns = 2`, `besieged_by_id = attacker`), lowers walls by **`-1` tier**, inflicts **`8%`** attacker / **`6%`** defender casualties, sets `feud_turns = 6`, alerts all allies urgently, and logs `"siege"`.
  - **Turn 2 — Breach & Capture**: A follow-up `conquer` while `under_siege_turns > 0` (or against an unwalled target) resolves the full assault, forcing a single-hex rival to flee/absorb (`1/3` survivors) or detaching the frontier district of a multi-hex city.
- **Unprovoked Reputation Penalties**: Raid **`-0.08`**, siege **`-0.10`**, conquer **`-0.15`**, betrayal **`-0.50`** (`0.0` for raid/siege/conquer when already feuding or holding `casus_belli`).

---

## 5. Metabolism, Weather, Epidemics & Milestones

![Late-Game Simulation with Active Empires & Weather](assets/img/screenshot_late_simulation.png)

### Colonization & Daughter Camp Emancipation (`settle`)

Demes clearing life-history thresholds may colonize empty passable hexes `1–3` hops away (`2` hops baseline, `3` hops when `spatial_mobility >= 0.45`):

| Biology | Min Population | Min Reserves | Migrating Cohort |
| :--- | :---: | :---: | :---: |
| **`bio-r-strategy`** | `65` | `32.0` | `34%` of parent pop |
| **Default** | `105` | `55.0` | `30%` of parent pop |
| **`bio-k-strategy`** | `145` | `75.0` | `24%` of parent pop |

`EvoSettlementPhase.found_camp()` gives newborn daughter camps (`-m<gen>`) a slight `±0.06` per-axis random ethos drift, **`opinion = 0.55`** (`trust = 0.55`), **`pact_turns = 1`**, and **`truce_turns = 3`**. Daughter camps emancipate once those initial timers expire and act autonomously; `10` turns of isolation outside parental contact triggers **allopatric speciation**.

### Metabolism, Weather Stress, Famine & Surplus Spoilage

- **Weather-Scaled Maintenance Need (`EvoPayoffs.food_need`)**:
  $$\text{food\_need} = \text{pop} \cdot 0.42 \cdot \big(1 + 0.55 F + \text{climate\_stress}\big) \cdot \text{weather\_mult} + \text{WALL\_UPKEEP}[\text{tier}]$$
  where $\text{climate\_stress} = 0.20 |T| \max(0, 1 - \max(0, M)) + (0.12 \text{ if } \texttt{drought} \text{ and } H < 0.45)$, and $\text{weather\_mult} = \mathbf{1.18}$ during **`frost`** (else `1.0`).
- **Logistic Population Growth**: Above a `0.35 * need` safety buffer, births scale from density $d = \text{pop} / \max(40, K_{\text{eff}})$ (urban $K$ plus `0.55 * K` per rural hex), multiplied by **`0.35 + 0.65 * salubrity`**:
  - `bio-r-strategy`: $0.16 \cdot \max(0.15,\ 1 - 0.55 d)$
  - Default: $0.115 \cdot \max(0.25,\ 1 - 0.35 d)$
  - `bio-k-strategy`: $0.095 \cdot \max(0.35,\ 1 - 0.20 d)$
  Each birth costs `BIRTH_COST = 2.0` reserves.
- **Famine**: Negative post-need reserves kill `min(ceil(-E / 1.2), ceil(pop * 0.25))` people, zero reserves, degrade walls by `-1` tier if deaths exceed `pop / 8`, and drift ethos (**`communal -0.03`**, **`martial +0.03`**).
- **Surplus Spoilage**: Reserves above `SPOILAGE_BUFFER_TURNS * food_need` (`1.6 * food_need`) lose **`SPOILAGE_RATE = 12%`** on the excess only; final reserves cap at `80 * districts + population`.

### Salubrity, Outbreaks & Contagion (`EvoEpidemicSalubrity`)

Each settlement smoothly updates `salubrity` (`lerp(..., 0.45)`) toward:

$$\text{target\_sal} = \text{clamp}\!\left(1.12 - 0.48 \cdot \max\!\left(0,\ \frac{\text{pop}}{K_{\text{eff}}} + 0.12 \cdot \max(0, \text{tier} - 2) - 0.60\right) + \text{sanitation},\ 0.05,\ 1.0\right)$$

where:

$$\text{sanitation} = (+0.20 \text{ if } \texttt{cul-communal-conservation}) + (+0.14 \text{ if } \texttt{bio-k-strategy}) + 0.08 \cdot \text{ethos}[\text{"communal"}] - 0.06 \cdot \max(0, H) \cdot \max(0, T)$$

- **Outbreaks**: Trigger when **`salubrity < 0.48` AND `population >= 100`** with probability $p_{\text{outbreak}} = \text{clamp}\big((0.48 - \text{salubrity}) \cdot 2.2,\ 0.0,\ 0.85\big)$, inflicting **`15%`** initial casualties (min `10`) and setting `infection_turns = 2`.
- **Ongoing Attrition & Spread**: Active infections inflict **`6%`** casualties/turn (min `4`) and spread across active pacts or contact flows to susceptible partners (`salubrity < 0.70`, `population >= 40`), dealing **`8%`** spread casualties (min `5`). Recovery grants **`immunity_turns = 6`** plus **`+0.25` salubrity**.

### Four Milestone Categories & Per-Turn Cap (`EvoMilestonePhase`)

[`EvoMilestonePhase.run_milestone_phase()`](https://github.com/arrase/Evolution/blob/main/src/engine/milestone_phase.gd) collects candidate milestones across all living demes, sorts by priority, and awards up to **3 distinct demes per turn** (at most `1` milestone per deme):

| Priority | Category | Trigger Conditions | Outcome |
| :---: | :--- | :--- | :--- |
| **0** | **`allopatric_speciation`** | `isolation_turns >= 10`, `< 3` emergent bio traits, separated from lineage founder hex. | Spawns child `LineageNode` with distinct color and new biological divergence trait. |
| **1** | **`baldwin_assimilation`** | Any non-`forage` `baldwin_counters[dec_id] >= 8` (`< 3` emergent bio traits). | Assimilates a thermodynamically balanced biological trait scaled from the dominant decision's vector: $0.40 F \in [-0.15, 0.30]$, $0.45 E/M/C \in [-0.30, 0.40]$, $0.45 \text{Eco} \in [-0.35, 0.35]$, $\max(0.12, 0.45 T) \in [0.10, 0.50]$. |
| **1** | **`cultural_schism`** | `generation >= 8`, ethos divergence from current strategy's `initial_ethos` reaches `euclid >= 0.70` **or** `manhattan >= 1.15`, and another catalog strategy is closer in Euclidean distance by `>= 0.10`. | Spawns child `LineageNode` (`divergence_reason = "cultural_schism"`), switches `strategy_id`, and assigns a distinct lineage color. |
| **2** | **`cultural_innovation`** | `innovation_counter >= 1.0`, cultural capacity, `< 3` emergent cultural traits, and `last_energy_delta >= 0` or `energy_reserves >= 35.0`. | Unlocks a permanent cultural trait from `6` archetypes (`agrarian`, `wayfinder`, `masonry`, `mercantile`, `martial`, `agroforestry`) matching behavioral history. |
