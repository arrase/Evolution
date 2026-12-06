class_name EvoPropFloraRenderer
extends RefCounted

const STATUS_COLORS: Dictionary = {
	"thriving": Color("#34d399"),
	"stable": Color("#38bdf8"),
	"declining": Color("#f59e0b"),
	"struggling": Color("#fbbf24"),
	"starving": Color("#fb7185")
}

const NON_SWAYING_SPRITES := EvoFloraPropLayout.NON_SWAYING_SPRITES
const BIOME_FLORA_PALETTES := EvoFloraPropLayout.BIOME_FLORA_PALETTES
const DEFAULT_FLORA_PALETTE := EvoFloraPropLayout.DEFAULT_FLORA_PALETTE
const VILLAGER_POSES: Array[String] = ["villager_idle", "villager_walk1", "villager_walk2"]
const TRAVELER_ROAD_KINDS: Array[String] = ["collab", "bridge", "pact", "tribute", "merge", "rural_farm"]


class Prop:
	var hex_id: String = ""
	var world_xy: Vector2
	var top_z: float
	var screen_offset: Vector2
	var anchor_offset: Vector2
	var y: float
	var texture: Texture2D
	var tunic_texture: Texture2D = null
	var tunic_color: Color = Color.WHITE
	var rect: Rect2
	var modulate: Color
	var trim_color: Color = Color.TRANSPARENT
	var sways: bool = false
	var sway_phase: float = 0.0

	func _init(p_texture: Texture2D, scale: float, anchor_y: float, p_modulate: Color) -> void:
		texture = p_texture
		var tex_sz := p_texture.get_size()
		var dpi_norm: float = 0.32 if tex_sz.x <= 64.0 else 0.24
		var size := tex_sz * (scale * dpi_norm)
		anchor_offset = Vector2(size.x * 0.5, size.y * anchor_y)
		rect = Rect2(Vector2.ZERO, size)
		modulate = p_modulate

	func set_foot(foot: Vector2) -> void:
		rect.position = foot - anchor_offset
		y = foot.y

	func project(ground: Transform2D, lift: float) -> void:
		set_foot(ground * world_xy + Vector2(0.0, -top_z * lift) + screen_offset)


static func resolve_deme_strategy_color(world_state: EvoTypes.WorldState, deme: EvoTypes.Deme) -> Color:
	var fallback := Color.from_string(deme.color, Color(0.88, 0.48, 0.37))
	if world_state != null and world_state.strategies_catalog.has(deme.strategy_id):
		var strategy: EvoTypes.StrategyDef = world_state.strategies_catalog[deme.strategy_id]
		return Color.from_string(strategy.color, fallback)
	return fallback


static func get_villager_textures_for_color(r: Node2D, tunic_col: Color) -> Array[ImageTexture]:
	var hex_key := tunic_col.to_html(false)
	if r._villager_tex_sets.has(hex_key):
		return r._villager_tex_sets[hex_key]
	var tex_set: Array[ImageTexture] = [
		EvoPixelArtGen.get_villager_texture(VILLAGER_POSES[0], tunic_col),
		EvoPixelArtGen.get_villager_texture(VILLAGER_POSES[1], tunic_col),
		EvoPixelArtGen.get_villager_texture(VILLAGER_POSES[2], tunic_col)
	]
	r._villager_tex_sets[hex_key] = tex_set
	return tex_set


static func resolve_architecture_style(deme: EvoTypes.Deme) -> String:
	match deme.strategy_id:
		"strat-war":
			return "war"
		"strat-trade":
			return "trade"
		"strat-cooperation":
			return "cooperation"
		"strat-expansion":
			return "expansion"
		"strat-innovation":
			return "innovation"
	var martial := float(deme.ethos.get("martial", 0.0))
	var mercantile := float(deme.ethos.get("mercantile", 0.0))
	var communal := float(deme.ethos.get("communal", 0.0))
	if martial >= mercantile and martial >= communal and martial > 0.15:
		return "war"
	if mercantile >= communal and mercantile > 0.15:
		return "trade"
	return "cooperation"


static func _style_from_inputs(strategy_id: String, archetype: String) -> String:
	match strategy_id:
		"war", "strat-war":
			return "war"
		"trade", "strat-trade":
			return "trade"
		"cooperation", "strat-cooperation":
			return "cooperation"
		"expansion", "strat-expansion":
			return "expansion"
		"innovation", "strat-innovation":
			return "innovation"
	if archetype in ["war", "raid", "dispute", "betrayal"]:
		return "war"
	if archetype in ["exchange"]:
		return "trade"
	if archetype in ["migrate"]:
		return "expansion"
	if archetype in ["innovate"]:
		return "innovation"
	return "cooperation"


