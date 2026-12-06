class_name EvoCatalog
extends RefCounted

const PRESET_IDS: Array[String] = [
	"preset-rift-savanna",
	"preset-darwin-archipelago",
	"preset-finite-island",
	"preset-four-realms"
]

const DEFAULT_STRATEGY_A_ID: String = "strat-cooperation"
const DEFAULT_STRATEGY_B_ID: String = "strat-war"

const COLOR_COOPERATION: String = "#12B8A6"
const COLOR_EXPANSION: String = "#3B82F6"
const COLOR_TRADE: String = "#F2AE2E"
const COLOR_WAR: String = "#E64553"
const COLOR_INNOVATION: String = "#A855F7"

const STRATEGY_COLORS: Dictionary = {
	"strat-cooperation": COLOR_COOPERATION,
	"strat-expansion": COLOR_EXPANSION,
	"strat-trade": COLOR_TRADE,
	"strat-war": COLOR_WAR,
	"strat-innovation": COLOR_INNOVATION
}

const STRATEGY_INITIAL_ETHOS: Dictionary = {
	"strat-cooperation": {"martial": -0.50, "mercantile": 0.20, "communal": 0.85},
	"strat-expansion": {"martial": 0.25, "mercantile": 0.15, "communal": 0.35},
	"strat-trade": {"martial": -0.35, "mercantile": 0.90, "communal": 0.25},
	"strat-war": {"martial": 0.90, "mercantile": -0.30, "communal": -0.45},
	"strat-innovation": {"martial": -0.15, "mercantile": 0.45, "communal": 0.30}
}


static func get_strategy_initial_ethos(strategy_id: String) -> Dictionary:
	if STRATEGY_INITIAL_ETHOS.has(strategy_id):
		return (STRATEGY_INITIAL_ETHOS[strategy_id] as Dictionary).duplicate()
	return {"martial": 0.0, "mercantile": 0.0, "communal": 0.0}


static func _make_trait(
	p_id: String,
	p_category: String,
	p_cost: float,
	p_extract: float,
	p_eco: float,
	p_mobility: float,
	p_cohesion: float,
	p_threshold: float,
	p_exclusive: Array[String],
	p_enables_culture: bool,
	lang: String
) -> EvoTypes.TraitDef:
	var t := EvoTypes.TraitDef.new()
	t.id = p_id
	t.category = p_category
	t.origin = "catalog"
	t.name = EvoI18n.t(lang, "trait." + p_id + ".name")
	t.description = EvoI18n.t(lang, "trait." + p_id + ".desc")
	t.vector = EvoTypes.BiophysicalVector.new(p_cost, p_extract, p_eco, p_mobility, p_cohesion, p_threshold)
	t.mutually_exclusive_with = p_exclusive.duplicate()
	t.enables_cultural_transmission = p_enables_culture
	return t


static func _make_decision(
	p_id: String,
	p_archetype: String,
	p_cost: float,
	p_extract: float,
	p_eco: float,
	p_mobility: float,
	p_cohesion: float,
	p_threshold: float,
	lang: String
) -> EvoTypes.DecisionDef:
	var d := EvoTypes.DecisionDef.new()
	d.id = p_id
	d.archetype = p_archetype
	d.origin = "catalog"
	d.name = EvoI18n.t(lang, "decision." + p_id + ".name")
	d.description = EvoI18n.t(lang, "decision." + p_id + ".desc")
	d.vector = EvoTypes.BiophysicalVector.new(p_cost, p_extract, p_eco, p_mobility, p_cohesion, p_threshold)
	return d


static func create_base_traits_catalog(lang: String = "es") -> Dictionary:
	var traits: Array[EvoTypes.TraitDef] = [
		_make_trait("bio-r-strategy", "biological", -0.08, 0.10, -0.12, 0.18, -0.08, 0.05, ["bio-k-strategy"], false, lang),
		_make_trait("bio-k-strategy", "biological", 0.10, 0.12, 0.10, 0.04, 0.18, 0.18, ["bio-r-strategy"], false, lang),
		_make_trait("bio-digestive-spec", "biological", 0.06, 0.18, 0.04, 0.10, 0.00, 0.08, [], false, lang),
		_make_trait("bio-thermal-tolerance", "biological", 0.08, 0.10, 0.04, 0.24, 0.06, 0.08, [], false, lang),
		_make_trait("bio-encephalization", "biological", 0.22, 0.14, 0.00, 0.10, 0.18, 0.28, [], true, lang),
		_make_trait("bio-social-instinct", "biological", 0.08, 0.08, 0.04, 0.06, 0.24, 0.20, [], true, lang),
		_make_trait("cul-fire-processing", "cultural", -0.06, 0.12, -0.12, 0.06, 0.08, 0.22, [], false, lang),
		_make_trait("cul-extraction-tools", "cultural", 0.14, 0.22, -0.16, 0.06, 0.08, 0.26, [], false, lang),
		_make_trait("cul-communal-conservation", "cultural", 0.08, 0.12, 0.30, 0.00, 0.22, 0.28, ["cul-warrior-expansion"], false, lang),
		_make_trait("cul-interdeme-barter", "cultural", 0.16, 0.20, 0.08, 0.16, 0.20, 0.30, [], false, lang),
		_make_trait("cul-warrior-expansion", "cultural", 0.18, 0.16, -0.16, 0.24, 0.18, 0.26, ["cul-communal-conservation"], false, lang)
	]
	var catalog: Dictionary = {}
	for t in traits:
		catalog[t.id] = t
	return catalog


