class_name EvoHudInspectorFormatters
extends RefCounted


static func resolve_deme_strategy_icon(state: EvoTypes.WorldState, d: EvoTypes.Deme) -> String:
	var strat_id := d.strategy_id
	if strat_id == "" and state.lineage_tree.has(d.lineage_id):
		strat_id = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
	if state.strategies_catalog.has(strat_id):
		return (state.strategies_catalog[strat_id] as EvoTypes.StrategyDef).icon
	return "🛡️"


static func format_salubrity_status(d: EvoTypes.Deme, lang: String) -> Dictionary:
	var sal_pct := int(round(d.salubrity * 100.0))
	var sal_badge := EvoUiStyle.tr_text(lang, "✓ Sano", "✓ Healthy")
	var sal_col := EvoUiStyle.COLOR_GREEN_OK
	if d.infection_turns > 0:
		sal_badge = EvoUiStyle.tr_text(lang, "☣ Inf. (%dt)" % d.infection_turns, "☣ Inf. (%dt)" % d.infection_turns)
		sal_col = EvoUiStyle.COLOR_RED_DANGER
	elif d.immunity_turns > 0:
		sal_badge = EvoUiStyle.tr_text(lang, "🛡 Inm. (%dt)" % d.immunity_turns, "🛡 Imm. (%dt)" % d.immunity_turns)
		sal_col = Color("#06b6d4")
	elif d.salubrity < 0.40:
		sal_col = EvoUiStyle.COLOR_RED_DANGER
	elif d.salubrity < 0.75:
		sal_col = EvoUiStyle.COLOR_AMBER_WARN
	return {
		"right_text": "%d%% · %s" % [sal_pct, sal_badge],
		"pct": clampf(d.salubrity * 100.0, 0.0, 100.0),
		"color": sal_col
	}


static func format_food_intake_status(d: EvoTypes.Deme) -> Dictionary:
	var food_ratio := d.last_food_intake / maxf(1.0, d.last_food_need) if d.last_food_need > 0.0 else 1.0
	var food_pct := int(round(food_ratio * 100.0))
	var food_col := EvoUiStyle.COLOR_GREEN_OK if food_ratio >= 0.95 else (EvoUiStyle.COLOR_AMBER_WARN if food_ratio >= 0.70 else EvoUiStyle.COLOR_RED_DANGER)
	return {
		"right_text": "%d%% (%.0f/%.0f)" % [food_pct, d.last_food_intake, d.last_food_need],
		"pct": clampf(food_ratio * 100.0, 0.0, 100.0),
		"color": food_col
	}


static func opinion_word(val: float, lang: String) -> String:
	var is_en := lang == "en"
	if val >= 0.55:
		return "Devoted" if is_en else "Aliado"
	if val >= 0.25:
		return "Friendly" if is_en else "Amistoso"
	if val > -0.20:
		return "Neutral" if is_en else "Neutral"
	if val > -0.50:
		return "Wary" if is_en else "Receloso"
	return "Hostile" if is_en else "Hostil"


