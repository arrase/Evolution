class_name EvoLabStrategyTab
extends VBoxContainer

signal use_strategy_slot_requested(slot: String)

const STRATEGY_ICONS: Array[String] = [
	"🤝", "🧭", "⚖️", "⚔️", "🔬", "🛡️", "🌿", "🔥", "👑", "⚡"
]

const STRATEGY_SWATCH_COLORS: Array[String] = [
	EvoCatalog.COLOR_COOPERATION,
	EvoCatalog.COLOR_EXPANSION,
	EvoCatalog.COLOR_TRADE,
	EvoCatalog.COLOR_WAR,
	EvoCatalog.COLOR_INNOVATION,
	"#EC4899",
	"#0EA5E9",
	"#F97316"
]

var doctrine_edit: TextEdit
var icon_option: OptionButton
var color_picker: ColorPickerButton
var traits_box: VBoxContainer
var trait_checks: Dictionary = {} # trait_id -> CheckBox
var vector_chart: EvoUiWidgets.BipolarVectorChart
var matchup_row: HBoxContainer
var use_strategy_a_button: Button
var use_strategy_b_button: Button

var _doctrine_lbl: Label
var _icon_lbl: Label
var _color_lbl: Label
var _traits_title_lbl: Label
var _vector_title_lbl: Label
var _updating_checks: bool = false
var _last_traits_sig: String = ""
var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"


func setup(lang: String = "es") -> void:
	_lang = lang
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	var doctrine_row := HBoxContainer.new()
	doctrine_row.add_theme_constant_override("separation", 8)
	add_child(doctrine_row)

	_doctrine_lbl = Label.new()
	_doctrine_lbl.custom_minimum_size = Vector2(96.0, 0.0)
	EvoUiStyle.style_label(_doctrine_lbl, "secondary")
	doctrine_row.add_child(_doctrine_lbl)

	doctrine_edit = TextEdit.new()
	doctrine_edit.custom_minimum_size = Vector2(0.0, 44.0)
	doctrine_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doctrine_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	doctrine_row.add_child(doctrine_edit)

	var emblem_row := HBoxContainer.new()
	emblem_row.add_theme_constant_override("separation", 8)
	add_child(emblem_row)

	_icon_lbl = Label.new()
	_icon_lbl.custom_minimum_size = Vector2(96.0, 0.0)
	EvoUiStyle.style_label(_icon_lbl, "secondary")
	emblem_row.add_child(_icon_lbl)

	icon_option = OptionButton.new()
	icon_option.custom_minimum_size = Vector2(78.0, 0.0)
	for i in range(STRATEGY_ICONS.size()):
		icon_option.add_item(STRATEGY_ICONS[i], i)
		icon_option.set_item_metadata(i, STRATEGY_ICONS[i])
	emblem_row.add_child(icon_option)

	_color_lbl = Label.new()
	EvoUiStyle.style_label(_color_lbl, "secondary")
	emblem_row.add_child(_color_lbl)

	color_picker = ColorPickerButton.new()
	color_picker.custom_minimum_size = Vector2(48.0, 26.0)
	color_picker.edit_alpha = false
	color_picker.color = Color(EvoCatalog.COLOR_COOPERATION)
	emblem_row.add_child(color_picker)

	for swatch_hex in STRATEGY_SWATCH_COLORS:
		var swatch_btn := Button.new()
		swatch_btn.custom_minimum_size = Vector2(22.0, 22.0)
		var col := Color(swatch_hex)
		swatch_btn.add_theme_stylebox_override("normal", EvoUiStyle.make_button_style(col, col.darkened(0.35), 1, 2, 2))
		swatch_btn.add_theme_stylebox_override("hover", EvoUiStyle.make_button_style(col.lightened(0.15), EvoUiStyle.ACCENT_GOLD_BRIGHT, 2, 2, 2))
		swatch_btn.pressed.connect(func() -> void: color_picker.color = col)
		emblem_row.add_child(swatch_btn)

	# 2-Column Trait Grid Card
	var traits_card := PanelContainer.new()
	traits_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(10, 8, EvoUiStyle.RADIUS_MD))
	add_child(traits_card)

	var traits_outer := VBoxContainer.new()
	traits_outer.add_theme_constant_override("separation", 6)
	traits_card.add_child(traits_outer)

	_traits_title_lbl = Label.new()
	EvoUiStyle.style_label(_traits_title_lbl, "section")
	traits_outer.add_child(_traits_title_lbl)

	traits_box = VBoxContainer.new()
	traits_box.add_theme_constant_override("separation", 6)
	traits_outer.add_child(traits_box)

	# 6-Axis Bipolar Vector Chart Card
	var vector_card := PanelContainer.new()
	vector_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(10, 8, EvoUiStyle.RADIUS_MD))
	add_child(vector_card)

	var vec_vbox := VBoxContainer.new()
	vec_vbox.add_theme_constant_override("separation", 6)
	vector_card.add_child(vec_vbox)

	_vector_title_lbl = Label.new()
	EvoUiStyle.style_label(_vector_title_lbl, "section")
	vec_vbox.add_child(_vector_title_lbl)

	vector_chart = EvoUiWidgets.BipolarVectorChart.new()
	vector_chart.custom_minimum_size = Vector2(260.0, 114.0)
	vec_vbox.add_child(vector_chart)

	# Matchup Slot Assignment Row (placed in modal footer by EvoLabModal or below actions)
	matchup_row = HBoxContainer.new()
	matchup_row.add_theme_constant_override("separation", 10)

	use_strategy_a_button = Button.new()
	use_strategy_a_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(use_strategy_a_button, "secondary")
	use_strategy_a_button.pressed.connect(use_strategy_slot_requested.emit.bind("a"))
	matchup_row.add_child(use_strategy_a_button)

	use_strategy_b_button = Button.new()
	use_strategy_b_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(use_strategy_b_button, "secondary")
	use_strategy_b_button.pressed.connect(use_strategy_slot_requested.emit.bind("b"))
	matchup_row.add_child(use_strategy_b_button)