static func create_base_decisions_catalog(lang: String = "es") -> Dictionary:
	var decisions: Array[EvoTypes.DecisionDef] = [
		_make_decision("none", "forage", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, lang),
		_make_decision("forage", "forage", 0.10, 0.35, 0.10, 0.00, 0.05, 0.05, lang),
		_make_decision("intensify", "overexploit", 0.25, 0.85, -0.65, 0.00, -0.10, 0.10, lang),
		_make_decision("fortify", "cooperate", 0.20, 0.10, 0.00, -0.20, 0.55, 0.20, lang),
		_make_decision("innovate", "innovate", 0.22, 0.42, 0.15, 0.40, 0.35, 0.65, lang),
		_make_decision("settle", "migrate", 0.30, 0.15, 0.15, 0.75, 0.05, 0.10, lang),
		_make_decision("trade", "exchange", 0.30, 0.50, 0.20, 0.20, 0.60, 0.45, lang),
		_make_decision("aid", "cooperate", 0.15, 0.20, 0.20, 0.00, 0.70, 0.35, lang),
		_make_decision("offer_pact", "pact", 0.10, 0.20, 0.10, 0.05, 0.65, 0.35, lang),
		_make_decision("accept_pact", "pact", 0.10, 0.20, 0.10, 0.05, 0.65, 0.35, lang),
		_make_decision("break_pact", "dispute", 0.15, 0.15, 0.00, 0.10, -0.20, 0.15, lang),
		_make_decision("demand_tribute", "dispute", 0.30, 0.40, -0.10, 0.20, -0.15, 0.15, lang),
		_make_decision("pay_tribute", "exchange", 0.10, 0.10, 0.05, 0.00, 0.30, 0.20, lang),
		_make_decision("revolt", "war", 0.40, 0.35, -0.15, 0.35, 0.30, 0.20, lang),
		_make_decision("raid", "raid", 0.42, 0.48, -0.22, 0.35, -0.25, 0.15, lang),
		_make_decision("betray", "betrayal", 0.40, 0.55, -0.20, 0.25, -0.45, 0.15, lang),
		_make_decision("conquer", "war", 0.50, 0.45, -0.30, 0.55, 0.10, 0.20, lang),
		_make_decision("unite", "pact", 0.15, 0.30, 0.15, 0.00, 0.75, 0.40, lang),
		_make_decision("accept_union", "pact", 0.15, 0.30, 0.15, 0.00, 0.75, 0.40, lang)
	]
	var catalog: Dictionary = {}
	for d in decisions:
		catalog[d.id] = d
	return catalog


static func _make_strategy(
	p_id: String,
	p_icon: String,
	p_color: String,
	p_bio: Array[String],
	p_cul: Array[String],
	lang: String
) -> EvoTypes.StrategyDef:
	var s := EvoTypes.StrategyDef.new()
	s.id = p_id
	s.name = EvoI18n.strategy_text(p_id, "name", p_id, lang)
	s.description = EvoI18n.strategy_text(p_id, "desc", "", lang)
	s.icon = p_icon
	s.color = p_color
	s.origin = "base"
	s.doctrine = EvoI18n.strategy_text(p_id, "doctrine", "", "en")
	s.initial_ethos = get_strategy_initial_ethos(p_id)
	s.biological_trait_ids = p_bio.duplicate()
	s.cultural_trait_ids = p_cul.duplicate()
	return s