static func populate_traits_sheet(hud: Control, d: EvoTypes.Deme) -> void:
	var mile_title := Label.new()
	mile_title.text = EvoUiStyle.tr_text(hud._lang, "⏳ Medidores de Hitos Evolutivos", "⏳ Evolutionary Milestone Meters")
	mile_title.add_theme_font_size_override("font_size", 12)
	mile_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._traits_sheet_vbox.add_child(mile_title)

	var max_baldwin := 0
	for b_k in d.baldwin_counters.keys():
		var cnt := int(d.baldwin_counters[b_k])
		if cnt > max_baldwin:
			max_baldwin = cnt
	add_milestone_bar(
		hud._traits_sheet_vbox,
		EvoUiStyle.tr_text(hud._lang, "Asimilación Genética (Baldwin)", "Genetic Assimilation (Baldwin)"),
		"%d / 8 gen" % max_baldwin,
		clampf(float(max_baldwin) / 8.0 * 100.0, 0.0, 100.0),
		Color("#0d9488")
	)

	var innov_pct := clampf(d.innovation_counter * 100.0, 0.0, 100.0)
	add_milestone_bar(
		hud._traits_sheet_vbox,
		EvoUiStyle.tr_text(hud._lang, "Innovación Cultural", "Cultural Innovation"),
		"%d%%" % int(round(innov_pct)),
		innov_pct,
		EvoUiStyle.COLOR_PURPLE_CULTURE
	)

	add_milestone_bar(
		hud._traits_sheet_vbox,
		EvoUiStyle.tr_text(hud._lang, "Aislamiento Alopátrico", "Allopatric Isolation"),
		"%d / 10 gen" % d.isolation_turns,
		clampf(float(d.isolation_turns) / 10.0 * 100.0, 0.0, 100.0),
		EvoUiStyle.COLOR_BLUE_INFO
	)

	var traits_title := Label.new()
	traits_title.text = EvoUiStyle.tr_text(hud._lang, "🧬 Medallones de Rasgos y Tradiciones", "🧬 Trait & Tradition Medallions")
	traits_title.add_theme_font_size_override("font_size", 12)
	traits_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._traits_sheet_vbox.add_child(traits_title)

	var traits_flow := HFlowContainer.new()
	traits_flow.add_theme_constant_override("h_separation", 4)
	traits_flow.add_theme_constant_override("v_separation", 4)
	hud._traits_sheet_vbox.add_child(traits_flow)

	for t_id in d.biological_trait_ids:
		traits_flow.add_child(make_trait_tag(hud._world_state, t_id, false, hud._lang))
	for t_id in d.cultural_trait_ids:
		traits_flow.add_child(make_trait_tag(hud._world_state, t_id, true, hud._lang))

	var open_forge_btn := Button.new()
	open_forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_forge_btn.text = EvoUiStyle.tr_text(hud._lang, "⚗️ Abrir Forja / Inyectar Rasgo", "⚗️ Open Forge / Inject Trait")
	open_forge_btn.pressed.connect(hud.open_lab_modal)
	hud._traits_sheet_vbox.add_child(open_forge_btn)


static func populate_hex_metrics(hud: Control, cell: EvoTypes.HexCell) -> void:
	add_sheet_kv(hud._hex_sheet_vbox, EvoUiStyle.tr_text(hud._lang, "🌡️ Temperatura:", "🌡️ Temperature:"), "%+.2f" % cell.temperature)
	add_sheet_kv(hud._hex_sheet_vbox, EvoUiStyle.tr_text(hud._lang, "💧 Humedad:", "💧 Humidity:"), "%d%%" % int(round(cell.humidity * 100.0)))
	add_sheet_kv(hud._hex_sheet_vbox, EvoUiStyle.tr_text(hud._lang, "⛰️ Altitud:", "⛰️ Altitude:"), "%.2f" % cell.altitude)

	if cell.land_use in ["crops", "pasture"] and cell.owner_deme_id != "":
		var lu_label := EvoUiStyle.tr_text(hud._lang, "Tierras de cultivo", "Crop fields") if cell.land_use == "crops" else EvoUiStyle.tr_text(hud._lang, "Pastizales", "Pasturelands")
		var owner_label := cell.owner_deme_id
		if hud._world_state.demes.has(cell.owner_deme_id):
			var owner_deme: EvoTypes.Deme = hud._world_state.demes[cell.owner_deme_id]
			owner_label = format_short_deme_label(owner_deme)
		add_sheet_kv(
			hud._hex_sheet_vbox,
			EvoUiStyle.tr_text(hud._lang, "🚜 Uso del suelo:", "🚜 Land use:"),
			"%s · %s" % [lu_label, owner_label]
		)

	if cell.has_ruins:
		add_sheet_kv(
			hud._hex_sheet_vbox,
			EvoUiStyle.tr_text(hud._lang, "🏚️ Estado:", "🏚️ Status:"),
			EvoUiStyle.tr_text(hud._lang, "Ruinas", "Ruins")
		)

	var r_ratio := clampf(cell.current_resources / maxf(1.0, cell.carrying_capacity), 0.0, 1.0)
	add_milestone_bar(
		hud._hex_sheet_vbox,
		EvoUiStyle.tr_text(hud._lang, "🌾 Biomasa Disponible (R)", "🌾 Available Biomass (R)"),
		"%.0f / %.0f" % [cell.current_resources, cell.carrying_capacity],
		r_ratio * 100.0,
		EvoUiStyle.COLOR_GOLD_BEVEL
	)

	var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
	var h_col := EvoUiStyle.COLOR_GREEN_OK
	if k_ratio < 0.60:
		h_col = EvoUiStyle.COLOR_RED_DANGER
	elif k_ratio < 0.85:
		h_col = EvoUiStyle.COLOR_AMBER_WARN

	add_milestone_bar(
		hud._hex_sheet_vbox,
		EvoUiStyle.tr_text(hud._lang, "💚 Salud Ecológica (K / Kmax)", "💚 Ecological Health (K / Kmax)"),
		"%.0f / %.0f (%d%%)" % [cell.carrying_capacity, cell.carrying_capacity_max, int(round(k_ratio * 100.0))],
		k_ratio * 100.0,
		h_col
	)


