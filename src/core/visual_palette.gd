class_name EvoVisualPalette
extends RefCounted

## Single Source of Truth for semantic colors, biome/lens palettes, and interaction
## metadata shared across Layer 2A (3D World) and Layer 2B (2D UI) without world<->ui cycles.

const ACCENT_BRASS := Color("#D4A959")
const DEFAULT_FALLBACK_COLOR := Color("#A5B4C7")
const DEFAULT_DEME_COLOR := Color("#E07A5F")

const BIOME_COLORS: Dictionary = {
	"tropical_forest": Color("#365E49"),
	"savanna": Color("#7E8F52"),
	"arid_steppe": Color("#A9845E"),
	"tundra": Color("#6E8394"),
	"high_mountain": Color("#585F6B"),
	"coastal_shallows": Color("#4A847D"),
	"ocean": Color("#234B69")
}

const FACTION_SLOT_COLORS: Dictionary = {
	"A": Color(EvoCatalog.COLOR_COOPERATION),
	"B": Color(EvoCatalog.COLOR_WAR),
	"C": Color(EvoCatalog.COLOR_TRADE),
	"D": Color(EvoCatalog.COLOR_INNOVATION)
}

const LENS_COLORS: Dictionary = {
	"food_scarce": Color("#D93845"),
	"food_moderate": Color("#E89F29"),
	"food_rich": Color("#48B874"),
	"food_abundant": Color("#14855F"),
	"health_healthy": Color("#14B8A6"),
	"health_susceptible": Color("#E89F29"),
	"health_risk": Color("#E64553"),
	"health_epidemic": Color("#84CC16"),
	"health_immune": Color("#0EA5C6"),
	"diplomacy_ally": Color("#12B8A6"),
	"diplomacy_trade": Color("#F2AE2E"),
	"diplomacy_vassal": Color("#A855F7"),
	"diplomacy_feud": Color("#E64553"),
	"diplomacy_truce": Color("#38BDF8")
}

