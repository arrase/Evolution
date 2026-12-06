class_name EvoTraitSynthesis
extends RefCounted

const CULTURAL_ARCHETYPES: Array[Dictionary] = [
	{
		"id": "agrarian",
		"en": "Agrarian Terrace Tradition",
		"es": "Tradición de Terrazas Agrarias",
		"vec": [0.08, 0.34, 0.12, 0.08, 0.16, 0.32]
	},
	{
		"id": "wayfinder",
		"en": "Wayfinder Navigation",
		"es": "Navegación de Pioneros",
		"vec": [0.08, 0.18, 0.08, 0.38, 0.14, 0.30]
	},
	{
		"id": "masonry",
		"en": "Fortified Masonry",
		"es": "Mampostería Fortificada",
		"vec": [0.07, 0.20, 0.16, 0.06, 0.34, 0.34]
	},
	{
		"id": "mercantile",
		"en": "Mercantile Guild Charter",
		"es": "Fuero de Gremios Mercantiles",
		"vec": [0.06, 0.24, 0.10, 0.24, 0.28, 0.28]
	},
	{
		"id": "martial",
		"en": "Martial Vanguard Code",
		"es": "Código de Vanguardia Marcial",
		"vec": [0.14, 0.26, -0.08, 0.34, 0.22, 0.30]
	},
	{
		"id": "agroforestry",
		"en": "Communal Agroforestry",
		"es": "Agroforestería Comunal",
		"vec": [0.05, 0.24, 0.30, 0.08, 0.28, 0.32]
	}
]


