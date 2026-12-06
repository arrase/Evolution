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


static func compute_strategy_vector(strategy: EvoTypes.StrategyDef, traits_catalog: Dictionary) -> EvoTypes.BiophysicalVector:
	var cost: float = 0.0
	var extract: float = 0.0
	var eco: float = 0.0
	var mobility: float = 0.0
	var cohesion: float = 0.0
	var threshold: float = 0.0
	for tid in strategy.biological_trait_ids:
		if traits_catalog.has(tid):
			var v := (traits_catalog[tid] as EvoTypes.TraitDef).vector
			cost += v.metabolic_cost
			extract += v.extraction_efficiency
			eco += v.ecological_impact
			mobility += v.spatial_mobility
			cohesion += v.social_cohesion
			threshold += v.transmission_threshold
	for tid in strategy.cultural_trait_ids:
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


static func compute_deme_vector(deme: EvoTypes.Deme, traits_catalog: Dictionary) -> EvoTypes.BiophysicalVector:
	var cost: float = 0.0
	var extract: float = 0.0
	var eco: float = 0.0
	var mobility: float = 0.0
	var cohesion: float = 0.0
	var threshold: float = 0.0
	for tid in deme.biological_trait_ids:
		if traits_catalog.has(tid):
			var v := (traits_catalog[tid] as EvoTypes.TraitDef).vector
			cost += v.metabolic_cost
			extract += v.extraction_efficiency
			eco += v.ecological_impact
			mobility += v.spatial_mobility
			cohesion += v.social_cohesion
			threshold += v.transmission_threshold
	for tid in deme.cultural_trait_ids:
		if traits_catalog.has(tid):
			var v := (traits_catalog[tid] as EvoTypes.TraitDef).vector
			cost += v.metabolic_cost
			extract += v.extraction_efficiency
			eco += v.ecological_impact
			mobility += v.spatial_mobility
			cohesion += v.social_cohesion
			threshold += v.transmission_threshold
	return EvoTypes.BiophysicalVector.new(
		snappedf(clampf(cost, -1.0, 1.0), 0.0001),
		snappedf(clampf(extract, -1.0, 1.0), 0.0001),
		snappedf(clampf(eco, -1.0, 1.0), 0.0001),
		snappedf(clampf(mobility, -1.0, 1.0), 0.0001),
		snappedf(clampf(cohesion, -1.0, 1.0), 0.0001),
		snappedf(clampf(threshold, 0.0, 1.0), 0.0001)
	)


static func deme_has_trait(deme: EvoTypes.Deme, trait_id: String) -> bool:
	return deme.biological_trait_ids.has(trait_id) or deme.cultural_trait_ids.has(trait_id)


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
	if deme_has_cultural_capacity(deme, state.traits_catalog):
		deme.cultural_trait_ids = strategy.cultural_trait_ids.duplicate()
	else:
		deme.cultural_trait_ids = []

	if state.lineage_tree.has(deme.lineage_id):
		var lin: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
		lin.strategy_id = strategy.id
		lin.color = strategy.color
		lin.biological_trait_ids = deme.biological_trait_ids.duplicate()
		lin.cultural_trait_ids = deme.cultural_trait_ids.duplicate()
		var acq: Array[String] = deme.biological_trait_ids.duplicate()
		for cid in deme.cultural_trait_ids:
			if not acq.has(cid):
				acq.append(cid)
		lin.acquired_trait_ids = acq


static func deme_has_cultural_capacity(deme: EvoTypes.Deme, traits_catalog: Dictionary) -> bool:
	for tid in deme.biological_trait_ids:
		if traits_catalog.has(tid):
			var t: EvoTypes.TraitDef = traits_catalog[tid]
			if t.enables_cultural_transmission:
				return true
	return false


static func inject_trait_into_deme(
	state: EvoTypes.WorldState,
	deme_id: String,
	trait_id: String
) -> bool:
	if not state.demes.has(deme_id) or not state.traits_catalog.has(trait_id):
		return false

	var deme: EvoTypes.Deme = state.demes[deme_id]
	var trait_def: EvoTypes.TraitDef = state.traits_catalog[trait_id]

	var excluded: Dictionary = {}
	for ex_id in trait_def.mutually_exclusive_with:
		excluded[ex_id] = true
	for other_id in state.traits_catalog.keys():
		var other_trait: EvoTypes.TraitDef = state.traits_catalog[other_id]
		if other_trait.mutually_exclusive_with.has(trait_id):
			excluded[other_trait.id] = true

	var next_bio: Array[String] = []
	for tid in deme.biological_trait_ids:
		if not excluded.has(tid):
			next_bio.append(tid)

	var next_cul: Array[String] = []
	for tid in deme.cultural_trait_ids:
		if not excluded.has(tid):
			next_cul.append(tid)

	if trait_def.category == "biological":
		if not next_bio.has(trait_id):
			next_bio.append(trait_id)
		deme.biological_trait_ids = next_bio
		deme.cultural_trait_ids = next_cul
		if not deme_has_cultural_capacity(deme, state.traits_catalog):
			deme.cultural_trait_ids = []
	else:
		var temp_deme := deme.duplicate_deme()
		temp_deme.biological_trait_ids = next_bio
		if not deme_has_cultural_capacity(temp_deme, state.traits_catalog):
			return false
		if not next_cul.has(trait_id):
			next_cul.append(trait_id)
		deme.biological_trait_ids = next_bio
		deme.cultural_trait_ids = next_cul

	if state.lineage_tree.has(deme.lineage_id):
		var lin: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
		lin.biological_trait_ids = deme.biological_trait_ids.duplicate()
		lin.cultural_trait_ids = deme.cultural_trait_ids.duplicate()
		for tid in deme.biological_trait_ids:
			if not lin.acquired_trait_ids.has(tid):
				lin.acquired_trait_ids.append(tid)
		for tid in deme.cultural_trait_ids:
			if not lin.acquired_trait_ids.has(tid):
				lin.acquired_trait_ids.append(tid)
	return true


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