static func create_base_strategies_catalog(lang: String = "es") -> Dictionary:
	var strategies: Array[EvoTypes.StrategyDef] = [
		_make_strategy("strat-cooperation", "🤝", COLOR_COOPERATION, ["bio-k-strategy", "bio-social-instinct"], ["cul-communal-conservation"], lang),
		_make_strategy("strat-expansion", "🧭", COLOR_EXPANSION, ["bio-r-strategy", "bio-thermal-tolerance", "bio-social-instinct"], ["cul-fire-processing"], lang),
		_make_strategy("strat-trade", "⚖️", COLOR_TRADE, ["bio-k-strategy", "bio-encephalization"], ["cul-interdeme-barter"], lang),
		_make_strategy("strat-war", "⚔️", COLOR_WAR, ["bio-r-strategy", "bio-social-instinct"], ["cul-warrior-expansion", "cul-extraction-tools"], lang),
		_make_strategy("strat-innovation", "🔬", COLOR_INNOVATION, ["bio-encephalization", "bio-digestive-spec"], ["cul-fire-processing", "cul-extraction-tools"], lang)
	]
	var catalog: Dictionary = {}
	for s in strategies:
		catalog[s.id] = s
	return catalog


static func _sum_trait_vectors(
	bio_ids: Array[String],
	cul_ids: Array[String],
	traits_catalog: Dictionary
) -> EvoTypes.BiophysicalVector:
	var cost: float = 0.0
	var extract: float = 0.0
	var eco: float = 0.0
	var mobility: float = 0.0
	var cohesion: float = 0.0
	var threshold: float = 0.0
	for ids in [bio_ids, cul_ids]:
		for tid in ids:
			if traits_catalog.has(tid):
				var v := (traits_catalog[tid] as EvoTypes.TraitDef).vector
				cost += v.metabolic_cost
				extract += v.extraction_efficiency
				eco += v.ecological_impact
				mobility += v.spatial_mobility
				cohesion += v.social_cohesion
				threshold += v.transmission_threshold
	return EvoThermodynamics.clamp_vector(
		EvoTypes.BiophysicalVector.new(cost, extract, eco, mobility, cohesion, threshold)
	)


static func compute_strategy_vector(strategy: EvoTypes.StrategyDef, traits_catalog: Dictionary) -> EvoTypes.BiophysicalVector:
	return _sum_trait_vectors(strategy.biological_trait_ids, strategy.cultural_trait_ids, traits_catalog)


static func compute_deme_vector(deme: EvoTypes.Deme, traits_catalog: Dictionary) -> EvoTypes.BiophysicalVector:
	return _sum_trait_vectors(deme.biological_trait_ids, deme.cultural_trait_ids, traits_catalog)


