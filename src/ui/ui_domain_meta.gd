class_name EvoUiDomainMeta
extends RefCounted

## UI domain label formatters & presentation wrappers over Layer-0 EvoVisualPalette
## and EvoTypes domain rules (zero duplicated simulation thresholds or palettes).


static func tr_text(lang: String, es_text: String, en_text: String) -> String:
	return en_text if lang == "en" else es_text


static func get_biome_color(biome: String) -> Color:
	return EvoVisualPalette.get_biome_color(biome)


static func get_interaction_color(event_type: String) -> Color:
	return EvoVisualPalette.get_interaction_color(event_type)


static func get_interaction_category(event_type: String) -> String:
	return EvoVisualPalette.get_interaction_category(event_type)


static func matches_interaction_filter(event_type: String, filter_id: String) -> bool:
	return EvoVisualPalette.matches_interaction_filter(event_type, filter_id)


static func get_interaction_tag(event_type: String) -> String:
	return EvoVisualPalette.get_interaction_tag(event_type)


static func get_interaction_callout(ev_type: String, lang: String = "es") -> Dictionary:
	return EvoVisualPalette.get_interaction_callout(ev_type, lang)


static func format_interaction_pill(ev_type: String, lang: String = "es") -> String:
	return EvoVisualPalette.format_interaction_pill(ev_type, lang)


static func get_event_type_label(event_type: String, lang: String = "es") -> String:
	return EvoVisualPalette.get_event_type_label(event_type, lang)


static func resolve_deme_color(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	fallback: Color = EvoVisualPalette.DEFAULT_DEME_COLOR
) -> Color:
	return EvoVisualPalette.resolve_deme_color(deme, state, fallback)


static func get_divergence_reason_label(reason: String, lang: String = "es") -> String:
	match reason:
		"initial":
			return tr_text(lang, "Ancestral", "Ancestral")
		"allopatric_speciation":
			return tr_text(lang, "Especiación Alopátrica", "Allopatric Speciation")
		"baldwin_assimilation":
			return tr_text(lang, "Asimilación Baldwin", "Baldwin Assimilation")
		"cultural_schism":
			return tr_text(lang, "Cisma Cultural", "Cultural Schism")
	return reason


static func get_biome_label(biome: String, lang: String = "es") -> String:
	match biome:
		"tropical_forest":
			return tr_text(lang, "Bosque Tropical", "Tropical Forest")
		"savanna":
			return tr_text(lang, "Sabana", "Savanna")
		"arid_steppe":
			return tr_text(lang, "Estepa Árida", "Arid Steppe")
		"tundra":
			return tr_text(lang, "Tundra", "Tundra")
		"high_mountain":
			return tr_text(lang, "Alta Montaña", "High Mountain")
		"coastal_shallows":
			return tr_text(lang, "Bajíos Costeros", "Coastal Shallows")
		"ocean":
			return tr_text(lang, "Océano", "Ocean")
	return biome


static func get_vital_status_label(status: String, lang: String = "es") -> String:
	match status:
		"thriving":
			return tr_text(lang, "Prosperando", "Thriving")
		"stable":
			return tr_text(lang, "Estable", "Stable")
		"struggling", "declining":
			return tr_text(lang, "En apuros", "Struggling")
		"starving":
			return tr_text(lang, "Hambruna", "Starving")
	return status


static func get_village_tier_label_for_tier(tier: int, lang: String = "es") -> String:
	match tier:
		4:
			return tr_text(lang, "IV · Metrópolis", "IV · Metropolis")
		3:
			return tr_text(lang, "III · Villa", "III · Town")
		2:
			return tr_text(lang, "II · Aldea", "II · Village")
		_:
			return tr_text(lang, "I · Campamento", "I · Camp")


static func get_village_tier_label_for_deme(deme: EvoTypes.Deme, lang: String = "es") -> String:
	return get_village_tier_label_for_tier(deme.get_village_tier(), lang)


static func get_village_tier_label(
	population: int,
	lang: String = "es",
	merged_count: int = 0,
	defense_tier: int = 0,
	is_multi_hex: bool = false
) -> String:
	var probe := EvoTypes.Deme.new()
	probe.population = population
	probe.merged_count = merged_count
	probe.defense_tier = defense_tier
	if is_multi_hex:
		probe.urban_hex_ids.assign(["0,0", "1,0"])
	return get_village_tier_label_for_tier(probe.get_village_tier(), lang)


static func get_defense_posture_label(posture: String, lang: String = "es") -> String:
	match posture:
		"patrol_fields":
			return tr_text(lang, "Patrullando cultivos", "Patrolling fields")
		"mobilized_garrison":
			return tr_text(lang, "Guarnición movilizada", "Mobilized garrison")
	return tr_text(lang, "Cosecha abierta", "Open harvest")