static func collect_villages(r: Node2D) -> Array[Dictionary]:
	var villages: Array[Dictionary] = []
	r._village_by_deme_id.clear()
	r._rural_cell_ids.clear()
	var state: EvoTypes.WorldState = r.world_state
	var geo_by_deme := build_geopolitics_by_deme(state)
	var hex_list: Array = r._sorted_hex_ids if not r._sorted_hex_ids.is_empty() else state.cells.keys()
	for hex_id in hex_list:
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if r._is_water(cell):
			continue
		if cell.deme_ids.is_empty():
			if (cell.land_use in ["crops", "pasture"]) and cell.owner_deme_id != "":
				r._rural_cell_ids.append(hex_id)
			continue
		var deme_id: String = cell.deme_ids[0]
		if not state.demes.has(deme_id):
			continue
		var deme: EvoTypes.Deme = state.demes[deme_id]
		var world_xy := HexMath.axial_to_world(cell.q, cell.r)
		var top_z: float = r._get_cell_top_z(cell)
		var v_world := world_xy
		var is_dimmed: bool = r.highlighted_lineage_id != "" and deme.lineage_id != r.highlighted_lineage_id
		var tier := deme.get_village_tier()
		var strat_vis := EvoWorldOverlayRenderer._resolve_deme_strategy_visuals(state, deme, r.lang)
		var strat_color: Color = strat_vis["color"]

		var v_pos: Vector2 = r._project(v_world, top_z)
		var vital_status := deme.get_vital_status()
		var status_col: Color = STATUS_COLORS[vital_status] if STATUS_COLORS.has(vital_status) else Color("#38bdf8")
		var geo: Dictionary = geo_by_deme.get(deme.id, {})
		var arch_style := resolve_architecture_style(deme)

		var v_entry := {
			"deme": deme,
			"deme_id": deme.id,
			"hex_id": hex_id,
			"is_capital": (hex_id == deme.hex_id),
			"posture": deme.defense_posture,
			"world_xy": v_world,
			"top_z": top_z,
			"pos": v_pos,
			"modulate": Color(1, 1, 1, 0.42) if is_dimmed else Color.WHITE,
			"is_dimmed": is_dimmed,
			"tier": tier,
			"archetype": get_deme_dominant_archetype(r, deme),
			"arch_style": arch_style,
			"has_pact": geo["has_pact"],
			"in_war": geo["in_war"],
			"in_raid": geo["in_raid"],
			"in_betrayal": geo["in_betrayal"],
			"in_tribute": geo["in_tribute"],
			"in_siege": bool(geo["in_siege"]) or deme.under_siege_turns > 0,
			"geo_icons": geo["geo_icons"],
			"status_col": status_col,
			"strat_color": strat_color,
			"strat_visuals": strat_vis,
			"villager_count": clampi(1 + tier, 2, 4),
			"hit_rect": Rect2(v_pos - Vector2(104, 92), Vector2(208, 168))
		}
		villages.append(v_entry)
		if hex_id == deme.hex_id:
			r._village_by_deme_id[deme.id] = v_entry
	return villages


static func get_village_building_layout(
	tier: int,
	has_culture: bool,
	cultural_count: int,
	archetype: String,
	strategy_id: String = ""
) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var style := _style_from_inputs(strategy_id, archetype)

	match tier:
		1:
			var center_t1 := "tent"
			match style:
				"war":
					center_t1 = "watchtower"
				"trade":
					center_t1 = "market"
				"cooperation":
					center_t1 = "temple_totem"
				"expansion":
					center_t1 = "longhouse"
				"innovation":
					center_t1 = "totem_innov"
			items.append({"sprite": "tent", "offset": Vector2(-68.0, -14.0), "scale": 2.15})
			items.append({"sprite": center_t1, "offset": Vector2(0.0, -48.0), "scale": 2.20})
			items.append({"sprite": "tent", "offset": Vector2(68.0, -14.0), "scale": 2.15})
		2:
			var center_t2 := "longhouse"
			var left_t2 := "granary"
			var front_t2 := "hut"
			match style:
				"war":
					center_t2 = "watchtower"
					left_t2 = "longhouse"
					front_t2 = "hut"
				"trade":
					center_t2 = "market"
					left_t2 = "granary"
					front_t2 = "house_clay"
				"cooperation":
					center_t2 = "hall"
					left_t2 = "temple"
					front_t2 = "house_clay"
				"expansion":
					center_t2 = "longhouse"
					left_t2 = "granary"
					front_t2 = "tent"
				"innovation":
					center_t2 = "watchtower"
					left_t2 = "temple"
					front_t2 = "house_clay"
			items.append({"sprite": center_t2, "offset": Vector2(0.0, -46.0), "scale": 2.25})
			items.append({"sprite": left_t2, "offset": Vector2(-82.0, -18.0), "scale": 2.12})
			items.append({"sprite": "house_clay" if has_culture else "hut", "offset": Vector2(82.0, -18.0), "scale": 2.14})
			items.append({"sprite": front_t2, "offset": Vector2(-58.0, 30.0), "scale": 2.08})
		3:
			var main_t3 := "hall"
			var civic_t3 := "temple" if has_culture else "windmill"
			var right_t3 := "house"
			match style:
				"war":
					main_t3 = "citadel"
					civic_t3 = "watchtower"
					right_t3 = "longhouse"
				"trade":
					main_t3 = "market"
					civic_t3 = "granary"
					right_t3 = "hall"
				"cooperation":
					main_t3 = "hall"
					civic_t3 = "temple"
					right_t3 = "house"
				"expansion":
					main_t3 = "longhouse"
					civic_t3 = "granary"
					right_t3 = "windmill"
				"innovation":
					main_t3 = "temple"
					civic_t3 = "watchtower"
					right_t3 = "hall"
			items.append({"sprite": main_t3, "offset": Vector2(0.0, -46.0), "scale": 2.30})
			items.append({"sprite": civic_t3, "offset": Vector2(-84.0, -20.0), "scale": 2.18})
			items.append({"sprite": right_t3, "offset": Vector2(84.0, -20.0), "scale": 2.14})
			items.append({"sprite": "house", "offset": Vector2(-64.0, 30.0), "scale": 2.10})
			items.append({"sprite": "house", "offset": Vector2(64.0, 30.0), "scale": 2.10})
		_:
			var monument := "cathedral"
			var rear_top := "tower"
			var left_t4 := "hall"
			var right_t4 := "market"
			match style:
				"war":
					monument = "citadel"
					rear_top = "watchtower"
					left_t4 = "watchtower"
					right_t4 = "hall"
				"trade":
					monument = "hall"
					rear_top = "windmill"
					left_t4 = "market"
					right_t4 = "granary"
				"cooperation":
					monument = "cathedral"
					rear_top = "temple"
					left_t4 = "hall"
					right_t4 = "market"
				"expansion":
					monument = "hall"
					rear_top = "watchtower"
					left_t4 = "longhouse"
					right_t4 = "granary"
				"innovation":
					monument = "cathedral" if (has_culture or cultural_count > 0) else "temple"
					rear_top = "watchtower"
					left_t4 = "temple"
					right_t4 = "hall"
			items.append({"sprite": monument, "offset": Vector2(0.0, -18.0), "scale": 2.38})
			items.append({"sprite": rear_top, "offset": Vector2(0.0, -76.0), "scale": 2.18})
			items.append({"sprite": left_t4, "offset": Vector2(-92.0, -26.0), "scale": 2.18})
			items.append({"sprite": right_t4, "offset": Vector2(92.0, -26.0), "scale": 2.16})
			items.append({"sprite": "house", "offset": Vector2(-74.0, 30.0), "scale": 2.10})
			items.append({"sprite": "granary" if style in ["trade", "expansion"] else "house", "offset": Vector2(74.0, 30.0), "scale": 2.10})

	return items


