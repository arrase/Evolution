class_name EvoHudBannersToasts
extends RefCounted

const POOL_SIZE: int = 30
const MAX_CHRONICLE_SCAN: int = 200

const EVENT_FEED_FILTER_IDS: Array[String] = [
	"all",
	"war",
	"diplomacy",
	"health",
	"evolution"
]

const EVENT_FEED_FILTER_MAP: Dictionary = {
	"war": ["war", "war_repelled", "raid", "raid_repelled", "siege", "betrayal", "pillage", "vendetta", "revolt", "conflict"],
	"diplomacy": ["pact", "break_pact", "tribute", "vassal", "aid", "trade", "proposal_rejected", "merge", "walled_union", "union", "absorption", "colonize", "diplomacy"],
	"health": ["epidemic", "epidemic_spread", "epidemic_recovered", "plague", "famine", "tragedy_of_commons", "weather", "economy", "harvest"],
	"evolution": [
		"baldwin_trait", "baldwin", "cultural_innovation", "allopatric_speciation", "speciation",
		"cultural_schism", "symbiosis", "cultural_loss", "extinction", "total_extinction",
		"single_survivor", "ecological_equilibrium", "fortify", "defense", "milestone"
	]
}

const GROUPABLE_ENV_TYPES: Array[String] = [
	"famine",
	"plague",
	"epidemic",
	"epidemic_spread",
	"epidemic_recovered",
	"tragedy_of_commons"
]

static var _coord_strip_regex: RegEx = null
static var _row_style_cache: Dictionary = {}


static func build_banners_and_toasts(hud: Control) -> void:
	hud._milestone_banner = PanelContainer.new()
	hud._milestone_banner.visible = false
	hud._milestone_banner.anchor_left = 0.5
	hud._milestone_banner.anchor_right = 0.5
	hud._milestone_banner.anchor_top = 0.0
	hud._milestone_banner.anchor_bottom = 0.0
	hud._milestone_banner.offset_left = -205
	hud._milestone_banner.offset_right = 205
	hud._milestone_banner.offset_top = 44
	hud._milestone_banner.offset_bottom = 108
	hud._milestone_banner.z_index = 25
	var banner_style := EvoUiStyle.make_parchment_card(Color("#fef3c7", 0.94), EvoUiStyle.COLOR_GOLD_BRIGHT, 6)
	banner_style.border_width_left = 3
	banner_style.border_width_right = 3
	banner_style.border_width_top = 2
	banner_style.border_width_bottom = 2
	hud._milestone_banner.add_theme_stylebox_override("panel", banner_style)
	hud.add_child(hud._milestone_banner)

	var b_hbox := HBoxContainer.new()
	b_hbox.add_theme_constant_override("separation", 6)
	hud._milestone_banner.add_child(b_hbox)

	var b_vbox := VBoxContainer.new()
	b_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_vbox.add_theme_constant_override("separation", 2)
	b_hbox.add_child(b_vbox)

	hud._banner_title_lbl = Label.new()
	hud._banner_title_lbl.add_theme_font_size_override("font_size", 12)
	hud._banner_title_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._banner_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_vbox.add_child(hud._banner_title_lbl)

	hud._banner_summary_lbl = Label.new()
	hud._banner_summary_lbl.add_theme_font_size_override("font_size", 10)
	hud._banner_summary_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hud._banner_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_vbox.add_child(hud._banner_summary_lbl)

	var close_banner_btn := Button.new()
	close_banner_btn.text = "✕"
	close_banner_btn.pressed.connect(func() -> void: hud._milestone_banner.visible = false)
	b_hbox.add_child(close_banner_btn)

	EvoHudSettingsModals.build_missing_models_modal(hud)


