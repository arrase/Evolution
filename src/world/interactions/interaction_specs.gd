class_name EvoInteractionSpecs
extends RefCounted

# Single data-driven specification table for all inter-group and solo interaction visuals.
# Replaces 10 parallel match tables across arc height, pattern, color, speed, energy, width, beat, priority, and kinetics.

const BAND_APEX: Dictionary = {"low": 0.30, "mid": 0.44, "high": 0.58, "spire": 0.72}
const BAND_APEX_INTENTION: Dictionary = {"low": 0.26, "mid": 0.38, "high": 0.50, "spire": 0.62}

const DEFAULT_SPEC: Dictionary = {
	"band": "high",
	"pattern": 0,
	"secondary": null,
	"speed": 1.25,
	"energy": 0.34,
	"half_w": 0.098,
	"beat": 3,
	"priority": 48,
	"canonical": "",
	"bilateral": false,
	"layer_b_cart": false,
	"show_mag": false,
	"kinetics": "default"
}

const SPECS: Dictionary = {
	"war": {"band": "mid", "secondary": Color("#fb923c"), "speed": 1.50, "energy": 0.40, "half_w": 0.118, "beat": 2, "priority": 92, "kinetics": "army"},
	"conquer": {"band": "mid", "secondary": Color("#fb923c"), "speed": 1.50, "energy": 0.40, "half_w": 0.118, "beat": 2, "priority": 92, "canonical": "war", "kinetics": "army"},
	"revolt": {"band": "mid", "secondary": Color("#fb923c"), "speed": 1.50, "energy": 0.40, "half_w": 0.108, "beat": 2, "priority": 92, "kinetics": "army"},
	"siege": {"band": "mid", "secondary": Color("#fb923c"), "speed": 1.50, "energy": 0.40, "half_w": 0.108, "beat": 2, "priority": 92, "kinetics": "siege"},
	"betrayal": {"band": "mid", "pattern": 2, "secondary": Color("#d946ef"), "speed": 1.65, "energy": 0.44, "half_w": 0.118, "beat": 2, "priority": 92, "kinetics": "betrayal"},
	"betray": {"band": "mid", "pattern": 2, "secondary": Color("#d946ef"), "speed": 1.65, "energy": 0.44, "half_w": 0.118, "beat": 2, "priority": 92, "canonical": "betrayal", "kinetics": "betrayal"},
	"raid": {"band": "mid", "secondary": Color("#fbbf24"), "speed": 1.50, "half_w": 0.108, "beat": 2, "priority": 84, "show_mag": true, "kinetics": "raid"},
	"pillage": {"band": "mid", "secondary": Color("#fbbf24"), "speed": 1.50, "half_w": 0.108, "beat": 2, "priority": 84, "show_mag": true, "kinetics": "raid"},
	"war_repelled": {"band": "mid", "secondary": Color("#7dd3fc"), "half_w": 0.108, "beat": 2, "priority": 84, "kinetics": "repelled"},
	"raid_repelled": {"band": "mid", "secondary": Color("#7dd3fc"), "half_w": 0.108, "beat": 2, "priority": 84, "kinetics": "repelled"},
	"ally_support": {"band": "mid", "secondary": Color("#60a5fa"), "speed": 1.50, "half_w": 0.108, "beat": 2, "priority": 84, "kinetics": "ally_support"},
	"break_pact": {"pattern": 2, "secondary": Color("#e64553"), "speed": 1.65, "beat": 1, "priority": 76, "kinetics": "herald_rebound"},
	"envoy": {"pattern": 1, "speed": 1.05, "beat": 1, "priority": 76, "kinetics": "herald_march"},
	"pact": {"pattern": 1, "secondary": Color("#f2ae2e"), "speed": 1.05, "half_w": 0.108, "beat": 2, "priority": 76, "bilateral": true, "kinetics": "herald_meet"},
	"accept_pact": {"pattern": 1, "secondary": Color("#f2ae2e"), "beat": 2, "priority": 48, "bilateral": true, "kinetics": "herald_meet"},
	"walled_union": {"pattern": 5, "secondary": Color("#fde047"), "speed": 1.05, "half_w": 0.118, "beat": 2, "priority": 76, "canonical": "union", "bilateral": true, "kinetics": "herald_meet"},
	"union": {"pattern": 5, "secondary": Color("#fde047"), "beat": 2, "priority": 76, "canonical": "union", "bilateral": true, "kinetics": "herald_meet"},
	"merge": {"pattern": 5, "secondary": Color("#fde047"), "beat": 2, "priority": 48, "canonical": "union", "bilateral": true, "kinetics": "herald_meet"},
	"absorption": {"pattern": 5, "secondary": Color("#fde047"), "beat": 2, "priority": 76, "show_mag": true, "kinetics": "herald_march"},
	"vassal": {"pattern": 1, "secondary": Color("#f2ae2e"), "beat": 2, "priority": 76, "layer_b_cart": true, "kinetics": "tribute_group"},
	"trade": {"band": "low", "secondary": Color("#fde047"), "beat": 2, "priority": 68, "layer_b_cart": true, "show_mag": true, "kinetics": "trade"},
	"exchange": {"band": "low", "secondary": Color("#fde047"), "beat": 2, "priority": 68, "canonical": "trade", "layer_b_cart": true, "show_mag": true, "kinetics": "trade"},
	"trade_blocked": {"band": "mid", "secondary": Color("#e64553"), "beat": 2, "priority": 68, "kinetics": "trade_blocked"},
	"aid": {"band": "low", "secondary": Color("#12b8a6"), "beat": 2, "priority": 68, "layer_b_cart": true, "show_mag": true, "kinetics": "aid"},
	"cooperate": {"band": "low", "secondary": Color("#12b8a6"), "beat": 2, "priority": 48, "canonical": "aid", "layer_b_cart": true, "show_mag": true, "kinetics": "aid"},
	"tribute": {"secondary": Color("#a855f7"), "beat": 2, "priority": 68, "layer_b_cart": true, "show_mag": true, "kinetics": "tribute_group"},
	"pay_tribute": {"secondary": Color("#a855f7"), "beat": 2, "priority": 48, "layer_b_cart": true, "show_mag": true, "kinetics": "tribute_group"},
	"demand_tribute": {"secondary": Color("#a855f7"), "beat": 1, "priority": 68, "show_mag": true, "kinetics": "tribute_group"},
	"symbiosis": {"band": "spire", "pattern": 5, "secondary": Color("#a855f7"), "speed": 1.05, "energy": 0.40, "half_w": 0.118, "beat": 2, "priority": 68, "kinetics": "herald_meet"},
	"epidemic_spread": {"band": "low", "pattern": 4, "secondary": Color("#bef264"), "speed": 0.85, "energy": 0.32, "priority": 68, "canonical": "epidemic", "kinetics": "epidemic"},
	"epidemic": {"band": "low", "pattern": 4, "secondary": Color("#bef264"), "speed": 0.85, "energy": 0.32, "kinetics": "epidemic"},
	"epidemic_recovered": {"secondary": Color("#67e8f9")},
	"offer_pact": {"pattern": 1, "secondary": Color("#f2ae2e"), "speed": 1.05, "beat": 1, "priority": 58, "kinetics": "herald_march"},
	"offer_union": {"pattern": 5, "secondary": Color("#fde047"), "beat": 1, "priority": 58, "kinetics": "herald_march"},
	"proposal_rejected": {"pattern": 1, "secondary": Color("#cbd5e1"), "beat": 1, "priority": 58, "kinetics": "herald_rebound"},
	"truce": {"pattern": 1},
	"colonize": {"band": "low", "secondary": Color("#7dd3fc"), "priority": 58, "show_mag": true, "kinetics": "wagon"},
	"settle": {"band": "low", "secondary": Color("#7dd3fc"), "kinetics": "wagon"},
	"migration": {"band": "low", "secondary": Color("#7dd3fc"), "priority": 58, "kinetics": "wagon"},
	"migrate": {"band": "low", "secondary": Color("#7dd3fc"), "kinetics": "wagon"},
	"refugee_flight": {"band": "low", "secondary": Color("#7dd3fc"), "priority": 58, "show_mag": true, "kinetics": "wagon"},
	"city_split": {"band": "low", "secondary": Color("#7dd3fc"), "priority": 58, "show_mag": true, "kinetics": "wagon"},
	"allopatric_speciation": {"band": "spire", "pattern": 5},
	"cultural_schism": {"band": "spire", "pattern": 5}
}