static func draw_village_plaza(r: Node2D, village: Dictionary) -> void:
	var v_pos: Vector2 = village["pos"]
	var ci: Node2D = r._network_layer
	var deme: EvoTypes.Deme = village["deme"]
	var modulate_col: Color = village["modulate"]
	var status_col: Color = village["status_col"]
	var plaza_center: Vector2 = v_pos + Vector2(0, 8.0)
	var strat_color: Color = village["strat_color"]
	var strat_hi := strat_color.lightened(0.25)

	EvoWorldOverlayRenderer.draw_ellipse_filled(ci, v_pos + Vector2(0, -4.0), 124.0, 72.0, Color(0.36, 0.25, 0.16, 0.30) * modulate_col)
	var eff_tier: int = deme.get_village_tier()
	var layout := get_village_building_layout(
		eff_tier,
		not deme.cultural_trait_ids.is_empty(),
		deme.cultural_trait_ids.size(),
		str(village["archetype"]),
		str(village["arch_style"])
	)
	for b_item in layout:
		var b_foot: Vector2 = v_pos + (b_item["offset"] as Vector2)
		EvoWorldOverlayRenderer.draw_ellipse_filled(ci, b_foot + Vector2(0, -2.5), 26.0, 14.5, Color("#7c5c3b") * modulate_col)
		EvoWorldOverlayRenderer.draw_ellipse_filled(ci, b_foot + Vector2(0, -2.5), 21.5, 11.5, Color("#cbb082") * modulate_col)

	var is_merged: bool = deme.merged_count > 0 or deme.is_multi_hex()
	var plinth_r := 54.0 if is_merged else 48.0
	var rim_r := plinth_r + 5.0
	EvoWorldOverlayRenderer.draw_ellipse_filled(ci, plaza_center, rim_r, rim_r * 0.58, Color("#5c4028") * modulate_col)
	EvoWorldOverlayRenderer.draw_ellipse_filled(ci, plaza_center, plinth_r, plinth_r * 0.58, Color("#c2a378") * modulate_col)
	EvoWorldOverlayRenderer.draw_ellipse_filled(ci, plaza_center, plinth_r * 0.74, plinth_r * 0.74 * 0.58, Color("#d9be96") * modulate_col)
	if is_merged:
		EvoWorldOverlayRenderer.draw_ellipse_outline(
			ci,
			plaza_center,
			plinth_r * 0.64,
			plinth_r * 0.64 * 0.58,
			Color("#fbbf24") * modulate_col,
			2.4
		)

	var mosaic_outer_r := plinth_r * 0.52
	var mosaic_inner_r := plinth_r * 0.36
	EvoWorldOverlayRenderer.draw_ellipse_filled(
		ci,
		plaza_center,
		mosaic_outer_r,
		mosaic_outer_r * 0.58,
		strat_color.darkened(0.22) * modulate_col
	)
	EvoWorldOverlayRenderer.draw_ellipse_filled(
		ci,
		plaza_center,
		mosaic_inner_r,
		mosaic_inner_r * 0.58,
		strat_color * modulate_col
	)
	EvoWorldOverlayRenderer.draw_ellipse_outline(
		ci,
		plaza_center,
		mosaic_outer_r,
		mosaic_outer_r * 0.58,
		strat_hi * modulate_col,
		2.2
	)
	EvoWorldOverlayRenderer.draw_ellipse_filled(
		ci,
		plaza_center,
		plinth_r * 0.14,
		plinth_r * 0.14 * 0.58,
		Color("#fef3c7") * modulate_col
	)

	for c_i in range(14):
		var c_ang := TAU * float(c_i) / 14.0
		var c_pt := plaza_center + Vector2(cos(c_ang) * plinth_r * 0.84, sin(c_ang) * plinth_r * 0.48)
		ci.draw_circle(c_pt, 4.0, (strat_color.darkened(0.15) if c_i % 2 == 0 else Color("#a38358")) * modulate_col)

	var ring_r := plinth_r + 4.8
	EvoWorldOverlayRenderer.draw_ellipse_outline(ci, plaza_center, ring_r, ring_r * 0.58, status_col * modulate_col, 3.2)