static func build_event_feed_panel(hud: Control) -> void:
	hud._event_feed_panel = PanelContainer.new()
	hud._event_feed_panel.anchor_left = 0.0
	hud._event_feed_panel.anchor_right = 0.0
	hud._event_feed_panel.anchor_top = 1.0
	hud._event_feed_panel.anchor_bottom = 1.0
	hud._event_feed_panel.offset_left = 8
	hud._event_feed_panel.offset_right = 328
	hud._event_feed_panel.offset_top = -188
	hud._event_feed_panel.offset_bottom = -6
	hud._event_feed_panel.z_index = 18
	hud._event_feed_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(hud._event_feed_panel)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 3)
	hud._event_feed_panel.add_child(outer_vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 2)
	outer_vbox.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_size_override("font_size", 10)
	title_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_GOLD_TEXT)
	header_row.add_child(title_lbl)

	var filter_btns: Dictionary = {}
	for f_id in EVENT_FEED_FILTER_IDS:
		var f_btn := Button.new()
		f_btn.custom_minimum_size = Vector2(22, 20)
		f_btn.add_theme_font_size_override("font_size", 10)
		f_btn.pressed.connect(func() -> void:
			hud._event_feed_filter = f_id
			refresh_event_feed(hud)
		)
		header_row.add_child(f_btn)
		filter_btns[f_id] = f_btn

	var body_card := PanelContainer.new()
	body_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(4, false))
	outer_vbox.add_child(body_card)

	var collapse_btn := Button.new()
	collapse_btn.text = "▾"
	collapse_btn.custom_minimum_size = Vector2(20, 20)
	collapse_btn.add_theme_font_size_override("font_size", 10)
	collapse_btn.pressed.connect(func() -> void:
		hud._event_feed_collapsed = not hud._event_feed_collapsed
		body_card.visible = not hud._event_feed_collapsed
		collapse_btn.text = "▸" if hud._event_feed_collapsed else "▾"
		hud._event_feed_panel.offset_top = -36 if hud._event_feed_collapsed else -188
	)
	header_row.add_child(collapse_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_card.add_child(scroll)

	hud._event_feed_vbox = VBoxContainer.new()
	hud._event_feed_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._event_feed_vbox.add_theme_constant_override("separation", 2)
	scroll.add_child(hud._event_feed_vbox)

	# Pre-allocate reusable pool of 30 Button rows + 1 empty label (0 queue_free per turn)
	hud._event_feed_pool.clear()
	for _i in range(POOL_SIZE):
		var row_btn := Button.new()
		row_btn.visible = false
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.clip_text = true
		row_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row_btn.custom_minimum_size = Vector2(0, 22)
		row_btn.add_theme_font_size_override("font_size", 10)
		row_btn.add_theme_color_override("font_hover_color", EvoUiStyle.COLOR_WOOD_DARK)
		row_btn.add_theme_color_override("font_pressed_color", EvoUiStyle.COLOR_WOOD_DARK)
		row_btn.mouse_entered.connect(_on_feed_row_hovered.bind(hud, row_btn))
		row_btn.mouse_exited.connect(_on_feed_row_unhovered.bind(hud))
		row_btn.pressed.connect(_on_feed_row_pressed.bind(hud, row_btn))
		hud._event_feed_vbox.add_child(row_btn)
		hud._event_feed_pool.append(row_btn)

	hud._event_feed_empty_lbl = Label.new()
	hud._event_feed_empty_lbl.visible = false
	hud._event_feed_empty_lbl.add_theme_font_size_override("font_size", 10)
	hud._event_feed_empty_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hud._event_feed_vbox.add_child(hud._event_feed_empty_lbl)

	hud.set_meta("_event_feed_title_lbl", title_lbl)
	hud.set_meta("_event_feed_filter_btns", filter_btns)


static func _on_feed_row_hovered(hud: Control, btn: Button) -> void:
	var from_hex := str(btn.get_meta("_ev_from_hex", ""))
	var to_hex := str(btn.get_meta("_ev_to_hex", ""))
	var ev_type := str(btn.get_meta("_ev_type", ""))
	if from_hex != "" or to_hex != "":
		hud.chronicle_entry_hovered.emit(from_hex, to_hex, ev_type)


static func _on_feed_row_unhovered(hud: Control) -> void:
	hud.chronicle_entry_unhovered.emit()


static func _on_feed_row_pressed(hud: Control, btn: Button) -> void:
	var from_hex := str(btn.get_meta("_ev_from_hex", ""))
	var to_hex := str(btn.get_meta("_ev_to_hex", ""))
	var deme_id := str(btn.get_meta("_ev_deme_id", ""))
	var ev_type := str(btn.get_meta("_ev_type", ""))
	var reason := str(btn.get_meta("_ev_reason", ""))
	hud._on_modal_jump_to_hex(from_hex, deme_id)
	hud.chronicle_entry_clicked.emit(from_hex, to_hex, ev_type, reason)


static func _format_feed_row_title(lead: EvoTypes.ChronicleEntry) -> String:
	var clean_title := _clean_toast_title(lead.title)
	var clean_actor := _clean_toast_title(lead.actor_name)
	var clean_target := _clean_toast_title(lead.target_name)
	if clean_actor != "" and clean_target != "" and not clean_title.contains(clean_actor):
		return "%s → %s · %s" % [clean_actor, clean_target, clean_title]
	if clean_actor != "" and not clean_title.contains(clean_actor):
		return "%s · %s" % [clean_actor, clean_title]
	return clean_title


static func refresh_event_feed(hud: Control) -> void:
	if hud._event_feed_panel == null or hud._event_feed_pool.is_empty():
		return

	var lang: String = hud._lang
	var header_key := "%s:%s" % [lang, hud._event_feed_filter]
	if str(hud.get_meta("_last_event_feed_hdr", "")) != header_key:
		hud.set_meta("_last_event_feed_hdr", header_key)
		var title_lbl := hud.get_meta("_event_feed_title_lbl") as Label
		title_lbl.text = EvoUiStyle.tr_text(lang, "📜 Crónica", "📜 Chronicle")
		var filter_btns: Dictionary = hud.get_meta("_event_feed_filter_btns")
		for f_id in EVENT_FEED_FILTER_IDS:
			var btn := filter_btns[f_id] as Button
			btn.text = _filter_short_label(lang, f_id)
			btn.tooltip_text = _filter_tooltip_label(lang, f_id)
			EvoUiStyle.apply_button_active(btn, hud._event_feed_filter == f_id)

	if hud._world_state == null:
		for btn in hud._event_feed_pool:
			btn.visible = false
		hud._event_feed_empty_lbl.visible = true
		hud._event_feed_empty_lbl.text = EvoUiStyle.tr_text(lang, "Sin eventos registrados en este filtro.", "No recorded events in this filter.")
		hud.set_meta("_last_event_feed_key", "")
		return

	var state: EvoTypes.WorldState = hud._world_state
	var active_filter: String = hud._event_feed_filter
	var last_entry_id: String = (state.chronicle[-1] as EvoTypes.ChronicleEntry).id if not state.chronicle.is_empty() else ""
	var feed_key := "%d:%d:%s:%s:%s:%d" % [
		state.get_instance_id(),
		state.generation,
		last_entry_id,
		active_filter,
		lang,
		state.chronicle.size()
	]
	if str(hud.get_meta("_last_event_feed_key", "")) == feed_key:
		return
	hud.set_meta("_last_event_feed_key", feed_key)

	var allowed_types: Array = EVENT_FEED_FILTER_MAP[active_filter] if EVENT_FEED_FILTER_MAP.has(active_filter) else []
	var filtered_entries: Array[EvoTypes.ChronicleEntry] = []
	var min_scan := maxi(0, state.chronicle.size() - MAX_CHRONICLE_SCAN)
	for i in range(state.chronicle.size() - 1, min_scan - 1, -1):
		var candidate: EvoTypes.ChronicleEntry = state.chronicle[i]
		if active_filter == "all" or candidate.event_type in allowed_types:
			filtered_entries.append(candidate)

	var shown := 0
	var idx := 0
	while idx < filtered_entries.size() and shown < POOL_SIZE:
		var lead: EvoTypes.ChronicleEntry = filtered_entries[idx]
		var group_count := 1
		var lead_tip := "📍 (%s) · %s\n%s" % [lead.hex_id, lead.title, lead.causal_explanation]
		if lead.reason != "":
			lead_tip += "\n💬 %s" % lead.reason
		var tooltip_blocks: Array[String] = [lead_tip]
		if lead.event_type in GROUPABLE_ENV_TYPES:
			while idx + group_count < filtered_entries.size():
				var nxt: EvoTypes.ChronicleEntry = filtered_entries[idx + group_count]
				if nxt.generation != lead.generation or nxt.event_type != lead.event_type:
					break
				tooltip_blocks.append("📍 (%s) · %s\n%s" % [nxt.hex_id, nxt.title, nxt.causal_explanation])
				group_count += 1

		var is_current := (lead.generation == state.generation)
		var style_key := "%s:%d" % [lead.event_type, 1 if is_current else 0]
		if not _row_style_cache.has(style_key):
			var ev_color := EvoEventFxRenderer.get_event_color(lead.event_type)
			var bg_col := Color("#fff8db", 0.94) if is_current else Color("#fbf2de", 0.90)
			var border_col := ev_color.lightened(0.12) if is_current else ev_color
			var n_style := EvoUiStyle.make_parchment_card(bg_col, border_col, 3)
			n_style.border_width_left = 3
			var h_style := EvoUiStyle.make_parchment_card(Color("#fef08a", 0.96), border_col, 3)
			h_style.border_width_left = 3
			var ink := ev_color.darkened(0.42) if ev_color.get_luminance() > 0.48 else ev_color.darkened(0.24)
			_row_style_cache[style_key] = {"normal": n_style, "hover": h_style, "ink": ink}
		var st: Dictionary = _row_style_cache[style_key]
		var icon := _event_semantic_icon(lead.event_type)
		var row_title := _format_feed_row_title(lead)
		var count_suffix := " (×%d)" % group_count if group_count > 1 else ""

		var row_btn: Button = hud._event_feed_pool[shown]
		row_btn.visible = true
		row_btn.text = "G%d %s %s%s" % [lead.generation, icon, row_title, count_suffix]
		row_btn.tooltip_text = "\n\n".join(tooltip_blocks)
		if str(row_btn.get_meta("_ev_style_key", "")) != style_key:
			row_btn.set_meta("_ev_style_key", style_key)
			row_btn.add_theme_stylebox_override("normal", st["normal"] as StyleBoxFlat)
			row_btn.add_theme_stylebox_override("hover", st["hover"] as StyleBoxFlat)
			row_btn.add_theme_stylebox_override("pressed", st["hover"] as StyleBoxFlat)
			row_btn.add_theme_color_override("font_color", st["ink"] as Color)
		row_btn.set_meta("_ev_from_hex", lead.hex_id)
		row_btn.set_meta("_ev_to_hex", lead.target_hex_id)
		row_btn.set_meta("_ev_deme_id", lead.deme_id)
		row_btn.set_meta("_ev_type", lead.event_type)
		row_btn.set_meta("_ev_reason", lead.reason if lead.reason != "" else lead.causal_explanation)

		idx += group_count
		shown += 1

	for j in range(shown, POOL_SIZE):
		hud._event_feed_pool[j].visible = false

	hud._event_feed_empty_lbl.visible = (shown == 0)
	if shown == 0:
		hud._event_feed_empty_lbl.text = EvoUiStyle.tr_text(lang, "Sin eventos registrados en este filtro.", "No recorded events in this filter.")


static func _event_semantic_icon(event_type: String) -> String:
	match event_type:
		"war", "war_repelled", "raid", "raid_repelled", "siege", "betrayal", "pillage", "vendetta", "conflict":
			return "⚔"
		"revolt":
			return "🔥"
		"pact", "tribute", "symbiosis", "aid", "trade", "diplomacy":
			return "🤝"
		"break_pact", "proposal_rejected":
			return "💔"
		"vassal":
			return "👑"
		"walled_union", "union", "merge", "absorption", "fortify", "defense", "colonize", "cultural_innovation", "single_survivor", "ecological_equilibrium", "milestone":
			return "🏛"
		"tragedy_of_commons", "economy", "harvest":
			return "🌾"
		"weather":
			return "🌦"
		"extinction", "total_extinction", "epidemic", "epidemic_spread", "plague", "famine", "cultural_loss":
			return "☠"
		"cultural_schism":
			return "⚡"
		"allopatric_speciation", "speciation", "baldwin_trait", "baldwin", "epidemic_recovered":
			return "🧬"
	return "📜"


static func _filter_short_label(lang: String, filter_id: String) -> String:
	match filter_id:
		"all":
			return EvoUiStyle.tr_text(lang, "Todo", "All")
		"war":
			return "⚔"
		"diplomacy":
			return "🤝"
		"health":
			return "☣"
		"evolution":
			return "🧬"
	return filter_id


static func _filter_tooltip_label(lang: String, filter_id: String) -> String:
	match filter_id:
		"all":
			return EvoUiStyle.tr_text(lang, "Todos los eventos", "All events")
		"war":
			return EvoUiStyle.tr_text(lang, "⚔ Guerra, asedio, saqueo, rebelión y traición", "⚔ War, siege, raid, revolt & betrayal")
		"diplomacy":
			return EvoUiStyle.tr_text(lang, "🤝 Pactos, comercio, ayuda, vasallaje y uniones", "🤝 Pacts, trade, aid, vassalage & unions")
		"health":
			return EvoUiStyle.tr_text(lang, "☣ Clima, epidemias, contagios y hambrunas", "☣ Weather, epidemics, contagion & famine")
		"evolution":
			return EvoUiStyle.tr_text(lang, "🧬 Evolución, cismas, rasgos, fortificación y extinción", "🧬 Evolution, schisms, traits, fortification & extinction")
	return filter_id


static func show_ollama_offline_popup(hud: Control) -> void:
	if hud._missing_models_modal == null:
		return
	hud._set_startup_blocked(true)
	hud._missing_models_title_lbl.text = EvoUiStyle.tr_text(hud._lang, "⚠️ Ollama Está Offline", "⚠️ Ollama Is Offline")
	hud._missing_models_desc_lbl.text = EvoUiStyle.tr_text(
		hud._lang,
		"No se ha podido conectar con el servidor local de Ollama (http://127.0.0.1:11434).\n\nEvolution requiere que Ollama esté activo para que los modelos cognitivos dirijan las poblaciones. El juego no puede iniciarse con Ollama offline.",
		"Could not connect to the local Ollama server (http://127.0.0.1:11434).\n\nEvolution requires Ollama to be running so cognitive models can govern populations. The game cannot start while Ollama is offline."
	)
	hud._missing_models_progress_bar.visible = false
	hud._missing_models_progress_bar.value = 0.0
	hud._missing_models_status_lbl.visible = false
	hud._missing_models_download_btn.visible = false
	hud._missing_models_skip_btn.text = EvoUiStyle.tr_text(hud._lang, "Cerrar aplicación", "Close application")
	hud._missing_models_modal.visible = true


static func show_missing_models_popup(hud: Control, missing_models: Array) -> void:
	if hud._missing_models_modal == null or missing_models.is_empty():
		return
	hud._set_startup_blocked(true)
	var models_str := ", ".join(PackedStringArray(missing_models))
	hud._missing_models_title_lbl.text = EvoUiStyle.tr_text(hud._lang, "⬇️ Modelo de Ollama No Descargado", "⬇️ Missing Ollama Model")
	hud._missing_models_desc_lbl.text = EvoUiStyle.tr_text(
		hud._lang,
		"El modelo configurado para el motor cognitivo activo no está descargado en Ollama:\n• %s\n\nEvolution requiere un modelo activo en Ollama para iniciar la simulación." % models_str,
		"The model configured for the active cognitive engine is not downloaded in Ollama:\n• %s\n\nEvolution requires an active Ollama model to start the simulation." % models_str
	)
	hud._missing_models_progress_bar.visible = false
	hud._missing_models_progress_bar.value = 0.0
	hud._missing_models_status_lbl.visible = false
	hud._missing_models_download_btn.visible = true
	hud._missing_models_download_btn.disabled = false
	hud._missing_models_download_btn.text = EvoUiStyle.tr_text(hud._lang, "⬇️ Descargar automáticamente", "⬇️ Download automatically")
	hud._missing_models_skip_btn.text = EvoUiStyle.tr_text(hud._lang, "Cerrar aplicación", "Close application")
	hud._missing_models_modal.visible = true


static func show_milestone_banner(hud: Control, title: String, summary: String, is_macro: bool = false) -> void:
	if hud._milestone_banner == null:
		return
	hud._banner_title_lbl.text = ("🏆 " if is_macro else "🌟 ") + title
	hud._banner_summary_lbl.text = summary
	hud._milestone_banner.visible = true


static func _clean_toast_title(raw_title: String) -> String:
	var cleaned := raw_title.strip_edges()
	for prefix in ["Hito Evolutivo en ", "Evolutionary Milestone in ", "Pérdida Cultural: ", "Cultural Loss: "]:
		if cleaned.begins_with(prefix):
			cleaned = cleaned.substr(prefix.length()).strip_edges()
			break
	if _coord_strip_regex == null:
		_coord_strip_regex = RegEx.create_from_string("(?i)(?:\\s+(?:en|at|in))?\\s*\\(-?\\d+,\\s*-?\\d+\\)")
	cleaned = _coord_strip_regex.sub(cleaned, "", true).strip_edges()
	return cleaned