const FLOW_TO_EVENT: Dictionary = {
	"exchange": "trade",
	"cooperate": "aid",
	"migration": "migration",
	"merge": "walled_union",
	"epidemic": "epidemic_spread"
}


static func _field(ev_type: String, key: String) -> Variant:
	if SPECS.has(ev_type):
		var s: Dictionary = SPECS[ev_type]
		if s.has(key):
			return s[key]
	return DEFAULT_SPEC[key]


static func arc_band_name(ev_type: String) -> String:
	return str(_field(ev_type, "band"))


static func arc_apex_height(ev_type: String, is_intention: bool) -> float:
	var band := arc_band_name(ev_type)
	return float(BAND_APEX_INTENTION[band]) if is_intention else float(BAND_APEX[band])


static func pattern_mode_for(ev_type: String) -> int:
	return int(_field(ev_type, "pattern"))


static func secondary_color(ev_type: String, base_col: Color, ev: Dictionary) -> Color:
	if ev_type == "ally_support":
		return Color("#f2ae2e") if str(ev.get("role", "defend")) == "flank" else Color("#60a5fa")
	if ev_type in ["aid", "cooperate"] and bool(ev.get("is_rescue", false)):
		return Color("#f2ae2e")
	if ev_type == "proposal_rejected" and bool(ev.get("casus_belli", false)):
		return Color("#e64553")
	var col: Variant = _field(ev_type, "secondary")
	return col as Color if col != null else base_col.lightened(0.24)


