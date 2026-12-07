class_name EvoActionPolicy
extends RefCounted

const TEMPERATURE := 0.45

## Fixed inference options for `/api/chat` (never vary across calls to preserve KV cache).
const CHAT_OPTIONS: Dictionary = {
	"num_ctx": 4096,
	"temperature": 0.55,
	"num_predict": 192
}

## Immutable static system prompt (~750 tokens > n_batch=512).
## Combined with a compact user turn (< 512 tokens), llama.cpp pins Checkpoint 1
## strictly inside this immutable prefix for 100% system-prompt KV-cache reuse!
const CHAT_SYSTEM_PROMPT: String = """You govern an autonomous settlement in Evolution, a hexagonal bio-cultural society simulation shaped by population, climate, food, land carrying capacity (K), walls, salubrity, epidemics, trade, diplomacy, vassalage, sieges, and wars.

CHOOSE THREE COORDINATED DECISIONS EACH TURN:
1. posture:
   - open_harvest: 100% harvest, 22% militia, 0% crop shield (peaceful, allied, or hungry).
   - patrol_fields: 90% harvest, 42% militia, 50% crop shield (cautious borders).
   - mobilized_garrison: 78% harvest, 65% militia, 80% crop shield (feud, siege, or war).
2. domestic:
   - forage: sustainable harvest that gently heals land K.
   - intensify: +45% emergency harvest, erodes K -7% permanently (risks collapse <60% K).
   - fortify: spend food + land resources to upgrade walls (palisade -> stone -> castle; +defense, +loot shield).
   - innovate: spend 16 food to advance toward unlocking a permanent cultural tradition.
3. action (exact schema enum key):
   - none: stay home, zero foreign risk.
   - settle:<hex>: found an allied daughter camp on fertile frontier land.
   - trade:<id>: exchange scaled by trust & reputation (-5% harvest caravan cost at dist >= 2); builds opinion, trade count, cultural ties.
   - aid:<id>: gift food; creates gratitude/favor, high opinion, reputation, famine rescue.
   - offer_pact:<id> / accept_pact:<id>: mutual-defense alliance (+30% trade, +4% harvest, ally flanking <=2 hexes; ends feud if feuding).
   - break_pact:<id>: end pact peacefully (2t truce, mild -0.15 cooling, no betrayal stigma).
   - demand_tribute:<id>: extort food; paid -> 4t tributary vassal (15% tithe); refused -> 2t casus belli (+20% raid power, 0 rep penalty).
   - pay_tribute:<id>: submit as 4t tributary vassal (tithe + overlord protection), builds grievance.
   - revolt:<id>: strike overlord (-10% harvest, grievance morale bonus, 25% loot on win); always ends vassalage & starts 6t feud.
   - raid:<id>: plunder food & scorch crops (-10% harvest escort cost, casualties, 4t feud).
   - betray:<id>: ambush ally; big plunder, breaks pact, 8t feud, severe -0.50 reputation stigma.
   - conquer:<id>: assault urban hex (-10% harvest). Against walls, turn 1 drops -1 wall tier with 8%/6% attrition & alerts allies; breach/unwalled sends 55% warriors + 25% rations into a garrison.
   - unite:<id> / accept_union:<id>: merge adjacent trusted allies into one larger or multi-hex city.

STRATEGY, CONTINUITY & PERSONALITY:
- Weather shifts over multi-turn phases (normal, wet bloom, drought, frost) telegraphed ahead; build reserves or alliances before drought/frost.
- Follow PLAN unless urgent raids, sieges, famines, betrayals, pending proposals, or INBOX envoys warrant pivoting.
- React to MEMORY and INBOX: repay favors, avenge raids, answer pleas, press casus belli (CB).
- Stay strictly faithful to your DOCTRINE and 3-axis ETHOS (martial, mercantile, communal):
  - Cooperative Alliance: honors pacts, aids friends, defends kin, avoids unprovoked raids or betrayal.
  - Conquering Horde: honors strength, raids/extorts/conquers weak rivals, presses sieges and CB.
  - Merchant League: maximizes profitable trade, commercial pacts, and reliable reputation over costly wars.
  - Expansionist Pioneers: colonizes fertile corridors rapidly and supports kin frontiers.
  - Innovator Technocrats: invests in innovation, resilient adaptation, and smart alliances.

JSON OUTPUT RULES:
- posture, domestic, action: exact enum strings.
- reason: <=10 words explaining why this fits doctrine, ethos, and situation.
- envoy: <=12 words spoken directly to target neighbor, or null if action does not target a settlement or no message is sent.
- plan: <=10 words multi-turn strategic goal for next turn."""