static func get_deme_vector(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.BiophysicalVector:
	var h: int = (
		deme.biological_trait_ids.hash()
		^ (deme.cultural_trait_ids.hash() * 31)
		^ (state.traits_catalog.size() * 131)
		^ (state.traits_catalog_version * 1009)
	)
	if deme._cached_vector == null or deme._cached_vector_hash != h:
		deme._cached_vector = compute_deme_vector(deme, state.traits_catalog)
		deme._cached_vector_hash = h
	return deme._cached_vector


static func has_cultural_capacity_ids(bio_ids: Array[String], traits_catalog: Dictionary) -> bool:
	for tid in bio_ids:
		if traits_catalog.has(tid) and (traits_catalog[tid] as EvoTypes.TraitDef).enables_cultural_transmission:
			return true
	return false


static func deme_has_cultural_capacity(deme: EvoTypes.Deme, traits_catalog: Dictionary) -> bool:
	return has_cultural_capacity_ids(deme.biological_trait_ids, traits_catalog)


static func are_traits_mutually_exclusive(trait_a_id: String, trait_b_id: String, traits_catalog: Dictionary) -> bool:
	if trait_a_id == trait_b_id:
		return false
	if traits_catalog.has(trait_a_id) and (traits_catalog[trait_a_id] as EvoTypes.TraitDef).mutually_exclusive_with.has(trait_b_id):
		return true
	if traits_catalog.has(trait_b_id) and (traits_catalog[trait_b_id] as EvoTypes.TraitDef).mutually_exclusive_with.has(trait_a_id):
		return true
	return false


static func sanitize_strategy_traits(
	bio_ids: Array[String],
	cul_ids: Array[String],
	traits_catalog: Dictionary,
	toggled_trait_id: String = ""
) -> Dictionary:
	var next_bio: Array[String] = []
	for tid in bio_ids:
		if not next_bio.has(tid) and (toggled_trait_id == "" or tid == toggled_trait_id or not are_traits_mutually_exclusive(toggled_trait_id, tid, traits_catalog)):
			next_bio.append(tid)

	var next_cul: Array[String] = []
	for tid in cul_ids:
		if not next_cul.has(tid) and (toggled_trait_id == "" or tid == toggled_trait_id or not are_traits_mutually_exclusive(toggled_trait_id, tid, traits_catalog)):
			next_cul.append(tid)

	if not next_cul.is_empty() and not has_cultural_capacity_ids(next_bio, traits_catalog):
		var toggled_is_cultural := toggled_trait_id != "" and next_cul.has(toggled_trait_id)
		if toggled_is_cultural:
			var enabler_id := ""
			for preferred in ["bio-social-instinct", "bio-encephalization"]:
				if traits_catalog.has(preferred) and (traits_catalog[preferred] as EvoTypes.TraitDef).enables_cultural_transmission:
					enabler_id = preferred
					break
			if enabler_id == "":
				for tid in traits_catalog.keys():
					var tr: EvoTypes.TraitDef = traits_catalog[tid]
					if tr.category == "biological" and tr.enables_cultural_transmission:
						enabler_id = tr.id
						break
			if enabler_id != "":
				next_bio.append(enabler_id)
			else:
				next_cul.clear()
		else:
			next_cul.clear()

	return {
		"biological_trait_ids": next_bio,
		"cultural_trait_ids": next_cul
	}


static func sync_lineage_traits(state: EvoTypes.WorldState, deme: EvoTypes.Deme) -> void:
	if not state.lineage_tree.has(deme.lineage_id):
		return
	var lin: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
	lin.biological_trait_ids = deme.biological_trait_ids.duplicate()
	lin.cultural_trait_ids = deme.cultural_trait_ids.duplicate()
	for tid in deme.biological_trait_ids:
		if not lin.acquired_trait_ids.has(tid):
			lin.acquired_trait_ids.append(tid)
	for tid in deme.cultural_trait_ids:
		if not lin.acquired_trait_ids.has(tid):
			lin.acquired_trait_ids.append(tid)


static func apply_strategy_to_deme(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	strategy_id: String
) -> void:
	if not state.strategies_catalog.has(strategy_id):
		return
	var strategy: EvoTypes.StrategyDef = state.strategies_catalog[strategy_id]
	deme.strategy_id = strategy.id
	deme.color = strategy.color
	deme.ethos = strategy.initial_ethos.duplicate()
	deme.biological_trait_ids = strategy.biological_trait_ids.duplicate()
	if has_cultural_capacity_ids(deme.biological_trait_ids, state.traits_catalog):
		deme.cultural_trait_ids = strategy.cultural_trait_ids.duplicate()
	else:
		deme.cultural_trait_ids = []

	if state.lineage_tree.has(deme.lineage_id):
		var lin: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
		lin.strategy_id = strategy.id
		lin.color = strategy.color
		lin.acquired_trait_ids = []
	sync_lineage_traits(state, deme)


static func inject_trait_into_deme(
	state: EvoTypes.WorldState,
	deme_id: String,
	trait_id: String
) -> bool:
	if not state.demes.has(deme_id) or not state.traits_catalog.has(trait_id):
		return false

	var deme: EvoTypes.Deme = state.demes[deme_id]
	var trait_def: EvoTypes.TraitDef = state.traits_catalog[trait_id]

	var next_bio: Array[String] = []
	for tid in deme.biological_trait_ids:
		if not are_traits_mutually_exclusive(trait_id, tid, state.traits_catalog):
			next_bio.append(tid)

	var next_cul: Array[String] = []
	for tid in deme.cultural_trait_ids:
		if not are_traits_mutually_exclusive(trait_id, tid, state.traits_catalog):
			next_cul.append(tid)

	if trait_def.category == "biological":
		if not next_bio.has(trait_id):
			next_bio.append(trait_id)
		deme.biological_trait_ids = next_bio
		deme.cultural_trait_ids = next_cul if has_cultural_capacity_ids(next_bio, state.traits_catalog) else []
	else:
		if not has_cultural_capacity_ids(next_bio, state.traits_catalog):
			return false
		if not next_cul.has(trait_id):
			next_cul.append(trait_id)
		deme.biological_trait_ids = next_bio
		deme.cultural_trait_ids = next_cul

	sync_lineage_traits(state, deme)
	return true


# Wave-2 compatibility shim for untouched main.gd & test_cognitive_ollama.gd / test_ui_and_world.gd.
# Remove once callers switch to EvoTurnEngine.start_world() / EvoPresets.create_preset_world().
static func create_preset_world(
	preset_id: String,
	lang: String = "es",
	strategy_a_id: String = DEFAULT_STRATEGY_A_ID,
	strategy_b_id: String = DEFAULT_STRATEGY_B_ID
) -> EvoTypes.WorldState:
	return EvoPresets.create_preset_world(
		preset_id,
		lang,
		strategy_a_id,
		strategy_b_id
	)