# Unified interaction metadata:
#   color: Color, category: String, tag: String, icon: String,
#   short_es / short_en: pill labels, label_es / label_en: full event titles,
#   priority: int (lower = higher camera/toast focus priority),
#   visual_priority: int (higher = prominent 3D interaction layer priority).
const INTERACTION_META: Dictionary = {
	# Conflict
	"war": {"color": Color("#E64553"), "category": "conflict", "tag": "WAR", "icon": "⚔", "short_es": "Guerra", "short_en": "War", "label_es": "Guerra de Conquista", "label_en": "War of Conquest", "priority": 4, "visual_priority": 92},
	"conquer": {"color": Color("#E64553"), "category": "conflict", "tag": "WAR", "icon": "⚔", "short_es": "Conquista", "short_en": "Conquer", "label_es": "Guerra de Conquista", "label_en": "War of Conquest", "priority": 4, "visual_priority": 92},
	"conflict": {"color": Color("#E64553"), "category": "conflict", "tag": "WAR", "icon": "⚔", "short_es": "Conflicto", "short_en": "Conflict", "label_es": "Conflicto", "label_en": "Conflict", "priority": 4, "visual_priority": 92},
	"siege": {"color": Color("#C92A3E"), "category": "conflict", "tag": "SGE", "icon": "🏰", "short_es": "Asedio", "short_en": "Siege", "label_es": "Asedio a Fortaleza", "label_en": "Fortress Siege", "priority": 5, "visual_priority": 92},
	"raid": {"color": Color("#F97316"), "category": "conflict", "tag": "RAD", "icon": "🔥", "short_es": "Saqueo", "short_en": "Raid", "label_es": "Incursión de Saqueo", "label_en": "Plunder Raid", "priority": 6, "visual_priority": 84},
	"pillage": {"color": Color("#EA580C"), "category": "conflict", "tag": "PLG", "icon": "🔥", "short_es": "Pillaje", "short_en": "Pillage", "label_es": "Saqueo Rural", "label_en": "Rural Pillage", "priority": 6, "visual_priority": 84},
	"betrayal": {"color": Color("#F43F5E"), "category": "conflict", "tag": "BTR", "icon": "💔", "short_es": "Traición", "short_en": "Betrayal", "label_es": "Traición de Pacto", "label_en": "Pact Betrayal", "priority": 3, "visual_priority": 92},
	"betray": {"color": Color("#F43F5E"), "category": "conflict", "tag": "BTR", "icon": "💔", "short_es": "Traición", "short_en": "Betrayal", "label_es": "Traición de Pacto", "label_en": "Pact Betrayal", "priority": 3, "visual_priority": 92},
	"revolt": {"color": Color("#FB7185"), "category": "conflict", "tag": "RVL", "icon": "✊", "short_es": "Rebelión", "short_en": "Revolt", "label_es": "Rebelión", "label_en": "Revolt", "priority": 3, "visual_priority": 92},
	"vendetta": {"color": Color("#E11D48"), "category": "conflict", "tag": "FUD", "icon": "⚔", "short_es": "Vendetta", "short_en": "Feud", "label_es": "Vendetta", "label_en": "Feud", "priority": 8, "visual_priority": 48},
	"feud": {"color": Color("#E11D48"), "category": "conflict", "tag": "FUD", "icon": "⚔", "short_es": "Rencor", "short_en": "Feud", "label_es": "Vendetta", "label_en": "Feud", "priority": 8, "visual_priority": 48},
	"war_repelled": {"color": Color("#38BDF8"), "category": "conflict", "tag": "REP", "icon": "🛡", "short_es": "Repelido", "short_en": "Repelled", "label_es": "Guerra Repelida", "label_en": "War Repelled", "priority": 7, "visual_priority": 84},
	"raid_repelled": {"color": Color("#38BDF8"), "category": "conflict", "tag": "REP", "icon": "🛡", "short_es": "Repelido", "short_en": "Repelled", "label_es": "Saqueo Repelido", "label_en": "Raid Repelled", "priority": 7, "visual_priority": 84},
	"fortify": {"color": Color("#0EA5E9"), "category": "conflict", "tag": "DEF", "icon": "🛡", "short_es": "Fortificar", "short_en": "Fortify", "label_es": "Fortificación Defensiva", "label_en": "Defensive Fortification", "priority": 14, "visual_priority": 48},
	"defense": {"color": Color("#0EA5E9"), "category": "conflict", "tag": "DEF", "icon": "🛡", "short_es": "Defensa", "short_en": "Defense", "label_es": "Fortificación Defensiva", "label_en": "Defensive Fortification", "priority": 14, "visual_priority": 48},
	"ally_support": {"color": Color("#60A5FA"), "category": "conflict", "tag": "SUP", "icon": "🛡", "short_es": "Refuerzo", "short_en": "Support", "label_es": "Refuerzo Aliado", "label_en": "Allied Support", "priority": 16, "visual_priority": 84},
	# Diplomacy
	"pact": {"color": Color("#12B8A6"), "category": "diplomacy", "tag": "PCT", "icon": "🤝", "short_es": "Pacto", "short_en": "Pact", "label_es": "Pacto Formal", "label_en": "Formal Pact", "priority": 8, "visual_priority": 76},
	"accept_pact": {"color": Color("#12B8A6"), "category": "diplomacy", "tag": "PCT", "icon": "🤝", "short_es": "Pacto", "short_en": "Pact", "label_es": "Pacto Formal", "label_en": "Formal Pact", "priority": 8, "visual_priority": 76},
	"diplomacy": {"color": Color("#12B8A6"), "category": "diplomacy", "tag": "DIP", "icon": "🤝", "short_es": "Diplomacia", "short_en": "Diplomacy", "label_es": "Diplomacia", "label_en": "Diplomacy", "priority": 12, "visual_priority": 68},
	"offer_pact": {"color": Color("#34D3B6"), "category": "diplomacy", "tag": "OFR", "icon": "✉", "short_es": "Propone Pacto", "short_en": "Offer Pact", "label_es": "Oferta de Pacto", "label_en": "Pact Offer", "priority": 12, "visual_priority": 58},
	"aid": {"color": Color("#2DD4BF"), "category": "diplomacy", "tag": "AID", "icon": "✚", "short_es": "Ayuda", "short_en": "Aid", "label_es": "Ayuda Alimentaria", "label_en": "Food Aid", "priority": 10, "visual_priority": 68},
	"cooperate": {"color": Color("#2DD4BF"), "category": "diplomacy", "tag": "COP", "icon": "🤝", "short_es": "Cooperar", "short_en": "Cooperate", "label_es": "Cooperación", "label_en": "Cooperation", "priority": 10, "visual_priority": 68},
	"truce": {"color": Color("#67E8F9"), "category": "diplomacy", "tag": "TRC", "icon": "🕊", "short_es": "Tregua", "short_en": "Truce", "label_es": "Tregua", "label_en": "Truce", "priority": 12, "visual_priority": 48},
	"break_pact": {"color": Color("#FB923C"), "category": "diplomacy", "tag": "BRK", "icon": "💔", "short_es": "Rompe Pacto", "short_en": "Break Pact", "label_es": "Pacto Roto", "label_en": "Pact Broken", "priority": 8, "visual_priority": 76},
	"proposal_rejected": {"color": Color("#94A3B8"), "category": "diplomacy", "tag": "REJ", "icon": "✖", "short_es": "Rechazo", "short_en": "Rejected", "label_es": "Propuesta Rechazada", "label_en": "Proposal Rejected", "priority": 16, "visual_priority": 58},
	"envoy": {"color": Color("#FCD34D"), "category": "diplomacy", "tag": "ENV", "icon": "✉", "short_es": "Enviado", "short_en": "Envoy", "label_es": "Enviado Diplomático", "label_en": "Diplomatic Envoy", "priority": 16, "visual_priority": 76},
	"vassal": {"color": Color("#C084FC"), "category": "diplomacy", "tag": "VAS", "icon": "👑", "short_es": "Vasallo", "short_en": "Vassal", "label_es": "Vasallaje", "label_en": "Vassalage", "priority": 8, "visual_priority": 76},
	"walled_union": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Unión", "short_en": "Union", "label_es": "Unión Amurallada", "label_en": "Walled Union", "priority": 2, "visual_priority": 76},
	"union": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Unión", "short_en": "Union", "label_es": "Unión Amurallada", "label_en": "Walled Union", "priority": 2, "visual_priority": 76},
	"merge": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Unión", "short_en": "Union", "label_es": "Unión de Poblaciones", "label_en": "Settlement Unification", "priority": 2, "visual_priority": 76},
	"absorption": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "ABS", "icon": "🏛", "short_es": "Absorción", "short_en": "Absorbed", "label_es": "Absorción Urbana", "label_en": "Urban Absorption", "priority": 2, "visual_priority": 76},
	"offer_union": {"color": Color("#FACC15"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Propone Unión", "short_en": "Offer Union", "label_es": "Propuesta de Unión", "label_en": "Union Offer", "priority": 12, "visual_priority": 58},
	"accept_union": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Unión", "short_en": "Union", "label_es": "Unión de Poblaciones", "label_en": "Settlement Unification", "priority": 2, "visual_priority": 76},
	"unite": {"color": Color("#EAB308"), "category": "diplomacy", "tag": "UNI", "icon": "🏛", "short_es": "Unión", "short_en": "Union", "label_es": "Unión de Poblaciones", "label_en": "Settlement Unification", "priority": 2, "visual_priority": 76},
	# Economy
	"trade": {"color": Color("#F2AE2E"), "category": "economy", "tag": "TRD", "icon": "⚖", "short_es": "Comercio", "short_en": "Trade", "label_es": "Comercio", "label_en": "Trade", "priority": 12, "visual_priority": 68},
	"exchange": {"color": Color("#F2AE2E"), "category": "economy", "tag": "TRD", "icon": "⚖", "short_es": "Comercio", "short_en": "Trade", "label_es": "Comercio", "label_en": "Trade", "priority": 12, "visual_priority": 68},
	"trade_blocked": {"color": Color("#B45309"), "category": "economy", "tag": "BLK", "icon": "⛔", "short_es": "Bloqueado", "short_en": "Blocked", "label_es": "Comercio Bloqueado", "label_en": "Trade Blocked", "priority": 16, "visual_priority": 68},
	"tribute": {"color": Color("#D97706"), "category": "economy", "tag": "TRB", "icon": "👑", "short_es": "Tributo", "short_en": "Tribute", "label_es": "Pago de Tributo", "label_en": "Tribute Payment", "priority": 10, "visual_priority": 68},
	"demand_tribute": {"color": Color("#F2AE2E"), "category": "economy", "tag": "TRB", "icon": "👑", "short_es": "Exige Tributo", "short_en": "Tribute", "label_es": "Exigencia de Tributo", "label_en": "Tribute Demand", "priority": 10, "visual_priority": 68},
	"pay_tribute": {"color": Color("#D97706"), "category": "economy", "tag": "TRB", "icon": "👑", "short_es": "Tributo", "short_en": "Tribute", "label_es": "Pago de Tributo", "label_en": "Tribute Payment", "priority": 10, "visual_priority": 68},
	"symbiosis": {"color": Color("#14B8A6"), "category": "economy", "tag": "SYM", "icon": "🌿", "short_es": "Simbiosis", "short_en": "Symbiosis", "label_es": "Simbiosis", "label_en": "Symbiosis", "priority": 12, "visual_priority": 68},
	"economy": {"color": Color("#84CC16"), "category": "economy", "tag": "ECO", "icon": "🌾", "short_es": "Economía", "short_en": "Economy", "label_es": "Economía", "label_en": "Economy", "priority": 99, "visual_priority": 48},
	"harvest": {"color": Color("#22C55E"), "category": "economy", "tag": "HRV", "icon": "🌾", "short_es": "Cosecha", "short_en": "Harvest", "label_es": "Cosecha", "label_en": "Harvest", "priority": 99, "visual_priority": 48},
	"forage": {"color": Color("#22C55E"), "category": "economy", "tag": "FOR", "icon": "🌾", "short_es": "Forrajeo", "short_en": "Forage", "label_es": "Forrajeo", "label_en": "Forage", "priority": 99, "visual_priority": 48},
	"intensify": {"color": Color("#F2AE2E"), "category": "economy", "tag": "INT", "icon": "⛏", "short_es": "Explotar", "short_en": "Exploit", "label_es": "Sobreexplotación", "label_en": "Overexploitation", "priority": 99, "visual_priority": 48},
	"overexploit": {"color": Color("#EA580C"), "category": "economy", "tag": "OVX", "icon": "⛏", "short_es": "Explotar", "short_en": "Exploit", "label_es": "Sobreexplotación", "label_en": "Overexploitation", "priority": 99, "visual_priority": 48},
	# Ecology & Evolution
	"colonize": {"color": Color("#0EA5E9"), "category": "ecology", "tag": "COL", "icon": "🌱", "short_es": "Colonia", "short_en": "Settle", "label_es": "Colonización", "label_en": "Colonization", "priority": 11, "visual_priority": 58},
	"settle": {"color": Color("#0EA5E9"), "category": "ecology", "tag": "COL", "icon": "🌱", "short_es": "Colonia", "short_en": "Settle", "label_es": "Colonización", "label_en": "Colonization", "priority": 11, "visual_priority": 58},
	"migration": {"color": Color("#0EA5E9"), "category": "ecology", "tag": "MIG", "icon": "🌱", "short_es": "Colonia", "short_en": "Settle", "label_es": "Colonización", "label_en": "Colonization", "priority": 11, "visual_priority": 58},
	"migrate": {"color": Color("#0EA5E9"), "category": "ecology", "tag": "MIG", "icon": "🌱", "short_es": "Colonia", "short_en": "Settle", "label_es": "Colonización", "label_en": "Colonization", "priority": 11, "visual_priority": 58},
	"refugee_flight": {"color": Color("#38BDF8"), "category": "ecology", "tag": "REF", "icon": "🏃", "short_es": "Refugiados", "short_en": "Refugees", "label_es": "Huida de Refugiados", "label_en": "Refugee Flight", "priority": 11, "visual_priority": 58},
	"city_split": {"color": Color("#F2AE2E"), "category": "ecology", "tag": "SPL", "icon": "⚡", "short_es": "Escisión", "short_en": "City Split", "label_es": "Escisión Urbana", "label_en": "City Split", "priority": 11, "visual_priority": 58},
	"epidemic": {"color": Color("#84CC16"), "category": "ecology", "tag": "EPI", "icon": "☣", "short_es": "Epidemia", "short_en": "Plague", "label_es": "Epidemia", "label_en": "Epidemic", "priority": 9, "visual_priority": 48},
	"epidemic_spread": {"color": Color("#A3E635"), "category": "ecology", "tag": "EPI", "icon": "☣", "short_es": "Contagio", "short_en": "Plague", "label_es": "Contagio Epidémico", "label_en": "Epidemic Contagion", "priority": 9, "visual_priority": 68},
	"plague": {"color": Color("#84CC16"), "category": "ecology", "tag": "EPI", "icon": "☣", "short_es": "Epidemia", "short_en": "Plague", "label_es": "Epidemia", "label_en": "Epidemic", "priority": 9, "visual_priority": 48},
	"epidemic_recovered": {"color": Color("#0EA5C6"), "category": "ecology", "tag": "IMM", "icon": "✚", "short_es": "Inmune", "short_en": "Immune", "label_es": "Inmunidad Adquirida", "label_en": "Immunity Acquired", "priority": 99, "visual_priority": 48},
	"famine": {"color": Color("#EA580C"), "category": "ecology", "tag": "FAM", "icon": "⚠", "short_es": "Hambruna", "short_en": "Famine", "label_es": "Hambruna", "label_en": "Famine", "priority": 9, "visual_priority": 48},
	"tragedy_of_commons": {"color": Color("#D97706"), "category": "ecology", "tag": "ECO", "icon": "⚠", "short_es": "Colapso K", "short_en": "Depleted", "label_es": "Tragedia de los Comunes", "label_en": "Tragedy of the Commons", "priority": 9, "visual_priority": 48},
	"extinction": {"color": Color("#B91C1C"), "category": "ecology", "tag": "EXT", "icon": "☠", "short_es": "Extinción", "short_en": "Extinction", "label_es": "Extinción", "label_en": "Extinction", "priority": 0, "visual_priority": 48},
	"total_extinction": {"color": Color("#991B1B"), "category": "ecology", "tag": "EXT", "icon": "☠", "short_es": "Extinción", "short_en": "Extinction", "label_es": "Extinción Total", "label_en": "Total Extinction", "priority": 0, "visual_priority": 48},
	"baldwin_trait": {"color": Color("#14B8A6"), "category": "ecology", "tag": "BLD", "icon": "🧬", "short_es": "Baldwin", "short_en": "Baldwin", "label_es": "Efecto Baldwin", "label_en": "Baldwin Effect", "priority": 14, "visual_priority": 48},
	"baldwin": {"color": Color("#14B8A6"), "category": "ecology", "tag": "BLD", "icon": "🧬", "short_es": "Baldwin", "short_en": "Baldwin", "label_es": "Efecto Baldwin", "label_en": "Baldwin Effect", "priority": 14, "visual_priority": 48},
	"cultural_innovation": {"color": Color("#A855F7"), "category": "ecology", "tag": "INN", "icon": "✦", "short_es": "Innovación", "short_en": "Innovation", "label_es": "Innovación Cultural", "label_en": "Cultural Innovation", "priority": 14, "visual_priority": 48},
	"innovate": {"color": Color("#A855F7"), "category": "ecology", "tag": "INN", "icon": "✦", "short_es": "Innovar", "short_en": "Innovate", "label_es": "Innovación Cultural", "label_en": "Cultural Innovation", "priority": 14, "visual_priority": 48},
	"cultural_schism": {"color": Color("#C084FC"), "category": "ecology", "tag": "SCH", "icon": "✦", "short_es": "Cisma", "short_en": "Schism", "label_es": "Cisma Cultural", "label_en": "Cultural Schism", "priority": 1, "visual_priority": 48},
	"cultural_loss": {"color": Color("#C2410C"), "category": "ecology", "tag": "LOS", "icon": "⚠", "short_es": "Pérdida", "short_en": "Loss", "label_es": "Pérdida Cultural", "label_en": "Cultural Loss", "priority": 99, "visual_priority": 48},
	"allopatric_speciation": {"color": Color("#3B82F6"), "category": "ecology", "tag": "SPC", "icon": "🧬", "short_es": "Especiación", "short_en": "Speciation", "label_es": "Especiación Alopátrica", "label_en": "Allopatric Speciation", "priority": 1, "visual_priority": 48},
	"speciation": {"color": Color("#3B82F6"), "category": "ecology", "tag": "SPC", "icon": "🧬", "short_es": "Especiación", "short_en": "Speciation", "label_es": "Especiación Alopátrica", "label_en": "Allopatric Speciation", "priority": 1, "visual_priority": 48},
	"weather": {"color": Color("#7DD3FC"), "category": "ecology", "tag": "WTH", "icon": "🌤", "short_es": "Clima", "short_en": "Weather", "label_es": "Cambio Climático", "label_en": "Weather Shift", "priority": 99, "visual_priority": 48},
	"single_survivor": {"color": Color("#F2C97D"), "category": "ecology", "tag": "HEG", "icon": "👑", "short_es": "Hegemonía", "short_en": "Hegemony", "label_es": "Hegemonía Evolutiva", "label_en": "Evolutionary Hegemony", "priority": 0, "visual_priority": 48},
	"ecological_equilibrium": {"color": Color("#12B8A6"), "category": "ecology", "tag": "EQL", "icon": "🌿", "short_es": "Equilibrio", "short_en": "Equilibrium", "label_es": "Equilibrio Ecológico", "label_en": "Ecological Equilibrium", "priority": 0, "visual_priority": 48},
	"milestone": {"color": Color("#F2C97D"), "category": "ecology", "tag": "MIL", "icon": "★", "short_es": "Hito", "short_en": "Milestone", "label_es": "Hito", "label_en": "Milestone", "priority": 14, "visual_priority": 48},
	"none": {"color": Color("#64748B"), "category": "ecology", "tag": "IDL", "icon": "•", "short_es": "Calma", "short_en": "Idle", "label_es": "Calma", "label_en": "Idle", "priority": 99, "visual_priority": 48}
}


static func get_biome_color(biome: String) -> Color:
	return BIOME_COLORS[biome] as Color if BIOME_COLORS.has(biome) else DEFAULT_FALLBACK_COLOR


static func get_interaction_meta(ev_type: String) -> Dictionary:
	return INTERACTION_META[ev_type] as Dictionary if INTERACTION_META.has(ev_type) else {}


static func get_interaction_color(ev_type: String) -> Color:
	if INTERACTION_META.has(ev_type):
		return (INTERACTION_META[ev_type] as Dictionary)["color"] as Color
	return DEFAULT_FALLBACK_COLOR


static func get_interaction_category(ev_type: String) -> String:
	if INTERACTION_META.has(ev_type):
		return str((INTERACTION_META[ev_type] as Dictionary)["category"])
	return "ecology"


static func matches_interaction_filter(ev_type: String, filter_id: String) -> bool:
	if filter_id == "all" or filter_id == "":
		return true
	return get_interaction_category(ev_type) == filter_id


static func get_interaction_tag(ev_type: String) -> String:
	if INTERACTION_META.has(ev_type):
		return str((INTERACTION_META[ev_type] as Dictionary)["tag"])
	return "EVT"


static func get_interaction_callout(ev_type: String, lang: String = "es") -> Dictionary:
	if INTERACTION_META.has(ev_type):
		var meta: Dictionary = INTERACTION_META[ev_type]
		return {
			"icon": str(meta["icon"]),
			"label": str(meta["short_en"]) if lang == "en" else str(meta["short_es"])
		}
	return {"icon": "•", "label": EvoI18n.event_verb(ev_type, lang)}


static func format_interaction_pill(ev_type: String, lang: String = "es") -> String:
	var c := get_interaction_callout(ev_type, lang)
	return "%s %s" % [str(c["icon"]), str(c["label"])]


static func get_event_type_label(ev_type: String, lang: String = "es") -> String:
	if ev_type == "all":
		return "All" if lang == "en" else "Todos"
	if INTERACTION_META.has(ev_type):
		var meta: Dictionary = INTERACTION_META[ev_type]
		return str(meta["label_en"]) if lang == "en" else str(meta["label_es"])
	return ev_type


static func get_focus_priority(ev_type: String) -> int:
	if INTERACTION_META.has(ev_type):
		return int((INTERACTION_META[ev_type] as Dictionary)["priority"])
	return 99


static func get_visual_priority(ev_type: String) -> int:
	if INTERACTION_META.has(ev_type):
		return int((INTERACTION_META[ev_type] as Dictionary)["visual_priority"])
	return 48


static func resolve_deme_color(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	fallback: Color = DEFAULT_DEME_COLOR
) -> Color:
	if deme == null:
		return fallback
	if deme.color != "":
		return Color.from_string(deme.color, fallback)
	if state != null and state.strategies_catalog.has(deme.strategy_id):
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
		return Color.from_string(strat.color, fallback)
	if FACTION_SLOT_COLORS.has(deme.faction_slot):
		return FACTION_SLOT_COLORS[deme.faction_slot] as Color
	return fallback


static func resolve_deme_color_by_id(
	deme_id: String,
	state: EvoTypes.WorldState,
	fallback_hex: String = "",
	fallback: Color = ACCENT_BRASS
) -> Color:
	if deme_id != "" and state != null and state.demes.has(deme_id):
		return resolve_deme_color(state.demes[deme_id], state, fallback)
	if fallback_hex != "":
		return Color.from_string(fallback_hex, fallback)
	return fallback