const CULTURAL_ETHOS_NOTES: Dictionary = {
	"cul-communal-conservation": "Communal land stewardship and civic endurance.",
	"cul-interdeme-barter": "Honest commerce, trade wealth, and commercial reputation.",
	"cul-warrior-expansion": "Martial dominance, raiding, tribute, and conquest.",
	"cul-extraction-tools": "Ambitious resource extraction and material output.",
	"cul-fire-processing": "Efficient food preparation and hardy vitality."
}


static func _cultural_focus_notes(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var notes: Array[String] = []
	for tid in deme.cultural_trait_ids:
		if CULTURAL_ETHOS_NOTES.has(tid):
			notes.append(str(CULTURAL_ETHOS_NOTES[tid]))
		elif state.traits_catalog.has(tid):
			notes.append((state.traits_catalog[tid] as EvoTypes.TraitDef).name + ".")
	return " ".join(notes)


static func build_instructions(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var cname := EvoSituationReport.culture_name(deme, state)
	var doctrine := EvoSituationReport.doctrine_of(deme, state)
	var ethos := EvoSituationReport.ethos_summary(deme)
	var cul := _cultural_focus_notes(deme, state)
	var cul_part := " Traditions: " + cul if cul != "" else ""
	return "For %s [%s]: %s Ethos: %s.%s Choose the single external action that best matches this settlement's doctrine, ethos, social history, and strategic outlook." % [
		deme.name, cname, doctrine, ethos, cul_part
	]


static func build_posture_instructions(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	return "For %s [%s]: %s Choose the defense posture balancing harvest against military threat." % [
		deme.name, EvoSituationReport.culture_name(deme, state), EvoSituationReport.doctrine_of(deme, state)
	]


static func build_domestic_instructions(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	return "For %s [%s]: %s Choose the domestic priority matching your ethos, food need, walls, and innovation." % [
		deme.name, EvoSituationReport.culture_name(deme, state), EvoSituationReport.doctrine_of(deme, state)
	]


static func chat_system_prompt(lang: String = "es") -> String:
	return CHAT_SYSTEM_PROMPT + "\n- LANGUAGE: Write reason, envoy, and plan strictly in %s. Keep posture, domestic, and action as exact English enum strings." % EvoI18n.language_name(lang)


static func build_chat_user_prompt(
	chat_briefing: String,
	posture_keys: Array,
	dom_keys: Array,
	compact_actions: Array[String],
	lang: String = "es"
) -> String:
	return "%s\nPOSTURE: %s | DOMESTIC: %s\nACTIONS: %s\nOUTPUT LANGUAGE (reason, envoy, plan): %s" % [
		chat_briefing,
		"/".join(posture_keys),
		"/".join(dom_keys),
		" | ".join(compact_actions),
		EvoI18n.language_name(lang)
	]


static func build_chat_schema(posture_keys: Array, dom_keys: Array, action_keys: Array) -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"posture": {"type": "string", "enum": posture_keys},
			"domestic": {"type": "string", "enum": dom_keys},
			"action": {"type": "string", "enum": action_keys},
			"reason": {"type": "string"},
			"envoy": {"type": ["string", "null"]},
			"plan": {"type": "string"}
		},
		"required": ["posture", "domestic", "action", "reason", "envoy", "plan"]
	}


static func prepare_deme_menu(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	contact_entry: Dictionary = {},
	mode_filter: String = "",
	lang: String = "es",
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var hops_map: Dictionary = contact_entry["settle_hops"] if contact_entry.has("settle_hops") else EvoSpatial.settle_corridor_hops(deme, state)
	var s_targets: Array[EvoTypes.HexCell] = contact_entry["settle_targets"] if contact_entry.has("settle_targets") else EvoSpatial.settle_targets_with_hops(deme, state, hops_map)
	var contacts: Array[EvoTypes.Deme] = contact_entry["contacts"] if contact_entry.has("contacts") else EvoActionMenu.sorted_contact_demes(deme, state)
	var raid_cache: Dictionary = {}
	var menu := EvoActionMenu.build_with_targets(deme, state, s_targets, contacts, raid_cache, turn_ctx)
	var forecast_items := EvoOutcomeForecast.compute_menu_forecasts(deme, menu, state, hops_map, raid_cache, turn_ctx)
	var forecasts := EvoOutcomeForecast.format_menu_verbose(forecast_items)
	var probs: Dictionary = {}
	var uniform_p := snappedf(1.0 / float(maxi(1, menu.size())), 0.0001)
	for opt in menu:
		probs[str(opt["key"])] = uniform_p
	deme.action_forecasts = forecasts
	deme.action_probabilities = probs
	deme.chosen_action = EvoActionMenu.option("none")
	deme.last_confidence = 0.0
	deme.last_reason = ""
	deme.last_envoy_sent = ""

	var dom_menu := EvoActionMenu.build_domestic(deme, state)
	var dom_criteria := EvoOutcomeForecast.describe_domestic_menu(deme, dom_menu, state, turn_ctx)
	var dom_probs: Dictionary = {}
	var uniform_dom := snappedf(1.0 / float(maxi(1, dom_menu.size())), 0.0001)
	for dk in dom_menu:
		dom_probs[dk] = uniform_dom
	deme.domestic_forecasts = dom_criteria
	deme.domestic_probabilities = dom_probs
	deme.domestic_action = dom_menu[0]

	if not EvoTypes.DEFENSE_POSTURES.has(deme.defense_posture):
		deme.defense_posture = "open_harvest"
	var threats := EvoActionMenu.threat_counts_from(deme, contacts, state)
	var posture_criteria := EvoOutcomeForecast.describe_postures_with_threats(deme, state, threats, turn_ctx)
	var posture_probs: Dictionary = {}
	var uniform_posture := snappedf(1.0 / float(EvoTypes.DEFENSE_POSTURES.size()), 0.0001)
	for p in EvoTypes.DEFENSE_POSTURES:
		posture_probs[p] = uniform_posture
	deme.posture_forecasts = posture_criteria
	deme.posture_probabilities = posture_probs
	deme.pending_raw_eval = {}

	var action_keys := forecasts.keys()
	var dom_keys := dom_criteria.keys()
	var posture_keys := posture_criteria.keys()
	var is_isolated_solitaire := (
		action_keys.size() == 1
		and str(action_keys[0]) == "none"
		and contacts.is_empty()
		and deme.inbox.is_empty()
		and deme.under_siege_turns == 0
	)

	var resolved_lang := EvoI18n.resolve_lang(lang)
	if is_isolated_solitaire and dom_keys.size() <= 2:
		return {
			"deme_id": deme.id,
			"strategy_id": deme.strategy_id,
			"preferred_tag": deme.decision_model_tag,
			"mode": mode_filter,
			"lang": resolved_lang,
			"is_isolated_solitaire": true,
			"dom_option_count": dom_keys.size()
		}

	var need_chat := mode_filter == "" or mode_filter == EvoUserSettings.MODE_CHAT_JSON
	var need_s1 := mode_filter == "" or mode_filter != EvoUserSettings.MODE_CHAT_JSON
	# Skip per-deme full briefing in systemone_batched mode (replaced by per-chunk shared_world_state).
	var briefing := EvoSituationReport.build_with_corridors(deme, state, hops_map, s_targets, contacts, turn_ctx) if mode_filter == "" else ""
	var chat_prompt := ""
	var chat_schema: Dictionary = {}
	if need_chat:
		var chat_briefing := EvoSituationReport.build_chat_briefing(deme, state, hops_map, s_targets, contacts, turn_ctx)
		var compact_actions := EvoOutcomeForecast.format_menu_compact(forecast_items)
		chat_prompt = build_chat_user_prompt(chat_briefing, posture_keys, dom_keys, compact_actions, resolved_lang)
		chat_schema = build_chat_schema(posture_keys, dom_keys, action_keys)

	return {
		"deme_id": deme.id,
		"strategy_id": deme.strategy_id,
		"preferred_tag": deme.decision_model_tag,
		"mode": mode_filter,
		"lang": resolved_lang,
		"is_isolated_solitaire": is_isolated_solitaire,
		"dom_option_count": dom_keys.size(),
		"briefing": briefing,
		"chat_user_prompt": chat_prompt,
		"chat_schema": chat_schema,
		"posture_instructions": build_posture_instructions(deme, state) if need_s1 else "",
		"posture_criteria": posture_criteria.duplicate() if need_s1 else {},
		"domestic_instructions": build_domestic_instructions(deme, state) if need_s1 else "",
		"domestic_criteria": dom_criteria.duplicate() if need_s1 else {},
		"instructions": build_instructions(deme, state) if need_s1 else "",
		"criteria": forecasts.duplicate() if need_s1 else {}
	}


## Flat per-option temperature sharpening (no multi-target category inflation).
static func _sharpen_and_normalize(probabilities: Dictionary, keys: Array) -> Dictionary:
	if keys.is_empty():
		return {}
	var inv_temp := 1.0 / TEMPERATURE
	var weights: Dictionary = {}
	var total_w := 0.0
	for k in keys:
		var raw_p := maxf(0.0, float(probabilities[k])) if probabilities.has(k) else 0.0
		var w := pow(raw_p, inv_temp) if raw_p > 0.0 else 0.0
		weights[k] = w
		total_w += w
	var norm: Dictionary = {}
	if total_w <= 0.0:
		var u := snappedf(1.0 / float(keys.size()), 0.0001)
		for k in keys:
			norm[k] = u
		return norm
	for k in keys:
		norm[k] = snappedf(float(weights[k]) / total_w, 0.0001)
	return norm


static func _peaked_distribution(chosen_key: String, keys: Array, peak_weight: float = 0.85) -> Dictionary:
	var out: Dictionary = {}
	if keys.is_empty():
		return out
	if keys.size() == 1:
		out[keys[0]] = 1.0
		return out
	var rem := snappedf((1.0 - peak_weight) / float(keys.size() - 1), 0.0001)
	for k in keys:
		out[k] = peak_weight if str(k) == chosen_key else rem
	return out


static func _argmax_key(probs: Dictionary, keys: Array) -> String:
	var best_key := str(keys[0])
	var best_p := -1.0
	for k in keys:
		var p := float(probs[k]) if probs.has(k) else 0.0
		if p > best_p:
			best_p = p
			best_key = str(k)
	return best_key


static func _sample_key(probs: Dictionary, keys: Array, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	var last_pos := str(keys[0])
	for k in keys:
		var p := maxf(0.0, float(probs[k])) if probs.has(k) else 0.0
		if p > 0.0:
			total += p
			last_pos = str(k)
	if total <= 0.0:
		return str(keys[0])
	var roll := rng.randf() * total
	var accum := 0.0
	for k in keys:
		var p := maxf(0.0, float(probs[k])) if probs.has(k) else 0.0
		accum += p
		if p > 0.0 and roll <= accum:
			return str(k)
	return last_pos


static func _trim_words(text: String, max_words: int) -> String:
	var clean := text.strip_edges().replace("\n", " ")
	var words := clean.split(" ", false)
	if words.size() <= max_words:
		return clean
	return " ".join(words.slice(0, max_words))


static func synthesize_deterministic_reason(deme: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String = "es") -> String:
	var resolved := EvoI18n.resolve_lang(lang)
	var cname := EvoI18n.strategy_name(resolved, state.strategies_catalog[deme.strategy_id]) if state != null and state.strategies_catalog.has(deme.strategy_id) else deme.strategy_id
	var act_type := str(deme.chosen_action["type"])
	var act_target := str(deme.chosen_action["target"])
	var act_key := str(deme.chosen_action["key"])
	var pct := int(roundf(float(deme.action_probabilities.get(act_key, deme.last_confidence)) * 100.0))
	if act_type == "none":
		var dom_pct := int(roundf(float(deme.domestic_probabilities.get(deme.domestic_action, deme.last_confidence)) * 100.0))
		return EvoI18n.t(resolved, "reason.domestic", {
			"culture": cname,
			"action": EvoI18n.t(resolved, "decision." + deme.domestic_action + ".name"),
			"pct": str(dom_pct)
		})
	var target_name := act_target
	if state != null and state.demes.has(act_target):
		target_name = (state.demes[act_target] as EvoTypes.Deme).name
	var rel_note := ""
	if state != null and state.demes.has(act_target):
		var pk := EvoRelationsStore.make_pair_key(deme.id, act_target)
		var rel: EvoTypes.Relation = state.relations.get(pk, null)
		if rel != null:
			if rel.feud_turns > 0:
				rel_note = EvoI18n.t(resolved, "reason.rel.feud")
			elif rel.pact_turns > 0:
				rel_note = EvoI18n.t(resolved, "reason.rel.ally")
			elif rel.vassal_of == act_target and rel.vassal_turns > 0:
				rel_note = EvoI18n.t(resolved, "reason.rel.overlord")
	return EvoI18n.t(resolved, "reason.external", {
		"culture": cname,
		"action": EvoI18n.t(resolved, "decision." + act_type + ".name"),
		"target": target_name,
		"pct": str(pct),
		"rel": rel_note
	})


static func apply_solitaire_decision(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	lang: String = "es",
	turn_ctx: Dictionary = {}
) -> void:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := (
		float((turn_ctx["need_by_deme"] as Dictionary)[deme.id])
		if turn_ctx.has("need_by_deme") and (turn_ctx["need_by_deme"] as Dictionary).has(deme.id)
		else EvoPayoffs.food_need(deme, cell, state)
	)
	var forage_inc := EvoPayoffs.expected_income_for_posture(deme, state, "forage", "open_harvest", turn_ctx)
	var intensify_inc := EvoPayoffs.expected_income_for_posture(deme, state, "intensify", "open_harvest", turn_ctx)
	var starving := (deme.energy_reserves + forage_inc) < need * 1.15
	var use_intensify := starving and intensify_inc > forage_inc + 1.0
	var dom := "intensify" if use_intensify else "forage"
	deme.defense_posture = "open_harvest"
	deme.posture_probabilities = _peaked_distribution("open_harvest", EvoTypes.DEFENSE_POSTURES, 0.90)
	deme.domestic_action = dom
	deme.domestic_probabilities = _peaked_distribution(dom, deme.domestic_forecasts.keys(), 0.85)
	deme.chosen_action = EvoActionMenu.option("none")
	deme.action_probabilities = {"none": 1.0}
	deme.last_confidence = 0.90
	deme.last_envoy_sent = ""
	var resolved := EvoI18n.resolve_lang(lang)
	deme.last_reason = EvoI18n.t(resolved, "reason.solitaire.intensify" if use_intensify else "reason.solitaire.forage")
	if deme.current_plan == "":
		deme.current_plan = EvoI18n.t(resolved, "plan.solitaire")
	deme.pending_raw_eval = {}


static func apply_live_result(deme: EvoTypes.Deme, entry: Dictionary, state: EvoTypes.WorldState = null, lang: String = "es") -> void:
	var action_keys := deme.action_forecasts.keys()
	var dom_keys := deme.domestic_forecasts.keys()
	var resolved_lang := EvoI18n.resolve_lang(lang)

	if str(entry.get("mode", "")) == EvoUserSettings.MODE_CHAT_JSON and entry.has("chosen_action_key"):
		var a_key := str(entry["chosen_action_key"])
		if not action_keys.has(a_key):
			a_key = "none" if action_keys.has("none") else (str(action_keys[0]) if not action_keys.is_empty() else "none")
		var d_key := str(entry["domestic_action"])
		if not dom_keys.has(d_key):
			d_key = "forage" if dom_keys.has("forage") else (str(dom_keys[0]) if not dom_keys.is_empty() else "forage")
		var p_key := str(entry["defense_posture"])
		if not EvoTypes.DEFENSE_POSTURES.has(p_key):
			p_key = "open_harvest"

		deme.chosen_action = EvoActionMenu.parse_key(a_key)
		deme.action_probabilities = _peaked_distribution(a_key, action_keys, 0.85)
		deme.domestic_action = d_key
		deme.domestic_probabilities = _peaked_distribution(d_key, dom_keys, 0.85)
		deme.defense_posture = p_key
		deme.posture_probabilities = _peaked_distribution(p_key, EvoTypes.DEFENSE_POSTURES, 0.85)
		deme.last_confidence = clampf(float(entry.get("confidence", 0.88)), 0.0, 1.0)
		deme.last_reason = _trim_words(str(entry.get("reason", "")), 16)
		var plan_txt := _trim_words(str(entry.get("plan", "")), 18)
		if plan_txt != "":
			deme.current_plan = plan_txt
		var raw_envoy: Variant = entry.get("envoy", null)
		var envoy_txt := "" if raw_envoy == null else _trim_words(str(raw_envoy), 16)
		if envoy_txt.to_lower() in ["null", "none", "n/a"]:
			envoy_txt = ""
		var act_type := str(deme.chosen_action["type"])
		var act_target := str(deme.chosen_action["target"])
		var targets_deme := act_target != "" and act_type != "settle" and (state == null or state.demes.has(act_target))
		if not targets_deme:
			envoy_txt = ""
		deme.last_envoy_sent = envoy_txt
		if deme.last_reason == "":
			deme.last_reason = synthesize_deterministic_reason(deme, state, resolved_lang)
		deme.pending_raw_eval = entry.duplicate(true)
		return

	if not action_keys.is_empty() and entry.has("probabilities"):
		deme.action_probabilities = _sharpen_and_normalize(entry["probabilities"], action_keys)
		deme.chosen_action = EvoActionMenu.parse_key(_argmax_key(deme.action_probabilities, action_keys))

	if not dom_keys.is_empty() and entry.has("domestic_probabilities"):
		deme.domestic_probabilities = _sharpen_and_normalize(entry["domestic_probabilities"], dom_keys)
		deme.domestic_action = _argmax_key(deme.domestic_probabilities, dom_keys)

	if entry.has("posture_probabilities"):
		deme.posture_probabilities = _sharpen_and_normalize(entry["posture_probabilities"], EvoTypes.DEFENSE_POSTURES)
		deme.defense_posture = _argmax_key(deme.posture_probabilities, EvoTypes.DEFENSE_POSTURES)

	if entry.has("confidence"):
		deme.last_confidence = float(entry["confidence"])
	deme.last_envoy_sent = ""
	deme.last_reason = synthesize_deterministic_reason(deme, state, resolved_lang)
	var raw_copy := entry.duplicate(true)
	raw_copy["lang"] = resolved_lang
	deme.pending_raw_eval = raw_copy


static func sample_turn_decisions(
	deme: EvoTypes.Deme,
	rng: RandomNumberGenerator,
	state: EvoTypes.WorldState = null,
	lang: String = "es"
) -> void:
	# Chat-JSON decisions are already coherently sampled by the LLM together with reason/envoy/plan.
	if str(deme.pending_raw_eval.get("mode", "")) == EvoUserSettings.MODE_CHAT_JSON:
		return
	if not deme.posture_probabilities.is_empty():
		deme.defense_posture = _sample_key(deme.posture_probabilities, EvoTypes.DEFENSE_POSTURES, rng)
	var dom_keys := deme.domestic_forecasts.keys()
	if not dom_keys.is_empty() and not deme.domestic_probabilities.is_empty():
		deme.domestic_action = _sample_key(deme.domestic_probabilities, dom_keys, rng)
	var action_keys := deme.action_forecasts.keys()
	if not action_keys.is_empty() and not deme.action_probabilities.is_empty():
		var chosen_key := _sample_key(deme.action_probabilities, action_keys, rng)
		deme.chosen_action = EvoActionMenu.parse_key(chosen_key)
	if state != null:
		deme.last_reason = synthesize_deterministic_reason(deme, state, lang)
