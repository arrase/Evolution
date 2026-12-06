# Cognitive Agency & Ollama Engine

Rather than scripting settlement behavior through brittle rule trees or hidden heuristic scorers, **Evolution** delegates strategic reasoning to local Ollama models across **two selectable cognitive modes** managed by [`EvoUserSettings`](https://github.com/arrase/Evolution/blob/main/src/core/user_settings.gd) and [`EvoOllamaClient`](https://github.com/arrase/Evolution/blob/main/src/engine/cognitive/ollama_client.gd):

1. **Structured JSON Mode (`chat_json` — Default)**: Sends a KV-cache-optimized prompt to `POST /api/chat` with strict JSON schema `enum` constraints, returning coordinated `posture`, `domestic`, and `action` choices together with natural-language **`reason`**, diplomatic **`envoy`** dispatches, and multi-turn **`plan`** continuity.
2. **Ultra-Fast Batched Mode (`systemone_batched` — Optional)**: Batches up to `4` settlements per `POST /v1/systemone` call using models with the `"decision"` capability, applying flat per-option Boltzmann sharpening ($T = 0.45$) and deterministic RNG sampling.

---

## 1. End-to-End Agency Pipeline

```mermaid
sequenceDiagram
    participant Turn as "EvoTurnEngine"
    participant DM as "EvoDecisionModel"
    participant Agency as "EvoActionMenu / Forecast / SituationReport"
    participant Client as "EvoOllamaClient (1 Serialized Worker)"
    participant Ollama as "Local Ollama (/api/chat or /v1/systemone)"

    Turn->>DM: evaluate_all_demes(state, lang, async=true)
    DM->>Agency: prepare_deme_menu(deme, state, contact_entry, mode)
    Agency-->>DM: {chat_user_prompt, chat_schema | briefing, criteria, is_isolated_solitaire}
    alt Isolated Solitaire (action=["none"], no contacts/inbox/siege, <=2 domestic)
        DM->>Agency: apply_solitaire_decision(deme, state) [skips Ollama]
    else Active Inference Job
        DM->>Client: enqueue_jobs(sorted by preferred_tag, strategy_id, deme_id)
        loop Single Serialized Worker (Grouped by Model Tag)
            alt chat_json (Default)
                Client->>Ollama: POST /api/chat (static system prompt + compact user turn + JSON schema)
                Ollama-->>Client: {posture, domestic, action, reason, envoy, plan}
            else systemone_batched (Optional, <=4 demes/call)
                Client->>Ollama: POST /v1/systemone (shared world state + <deme>__posture/domestic/decision)
                Ollama-->>Client: {answers: {<deme>__posture, __domestic, __decision}}
            end
            Client->>DM: _results_by_deme[deme_id] = entry
        end
    end
    Note over DM: Live UI Preview: apply_completed_live_results() -> direct JSON or argmax (no state.rng)
    Turn->>DM: finalize_turn_decisions() before next turn executes
    DM->>Agency: sample_turn_decisions(deme, state.rng) [chat_json preserved; systemone sampled at T=0.45]
```

![Mind & Cognitive Inspector](assets/img/screenshot_inspector_mind.png)

### Dual Cognitive Mode Comparison

| Aspect | Structured JSON (`chat_json`, **Default**) | Batched Decision (`systemone_batched`, Optional) |
| :--- | :--- | :--- |
| **Endpoint** | `POST /api/chat` (`stream: false`, `think: false`, `keep_alive: "30m"`) | `POST /v1/systemone` (`keep_alive: "30m"`, no `options`) |
| **Capability Filter** | `"completion"` (`PREFERRED_CHAT_MODELS`) | `"decision"` (`PREFERRED_DECISION_MODELS`) |
| **Default Model** | **`gemma4:e4b-it-qat`** (`ornith-1.5:9b`, `gemma4:12b-it-qat`, `ornith:9b`, `gemma4:e2b`) | **`tev1:4b`** (`d3:4b`, `d3:9b`, `nimble:9b`, `nimble:latest`) |
| **Batching / Caching** | 1 deme/call with ~700-token immutable `CHAT_SYSTEM_PROMPT` (`> n_batch=512`) + `< 512`-token user turn for 100% KV-cache prefix reuse | Up to **`SYSTEMONE_BATCH_DEMES = 4`** demes/call sharing `EvoSituationReport.build_shared_world_state()` |
| **Inference Options** | Fixed `CHAT_OPTIONS`: `{"num_ctx": 4096, "temperature": 0.55, "num_predict": 192}` | None (server/model defaults) |
| **Narrative Fields** | LLM-authored **`reason`**, **`envoy`** (delivered to recipient `inbox`), and **`plan`** (persisted in `deme.current_plan`) | Deterministic `synthesize_deterministic_reason()`, empty `last_envoy_sent` |
| **Commit Semantics** | `_peaked_distribution(..., 0.85)`, `confidence = 0.88`; preserved directly without re-sampling | Flat per-option sharpening ($T = 0.45$); UI preview via argmax, turn commit via `state.rng` |

### Zero Heuristic Blending & Solitaire Bypass

When a turn advances before an async response arrives, `prepare_deme_menu()` initializes uniform priors (`1 / N`), `defense_posture = "open_harvest"`, `domestic_action = dom_menu[0]`, and `chosen_action = menu[0]`—there is **zero fallback heuristic scorer** and **zero artificial mathematical override**.

The sole deliberate optimization is the **Solitaire Bypass** (`EvoActionPolicy.apply_solitaire_decision()`): when a settlement is completely isolated (`action_keys == ["none"]`, zero contacts, empty `inbox`, `under_siege_turns == 0`) and only has `<= 2` domestic choices (`forage` / `intensify`), `EvoDecisionModel` skips Ollama inference cleanly and picks `open_harvest`, `none`, and `intensify` if `reserves + forage_inc < need * 1.15` else `forage`.

---

## 2. Feasible Action Menus & Spatial Contact (`EvoActionMenu`)

For each living settlement, [`EvoActionMenu`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/action_menu.gd) builds decoupled domestic and external action menus using `MAX_NEIGHBORS = 4`, `MAX_SETTLE_OPTIONS = 3` (capped to `2` when contacts exist), `MAX_OPTIONS = 18`, and `MAX_EMERGENT_CULTURAL = 3`.

### Defense Postures (3) & Domestic Menu (4)

- **Defense Postures**: `open_harvest`, `patrol_fields`, `mobilized_garrison`.
- **Domestic Menu (`build_domestic`)**: Always includes `forage` (`+5%` urban harvest, `+1%` urban $K$ recovery) and `intensify` (`+45%` urban harvest, `-7%` urban $K$), plus:
  - `fortify` (when `defense_tier < 3` and `EvoPayoffs.can_fortify()` clears pop/food/hex resource gates)
  - `innovate` (when `EvoPayoffs.can_innovate()` confirms cultural capacity, `< 3` emergent cultural traits, and `energy_reserves >= 16.0`)

### External Menu (`build_with_targets`, 15 Action Types)

Generates up to **`MAX_OPTIONS = 18`** discrete choices combining open responses, local autonomy/colonization, and balanced per-neighbor tracks:

1. **Open Proposal Responses**: `accept_pact`, `accept_union` (at `min_urban_distance == 1`), and `pay_tribute`.
2. **Baseline Autonomy & Colonization (`none`, `settle`)**:
   - `"none"` is always included.
   - `settle:<hex>` offers up to `MAX_SETTLE_OPTIONS = 3` targets (reduced to `2` when social contacts exist) via friendly-corridor BFS (`2` hops baseline, `3` hops when `spatial_mobility >= 0.45`; `high_mountain` and `altitude <= 0.88` gated by `spatial_mobility >= 0.45`, else `altitude <= 0.85`). Targets wild unowned hexes (or own fields at `pop >= 155`, overflow onto own perimeter at `pop >= 260`) with `+120` frontier bridge bonus and `+80` allied-city bonus.
3. **Social & Neighbor Actions (up to `MAX_NEIGHBORS = 4` salient contacts)**:
   - **Immediate Gen-0 Contact**: All four presets (`map_radius = 5`, `91` hexes) spawn founders at passable distance `2`, granting immediate Turn-0 social contact.
   - **Social Contact (`has_social_contact`)**: **`passable_hop_distance <= 2` OR `has_territorial_contact`** (a settlement's urban perimeter touches another's rural field, or their cultivated fields touch).
   - **Conquest Reach (`can_reach_for_conquest`)**: **`min_urban_distance <= 1`** (and passable) **OR** (**`has_territorial_contact` AND `passable_hop_distance <= 2`**).
   - **Per-Relationship Legality**:
     - **Vassal of Neighbor**: `revolt` (`pop >= 30`), plus `trade`/`aid` when not feuding and `trust >= -0.15`.
     - **Active Pact Ally (`pact_turns > 0`)**: `trade`, `aid` (`reserves >= 35.0`, partner `< 85%` cap), `unite` (`min_urban_distance == 1`, `pact_turns >= 3`, `trust >= 0.35`, no pending proposal), `break_pact` (peaceful dissolution), and `betray` (`pop >= 35`).
     - **Non-Allied Contact**: `trade` & `aid` (`feud_turns == 0` and `trust >= -0.15`), `offer_pact` (not overlord, no pending proposal, and `feud_turns > 0 or trust >= 0.0`), `raid` (`pop >= 35`, no truce/overlord, walls `< 3` or border field exists), `conquer` (`can_reach_for_conquest`, `pop >= 65`, post-campaign home pop `>= 25`), and `demand_tribute` (`target_reserves >= 18`, `raid_odds["p_win"] >= 0.28`, no truce/proposal/overlord).
   - **Balanced Diplomatic vs. Martial Interleaving**: Each contact's options are split into separate `dip_tracks` and `mil_tracks` so neither category can ever be truncated by `MAX_OPTIONS = 18`. Settlements with `ethos["martial"] > 0.25` interleave martial tracks first; all others interleave diplomatic tracks first (Pass 1 guarantees one primary + one secondary option per salient contact; Pass 2 deepens top contacts across both tracks).

---

## 3. Purified Situation Reports & Counterfactual Forecasts

[`EvoSituationReport`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/situation_report.gd) and [`EvoOutcomeForecast`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/outcome_forecast.gd) keep prompts strictly **purified**—containing **zero raw biophysical float dumps** and **zero brittle `if/then` rule heuristics**. Every report follows a **stable-to-volatile ordering** for optimal LLM attention and KV-cache locality:

1. **Stable Identity Block**: Settlement name, tier, biome, culture, `StrategyDef.doctrine`, 3-axis living **Ethos** (`martial`, `mercantile`, `communal`), and plain-English active trait summaries.
2. **Semi-Stable Continuity Block**: Persistent **`CURRENT PLAN`** (`deme.current_plan`), episodic **`SOCIAL MEMORY`** (up to `10` entries in full briefing / `5` in compact chat briefing), and incoming **`DIPLOMATIC INBOX`** (up to `4` messages in full / `3` in compact).
3. **Volatile Turn State**: Generation, season, telegraphed weather (`weather_phase`, `weather_turns_left`, `next_weather_phase`), population, reserves, food turns/spoilage, land $K\%$, fields/quota, wall tier, salubrity/epidemic/siege alerts, horizons/ready thresholds, reputation & lineage balance, salient neighbors (asymmetric `opinion`, `grievance`, `favor`, `trade_count`, `CASUS BELLI`, `UNDER SIEGE`), regional radar (`3–4` hexes), colonization corridors, and pending proposals.

Three formatters serve the two cognitive modes:

- **`build_chat_briefing()` + `describe_menu_compact()`**: Ultra-compact user turn (`< 512` tokens) paired with the immutable `CHAT_SYSTEM_PROMPT` for `/api/chat`.
- **`build_with_corridors()` + `describe_menu()`**: Detailed single-deme snapshot and full counterfactual forecasts (used for Inspector tooltips and single-deme `/v1/systemone` payloads).
- **`build_shared_world_state()`**: Compact multi-settlement world + relations header shared across up to `4` demes in a single batched `/v1/systemone` call.

---

## 4. Wire Protocols, Settings & Serialized Single Worker

![Cognitive Engine Settings Popover](assets/img/screenshot_settings_popover.png)

### Structured JSON Protocol (`POST /api/chat` — Default)

`EvoOllamaClient.build_chat_payload()` pairs the ~700-token immutable `EvoActionPolicy.CHAT_SYSTEM_PROMPT` (`> n_batch=512`) with the compact user turn and a dynamic JSON Schema constraining `posture`, `domestic`, and `action` to legal option keys:

```json
{
  "model": "gemma4:e4b-it-qat",
  "keep_alive": "30m",
  "stream": false,
  "think": false,
  "format": {
    "type": "object",
    "properties": {
      "posture": { "type": "string", "enum": ["open_harvest", "patrol_fields", "mobilized_garrison"] },
      "domestic": { "type": "string", "enum": ["forage", "intensify", "fortify", "innovate"] },
      "action": { "type": "string", "enum": ["none", "settle:0,-1", "trade:deme-rift-east", "offer_pact:deme-rift-east"] },
      "reason": { "type": "string" },
      "envoy": { "type": "string" },
      "plan": { "type": "string" }
    },
    "required": ["posture", "domestic", "action", "reason", "envoy", "plan"]
  },
  "options": { "num_ctx": 4096, "temperature": 0.55, "num_predict": 192 },
  "messages": [
    { "role": "system", "content": "<Immutable CHAT_SYSTEM_PROMPT (~700 tokens)>" },
    { "role": "user", "content": "<build_chat_briefing()>\nPOSTURE: ...\nACTIONS: <describe_menu_compact()>" }
  ]
}
```

Returned text fields are sanitized cleanly (`reason` trimmed to `16` words, `plan` to `18` words and saved in `deme.current_plan`, `envoy` to `16` words and cleared whenever the action does not target another living settlement or outputs a placeholder such as `"none"`).

### Batched Decision Protocol (`POST /v1/systemone` — Optional)

`EvoOllamaClient.build_batched_systemone_payload()` packs up to **`SYSTEMONE_BATCH_DEMES = 4`** demes sharing one model tag into a single HTTP call with namespaced keys (`<deme_id>__posture`, `<deme_id>__domestic`, `<deme_id>__decision`):

```json
{
  "model": "tev1:4b",
  "keep_alive": "30m",
  "state": "<EvoSituationReport.build_shared_world_state()>",
  "questions": {
    "deme-rift-west__posture": { "type": "choice", "instructions": "...", "criteria": { "open_harvest": "...", "patrol_fields": "...", "mobilized_garrison": "..." } },
    "deme-rift-west__domestic": { "type": "choice", "instructions": "...", "criteria": { "forage": "...", "intensify": "..." } },
    "deme-rift-west__decision": { "type": "choice", "instructions": "...", "criteria": { "none": "...", "trade:deme-rift-east": "..." } }
  }
}
```

### Model Configuration, Startup Discovery & Single-Worker Execution

- **Single-Pinned Default & Opt-In Dual-Model Duel (`EvoUserSettings`)**:
  - `dual_model_duel = false` by default: **all** faction slots (`A`/`B`/`C`/`D`) share ONE active model (`primary_model` in `chat_json`, `systemone_model` in `systemone_batched`), maximizing Ollama KV-cache reuse and eliminating VRAM swaps.
  - Enabling `dual_model_duel = true` routes Faction Slot `B` to `secondary_model` (default `tev1:4b`).
  - `~/.config/Evolution/settings.json` persists **`6` keys**: `cognitive_mode`, `primary_model`, `systemone_model`, `secondary_model`, `dual_model_duel`, and `show_intentions_overlay`.
- **Startup Discovery (`/api/tags`)**: Probes installed models for both `"completion"` (`chat_json`) and `"decision"` (`systemone_batched`) capabilities, sorting by `PREFERRED_CHAT_MODELS` / `PREFERRED_DECISION_MODELS`. If a configured tag is absent, the client automatically selects an available model from the active pool (or offers one-click `POST /api/pull` downloads when no compatible model is installed).
- **Serialized Single Worker (`EvoOllamaClient`)**:
  - Replaces the legacy 4-thread pool with a **single serialized `WorkerThreadPool` worker (`_worker_task_id`)** so local GPUs never thrash VRAM or evict KV caches under concurrent requests.
  - `EvoDecisionModel.evaluate_all_demes()` sorts pending jobs by **`(preferred_tag, strategy_id, deme_id)`** for KV-cache prefix locality.
  - The worker groups jobs strictly by resolved model tag (never interleaving two models within a batch) and alternates model order across turns via **`_ping_pong_flip`** when `dual_model_duel` is enabled.
  - Uses **`_cache_epoch`** for instant stale-run cancellation on reset/step, with `STATUS_TIMEOUT_MS = 1500`, `EVAL_TIMEOUT_MS = 60000`, and `PULL_STALL_TIMEOUT_MS = 60000`.

---

## 5. Probability Shaping & Authoritative Turn Commit

[`EvoActionPolicy`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/action_policy.gd) handles preview and turn commitment cleanly for both cognitive modes:

1. **Structured JSON Mode (`chat_json`)**:
   - `apply_live_result()` validates the returned `posture`, `domestic`, and `action` keys against the legal menu, builds `_peaked_distribution(chosen_key, keys, 0.85)` for UI visualization, sets `last_confidence = 0.88`, and stores `last_reason`, `current_plan`, and `last_envoy_sent`.
   - `sample_turn_decisions()` returns immediately for `chat_json`, preserving the LLM's coherent decision-plus-narrative bundle intact without re-sampling.
2. **Batched Decision Mode (`systemone_batched`) — Flat Per-Option Sharpening**:
   - `_sharpen_and_normalize()` applies **flat per-option Boltzmann power sharpening** with **`TEMPERATURE = 0.45`** directly to each option probability (explicitly **without** category-level aggregation, preventing multi-target actions from inflating over `"none"`):
     $$P'(k) = \frac{P(k)^{1 / 0.45}}{\sum_{j} P(j)^{1 / 0.45}}$$
   - **Live UI Preview (`apply_live_result`)**: Immediately sets preview selections via `_argmax_key()` and synthesizes `last_reason` via `synthesize_deterministic_reason()` without mutating `state.rng`.
   - **Authoritative Commit (`finalize_turn_decisions` $\to$ `sample_turn_decisions`)**: At the start of `advance_generation()`, sorts living `deme_id` keys lexicographically and samples `defense_posture`, `domestic_action`, and `chosen_action` deterministically through `state.rng`.