func refresh_labels(lang: String, world_state: EvoTypes.WorldState) -> void:
	_lang = lang
	_world_state = world_state
	_doctrine_lbl.text = EvoUiStyle.tr_text(_lang, "Doctrina:", "Doctrine:")
	_icon_lbl.text = EvoI18n.t(_lang, "lab_strat_icon") + ":"
	_color_lbl.text = EvoI18n.t(_lang, "lab_strat_color") + ":"
	_traits_title_lbl.text = EvoI18n.t(_lang, "lab_strat_traits").to_upper()
	_vector_title_lbl.text = EvoI18n.t(_lang, "lab_strat_vector").to_upper()
	use_strategy_a_button.text = EvoI18n.t(_lang, "lab_use_strat_a")
	use_strategy_b_button.text = EvoI18n.t(_lang, "lab_use_strat_b")

	var is_four_realms := world_state != null and world_state.preset_id == "preset-four-realms"
	use_strategy_a_button.disabled = is_four_realms
	use_strategy_b_button.disabled = is_four_realms
	var disabled_tip := EvoUiStyle.tr_text(
		_lang,
		"Cuatro Reinos usa doctrinas fijas; selecciona un duelo 1v1 para asignar Estrategia A/B.",
		"Four Realms uses fixed doctrines; switch to a 1v1 duel preset to assign Strategy A/B."
	) if is_four_realms else ""
	use_strategy_a_button.tooltip_text = disabled_tip
	use_strategy_b_button.tooltip_text = disabled_tip