static func slugify(text: String) -> String:
	var lower := text.to_lower()
	var out := ""
	var prev_dash := false
	for i in range(lower.length()):
		var ch := lower[i]
		var is_alnum := (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if is_alnum:
			out += ch
			prev_dash = false
		elif not prev_dash and out.length() > 0:
			out += "-"
			prev_dash = true
	out = out.trim_suffix("-")
	if out.length() > 28:
		out = out.substr(0, 28).trim_suffix("-")
	return out if out.length() > 0 else "adaptation"


static func _bc(deme: EvoTypes.Deme, key: String) -> int:
	return int(deme.baldwin_counters[key]) if deme.baldwin_counters.has(key) else 0


static func _select_cultural_archetype(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState
) -> Dictionary:
	var owned_names_lower: Array[String] = []
	for tid in deme.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			owned_names_lower.append((state.traits_catalog[tid] as EvoTypes.TraitDef).name.to_lower())

	var scores: Dictionary = {
		"agrarian": float(_bc(deme, "intensify") + _bc(deme, "innovate")) + (2.5 if deme.strategy_id == "strat-innovation" else 0.0),
		"wayfinder": float(_bc(deme, "settle") * 2) + (3.0 if deme.strategy_id == "strat-expansion" or cell.biome == "coastal_shallows" else 0.0),
		"masonry": float(_bc(deme, "fortify") * 2 + deme.defense_tier * 2) + (1.5 if deme.biological_trait_ids.has("bio-k-strategy") else 0.0),
		"mercantile": float(_bc(deme, "trade") * 2) + (3.0 if deme.strategy_id == "strat-trade" or deme.cultural_trait_ids.has("cul-interdeme-barter") else 0.0),
		"martial": float(_bc(deme, "raid") + _bc(deme, "conquer") * 2 + _bc(deme, "demand_tribute") + _bc(deme, "betray")) + (3.0 if deme.strategy_id == "strat-war" or deme.cultural_trait_ids.has("cul-warrior-expansion") else 0.0),
		"agroforestry": float(_bc(deme, "aid") + _bc(deme, "offer_pact") + _bc(deme, "accept_pact") + _bc(deme, "unite")) + (3.0 if deme.strategy_id == "strat-cooperation" or deme.cultural_trait_ids.has("cul-communal-conservation") else 0.5)
	}

	var best_arch: Dictionary = CULTURAL_ARCHETYPES[0]
	var best_score := -9999.0
	for arch in CULTURAL_ARCHETYPES:
		var aid := str(arch["id"])
		var en_lower := str(arch["en"]).to_lower()
		var es_lower := str(arch["es"]).to_lower()
		var already_owned := false
		for oname in owned_names_lower:
			if oname.begins_with(en_lower) or oname.begins_with(es_lower):
				already_owned = true
				break
		var s := float(scores[aid]) - (100.0 if already_owned else 0.0)
		if s > best_score:
			best_score = s
			best_arch = arch
	return best_arch


static func synthesize_milestone_trait(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	trigger_type: String,
	lang: String = "es",
	decision_id: String = ""
) -> EvoTypes.TraitDef:
	var is_en := lang == "en"
	var category := "cultural" if trigger_type == "cultural_innovation" else "biological"
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id] if state.cells.has(deme.hex_id) else EvoTypes.HexCell.new()
	var biome_label := EvoI18n.biome_name(lang, cell.biome)

	var base_name := ""
	var raw_vec: EvoTypes.BiophysicalVector
	var ext_act := str(deme.chosen_action["type"])
	var active_act := deme.domestic_action if ext_act == "none" else ext_act
	var baldwin_dec_id := decision_id if (decision_id != "" and decision_id != "none") else active_act

	if category == "cultural":
		var arch := _select_cultural_archetype(deme, cell, state)
		base_name = str(arch["en"]) if is_en else str(arch["es"])
		var v_arr: Array = arch["vec"]
		raw_vec = EvoTypes.BiophysicalVector.new(
			float(v_arr[0]),
			float(v_arr[1]),
			float(v_arr[2]),
			float(v_arr[3]),
			float(v_arr[4]),
			float(v_arr[5])
		)
	elif trigger_type == "allopatric_speciation":
		base_name = "Allopatric Divergence" if is_en else "Divergencia Alopátrica"
		raw_vec = EvoTypes.BiophysicalVector.new(0.18, 0.35, 0.10, 0.30, 0.20, 0.20)
	else:
		base_name = "Adaptive Homeostasis" if is_en else "Homeostasis Adaptativa"
		if baldwin_dec_id != "" and state.decisions_catalog.has(baldwin_dec_id):
			var dom_dec: EvoTypes.DecisionDef = state.decisions_catalog[baldwin_dec_id]
			var dv := dom_dec.vector
			raw_vec = EvoTypes.BiophysicalVector.new(
				clampf(dv.metabolic_cost * 0.40, -0.15, 0.30),
				clampf(dv.extraction_efficiency * 0.45, -0.30, 0.40),
				clampf(dv.ecological_impact * 0.45, -0.35, 0.35),
				clampf(dv.spatial_mobility * 0.45, -0.30, 0.40),
				clampf(dv.social_cohesion * 0.45, -0.30, 0.40),
				clampf(maxf(0.12, dv.transmission_threshold * 0.45), 0.10, 0.50)
			)
		else:
			raw_vec = EvoTypes.BiophysicalVector.new(0.10, 0.22, 0.06, 0.18, 0.14, 0.16)

	var candidate_name := "%s (%s)" % [base_name, biome_label]
	if candidate_name.length() > 60:
		candidate_name = candidate_name.substr(0, 60)

	var existing_names: Dictionary = {}
	for tid in state.traits_catalog.keys():
		existing_names[(state.traits_catalog[tid] as EvoTypes.TraitDef).name.to_lower()] = true

	var final_name := candidate_name
	var suffix := 2
	while existing_names.has(final_name.to_lower()):
		var suffix_str := " #%d" % suffix
		final_name = candidate_name.substr(0, maxi(1, 60 - suffix_str.length())) + suffix_str
		suffix += 1

	var balanced_vec := EvoThermodynamics.validate_and_balance_thermodynamics(raw_vec, false)

	var slug := slugify(final_name)
	var sanitized_deme := slugify(deme.id)
	var base_id := "emergent-%d-%s" % [state.generation, slug]
	var trait_id := base_id if not state.traits_catalog.has(base_id) else "%s-%s" % [base_id, sanitized_deme]
	var id_suffix := 2
	while state.traits_catalog.has(trait_id):
		trait_id = "%s-%s-%d" % [base_id, sanitized_deme, id_suffix]
		id_suffix += 1

	var dom_name := baldwin_dec_id if trigger_type == "baldwin_assimilation" else active_act
	if state.decisions_catalog.has(dom_name):
		dom_name = EvoI18n.decision_name(lang, state.decisions_catalog[dom_name])

	var desc := (
		"Emergent adaptation consolidating sustained behavioral selection in %s (%s)." % [biome_label, dom_name]
		if is_en
		else "Adaptación emergente que consolida la selección conductual sostenida en %s (%s)." % [biome_label, dom_name]
	)

	var trait_def := EvoTypes.TraitDef.new()
	trait_def.id = trait_id
	trait_def.name = final_name
	trait_def.category = category
	trait_def.origin = "emergent"
	trait_def.description = desc
	trait_def.vector = balanced_vec
	trait_def.mutually_exclusive_with = []
	trait_def.enables_cultural_transmission = false
	return trait_def
