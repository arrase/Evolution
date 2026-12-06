class_name EvoInspectorEconomyTab
extends VBoxContainer

signal hex_jump_requested(hex_id: String, deme_id: String)
signal open_forge_requested()

const RURAL_CHIP_POOL_SIZE: int = 6
const TRAIT_POOL_SIZE: int = 16
const MAX_EMERGENT_BIO_TRAITS: int = 3

var rural_card: PanelContainer
var rural_quota_pill: EvoUiWidgets.StatusPill
var rural_chips: Array[Button] = []

var _habitat_card: PanelContainer
var _habitat_hdr_lbl: Label
var _biome_pill: EvoUiWidgets.StatusPill
var _hab_coords_lbl: Label
var _temp_k_lbl: Label
var _temp_v_lbl: Label
var _hum_k_lbl: Label
var _hum_v_lbl: Label
var _alt_k_lbl: Label
var _alt_v_lbl: Label
var _biomass_bar: Dictionary = {}
var _eco_health_bar: Dictionary = {}
var _land_use_row: HBoxContainer
var _land_use_k_lbl: Label
var _land_use_v_lbl: Label
var _ruins_pill: EvoUiWidgets.StatusPill
var _rural_hdr_lbl: Label
var _rural_yield_lbl: Label
var _rural_empty_lbl: Label
var _evo_card: PanelContainer
var _evo_hdr_lbl: Label
var _baldwin_bar: Dictionary = {}
var _innov_bar: Dictionary = {}
var _isol_bar: Dictionary = {}
var _traits_hdr_lbl: Label
var _traits_empty_lbl: Label
var _trait_badges: Array[Dictionary] = []
var _open_forge_btn: Button


