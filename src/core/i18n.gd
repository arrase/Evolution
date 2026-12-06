class_name EvoI18n
extends RefCounted

const STRINGS: Dictionary = {
	"es": EvoI18nEs.STRINGS,
	"en": EvoI18nEn.STRINGS
}

const EVENT_VERBS: Dictionary = {
	"es": EvoI18nEs.EVENT_VERBS,
	"en": EvoI18nEn.EVENT_VERBS
}

const FOUNDER_DEME_NAMES: Dictionary = {
	"es": EvoI18nEs.FOUNDER_DEME_NAMES,
	"en": EvoI18nEn.FOUNDER_DEME_NAMES
}

const FOUNDER_LINEAGE_NAMES: Dictionary = {
	"es": EvoI18nEs.FOUNDER_LINEAGE_NAMES,
	"en": EvoI18nEn.FOUNDER_LINEAGE_NAMES
}

const LANG_NAMES: Dictionary = {
	"es": "Spanish (Español)",
	"en": "English"
}

const _SHORT_PREFIXES_ES: Array[String] = [
	"Homínidos del ",
	"Homínidos de la ",
	"Clan del ",
	"Clan de la ",
	"Horda de la ",
	"Gremio del ",
	"Eruditos del "
]

const _SHORT_SUFFIXES_EN: Array[String] = [
	" Hominids",
	" Founders",
	" Rivals",
	" Scholars",
	" Guild",
	" Horde",
	" Clan"
]


static func resolve_lang(lang: String) -> String:
	return lang if STRINGS.has(lang) else "es"


static func language_name(lang: String) -> String:
	return str(LANG_NAMES[resolve_lang(lang)])


static func event_verb(ev_type: String, lang: String) -> String:
	var table: Dictionary = EVENT_VERBS[resolve_lang(lang)]
	return str(table[ev_type]) if table.has(ev_type) else ev_type


static func t(lang: String, key: String, params: Dictionary = {}) -> String:
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	var res := key
	if table.has(key):
		res = str(table[key])
	elif STRINGS["es"].has(key):
		res = str(STRINGS["es"][key])
	return res.format(params) if not params.is_empty() else res


static func founder_deme_name(lang: String, deme_id: String) -> String:
	var table: Dictionary = FOUNDER_DEME_NAMES[resolve_lang(lang)]
	return str(table[deme_id]) if table.has(deme_id) else deme_id


static func founder_lineage_name(lang: String, lineage_id: String) -> String:
	var table: Dictionary = FOUNDER_LINEAGE_NAMES[resolve_lang(lang)]
	return str(table[lineage_id]) if table.has(lineage_id) else lineage_id


static func short_deme_name(raw_name: String, max_len: int = 18, strip_prefixes: bool = false) -> String:
	var s := raw_name.strip_edges()
	var paren_idx := s.find(" (")
	if paren_idx > 0:
		s = s.substr(0, paren_idx).strip_edges()
	if strip_prefixes:
		var stripped := false
		for prefix in _SHORT_PREFIXES_ES:
			if s.begins_with(prefix):
				s = s.substr(prefix.length()).strip_edges()
				stripped = true
				break
		if not stripped:
			for suffix in _SHORT_SUFFIXES_EN:
				if s.ends_with(suffix) and s.length() > suffix.length() + 2:
					s = s.substr(0, s.length() - suffix.length()).strip_edges()
					break
	if s.length() > max_len:
		return s.substr(0, maxi(1, max_len - 1)) + "…"
	return s


static func strategy_text(strategy_id: String, field: String, fallback: String = "", lang: String = "es") -> String:
	var key_suffix := "desc" if field == "description" else field
	var key := "strategy.%s.%s" % [strategy_id, key_suffix]
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	if table.has(key):
		return str(table[key])
	return fallback


static func strategy_name(lang: String, strat_def: EvoTypes.StrategyDef) -> String:
	if strat_def.origin not in ["base", "catalog"]:
		return strat_def.name
	return strategy_text(strat_def.id, "name", strat_def.name, lang)


static func strategy_description(lang: String, strat_def: EvoTypes.StrategyDef) -> String:
	if strat_def.origin not in ["base", "catalog"]:
		return strat_def.description
	return strategy_text(strat_def.id, "desc", strat_def.description, lang)