static func draw_village_banners(r: Node2D) -> void:
	var ci: Node2D = r._anim_layer
	var vis_rect: Rect2 = r._visible_world_rect
	var anim_time: float = r._anim_time
	for village in r._villages:
		var v_pos: Vector2 = village["pos"]
		if not vis_rect.has_point(v_pos):
			continue
		var deme: EvoTypes.Deme = village["deme"]
		var mod_col: Color = village["modulate"]
		var strat_color: Color = village["strat_color"]
		var strat_hi := strat_color.lightened(0.28)
		var is_merged: bool = deme.merged_count > 0 or deme.is_multi_hex()

		var pole_base := v_pos + Vector2(-46.0, -34.0)
		var pole_top := pole_base + Vector2(0.0, -56.0)
		ci.draw_circle(pole_base + Vector2(2.5, 2.0), 4.6, Color(0.0, 0.0, 0.0, 0.30) * mod_col)
		ci.draw_line(pole_base, pole_top, Color("#23150c") * mod_col, 5.4)
		ci.draw_line(pole_base, pole_top, Color("#6b3b1e") * mod_col, 3.4)
		ci.draw_line(pole_base + Vector2(-0.8, 0.0), pole_top + Vector2(-0.8, 0.0), Color("#a86b3e") * mod_col, 1.3)
		ci.draw_circle(pole_top, 4.0, Color("#23150c") * mod_col)
		ci.draw_circle(pole_top, 2.8, Color("#fbbf24") * mod_col)

		var wave := sin(anim_time * 4.4 + v_pos.x * 0.04) * 2.8
		var flag_pts := PackedVector2Array([
			pole_top + Vector2(1.5, 2.0),
			pole_top + Vector2(34.0, 5.5 + wave),
			pole_top + Vector2(26.0, 10.5 + wave * 0.7),
			pole_top + Vector2(34.0, 15.5 + wave * 0.9),
			pole_top + Vector2(1.5, 19.0)
		])
		ci.draw_colored_polygon(flag_pts, strat_color * mod_col)
		var hi_pts := PackedVector2Array([
			pole_top + Vector2(1.5, 2.0),
			pole_top + Vector2(24.0, 5.0 + wave * 0.75),
			pole_top + Vector2(1.5, 9.0)
		])
		ci.draw_colored_polygon(hi_pts, strat_hi * mod_col)
		var outline := flag_pts.duplicate()
		outline.append(flag_pts[0])
		ci.draw_polyline(outline, Color("#23150c") * mod_col, 1.8)

		if is_merged:
			var sec_col := Color(deme.secondary_color) if deme.secondary_color != "" else Color("#fbbf24")
			var sec_pts := PackedVector2Array([
				pole_top + Vector2(1.5, 21.0),
				pole_top + Vector2(24.0, 24.5 - wave * 0.7),
				pole_top + Vector2(1.5, 31.0)
			])
			ci.draw_colored_polygon(sec_pts, sec_col * mod_col)
			var sec_out := sec_pts.duplicate()
			sec_out.append(sec_pts[0])
			ci.draw_polyline(sec_out, Color("#23150c") * mod_col, 1.5)


static func compute_cell_flora_key(r: Node2D, cell: EvoTypes.HexCell, top_z: float) -> Array:
	return EvoFloraPropLayout.compute_cell_flora_key(r, cell, top_z)


static func collect_static_props(r: Node2D) -> Array[Prop]:
	return EvoFloraPropLayout.collect_static_props(r)


static func get_cell_road_corridors_local(
	r: Node2D,
	cell: EvoTypes.HexCell,
	village_local_centers: Array[Vector2]
) -> Array[Dictionary]:
	return EvoFloraPropLayout.get_cell_road_corridors_local(r, cell, village_local_centers)


static func collect_cell_flora_props(
	r: Node2D,
	cell: EvoTypes.HexCell,
	world_xy: Vector2,
	top_z: float,
	props: Array[Prop]
) -> void:
	EvoFloraPropLayout.collect_cell_flora_props(r, cell, world_xy, top_z, props)