func setup() -> void:
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	# 1. Habitat Hex Card
	var hab_bundle := EvoUiWidgets.make_inspector_card(self, 6)
	_habitat_card = hab_bundle["card"]
	var hab_vb: VBoxContainer = hab_bundle["vbox"]

	var hab_top := HBoxContainer.new()
	hab_top.add_theme_constant_override("separation", 6)
	hab_vb.add_child(hab_top)

	_habitat_hdr_lbl = Label.new()
	_habitat_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_habitat_hdr_lbl, "section")
	hab_top.add_child(_habitat_hdr_lbl)

	_hab_coords_lbl = Label.new()
	EvoUiStyle.style_label(_hab_coords_lbl, "mono")
	_hab_coords_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_hab_coords_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	hab_top.add_child(_hab_coords_lbl)

	var biome_row := HBoxContainer.new()
	biome_row.add_theme_constant_override("separation", 6)
	hab_vb.add_child(biome_row)

	_biome_pill = EvoUiWidgets.StatusPill.new()
	biome_row.add_child(_biome_pill)

	_ruins_pill = EvoUiWidgets.StatusPill.new()
	_ruins_pill.visible = false
	biome_row.add_child(_ruins_pill)

	var env_row := HBoxContainer.new()
	env_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_row.add_theme_constant_override("separation", 6)
	hab_vb.add_child(env_row)

	var t_tile := _make_mini_kpi(env_row)
	_temp_k_lbl = t_tile["key"]
	_temp_v_lbl = t_tile["val"]
	var h_tile := _make_mini_kpi(env_row)
	_hum_k_lbl = h_tile["key"]
	_hum_v_lbl = h_tile["val"]
	var a_tile := _make_mini_kpi(env_row)
	_alt_k_lbl = a_tile["key"]
	_alt_v_lbl = a_tile["val"]

	_biomass_bar = EvoUiWidgets.make_meter_bar(hab_vb, 7.0)
	_eco_health_bar = EvoUiWidgets.make_meter_bar(hab_vb, 7.0)

	var lu_row := EvoUiWidgets.make_kv_row("", "", EvoUiStyle.TEXT_PRIMARY, "body")
	_land_use_row = lu_row["row"]
	_land_use_k_lbl = lu_row["key"]
	_land_use_v_lbl = lu_row["val"]
	_land_use_k_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_land_use_v_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_land_use_row.visible = false
	hab_vb.add_child(_land_use_row)

	# 2. Rural Hinterland Card
	var rural_bundle := EvoUiWidgets.make_inspector_card(self, 6)
	rural_card = rural_bundle["card"]
	var rural_vb: VBoxContainer = rural_bundle["vbox"]

	var rural_top := HBoxContainer.new()
	rural_top.add_theme_constant_override("separation", 6)
	rural_vb.add_child(rural_top)

	_rural_hdr_lbl = Label.new()
	_rural_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_rural_hdr_lbl, "section")
	rural_top.add_child(_rural_hdr_lbl)

	rural_quota_pill = EvoUiWidgets.StatusPill.new()
	rural_top.add_child(rural_quota_pill)

	_rural_yield_lbl = Label.new()
	EvoUiStyle.style_label(_rural_yield_lbl, "mono")
	_rural_yield_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_rural_yield_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	rural_vb.add_child(_rural_yield_lbl)

	var rural_flow := HFlowContainer.new()
	rural_flow.add_theme_constant_override("h_separation", 5)
	rural_flow.add_theme_constant_override("v_separation", 5)
	rural_vb.add_child(rural_flow)

	for _i in range(RURAL_CHIP_POOL_SIZE):
		var chip := Button.new()
		chip.visible = false
		chip.custom_minimum_size = Vector2(0, 26)
		EvoUiStyle.style_button(chip, "secondary")
		chip.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		chip.pressed.connect(_on_rural_chip_pressed.bind(chip))
		rural_flow.add_child(chip)
		rural_chips.append(chip)

	_rural_empty_lbl = Label.new()
	_rural_empty_lbl.visible = false
	_rural_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_rural_empty_lbl, "muted")
	rural_vb.add_child(_rural_empty_lbl)

	# 3. Evolution & Traits Card
	var evo_bundle := EvoUiWidgets.make_inspector_card(self, 6)
	_evo_card = evo_bundle["card"]
	var evo_vb: VBoxContainer = evo_bundle["vbox"]

	_evo_hdr_lbl = Label.new()
	EvoUiStyle.style_label(_evo_hdr_lbl, "section")
	evo_vb.add_child(_evo_hdr_lbl)

	_baldwin_bar = EvoUiWidgets.make_meter_bar(evo_vb, 7.0)
	_innov_bar = EvoUiWidgets.make_meter_bar(evo_vb, 7.0)
	_isol_bar = EvoUiWidgets.make_meter_bar(evo_vb, 7.0)

	evo_vb.add_child(HSeparator.new())

	_traits_hdr_lbl = Label.new()
	EvoUiStyle.style_label(_traits_hdr_lbl, "section")
	evo_vb.add_child(_traits_hdr_lbl)

	_traits_empty_lbl = Label.new()
	_traits_empty_lbl.visible = false
	EvoUiStyle.style_label(_traits_empty_lbl, "muted")
	evo_vb.add_child(_traits_empty_lbl)

	var traits_flow := HFlowContainer.new()
	traits_flow.add_theme_constant_override("h_separation", 5)
	traits_flow.add_theme_constant_override("v_separation", 5)
	evo_vb.add_child(traits_flow)

	for _i in range(TRAIT_POOL_SIZE):
		var badge := PanelContainer.new()
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		traits_flow.add_child(badge)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
		lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		badge.add_child(lbl)
		_trait_badges.append({"panel": badge, "label": lbl, "col_hex": ""})

	_open_forge_btn = Button.new()
	_open_forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open_forge_btn.custom_minimum_size = Vector2(0, 32)
	EvoUiStyle.style_button(_open_forge_btn, "primary")
	_open_forge_btn.pressed.connect(open_forge_requested.emit)
	evo_vb.add_child(_open_forge_btn)


func update_chrome(lang: String) -> void:
	_habitat_hdr_lbl.text = EvoI18n.t(lang, "panel.habitat").to_upper()
	_temp_k_lbl.text = EvoI18n.t(lang, "panel.temperature").to_upper()
	_hum_k_lbl.text = EvoI18n.t(lang, "panel.humidity").to_upper()
	_alt_k_lbl.text = EvoI18n.t(lang, "panel.altitude").to_upper()
	_land_use_k_lbl.text = EvoUiStyle.tr_text(lang, "Uso del suelo", "Land use")
	_rural_hdr_lbl.text = EvoI18n.t(lang, "badge.rural_hinterland").to_upper()
	_evo_hdr_lbl.text = EvoI18n.t(lang, "panel.milestones").to_upper()
	_traits_hdr_lbl.text = EvoUiStyle.tr_text(lang, "RASGOS Y TRADICIONES", "TRAITS & TRADITIONS")
	_open_forge_btn.text = EvoI18n.t(lang, "ui.open_forge")


