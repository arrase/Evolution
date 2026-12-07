class_name EvoTerrainLensEncoder
extends RefCounted

# Pure N x 3 RGBAF hex_data_tex encoder for all 5 analytical map lenses.
#   Row 0: top_albedo.rgb (linear), lens_blend (a)
#   Row 1: rim_glow.rgb (linear), rim_strength (a)
#   Row 2: r = k_ratio, g = land_use (0 wild / 0.5 crops / 1 pasture), b = ruins (0/1), a = 1.0

const LENS_UNCLAIMED_SLATE := Color("#344150")
const LENS_HEALTH_IDLE := Color("#364656")
const GOLD_HIGHLIGHT := Color("#F2C97D")
const SALUBRITY_RISK_THRESHOLD := 0.48
const SALUBRITY_HEALTHY_THRESHOLD := 0.70


static func encode_hex_data_image(
	img: Image,
	hex_ids_ordered: Array[String],
	state: EvoTypes.WorldState,
	active_lens: String,
	selected_hex_id: String,
	selected_deme_id: String,
	highlighted_lineage_id: String
) -> void:
	var ref_deme_id := _resolve_diplomacy_ref_deme(state, selected_hex_id, selected_deme_id)
	var trade_partners: Dictionary = {}
	if active_lens == "diplomacy" and ref_deme_id != "":
		for flow: EvoTypes.HexEdgeFlow in state.active_flows:
			if flow.flow_type == "exchange":
				if flow.from_deme_id == ref_deme_id and flow.to_deme_id != "":
					trade_partners[flow.to_deme_id] = true
				elif flow.to_deme_id == ref_deme_id and flow.from_deme_id != "":
					trade_partners[flow.from_deme_id] = true

	var recent_extinct: Dictionary = {}
	for hid: String in state.recent_extinction_hexes:
		recent_extinct[hid] = true

	for i in range(hex_ids_ordered.size()):
		var hex_id := hex_ids_ordered[i]
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		var is_water := EvoWorldCoords.is_water_cell(cell, state.sea_level)
		_write_cell_texels(
			img,
			i,
			state,
			cell,
			is_water,
			active_lens,
			ref_deme_id,
			highlighted_lineage_id,
			trade_partners,
			recent_extinct
		)


