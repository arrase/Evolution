# Cognitive Agency & Ollama Engine

Rather than scripting settlement behavior through brittle rule trees or hidden heuristic scorers, **Evolution** delegates strategic reasoning to a local Ollama LLM via **Structured JSON (`POST /api/chat`)**, managed by [`EvoUserSettings`](https://github.com/arrase/Evolution/blob/main/src/core/user_settings.gd), [`EvoOllamaRegistry`](https://github.com/arrase/Evolution/blob/main/src/engine/cognitive/ollama_registry.gd), and [`EvoOllamaClient`](https://github.com/arrase/Evolution/blob/main/src/engine/cognitive/ollama_client.gd).

Every settlement sends a KV-cache-optimized prompt to `POST /api/chat` with strict JSON Schema `enum` constraints, returning coordinated `posture`, `domestic`, and `action` choices together with natural-language **`reason`**, diplomatic **`envoy`** dispatches, and multi-turn **`plan`** continuity.

---

## 1. End-to-End Agency Pipeline

```mermaid
sequenceDiagram
    participant Turn as "EvoTurnEngine"
    participant DM as "EvoDecisionModel"
    participant Agency as "EvoActionMenu / Forecast / SituationReport"
    participant Client as "EvoOllamaClient (1 Serialized Worker)"
    participant Ollama as "Local Ollama (POST /api/chat)"

    Turn->>DM: evaluate_all_demes(state, lang, enqueue=true)
    DM->>Agency: prepare_deme_menu(deme, state, contact_entry, lang, turn_ctx)
    Agency-->>DM: {chat_user_prompt, chat_schema, is_isolated_solitaire}
    alt Isolated Solitaire (action=["none"], no contacts/inbox/siege, <=2 domestic)
        DM->>Agency: apply_solitaire_decision(deme, state, lang, turn_ctx) [skips Ollama]
    else Active Inference Job
        DM->>Client: enqueue_jobs(sorted by strategy_id, deme_id)
        loop Single Serialized Worker (1 Active Chat Model)
            Client->>Ollama: POST /api/chat (static system prompt + compact user turn + JSON schema)
            Ollama-->>Client: {posture, domestic, action, reason, envoy, plan}
            Client->>DM: _results_by_deme[deme_id] = entry
        end
    end
    Note over Turn: Before executing next turn: apply_completed_live_results() applies choices directly
```

![Mind & Cognitive Inspector](assets/img/screenshot_inspector_mind.png)

### Engine Parameters

| Aspect | Structured JSON (`POST /api/chat`) |
| :--- | :--- |
| **Endpoint** | `POST /api/chat` (`stream: false`, `think: false`, `keep_alive: "30m"`) |
| **Capability Filter** | `"completion"` (`PREFERRED_CHAT_MODELS`, excluding embedding models) |
| **Default Model** | **`gemma4:e4b-it-qat`** (preferred order: `ornith-1.5:9b`, `gemma4:12b-it-qat`, `ornith:9b`, `gemma4:e2b`, or any installed Ollama chat model via Settings) |
| **Caching Strategy** | 1 deme/call with ~750-token immutable `CHAT_SYSTEM_PROMPT` (`> n_batch=512`) + `< 512`-token user turn for 100% KV-cache prefix reuse |
| **Inference Options** | Fixed `CHAT_OPTIONS`: `{"num_ctx": 4096, "temperature": 0.55, "num_predict": 192}` |
| **Narrative Fields** | LLM-authored **`reason`**, **`envoy`** (delivered to recipient `inbox`), and **`plan`** (persisted in `deme.current_plan`) |
| **Commit Semantics** | Discrete choices validated against the legal menu and applied directly—no synthetic probabilities or re-sampling |

### Zero Heuristic Blending & Solitaire Bypass

When a turn advances before an async response arrives, `prepare_deme_menu()` initializes `defense_posture = "open_harvest"`, `domestic_action = dom_menu[0]`, and `chosen_action = option("none")`—there is **zero fallback heuristic scorer** and **zero artificial mathematical override**.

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

## 3. Compact Situation Reports & Counterfactual Forecasts

[`EvoSituationReport`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/situation_report.gd) (`build_chat_briefing()`) and [`EvoOutcomeForecast`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/outcome_forecast.gd) (`format_menu_compact()` / `format_menu_verbose()`) keep prompts strictly **purified**—containing **zero raw biophysical float dumps** and **zero brittle `if/then` rule heuristics**. Every compact user briefing stays under `512` tokens and follows a **stable-to-volatile ordering** for optimal LLM attention and KV-cache locality:

1. **Stable Identity Block**: Settlement name, tier, biome, culture, `StrategyDef.doctrine`, 3-axis living **Ethos** (`martial`, `mercantile`, `communal`), and active trait names.
2. **Semi-Stable Continuity Block**: Persistent **`PLAN`** (`deme.current_plan`), episodic **`MEMORY`** (up to `5` social memory entries / `3` domestic entries), and incoming **`INBOX`** (up to `3` messages).
3. **Volatile Turn State**: Generation, season, telegraphed weather (`weather_phase`, `weather_turns_left`, `next_weather_phase`), population, reserves, food need/harvest estimates/spoilage, land $K\%$, fields/quota, wall tier, salubrity/epidemic/siege alerts, `READY` thresholds, reputation & lineage balance, salient `NEIGHBORS` (asymmetric opinion, grievance, favor, trades, `CB`, `SIEGED`), perimeter scorched `RUINS`, regional radar (`3–4` hexes), `PENDING` proposals, best `FRONTIER` target, and `LAST` outcome.

Verbose counterfactual forecasts (`format_menu_verbose()`, `describe_domestic_menu()`, `describe_postures_with_threats()`) are stored on the deme for the **Mind** tab's tooltips and chosen-option subtitles.

---

## 4. Wire Protocol, Settings & Serialized Single Worker

![Cognitive Engine Settings Popover](assets/img/screenshot_settings_popover.png)

### Structured JSON Protocol (`POST /api/chat`)

`EvoOllamaClient.build_chat_payload()` pairs the ~750-token immutable `EvoActionPolicy.CHAT_SYSTEM_PROMPT` (`> n_batch=512`) with the compact user turn and a dynamic JSON Schema constraining `posture`, `domestic`, and `action` to legal option keys:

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
      "envoy": { "type": ["string", "null"] },
      "plan": { "type": "string" }
    },
    "required": ["posture", "domestic", "action", "reason", "envoy", "plan"]
  },
  "options": { "num_ctx": 4096, "temperature": 0.55, "num_predict": 192 },
  "messages": [
    { "role": "system", "content": "<Immutable CHAT_SYSTEM_PROMPT (~750 tokens) + language directive>" },
    { "role": "user", "content": "<build_chat_briefing()>\nPOSTURE: ...\nACTIONS: <format_menu_compact()>" }
  ]
}
```

Returned text fields are sanitized cleanly (`reason` trimmed to `16` words, `plan` to `18` words and saved in `deme.current_plan`, `envoy` to `16` words and cleared whenever the action does not target another living settlement or outputs a placeholder such as `"none"` / `"null"`).

### Model Configuration, Startup Discovery & Single-Worker Execution

- **Single Active Model (`EvoUserSettings`)**:
  - All settlements share ONE active chat model (`EvoUserSettings.model`, default **`gemma4:e4b-it-qat`**), maximizing Ollama KV-cache reuse and eliminating VRAM swaps.
  - Users can switch to any other installed Ollama chat model via the **Ollama Model** dropdown in Settings.
  - `settings.json` (in `OS.get_user_data_dir()`) persists **`2` keys**: `model` and `show_intentions_overlay`.
- **Startup Discovery (`/api/tags`)**: Probes installed Ollama models for chat compatibility (`"completion"` capability when present, otherwise excluding embedding models) sorted by `PREFERRED_CHAT_MODELS`. If the configured tag is absent, the client selects the first available installed chat model—or presents a blocking modal with one-click `POST /api/pull` download when no compatible model is installed.
- **Serialized Single Worker (`EvoOllamaClient`)**:
  - Uses a **single serialized `WorkerThreadPool` worker (`_worker_task_id`)** so local GPUs never thrash VRAM or evict KV caches under concurrent requests.
  - `EvoDecisionModel.evaluate_all_demes()` sorts pending jobs by **`(strategy_id, deme_id)`** for KV-cache prefix locality and captures `EvoUserSettings.model` at enqueue time.
  - Uses **`_cache_epoch`** for instant stale-run cancellation on reset/step, with `STATUS_TIMEOUT_MS = 1500`, `EVAL_TIMEOUT_MS = 60000`, and `PULL_STALL_TIMEOUT_MS = 60000`.

---

## 5. Direct Decision Application (`EvoActionPolicy`)

[`EvoActionPolicy.apply_live_result()`](https://github.com/arrase/Evolution/blob/main/src/engine/agency/action_policy.gd) applies each `/api/chat` response directly without intermediate probability shims or deferred re-sampling:

1. Validates `chosen_action_key`, `domestic_action`, and `defense_posture` against the settlement's legal turn menu.
2. Stores `chosen_action`, `domestic_action`, `defense_posture`, trimmed `last_reason` (falling back to localized `synthesize_deterministic_reason()` only if the model returned an empty string), persistent `current_plan`, and recipient-validated `last_envoy_sent`.
3. Before executing each generation, `EvoTurnEngine.advance_generation()` drains any newly completed results via `EvoDecisionModel.apply_completed_live_results(state, lang, -1)` so every coherent decision-plus-narrative bundle is applied atomically.