static func strategy_doctrine(lang: String, strat_def: EvoTypes.StrategyDef) -> String:
	if strat_def.origin not in ["base", "catalog"]:
		return strat_def.doctrine
	return strategy_text(strat_def.id, "doctrine", strat_def.doctrine, lang)


static func localize_world_state(state: EvoTypes.WorldState, lang: String = "es") -> void:
	if state == null:
		return
	var rlang := resolve_lang(lang)
	var is_en := rlang == "en"
	state.world_name = preset_title(rlang, state.preset_id)
	for tr_id in state.traits_catalog.keys():
		var tr: EvoTypes.TraitDef = state.traits_catalog[tr_id]
		if tr.origin in ["catalog", "base"]:
			tr.name = trait_name(rlang, tr)
			tr.description = trait_description(rlang, tr)
	for dec_id in state.decisions_catalog.keys():
		var dec: EvoTypes.DecisionDef = state.decisions_catalog[dec_id]
		if dec.origin in ["catalog", "base"]:
			dec.name = decision_name(rlang, dec)
			dec.description = decision_description(rlang, dec)
	for strat_id in state.strategies_catalog.keys():
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[strat_id]
		if strat.origin in ["base", "catalog"]:
			strat.name = strategy_text(strat.id, "name", strat.name, rlang)
			strat.description = strategy_text(strat.id, "desc", strat.description, rlang)

	var base_deme_names: Dictionary = FOUNDER_DEME_NAMES[rlang]
	var base_lineage_names: Dictionary = FOUNDER_LINEAGE_NAMES[rlang]
	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		if base_deme_names.has(did):
			d.name = str(base_deme_names[did])
		elif base_lineage_names.has(d.lineage_id):
			var did_str := str(did)
			var root_id := EvoTypes.strip_migration_suffix(did_str)
			if base_deme_names.has(root_id):
				if did_str.substr(root_id.length()).begins_with("-w"):
					d.name = "%s · %s (%s)" % [base_deme_names[root_id], "Warband" if is_en else "Horda", d.hex_id]
				else:
					d.name = "%s (%s)" % [base_deme_names[root_id], d.hex_id]

	for lid in state.lineage_tree.keys():
		if base_lineage_names.has(lid):
			(state.lineage_tree[lid] as EvoTypes.LineageNode).name = str(base_lineage_names[lid])


static func biome_name(lang: String, biome: String) -> String:
	return t(lang, "biome." + biome)


static func trait_name(lang: String, trait_def: EvoTypes.TraitDef) -> String:
	if trait_def.origin not in ["catalog", "base"]:
		return trait_def.name
	var key := "trait." + trait_def.id + ".name"
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	if table.has(key):
		return str(table[key])
	return trait_def.name


static func trait_description(lang: String, trait_def: EvoTypes.TraitDef) -> String:
	if trait_def.origin not in ["catalog", "base"]:
		return trait_def.description
	var key := "trait." + trait_def.id + ".desc"
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	if table.has(key):
		return str(table[key])
	return trait_def.description


static func decision_name(lang: String, dec_def: EvoTypes.DecisionDef) -> String:
	if dec_def.origin not in ["catalog", "base"]:
		return dec_def.name
	var key := "decision." + dec_def.id + ".name"
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	if table.has(key):
		if dec_def.name != "" and dec_def.name != str(STRINGS["es"][key]) and dec_def.name != str(STRINGS["en"][key]):
			return dec_def.name
		return str(table[key])
	return dec_def.name


static func decision_description(lang: String, dec_def: EvoTypes.DecisionDef) -> String:
	if dec_def.origin not in ["catalog", "base"]:
		return dec_def.description
	var key := "decision." + dec_def.id + ".desc"
	var table: Dictionary = STRINGS[resolve_lang(lang)]
	if table.has(key):
		if dec_def.description != "" and dec_def.description != str(STRINGS["es"][key]) and dec_def.description != str(STRINGS["en"][key]):
			return dec_def.description
		return str(table[key])
	return dec_def.description


static func preset_title(lang: String, preset_id: String) -> String:
	return t(lang, "preset." + preset_id + ".name")