static func format_active_pacts_summary(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> String:
	var allies: Array[String] = []
	for other_id in world_state.demes.keys():
		if other_id == d.id:
			continue
		var od: EvoTypes.Deme = world_state.demes[other_id]
		if od.population > 0 and EvoTypes.is_pact_active(world_state, d.id, other_id):
			allies.append("🤝 " + format_short_deme_label(od))
	if allies.is_empty():
		return EvoI18n.t(lang, "inspector_no_pacts")
	return ", ".join(allies)


static func build_deme_relations_lines(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if world_state == null:
		return lines

	var related_ids: Array[String] = []
	var seen: Dictionary = {d.id: true}

	# 1. Include all demes with an explicit relation record
	for pk_var in world_state.relations.keys():
		var partner_id := EvoTypes.pair_partner(str(pk_var), d.id)
		if partner_id != "" and not seen.has(partner_id) and world_state.demes.has(partner_id):
			var od: EvoTypes.Deme = world_state.demes[partner_id]
			if od.population > 0:
				seen[partner_id] = true
				related_ids.append(partner_id)

	# 2. Include all demes currently in social contact
	for other_id in world_state.demes.keys():
		if seen.has(other_id):
			continue
		var od: EvoTypes.Deme = world_state.demes[other_id]
		if od.population > 0 and EvoActionMenu.has_social_contact(d, od, world_state):
			seen[other_id] = true
			related_ids.append(other_id)

	# 3. Include demes from active or disused flows
	for fl in world_state.active_flows:
		var other_id := fl.to_deme_id if fl.from_deme_id == d.id else (fl.from_deme_id if fl.to_deme_id == d.id else "")
		if other_id != "" and not seen.has(other_id) and world_state.demes.has(other_id):
			if (world_state.demes[other_id] as EvoTypes.Deme).population > 0:
				seen[other_id] = true
				related_ids.append(other_id)

	for dis in world_state.disused_connections:
		var fa := str(dis.get("from_deme_id", ""))
		var fb := str(dis.get("to_deme_id", ""))
		var other_id := fb if fa == d.id else (fa if fb == d.id else "")
		if other_id != "" and not seen.has(other_id) and world_state.demes.has(other_id):
			if (world_state.demes[other_id] as EvoTypes.Deme).population > 0:
				seen[other_id] = true
				related_ids.append(other_id)

	# Sort by salience: feud/vassal/pact first, then absolute trust magnitude
	related_ids.sort_custom(func(a: String, b: String) -> bool:
		return _relation_salience(world_state, d.id, a) > _relation_salience(world_state, d.id, b)
	)

	for other_id in related_ids:
		var od: EvoTypes.Deme = world_state.demes[other_id]
		var pk := EvoTypes.make_pair_key(d.id, other_id)
		var rel: EvoTypes.Relation = world_state.relations[pk] if world_state.relations.has(pk) else EvoTypes.Relation.new()
		var my_op := rel.get_opinion_from(d.id) if world_state.relations.has(pk) else 0.0
		var their_op := rel.get_opinion_from(other_id) if world_state.relations.has(pk) else 0.0
		var my_griev := rel.get_grievance(d.id) if world_state.relations.has(pk) else 0.0
		var my_fav := rel.get_favor(d.id) if world_state.relations.has(pk) else 0.0

		var status_parts: Array[String] = []
		var danger := false
		var ev_type := "diplomacy"
		if rel.pact_turns > 0:
			status_parts.append("🤝 %dt" % rel.pact_turns)
			ev_type = "pact"
		if rel.feud_turns > 0:
			status_parts.append("⚔ %dt" % rel.feud_turns)
			danger = true
			ev_type = "war"
		if rel.vassal_of != "" and rel.vassal_turns > 0:
			if rel.vassal_of == other_id:
				status_parts.append("👑 %s (%dt)" % [EvoI18n.t(lang, "ui.vassal_of", {"overlord": format_short_deme_label(od).split(" (")[0]}), rel.vassal_turns])
			else:
				status_parts.append("👑 %s (%dt)" % [EvoI18n.t(lang, "ui.overlord_of", {"vassal": format_short_deme_label(od).split(" (")[0]}), rel.vassal_turns])
			ev_type = "vassal"
		if rel.truce_turns > 0:
			status_parts.append("🏳 %dt" % rel.truce_turns)
		if my_griev >= 0.15:
			status_parts.append("😠")
			danger = danger or my_griev >= 0.40
		if my_fav >= 0.15:
			status_parts.append("💚")
		if my_op <= -0.35:
			danger = true

		var s_icon := resolve_deme_strategy_icon(world_state, od)
		var short_nm := format_short_deme_label(od).split(" (")[0]
		var status_str := (" · " + " ".join(status_parts)) if not status_parts.is_empty() else ""
		var text := "%s %s · %+.2f %s%s" % [s_icon, short_nm, my_op, opinion_word(my_op, lang), status_str]

		var tip_lines: Array[String] = [
			"%s %s (%s)" % [s_icon, od.name, od.hex_id],
			EvoUiStyle.tr_text(
				lang,
				"Opinión: Tú→Ellos %+.2f (%s) · Ellos→Tú %+.2f (%s)" % [my_op, opinion_word(my_op, lang), their_op, opinion_word(their_op, lang)],
				"Opinion: You→Them %+.2f (%s) · Them→You %+.2f (%s)" % [my_op, opinion_word(my_op, lang), their_op, opinion_word(their_op, lang)]
			)
		]
		if my_griev > 0.01 or my_fav > 0.01 or rel.trade_count > 0:
			tip_lines.append("%s: %.0f%% · %s: %.0f%% · ⚖ %d" % [
				EvoI18n.t(lang, "ui.grievance"), my_griev * 100.0,
				EvoI18n.t(lang, "ui.favor"), my_fav * 100.0,
				rel.trade_count
			])
		if rel.last_event != "":
			tip_lines.append("📜 " + rel.last_event)

		lines.append({
			"text": text,
			"tooltip": "\n".join(tip_lines),
			"hex_id": od.hex_id,
			"deme_id": od.id,
			"color": Color.from_string(od.color, EvoUiStyle.COLOR_GOLD_BEVEL),
			"event_type": ev_type,
			"last_event": rel.last_event,
			"danger": danger
		})

	if lines.is_empty():
		lines.append({
			"text": EvoUiStyle.tr_text(lang, "🏞️ Sin vecinos en contacto (aldea aislada)", "🏞️ No neighbors in contact (isolated)"),
			"tooltip": "",
			"hex_id": "",
			"deme_id": "",
			"color": EvoUiStyle.COLOR_SEPIA,
			"event_type": "",
			"last_event": "",
			"danger": false
		})
	return lines


static func _relation_salience(state: EvoTypes.WorldState, my_id: String, other_id: String) -> float:
	var pk := EvoTypes.make_pair_key(my_id, other_id)
	if not state.relations.has(pk):
		return 0.0
	var rel: EvoTypes.Relation = state.relations[pk]
	var score := absf(rel.trust)
	if rel.feud_turns > 0:
		score += 4.0
	if rel.vassal_turns > 0:
		score += 3.5
	if rel.pact_turns > 0:
		score += 3.0
	if rel.proposal_kind != "":
		score += 2.5
	if rel.truce_turns > 0:
		score += 1.5
	return score


static func format_deme_with_hex(od: EvoTypes.Deme) -> String:
	var suffix := "(%s)" % od.hex_id
	if od.name.ends_with(suffix):
		return od.name
	return "%s %s" % [od.name, suffix]


static func format_short_deme_label(od: EvoTypes.Deme) -> String:
	var suffix := "(%s)" % od.hex_id
	var base := od.name
	if base.ends_with(suffix):
		base = base.substr(0, base.length() - suffix.length()).strip_edges()
	if base.length() > 16:
		base = base.substr(0, 15) + "…"
	return "%s (%s)" % [base, od.hex_id]


static func make_trait_tag(world_state: EvoTypes.WorldState, trait_id: String, is_cultural: bool, lang: String = "es") -> Control:
	var t_name := trait_id
	var tip := trait_id
	if world_state != null and world_state.traits_catalog.has(trait_id):
		var tr: EvoTypes.TraitDef = world_state.traits_catalog[trait_id]
		t_name = EvoI18n.trait_name(lang, tr)
		var t_desc := EvoI18n.trait_description(lang, tr)
		var v := tr.vector
		tip = "%s\n%s\nCost: %+.2f | Extr: %+.2f | Eco: %+.2f | Mob: %+.2f | Coh: %+.2f | Thr: %.2f" % [
			t_name, t_desc,
			v.metabolic_cost, v.extraction_efficiency, v.ecological_impact,
			v.spatial_mobility, v.social_cohesion, v.transmission_threshold
		]
	var badge := PanelContainer.new()
	var col := EvoUiStyle.COLOR_PURPLE_CULTURE if is_cultural else Color("#0d9488")
	badge.add_theme_stylebox_override("panel", EvoUiStyle.make_badge_style(col))
	badge.tooltip_text = tip

	var lbl := Label.new()
	var short_name := t_name
	if short_name.length() > 30:
		short_name = short_name.substr(0, 28) + "…"
	lbl.text = ("🔥 " if is_cultural else "🧬 ") + short_name
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	badge.add_child(lbl)
	return badge


static func add_milestone_bar(parent: VBoxContainer, label_str: String, right_str: String, pct: float, fill_col: Color) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	parent.add_child(vb)

	var hb := HBoxContainer.new()
	vb.add_child(hb)

	var l1 := Label.new()
	l1.text = label_str
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.clip_text = true
	l1.add_theme_font_size_override("font_size", 11)
	hb.add_child(l1)

	var l2 := Label.new()
	l2.text = right_str
	l2.add_theme_font_size_override("font_size", 11)
	hb.add_child(l2)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = pct
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 9)
	EvoUiStyle.style_progress_bar(bar, fill_col)
	vb.add_child(bar)


static func add_sheet_kv(parent: VBoxContainer, k_str: String, v_str: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)

	var kl := Label.new()
	kl.text = k_str
	kl.add_theme_font_size_override("font_size", 11)
	kl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hb.add_child(kl)

	var vl := Label.new()
	vl.text = v_str
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vl.add_theme_font_size_override("font_size", 11)
	vl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
	hb.add_child(vl)