func rebuild_trait_checks(world_state: EvoTypes.WorldState, lang: String, force: bool = false) -> void:
	_world_state = world_state
	_lang = lang
	var traits_cat: Dictionary = world_state.traits_catalog if world_state != null else EvoCatalog.create_base_traits_catalog(lang)
	var keys := traits_cat.keys()
	keys.sort()
	var sig := "%s|%s" % [lang, ",".join(keys)]
	if not force and sig == _last_traits_sig and not trait_checks.is_empty():
		return
	_last_traits_sig = sig

	var prev_checked := get_checked_trait_ids()
	for child in traits_box.get_children():
		traits_box.remove_child(child)
		child.queue_free()
	trait_checks.clear()

	traits_box.add_child(EvoUiWidgets.make_section_header(EvoI18n.t(lang, "panel.traits_bio")))
	var bio_grid := _make_trait_grid()
	traits_box.add_child(bio_grid)
	for tid in traits_cat.keys():
		var t: EvoTypes.TraitDef = traits_cat[tid]
		if t.category == "biological":
			var cb := _make_trait_checkbox(t)
			trait_checks[t.id] = cb
			bio_grid.add_child(cb)

	traits_box.add_child(EvoUiWidgets.make_section_header(EvoI18n.t(lang, "panel.traits_cul")))
	var cul_grid := _make_trait_grid()
	traits_box.add_child(cul_grid)
	for tid in traits_cat.keys():
		var t: EvoTypes.TraitDef = traits_cat[tid]
		if t.category == "cultural":
			var cb := _make_trait_checkbox(t)
			trait_checks[t.id] = cb
			cul_grid.add_child(cb)

	if not prev_checked.is_empty():
		set_checked_trait_ids(prev_checked)