func refresh(
	state: EvoTypes.WorldState,
	has_deme: bool,
	selected_deme_id: String,
	has_cell: bool,
	selected_hex_id: String,
	lang: String
) -> void:
	var target_hex_id := selected_hex_id
	if not has_cell and has_deme:
		target_hex_id = (state.demes[selected_deme_id] as EvoTypes.Deme).hex_id
		has_cell = state.cells.has(target_hex_id)

	_habitat_card.visible = has_cell
	if has_cell:
		_refresh_habitat(state, state.cells[target_hex_id] as EvoTypes.HexCell, lang)

	rural_card.visible = has_deme
	_evo_card.visible = has_deme
	if not has_deme:
		return

	var d: EvoTypes.Deme = state.demes[selected_deme_id]
	_refresh_rural(state, d, lang)
	_refresh_evolution_and_traits(state, d, lang)


func _refresh_habitat(state: EvoTypes.WorldState, cell: EvoTypes.HexCell, lang: String) -> void:
	_hab_coords_lbl.text = "(%d, %d)" % [cell.q, cell.r]
	_biome_pill.set_status(EvoUiStyle.get_biome_label(cell.biome, lang), EvoUiStyle.get_biome_color(cell.biome), "", true)

	_ruins_pill.visible = cell.has_ruins
	if cell.has_ruins:
		var r_txt := EvoUiStyle.tr_text(lang, "Ruinas", "Ruins")
		if cell.ruin_turns > 0:
			r_txt += " (%dt)" % cell.ruin_turns
		_ruins_pill.set_status(r_txt, EvoUiStyle.STATUS_WARN, "", true)

	_temp_v_lbl.text = "%+.2f" % cell.temperature
	_hum_v_lbl.text = "%d%%" % int(round(cell.humidity * 100.0))
	_alt_v_lbl.text = "%.2f" % cell.altitude

	var r_pct := clampf(cell.current_resources / maxf(1.0, cell.carrying_capacity) * 100.0, 0.0, 100.0)
	EvoUiWidgets.update_meter_bar(_biomass_bar, EvoI18n.t(lang, "panel.food"), "%.0f / %.0f" % [cell.current_resources, cell.carrying_capacity], r_pct, EvoUiStyle.ACCENT_BRASS)

	var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
	var k_col := EvoUiStyle.STATUS_OK if k_ratio >= 0.85 else (EvoUiStyle.STATUS_WARN if k_ratio >= 0.60 else EvoUiStyle.STATUS_DANGER)
	EvoUiWidgets.update_meter_bar(_eco_health_bar, EvoI18n.t(lang, "panel.health"), "%.0f / %.0f (%d%%)" % [cell.carrying_capacity, cell.carrying_capacity_max, int(round(k_ratio * 100.0))], k_ratio * 100.0, k_col)

	if cell.land_use in ["crops", "pasture"] and cell.owner_deme_id != "":
		_land_use_row.visible = true
		var lu_lbl := EvoUiStyle.tr_text(lang, "Cultivos", "Crops") if cell.land_use == "crops" else EvoUiStyle.tr_text(lang, "Pastizales", "Pasture")
		var owner_nm := EvoHudInspectorFormatters.clean_deme_name(state.demes[cell.owner_deme_id]) if state.demes.has(cell.owner_deme_id) else cell.owner_deme_id
		_land_use_v_lbl.text = "%s · %s" % [lu_lbl, owner_nm]
	else:
		_land_use_row.visible = false