static func _write_cell_texels(
	img: Image,
	idx: int,
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	is_water: bool,
	active_lens: String,
	ref_deme_id: String,
	highlighted_lineage_id: String,
	trade_partners: Dictionary,
	recent_extinct: Dictionary
) -> void:
	var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
	var land_use_code := 0.5 if cell.land_use == "crops" else (1.0 if cell.land_use == "pasture" else 0.0)
	var ruins_code := 1.0 if (cell.has_ruins or recent_extinct.has(cell.id)) else 0.0

	var top_col: Color
	var lens_blend: float = 0.0
	var rim_col := Color.BLACK
	var rim_strength: float = 0.0

	if is_water:
		top_col = EvoVisualPalette.BIOME_COLORS["ocean"]
		lens_blend = 0.0 if active_lens == "biome" else 0.35
	else:
		var biome_base: Color = EvoVisualPalette.BIOME_COLORS[cell.biome]
		var owner_info := EvoWorldCoords.resolve_cell_owner(state, cell)
		var owner_deme: EvoTypes.Deme = owner_info["deme"]
		var is_urban: bool = owner_info["is_urban"]

		match active_lens:
			"food":
				lens_blend = 1.0
				var rel_res := clampf(cell.current_resources / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
				var abs_res := clampf(cell.current_resources / 310.0, 0.0, 1.0)
				var food_score := clampf(rel_res * 0.42 + abs_res * 0.58, 0.0, 1.0)
				top_col = _food_heatmap_color(food_score)
				if k_ratio < 0.60:
					rim_col = EvoVisualPalette.get_interaction_color("war")
					rim_strength = 0.90
				elif k_ratio < 0.85:
					rim_col = EvoVisualPalette.get_interaction_color("trade")
					rim_strength = 0.54
				else:
					rim_col = top_col.lightened(0.20)
					rim_strength = 0.26

			"health":
				lens_blend = 1.0
				if owner_deme != null:
					var h_res := _health_lens_color(owner_deme, is_urban)
					top_col = h_res["fill"]
					rim_col = h_res["rim"]
					rim_strength = h_res["rim_strength"]
				else:
					top_col = LENS_HEALTH_IDLE.lerp(biome_base, 0.16)

			"diplomacy":
				lens_blend = 1.0
				if owner_deme != null:
					var d_res := _diplomacy_lens_color(state, owner_deme, is_urban, ref_deme_id, trade_partners)
					top_col = d_res["fill"]
					rim_col = d_res["rim"]
					rim_strength = d_res["rim_strength"]
				else:
					top_col = LENS_UNCLAIMED_SLATE.lerp(biome_base, 0.12)

			"territory":
				lens_blend = 1.0
				if owner_deme != null:
					var f_col := EvoWorldCoords.resolve_deme_color(state, owner_deme)
					top_col = f_col if is_urban else f_col.lerp(biome_base, 0.24)
					rim_col = f_col.lightened(0.26)
					rim_strength = 0.72 if is_urban else 0.48
					if highlighted_lineage_id != "":
						if owner_deme.lineage_id == highlighted_lineage_id:
							rim_col = GOLD_HIGHLIGHT
							rim_strength = 1.0
						else:
							top_col = top_col.lerp(LENS_UNCLAIMED_SLATE, 0.52)
							rim_strength *= 0.35
				else:
					top_col = LENS_UNCLAIMED_SLATE.lerp(biome_base, 0.24)

			_: # "biome"
				lens_blend = 0.0
				top_col = biome_base
				if owner_deme != null:
					var f_col := EvoWorldCoords.resolve_deme_color(state, owner_deme)
					rim_col = f_col
					rim_strength = 0.68 if is_urban else 0.36
					if highlighted_lineage_id != "" and owner_deme.lineage_id == highlighted_lineage_id:
						rim_col = GOLD_HIGHLIGHT
						rim_strength = 0.96

	var lin_top := top_col.srgb_to_linear()
	var lin_rim := rim_col.srgb_to_linear()
	img.set_pixel(idx, 0, Color(lin_top.r, lin_top.g, lin_top.b, lens_blend))
	img.set_pixel(idx, 1, Color(lin_rim.r, lin_rim.g, lin_rim.b, rim_strength))
	img.set_pixel(idx, 2, Color(k_ratio, land_use_code, ruins_code, 1.0))


static func _food_heatmap_color(ratio: float) -> Color:
	var scarce: Color = EvoVisualPalette.LENS_COLORS["food_scarce"]
	var moderate: Color = EvoVisualPalette.LENS_COLORS["food_moderate"]
	var rich: Color = EvoVisualPalette.LENS_COLORS["food_rich"]
	var abundant: Color = EvoVisualPalette.LENS_COLORS["food_abundant"]
	if ratio < 0.35:
		return scarce.lerp(moderate, ratio / 0.35)
	if ratio < 0.72:
		return moderate.lerp(rich, (ratio - 0.35) / 0.37)
	return rich.lerp(abundant, (ratio - 0.72) / 0.28)


static func _health_lens_color(deme: EvoTypes.Deme, is_urban: bool) -> Dictionary:
	var healthy: Color = EvoVisualPalette.LENS_COLORS["health_healthy"]
	var susceptible: Color = EvoVisualPalette.LENS_COLORS["health_susceptible"]
	var risk: Color = EvoVisualPalette.LENS_COLORS["health_risk"]
	var epidemic: Color = EvoVisualPalette.LENS_COLORS["health_epidemic"]
	var immune: Color = EvoVisualPalette.LENS_COLORS["health_immune"]
	var fill: Color
	var rim: Color
	var rim_s: float
	if deme.infection_turns > 0:
		fill = epidemic
		rim = epidemic.lightened(0.35)
		rim_s = 0.95
	elif deme.immunity_turns > 0:
		fill = immune
		rim = immune.lightened(0.35)
		rim_s = 0.78
	elif deme.salubrity < SALUBRITY_RISK_THRESHOLD:
		fill = risk.lerp(susceptible, clampf(deme.salubrity / SALUBRITY_RISK_THRESHOLD, 0.0, 1.0))
		rim = risk.lightened(0.35)
		rim_s = 0.80
	elif deme.salubrity < SALUBRITY_HEALTHY_THRESHOLD:
		fill = susceptible.lerp(healthy, (deme.salubrity - SALUBRITY_RISK_THRESHOLD) / (SALUBRITY_HEALTHY_THRESHOLD - SALUBRITY_RISK_THRESHOLD))
		rim = susceptible.lightened(0.35)
		rim_s = 0.58
	else:
		fill = healthy.lerp(immune, clampf((deme.salubrity - SALUBRITY_HEALTHY_THRESHOLD) / (1.0 - SALUBRITY_HEALTHY_THRESHOLD), 0.0, 1.0))
		rim = healthy.lightened(0.35)
		rim_s = 0.62
	if not is_urban:
		fill = fill.lerp(LENS_HEALTH_IDLE, 0.28)
		rim_s *= 0.65
	return {"fill": fill, "rim": rim, "rim_strength": rim_s}


static func _diplomacy_lens_color(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	is_urban: bool,
	ref_deme_id: String,
	trade_partners: Dictionary
) -> Dictionary:
	if ref_deme_id == "":
		var f_col := EvoWorldCoords.resolve_deme_color(state, deme)
		var soft := f_col.lerp(LENS_UNCLAIMED_SLATE, 0.35 if is_urban else 0.55)
		return {"fill": soft, "rim": f_col.lightened(0.15), "rim_strength": 0.55 if is_urban else 0.32}

	var fill := Color("#64748B")
	var rim := Color("#94A3B8")
	var rim_s: float = 0.38

	if deme.id == ref_deme_id:
		fill = GOLD_HIGHLIGHT
		rim = Color("#FFF0BE")
		rim_s = 0.96
	else:
		var ref_deme: EvoTypes.Deme = state.demes[ref_deme_id]
		var pk := EvoRelationsStore.make_pair_key(ref_deme_id, deme.id)
		var rel: EvoTypes.Relation = state.relations[pk] if state.relations.has(pk) else null
		var in_siege := deme.besieged_by_id == ref_deme_id or ref_deme.besieged_by_id == deme.id
		if in_siege or (rel != null and rel.feud_turns > 0):
			fill = EvoVisualPalette.LENS_COLORS["diplomacy_feud"]
			rim = fill.lightened(0.32)
			rim_s = 0.90
		elif rel != null and (rel.vassal_of == ref_deme_id or rel.vassal_of == deme.id):
			fill = EvoVisualPalette.LENS_COLORS["diplomacy_vassal"]
			rim = fill.lightened(0.32)
			rim_s = 0.84
		elif rel != null and rel.pact_turns > 0:
			fill = EvoVisualPalette.LENS_COLORS["diplomacy_ally"]
			rim = fill.lightened(0.32)
			rim_s = 0.84
		elif trade_partners.has(deme.id) or (rel != null and rel.trade_count > 0):
			fill = EvoVisualPalette.LENS_COLORS["diplomacy_trade"]
			rim = fill.lightened(0.32)
			rim_s = 0.78
		elif rel != null and rel.truce_turns > 0:
			fill = EvoVisualPalette.LENS_COLORS["diplomacy_truce"]
			rim = fill.lightened(0.32)
			rim_s = 0.68
		elif rel != null and rel.trust >= 0.25:
			fill = (EvoVisualPalette.LENS_COLORS["diplomacy_ally"] as Color).lightened(0.22)
			rim = fill.lightened(0.25)
			rim_s = 0.58
		elif rel != null and rel.trust <= -0.25:
			fill = EvoVisualPalette.get_interaction_color("raid")
			rim = fill.lightened(0.32)
			rim_s = 0.65

	if not is_urban:
		fill = fill.lerp(LENS_UNCLAIMED_SLATE, 0.24)
		rim_s *= 0.68
	return {"fill": fill, "rim": rim, "rim_strength": rim_s}


static func _resolve_diplomacy_ref_deme(
	state: EvoTypes.WorldState,
	selected_hex_id: String,
	selected_deme_id: String
) -> String:
	if selected_deme_id != "" and state.demes.has(selected_deme_id):
		return selected_deme_id
	if selected_hex_id != "" and state.cells.has(selected_hex_id):
		var c: EvoTypes.HexCell = state.cells[selected_hex_id]
		if not c.deme_ids.is_empty() and state.demes.has(c.deme_ids[0]):
			return c.deme_ids[0]
	return ""