static func collect_village_building_props(
	state: EvoTypes.WorldState,
	village: Dictionary,
	props: Array[Prop]
) -> void:
	var deme: EvoTypes.Deme = village["deme"]
	var cell: EvoTypes.HexCell = state.cells[str(village["hex_id"])]
	var v_pos: Vector2 = village["pos"]
	var m: Color = village["modulate"]
	var eff_tier: int = deme.get_village_tier()
	var c_count := deme.cultural_trait_ids.size()
	var arch := str(village["archetype"])
	var arch_style := str(village["arch_style"])
	var flags: int = 32 if bool(village.get("in_siege", false)) else 0
	var vp_key: Array = [
		eff_tier,
		c_count,
		arch_style,
		flags,
		deme.defense_tier,
		deme.merged_count,
		deme.is_multi_hex(),
		snappedf(deme.salubrity, 0.05),
		m,
		v_pos
	]
	if cell.has_meta("_vp_key") and (cell.get_meta("_vp_key") as Array) == vp_key:
		props.append_array(cell.get_meta("_vp_val") as Array[Prop])
		return

	var v_props: Array[Prop] = []
	var v_world: Vector2 = village["world_xy"]
	var top_z: float = village["top_z"]
	var layout := get_village_building_layout(eff_tier, c_count > 0, c_count, arch, arch_style)
	for b_item in layout:
		var off: Vector2 = b_item["offset"]
		var p := world_prop(str(b_item["sprite"]), v_world, top_z, off, float(b_item["scale"]), m)
		p.set_foot(v_pos + off)
		v_props.append(p)
	_draw_settlement_props(village, v_props)
	cell.set_meta("_vp_key", vp_key)
	cell.set_meta("_vp_val", v_props)
	props.append_array(v_props)


static func _draw_settlement_props(village: Dictionary, props: Array[Prop]) -> void:
	var v_world: Vector2 = village["world_xy"]
	var v_pos: Vector2 = village["pos"]
	var top_z: float = village["top_z"]
	var m: Color = village["modulate"]
	var deme: EvoTypes.Deme = village["deme"]
	var arch_style := str(village["arch_style"])

	match arch_style:
		"war":
			var b_off := Vector2(-74.0, 44.0)
			var bp := world_prop("prop_war_banner", v_world, top_z, b_off, 1.85, m)
			bp.set_foot(v_pos + b_off)
			props.append(bp)
			var s_off := Vector2(74.0, 46.0)
			var sp := world_prop("barricade_spikes", v_world, top_z, s_off, 1.70, m)
			sp.set_foot(v_pos + s_off)
			props.append(sp)
		"trade":
			var c_off := Vector2(74.0, 44.0)
			var cp := world_prop("trader_cart", v_world, top_z, c_off, 1.85, m)
			cp.set_foot(v_pos + c_off)
			props.append(cp)
		"cooperation":
			var u_sprite := "prop_unity_monument" if (deme.merged_count > 0 or int(village["tier"]) >= 3) else "totem_coop"
			var u_off := Vector2(74.0, 44.0)
			var up := world_prop(u_sprite, v_world, top_z, u_off, 1.85, m)
			up.set_foot(v_pos + u_off)
			props.append(up)
		"expansion":
			var w_off := Vector2(74.0, 44.0)
			var wp := world_prop("covered_wagon", v_world, top_z, w_off, 1.85, m)
			wp.set_foot(v_pos + w_off)
			props.append(wp)
		"innovation":
			var i_off := Vector2(74.0, 44.0)
			var ip := world_prop("totem_innov", v_world, top_z, i_off, 1.85, m)
			ip.set_foot(v_pos + i_off)
			props.append(ip)

	if bool(village.get("in_siege", false)):
		var off := Vector2(-96.0, 62.0)
		var p := world_prop("prop_siege_engine", v_world, top_z, off, 2.15, m)
		p.set_foot(v_pos + off)
		props.append(p)