func _refresh_rural(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var rural := EvoHudInspectorFormatters.collect_rural_hinterland(state, d)
	var cells: Array[EvoTypes.HexCell] = rural["cells"]
	var quota: int = rural["quota"]
	var yield_est: float = rural["yield_est"]
	var q_col := EvoUiStyle.STATUS_OK if (quota > 0 and cells.size() >= quota) else (EvoUiStyle.ACCENT_BRASS if cells.size() > 0 else EvoUiStyle.TEXT_MUTED)
	rural_quota_pill.set_status("%d / %d" % [cells.size(), quota], q_col, "", false)
	_rural_yield_lbl.text = EvoUiStyle.tr_text(lang, "Rendimiento rural estimado: +%.0f / turno" % yield_est, "Estimated rural yield: +%.0f / turn" % yield_est)

	_rural_empty_lbl.visible = cells.is_empty()
	if cells.is_empty():
		_rural_empty_lbl.text = EvoUiStyle.tr_text(lang, "Sin tierras rurales reclamadas (requiere nivel Aldea II+).", "No claimed rural hinterland (requires Village tier II+).")

	for i in range(RURAL_CHIP_POOL_SIZE):
		var chip := rural_chips[i]
		if i < cells.size():
			var rc := cells[i]
			var kind_s := EvoUiStyle.tr_text(lang, "Cultivos", "Crops") if rc.land_use == "crops" else EvoUiStyle.tr_text(lang, "Pastizal", "Pasture")
			chip.visible = true
			chip.text = "%s (%s)" % [kind_s, rc.id]
			chip.tooltip_text = "%s · R %.0f / K %.0f" % [EvoUiStyle.get_biome_label(rc.biome, lang), rc.current_resources, rc.carrying_capacity]
			chip.set_meta("_hex_id", rc.id)
		else:
			chip.visible = false


func _refresh_evolution_and_traits(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var emergent_bio_count := 0
	for tid in d.biological_trait_ids:
		if state.traits_catalog.has(tid) and (state.traits_catalog[tid] as EvoTypes.TraitDef).origin == "emergent":
			emergent_bio_count += 1

	var baldwin_val_s := ""
	var baldwin_pct := 0.0
	if emergent_bio_count >= MAX_EMERGENT_BIO_TRAITS:
		baldwin_val_s = EvoUiStyle.tr_text(lang, "Máx (%d/%d)" % [emergent_bio_count, MAX_EMERGENT_BIO_TRAITS], "Max (%d/%d)" % [emergent_bio_count, MAX_EMERGENT_BIO_TRAITS])
		baldwin_pct = 100.0
	else:
		var max_baldwin := 0
		for b_k in d.baldwin_counters.keys():
			if str(b_k) == "forage":
				continue
			max_baldwin = maxi(max_baldwin, int(d.baldwin_counters[b_k]))
		var clamped_b := mini(max_baldwin, 8)
		baldwin_val_s = "%d / 8 gen" % clamped_b
		baldwin_pct = clampf(float(clamped_b) / 8.0 * 100.0, 0.0, 100.0)
	EvoUiWidgets.update_meter_bar(_baldwin_bar, EvoI18n.t(lang, "panel.baldwin"), baldwin_val_s, baldwin_pct, Color("#14B8A6"))

	var innov_pct := clampf(d.innovation_counter * 100.0, 0.0, 100.0)
	EvoUiWidgets.update_meter_bar(_innov_bar, EvoI18n.t(lang, "panel.innovation"), "%d%%" % int(round(innov_pct)), innov_pct, EvoUiStyle.STATUS_CULTURE)
	EvoUiWidgets.update_meter_bar(_isol_bar, EvoI18n.t(lang, "panel.isolation"), "%d / 10 gen" % d.isolation_turns, clampf(float(d.isolation_turns) / 10.0 * 100.0, 0.0, 100.0), EvoUiStyle.STATUS_INFO)

	var all_traits: Array[Dictionary] = []
	for t_id in d.biological_trait_ids:
		all_traits.append(EvoHudInspectorFormatters.format_trait_info(state, t_id, false, lang))
	for t_id in d.cultural_trait_ids:
		all_traits.append(EvoHudInspectorFormatters.format_trait_info(state, t_id, true, lang))

	_traits_empty_lbl.visible = all_traits.is_empty()
	if all_traits.is_empty():
		_traits_empty_lbl.text = EvoI18n.t(lang, "panel.no_traits")

	for i in range(TRAIT_POOL_SIZE):
		var tb := _trait_badges[i]
		var panel := tb["panel"] as PanelContainer
		if i < all_traits.size():
			var ti := all_traits[i]
			var is_cul := bool(ti["is_cultural"])
			var col := EvoUiStyle.STATUS_CULTURE if is_cul else Color("#14B8A6")
			var col_hex := col.to_html()
			panel.visible = true
			if str(tb["col_hex"]) != col_hex:
				tb["col_hex"] = col_hex
				panel.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(col, 0.72, 8, 3))
				(tb["label"] as Label).add_theme_color_override("font_color", col.lightened(0.38))
			panel.tooltip_text = str(ti["tooltip"])
			var next_lbl := ("◆ " if is_cul else "● ") + str(ti["name"])
			if (tb["label"] as Label).text != next_lbl:
				(tb["label"] as Label).text = next_lbl
		else:
			panel.visible = false


func _make_mini_kpi(parent: HBoxContainer) -> Dictionary:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(6, 5, EvoUiStyle.RADIUS_SM))
	parent.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	box.add_child(vb)

	var kl := Label.new()
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.clip_text = true
	kl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(kl, "muted")
	vb.add_child(kl)

	var vl := Label.new()
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EvoUiStyle.style_label(vl, "mono")
	vl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_MD)
	vb.add_child(vl)
	return {"key": kl, "val": vl}


func _on_rural_chip_pressed(chip: Button) -> void:
	var hex_id := str(chip.get_meta("_hex_id", ""))
	if hex_id != "":
		hex_jump_requested.emit(hex_id, "")