static func flow_speed_for(ev_type: String, is_intention: bool) -> float:
	return 0.90 if is_intention else float(_field(ev_type, "speed"))


static func emission_energy_for(ev_type: String, ev: Dictionary) -> float:
	if ev_type == "aid" and bool(ev.get("is_rescue", false)):
		return 0.38
	return float(_field(ev_type, "energy"))


static func ribbon_half_width(ev_type: String, ev: Dictionary) -> float:
	if ev_type == "aid" and bool(ev.get("is_rescue", false)):
		return 0.112
	return float(_field(ev_type, "half_w"))


static func event_beat(ev_type: String) -> int:
	return int(_field(ev_type, "beat"))


static func beat_window(beat: int) -> Vector2:
	if beat == 1:
		return Vector2(0.0, 0.38)
	if beat == 2:
		return Vector2(0.20, 0.78)
	return Vector2(0.54, 1.0)


static func event_priority(ev_type: String) -> int:
	return int(_field(ev_type, "priority"))


static func canonical_flow_key(ev_type: String) -> String:
	var c := str(_field(ev_type, "canonical"))
	return c if c != "" else ev_type


static func flow_to_event_type(flow_type: String) -> String:
	return str(FLOW_TO_EVENT[flow_type]) if FLOW_TO_EVENT.has(flow_type) else flow_type


static func uses_dual_arrowheads(ev_type: String, ev: Dictionary) -> bool:
	if bool(_field(ev_type, "bilateral")):
		return true
	return ev_type in ["trade", "exchange"] and bool(ev.get("mutual", false))


static func is_layer_b_cart_type(ev_type: String) -> bool:
	return bool(_field(ev_type, "layer_b_cart"))


static func kinetics_kind(ev_type: String) -> String:
	return str(_field(ev_type, "kinetics"))


static func format_badge_label(ev_type: String, ev: Dictionary, is_intention: bool, lang: String) -> String:
	var pill := EvoVisualPalette.format_interaction_pill(ev_type, lang)
	if is_intention:
		return "→ %s" % pill
	var mag := int(round(float(ev.get("magnitude", 0.0))))
	var cas := int(ev.get("casualties", 0))
	var stats := PackedStringArray()
	if mag > 0 and bool(_field(ev_type, "show_mag")):
		stats.append("+%d" % mag)
	if cas > 0:
		stats.append("-%d" % cas)
	if not stats.is_empty():
		return "%s · %s" % [pill, " ".join(stats)]
	return pill