static func build_geopolitics_by_deme(state: EvoTypes.WorldState) -> Dictionary:
	var geo_by_deme: Dictionary = {}
	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		var empty_icons: Array[String] = []
		geo_by_deme[did] = {
			"has_pact": false,
			"has_vendetta": false,
			"in_war": false,
			"in_raid": false,
			"in_betrayal": false,
			"in_tribute": false,
			"in_siege": false,
			"in_merge": d.merged_count > 0 or d.is_multi_hex(),
			"geo_icons": empty_icons
		}
	for pk_var in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk_var]
		if rel.pact_turns > 0 or rel.feud_turns > 0:
			var pk := str(pk_var)
			var parts := pk.split("__")
			if parts.size() == 2 and geo_by_deme.has(parts[0]) and geo_by_deme.has(parts[1]):
				if rel.pact_turns > 0:
					geo_by_deme[parts[0]]["has_pact"] = true
					geo_by_deme[parts[1]]["has_pact"] = true
				if rel.feud_turns > 0:
					geo_by_deme[parts[0]]["has_vendetta"] = true
					geo_by_deme[parts[1]]["has_vendetta"] = true
	for flow in state.active_flows:
		var ft := flow.flow_type
		if ft == "union":
			ft = "merge"
		if not ft in ["war", "raid", "betrayal", "pact", "tribute", "siege", "merge"]:
			continue
		var flag_key := "has_pact" if ft == "pact" else ("in_" + ft)
		if flow.from_deme_id != "" or flow.to_deme_id != "":
			if geo_by_deme.has(flow.from_deme_id):
				geo_by_deme[flow.from_deme_id][flag_key] = true
			if geo_by_deme.has(flow.to_deme_id):
				geo_by_deme[flow.to_deme_id][flag_key] = true
		else:
			if state.cells.has(flow.from_hex_id):
				for did in (state.cells[flow.from_hex_id] as EvoTypes.HexCell).deme_ids:
					if geo_by_deme.has(did):
						geo_by_deme[did][flag_key] = true
			if state.cells.has(flow.to_hex_id):
				for did in (state.cells[flow.to_hex_id] as EvoTypes.HexCell).deme_ids:
					if geo_by_deme.has(did):
						geo_by_deme[did][flag_key] = true
	for did in geo_by_deme.keys():
		var d: EvoTypes.Deme = state.demes[did]
		var entry: Dictionary = geo_by_deme[did]
		var icons: Array[String] = entry["geo_icons"]
		if bool(entry["in_siege"]):
			icons.append("siege")
		if bool(entry["in_war"]):
			icons.append("war")
		if d.infection_turns > 0:
			icons.append("epidemic")
		if d.get_vital_status() == "starving":
			icons.append("famine")
		if bool(entry["in_betrayal"]):
			icons.append("betrayal")
		if bool(entry["in_raid"]):
			icons.append("raid")
		if bool(entry["has_vendetta"]):
			icons.append("vendetta")
		if bool(entry["in_tribute"]):
			icons.append("tribute")
		if bool(entry["has_pact"]):
			icons.append("pact")
		if d.merged_count > 0 or d.is_multi_hex() or bool(entry["in_merge"]):
			icons.append("merge")
		if d.defense_tier > 0:
			icons.append("defense")
	return geo_by_deme


static func get_deme_dominant_archetype(r: Node2D, deme: EvoTypes.Deme) -> String:
	var ext_type := str(deme.chosen_action["type"])
	var action_type := ext_type if ext_type != "none" else deme.domestic_action
	var catalog: Dictionary = r.world_state.decisions_catalog
	if catalog.has(action_type):
		var dec: EvoTypes.DecisionDef = catalog[action_type]
		return dec.archetype
	return "forage"


static func draw_static_props(r: Node2D) -> void:
	var ci: Node2D = r._static_props_layer
	# Pass 1: single untextured batch for all static prop ground shadows.
	for prop: Prop in r._static_props:
		var foot := prop.rect.position + prop.anchor_offset
		var sh_rx := clampf(prop.rect.size.x * 0.27, 6.0, 26.0)
		var sh_ry := sh_rx * 0.50
		var sh_pos := foot + Vector2(sh_rx * 0.28, sh_ry * 0.22)
		EvoWorldOverlayRenderer.draw_ellipse_filled(
			ci,
			sh_pos,
			sh_rx,
			sh_ry,
			Color(0.06, 0.04, 0.02, 0.22 * prop.modulate.a)
		)

	# Pass 2: Y-sorted static prop textures interleaved with settlement front walls.
	var road_edges := EvoRoadWallDrawer.collect_settlement_road_edges(r)
	var front_walls: Array[Dictionary] = []
	for village in r._villages:
		var fy := EvoRoadWallDrawer.compute_village_front_wall_y(r, village)
		if fy < INF:
			front_walls.append({"y": fy, "village": village})
	front_walls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["y"]) < float(b["y"])
	)

	var w_idx := 0
	for prop: Prop in r._static_props:
		while w_idx < front_walls.size() and float(front_walls[w_idx]["y"]) < prop.y:
			EvoRoadWallDrawer.draw_village_wall_pass(
				r,
				front_walls[w_idx]["village"] as Dictionary,
				ci,
				true,
				road_edges
			)
			w_idx += 1
		ci.draw_texture_rect(prop.texture, prop.rect, false, prop.modulate)

	while w_idx < front_walls.size():
		EvoRoadWallDrawer.draw_village_wall_pass(
			r,
			front_walls[w_idx]["village"] as Dictionary,
			ci,
			true,
			road_edges
		)
		w_idx += 1


static func draw_props(r: Node2D) -> void:
	draw_animated_props(r)


static func draw_animated_props(r: Node2D) -> void:
	var ci: Node2D = r._anim_layer
	var moving := collect_moving_props(r)
	moving.sort_custom(func(a: Prop, b: Prop) -> bool: return a.y < b.y)

	# Pass 1: moving shadows and faction trim rings.
	for prop in moving:
		var foot := prop.rect.position + prop.anchor_offset
		var sh_rx := clampf(prop.rect.size.x * 0.27, 6.0, 26.0)
		var sh_ry := sh_rx * 0.50
		EvoWorldOverlayRenderer.draw_ellipse_filled(
			ci,
			foot + Vector2(sh_rx * 0.28, sh_ry * 0.22),
			sh_rx,
			sh_ry,
			Color(0.06, 0.04, 0.02, 0.22 * prop.modulate.a)
		)
		if prop.trim_color.a > 0.0:
			var ring_rx := clampf(prop.rect.size.x * 0.26, 6.5, 13.0)
			var ring_ry := ring_rx * 0.56
			var ring_center := foot + Vector2(0.0, 1.0)
			var fill_col := prop.trim_color
			fill_col.a *= 0.32
			EvoWorldOverlayRenderer.draw_ellipse_filled(ci, ring_center, ring_rx, ring_ry, fill_col)
			EvoWorldOverlayRenderer.draw_ellipse_outline(ci, ring_center, ring_rx, ring_ry, prop.trim_color, 1.8)

	# Pass 2: moving sprites (base + GPU-tinted tunic overlay for zero-hitch faction colors).
	for prop in moving:
		ci.draw_texture_rect(prop.texture, prop.rect, false, prop.modulate)
		if prop.tunic_texture != null:
			ci.draw_texture_rect(prop.tunic_texture, prop.rect, false, prop.tunic_color * prop.modulate)

	draw_village_banners(r)