func init_new(world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	doctrine_edit.text = EvoUiStyle.tr_text(
		lang,
		"Busca hacer crecer el linaje mediante alianzas recíprocas, comercio de excedentes y defensa firme ante agresores.",
		"Grow the lineage through reciprocal alliances, surplus trade, and firm defense against aggressors."
	)
	select_icon("🛡️")
	color_picker.color = Color(EvoCatalog.COLOR_COOPERATION)
	rebuild_trait_checks(world_state, lang)
	set_checked_trait_ids(["bio-k-strategy", "bio-social-instinct", "cul-communal-conservation"])


func load_strategy(strat: EvoTypes.StrategyDef, world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	doctrine_edit.text = EvoI18n.strategy_doctrine(lang, strat)
	select_icon(strat.icon)
	color_picker.color = Color.from_string(strat.color, Color(EvoCatalog.COLOR_COOPERATION))
	var combined: Array[String] = []
	combined.append_array(strat.biological_trait_ids)
	combined.append_array(strat.cultural_trait_ids)
	set_checked_trait_ids(combined)


func get_checked_trait_ids() -> Array[String]:
	var res: Array[String] = []
	for tid in trait_checks.keys():
		if (trait_checks[tid] as CheckBox).button_pressed:
			res.append(str(tid))
	return res


func set_checked_trait_ids(trait_ids: Array) -> void:
	_updating_checks = true
	for tid in trait_checks.keys():
		(trait_checks[tid] as CheckBox).button_pressed = trait_ids.has(tid)
	_updating_checks = false
	update_vector_preview(_world_state, _lang)


func build_strategy(
	target_id: String,
	clean_name: String,
	clean_desc: String,
	world_state: EvoTypes.WorldState
) -> EvoTypes.StrategyDef:
	var strat := EvoTypes.StrategyDef.new()
	strat.id = target_id
	strat.name = clean_name if clean_name != "" else "Custom Strategy"
	strat.description = clean_desc
	strat.doctrine = doctrine_edit.text.strip_edges()
	strat.icon = get_selected_icon()
	strat.color = "#" + color_picker.color.to_html(false).to_upper()

	var traits_cat: Dictionary = world_state.traits_catalog if world_state != null else {}
	var bio_ids: Array[String] = []
	var cul_ids: Array[String] = []
	var accepted_ids: Array[String] = []
	for tid_var in trait_checks.keys():
		var tid := str(tid_var)
		if not (trait_checks[tid_var] as CheckBox).button_pressed:
			continue
		var has_conflict := false
		for kept_id in accepted_ids:
			if _are_mutually_exclusive(tid, kept_id, traits_cat):
				has_conflict = true
				break
		if has_conflict:
			continue
		accepted_ids.append(tid)
		var is_cul := (traits_cat[tid] as EvoTypes.TraitDef).category == "cultural" if traits_cat.has(tid) else tid.begins_with("cul-")
		if is_cul:
			cul_ids.append(tid)
		else:
			bio_ids.append(tid)

	if not cul_ids.is_empty():
		var has_cap := false
		for bid in bio_ids:
			if traits_cat.has(bid):
				if (traits_cat[bid] as EvoTypes.TraitDef).enables_cultural_transmission:
					has_cap = true
					break
			elif bid in ["bio-social-instinct", "bio-encephalization"]:
				has_cap = true
				break
		if not has_cap:
			var fallback_bio := _find_cultural_enabler_id(traits_cat)
			if fallback_bio != "" and not bio_ids.has(fallback_bio):
				bio_ids.append(fallback_bio)
			elif fallback_bio == "":
				cul_ids.clear()

	strat.biological_trait_ids = bio_ids
	strat.cultural_trait_ids = cul_ids
	return strat


func is_form_dirty(
	existing: EvoTypes.StrategyDef,
	target_id: String,
	name_val: String,
	desc_val: String,
	world_state: EvoTypes.WorldState,
	lang: String
) -> bool:
	var form_strat := build_strategy(target_id, name_val, desc_val, world_state)
	if form_strat.id != existing.id:
		return true
	if form_strat.name != existing.name.strip_edges() and form_strat.name != EvoI18n.strategy_name(lang, existing).strip_edges():
		return true
	if form_strat.description != existing.description.strip_edges() and form_strat.description != EvoI18n.strategy_description(lang, existing).strip_edges():
		return true
	if form_strat.doctrine != existing.doctrine.strip_edges() and form_strat.doctrine != EvoI18n.strategy_doctrine(lang, existing).strip_edges():
		return true
	if form_strat.icon != existing.icon or form_strat.color.to_upper() != existing.color.to_upper():
		return true
	return form_strat.biological_trait_ids != existing.biological_trait_ids or form_strat.cultural_trait_ids != existing.cultural_trait_ids


func update_vector_preview(world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	var temp_strat := build_strategy("preview", "Preview", "", world_state)
	var traits_cat: Dictionary = world_state.traits_catalog if world_state != null else EvoCatalog.create_base_traits_catalog(lang)
	vector_chart.set_vector(EvoCatalog.compute_strategy_vector(temp_strat, traits_cat), lang)


func select_icon(icon: String) -> void:
	for i in range(icon_option.item_count):
		if icon_option.get_item_text(i) == icon:
			icon_option.select(i)
			return
	if icon_option.item_count > 0:
		icon_option.select(0)


func get_selected_icon() -> String:
	var idx := icon_option.selected
	if idx >= 0 and idx < icon_option.item_count:
		return icon_option.get_item_text(idx)
	return "🛡️"


func _make_trait_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	return grid


func _make_trait_checkbox(t: EvoTypes.TraitDef) -> CheckBox:
	var cb := CheckBox.new()
	var t_name := EvoI18n.trait_name(_lang, t)
	var summary := _format_trait_vector_summary(t.vector)
	var culture_tag := " ★" if t.enables_cultural_transmission else ""
	cb.text = "%s%s" % [t_name, culture_tag]
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.clip_text = true
	cb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var culture_note := ""
	if t.enables_cultural_transmission:
		culture_note = "\n" + EvoUiStyle.tr_text(_lang, "★ Habilita transmisión cultural", "★ Enables cultural transmission")
	cb.tooltip_text = "%s\n%s\n[%s]%s" % [t_name, EvoI18n.trait_description(_lang, t), summary, culture_note]
	cb.toggled.connect(_on_trait_toggled.bind(t.id))
	return cb


func _on_trait_toggled(is_checked: bool, trait_id: String) -> void:
	if _updating_checks:
		return
	var traits_cat: Dictionary = _world_state.traits_catalog if _world_state != null else {}
	_updating_checks = true

	if is_checked:
		for other_id in trait_checks.keys():
			if str(other_id) != trait_id and _are_mutually_exclusive(trait_id, str(other_id), traits_cat):
				(trait_checks[other_id] as CheckBox).button_pressed = false

		if traits_cat.has(trait_id):
			var tr: EvoTypes.TraitDef = traits_cat[trait_id]
			if tr.category == "cultural" and not _has_checked_cultural_capacity(traits_cat):
				var enabler_id := _find_cultural_enabler_id(traits_cat)
				if enabler_id != "" and trait_checks.has(enabler_id):
					(trait_checks[enabler_id] as CheckBox).button_pressed = true
	else:
		var is_enabler := false
		if traits_cat.has(trait_id):
			var tr: EvoTypes.TraitDef = traits_cat[trait_id]
			is_enabler = (tr.category == "biological" and tr.enables_cultural_transmission)
		else:
			is_enabler = trait_id in ["bio-social-instinct", "bio-encephalization"]
		if is_enabler and not _has_checked_cultural_capacity(traits_cat):
			for cid in trait_checks.keys():
				var is_cul := (traits_cat[cid] as EvoTypes.TraitDef).category == "cultural" if traits_cat.has(cid) else str(cid).begins_with("cul-")
				if is_cul:
					(trait_checks[cid] as CheckBox).button_pressed = false

	_updating_checks = false
	update_vector_preview(_world_state, _lang)


func _has_checked_cultural_capacity(traits_cat: Dictionary) -> bool:
	for tid in trait_checks.keys():
		if not (trait_checks[tid] as CheckBox).button_pressed:
			continue
		if traits_cat.has(tid):
			var tr: EvoTypes.TraitDef = traits_cat[tid]
			if tr.category == "biological" and tr.enables_cultural_transmission:
				return true
		elif str(tid) in ["bio-social-instinct", "bio-encephalization"]:
			return true
	return false


func _find_cultural_enabler_id(traits_cat: Dictionary) -> String:
	for cand in ["bio-social-instinct", "bio-encephalization"]:
		if not traits_cat.has(cand) or (traits_cat[cand] as EvoTypes.TraitDef).enables_cultural_transmission:
			return cand
	for tid in traits_cat.keys():
		var t: EvoTypes.TraitDef = traits_cat[tid]
		if t.category == "biological" and t.enables_cultural_transmission:
			return t.id
	return ""


static func _are_mutually_exclusive(tid_a: String, tid_b: String, traits_cat: Dictionary) -> bool:
	if (tid_a == "bio-r-strategy" and tid_b == "bio-k-strategy") or (tid_a == "bio-k-strategy" and tid_b == "bio-r-strategy"):
		return true
	if traits_cat.has(tid_a) and (traits_cat[tid_a] as EvoTypes.TraitDef).mutually_exclusive_with.has(tid_b):
		return true
	if traits_cat.has(tid_b) and (traits_cat[tid_b] as EvoTypes.TraitDef).mutually_exclusive_with.has(tid_a):
		return true
	return false


static func _format_trait_vector_summary(v: EvoTypes.BiophysicalVector) -> String:
	var parts: Array[String] = []
	if not is_zero_approx(v.metabolic_cost):
		parts.append("Cost %+.2f" % v.metabolic_cost)
	if not is_zero_approx(v.extraction_efficiency):
		parts.append("Ext %+.2f" % v.extraction_efficiency)
	if not is_zero_approx(v.ecological_impact):
		parts.append("Eco %+.2f" % v.ecological_impact)
	if not is_zero_approx(v.spatial_mobility):
		parts.append("Mob %+.2f" % v.spatial_mobility)
	if not is_zero_approx(v.social_cohesion):
		parts.append("Soc %+.2f" % v.social_cohesion)
	return ", ".join(parts) if not parts.is_empty() else "0.00"