static func acquire_moving_prop(
	r: Node2D,
	tex: Texture2D,
	foot: Vector2,
	scale_val: float,
	anchor_y_ratio: float,
	modulate_col: Color
) -> Prop:
	var prop: Prop
	if r._moving_prop_count < r._moving_prop_pool.size():
		prop = r._moving_prop_pool[r._moving_prop_count]
	else:
		prop = Prop.new(tex, scale_val, anchor_y_ratio, modulate_col)
		r._moving_prop_pool.append(prop)
	r._moving_prop_count += 1
	prop.texture = tex
	prop.tunic_texture = null
	prop.tunic_color = Color.WHITE
	var tex_sz := tex.get_size()
	var dpi_norm: float = 0.32 if tex_sz.x <= 64.0 else 0.24
	var sz: Vector2 = tex_sz * (scale_val * dpi_norm)
	prop.anchor_offset = Vector2(sz.x * 0.5, sz.y * anchor_y_ratio)
	prop.rect = Rect2(foot - prop.anchor_offset, sz)
	prop.y = foot.y
	prop.modulate = modulate_col
	prop.trim_color = Color.TRANSPARENT
	prop.sways = false
	return prop


static func acquire_villager_prop(
	r: Node2D,
	pose: String,
	foot: Vector2,
	scale_val: float,
	anchor_y_ratio: float,
	tunic_col: Color,
	modulate_col: Color = Color.WHITE
) -> Prop:
	var layers := EvoPixelArtGen.get_villager_tinted_layers(pose)
	var prop := acquire_moving_prop(r, layers["base"] as Texture2D, foot, scale_val, anchor_y_ratio, modulate_col)
	prop.tunic_texture = layers["tunic"] as Texture2D
	prop.tunic_color = tunic_col
	return prop


static func collect_moving_props(r: Node2D) -> Array[Prop]:
	r._moving_prop_count = 0
	var props: Array[Prop] = []
	var vis_rect: Rect2 = r._visible_world_rect
	var anim_time: float = r._anim_time
	var zoom_val: float = r._get_camera_zoom() if r.has_method("_get_camera_zoom") else (r.camera.zoom_level if r.camera != null else 1.0)
	var show_walkers := zoom_val >= 0.28

	for v_idx in range(r._villages.size()):
		var village: Dictionary = r._villages[v_idx]
		var v_pos: Vector2 = village["pos"]
		if not vis_rect.has_point(v_pos):
			continue
		var m: Color = village["modulate"]
		var tier := int(village["tier"])
		var fire_sprite := "tier1_campfire" if int(anim_time * 5.0) % 2 == 0 else "tier1_campfire_2"
		var fire_off := Vector2(0.0, 26.0) if tier >= 4 else Vector2(0.0, 6.0)
		var fire_scale := 2.25 if tier == 1 else 2.05
		props.append(acquire_moving_prop(r, EvoPixelArtGen.get_texture(fire_sprite), v_pos + fire_off, fire_scale, 0.78, m))

		if show_walkers:
			var strat_col: Color = village["strat_color"]
			var v_count := int(village.get("villager_count", 2))
			var plaza_center := v_pos + Vector2(0.0, 8.0)
			for u_i in range(v_count):
				var speed := 0.42 + float(u_i % 3) * 0.11
				var dir_sign := 1.0 if (u_i % 2 == 0) else -1.0
				var ang := anim_time * speed * dir_sign + float(v_idx) * 1.37 + float(u_i) * (TAU / float(maxi(1, v_count)))
				var rx := 34.0 + float(u_i % 2) * 16.0
				var ry := rx * 0.56
				var foot := plaza_center + Vector2(cos(ang) * rx, sin(ang) * ry)
				var step_frame := (int(anim_time * 5.0) + u_i) % 3
				var pose := "villager_work" if (u_i == 0 and step_frame == 0) else ("villager_walk1" if step_frame == 1 else "villager_walk2")
				props.append(acquire_villager_prop(r, pose, foot, 2.20, 0.88, strat_col, m))

	if not show_walkers:
		return props

	for r_idx in range(r._roads.size()):
		var road: Dictionary = r._roads[r_idx]
		if not bool(road.get("active_flow", false)) or not bool(road.get("show_traffic", true)):
			continue
		var p_a: Vector2 = road["p_a"]
		var p_b: Vector2 = road["p_b"]
		if not vis_rect.has_point(p_a) and not vis_rect.has_point(p_b):
			continue

		var ft := str(road.get("flow_type", ""))
		var f_col: Color = road.get("color", Color("#eab308"))
		var ring_col := f_col.lightened(0.18)

		match ft:
			"rural_farm":
				var raw_w := fposmod(anim_time * 0.24 + float(r_idx) * 0.37, 1.0)
				var w_foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.22, 0.80, raw_w), 1.0)
				props.append(acquire_moving_prop(r, EvoPixelArtGen.get_texture("covered_wagon"), w_foot, 1.85, 0.82, Color.WHITE))
				var raw_f := fposmod(raw_w + 0.45, 1.0)
				var f_foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.80, 0.22, raw_f), 1.0)
				var f_pose := "villager_work" if int(anim_time * 5.0 + float(r_idx)) % 2 == 0 else "villager_walk1"
				var f_prop := acquire_villager_prop(r, f_pose, f_foot, 2.45, 0.88, f_col)
				f_prop.trim_color = ring_col
				props.append(f_prop)

			"trade", "exchange", "cooperate", "pact":
				for u_i in range(2):
					var raw_t := fposmod(anim_time * 0.26 + float(r_idx) * 0.31 + float(u_i) * 0.48, 1.0)
					var t_val := lerpf(0.20, 0.80, raw_t) if u_i == 0 else lerpf(0.80, 0.20, raw_t)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, t_val, 1.0)
					var pose := "traveler" if (int(anim_time * 5.5) + u_i) % 2 == 0 else "villager_walk1"
					var u_prop := acquire_villager_prop(r, pose, foot, 2.48, 0.88, f_col)
					u_prop.trim_color = ring_col
					props.append(u_prop)

			"aid", "tribute", "vassal":
				for u_i in range(2):
					var raw_a := fposmod(anim_time * 0.30 + float(r_idx) * 0.29 + float(u_i) * 0.46, 1.0)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.18, 0.82, raw_a), 1.0)
					var pose := "traveler" if (int(anim_time * 5.5) + u_i) % 2 == 0 else "villager_work"
					var u_prop := acquire_villager_prop(r, pose, foot, 2.48, 0.88, f_col)
					u_prop.trim_color = ring_col
					props.append(u_prop)

			"union", "merge", "colonize", "migration":
				var c_sign := -1.0 if str(road.get("kind", "")) == "expedition" else 1.0
				for u_i in range(2):
					var raw_m := fposmod(anim_time * 0.32 + float(r_idx) * 0.27 + float(u_i) * 0.44, 1.0)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.18, 0.82, raw_m), c_sign)
					var pose := "traveler" if (int(anim_time * 6.0) + u_i) % 2 == 0 else "villager_walk2"
					var u_prop := acquire_villager_prop(r, pose, foot, 2.48, 0.88, f_col)
					u_prop.trim_color = ring_col
					props.append(u_prop)

			"war", "siege", "betrayal", "revolt":
				var diff := p_b - p_a
				var perp := Vector2(-diff.y, diff.x).normalized() if diff.length() > 0.01 else Vector2.UP
				for w_i in range(3):
					var raw_w := fposmod(anim_time * 0.38 + float(w_i) * 0.28, 1.0)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.14, 0.74, raw_w), 0.0) + perp * (float(w_i - 1) * 4.5)
					var pose := "raider" if (int(anim_time * 7.0) + w_i) % 2 == 0 else "villager_walk1"
					var w_prop := acquire_villager_prop(r, pose, foot, 2.50, 0.88, f_col)
					w_prop.trim_color = Color("#ef4444")
					props.append(w_prop)

			"raid":
				for r_i in range(2):
					var raw_r := fposmod(anim_time * 0.52 + float(r_i) * 0.48, 1.0)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, lerpf(0.18, 0.84, raw_r), 0.0)
					var pose := "raider" if (int(anim_time * 8.0) + r_i) % 2 == 0 else "villager_walk2"
					var r_prop := acquire_villager_prop(r, pose, foot, 2.50, 0.88, f_col)
					r_prop.trim_color = Color("#f97316")
					props.append(r_prop)

			"raid_repelled":
				for r_i in range(2):
					var raw_r := fposmod(anim_time * 0.52 + float(r_i) * 0.46, 1.0)
					var t_rep := lerpf(0.16, 0.72, raw_r / 0.55) if raw_r < 0.55 else lerpf(0.72, 0.20, (raw_r - 0.55) / 0.45)
					var foot := EvoRoadNetworkRenderer.sample_road_path(road, t_rep, 0.0)
					var pose := "raider" if raw_r < 0.55 else "villager_walk1"
					var r_prop := acquire_villager_prop(r, pose, foot, 2.50, 0.88, f_col)
					r_prop.trim_color = Color("#f97316")
					props.append(r_prop)

	return props


static func world_prop(
	sprite_name: String,
	world_xy: Vector2,
	top_z: float,
	screen_offset: Vector2,
	scale_val: float,
	modulate_col: Color
) -> Prop:
	var prop := Prop.new(EvoPixelArtGen.get_texture(sprite_name), scale_val, 0.78, modulate_col)
	prop.world_xy = world_xy
	prop.top_z = top_z
	prop.screen_offset = screen_offset
	return prop
