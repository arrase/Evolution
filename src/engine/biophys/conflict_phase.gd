class_name EvoConflictPhase
extends RefCounted

## Resolves betrayals, vassal revolts, raids, 2-turn walled sieges, and conquests.


static func resolve(state: EvoTypes.WorldState, lang: String, income_by_deme: Dictionary = {}) -> void:
	EvoRelations.resolve_expired_tributes(state, lang)
	for action_type in ["betray", "revolt", "raid", "conquer"]:
		for did in state.demes.keys():
			if not state.demes.has(did):
				continue
			var deme: EvoTypes.Deme = state.demes[did]
			if deme.population <= 0 or str(deme.chosen_action["type"]) != action_type:
				continue
			var other: EvoTypes.Deme = null
			if action_type == "conquer":
				var target_id := str(deme.chosen_action["target"])
				if state.demes.has(target_id):
					var cand: EvoTypes.Deme = state.demes[target_id]
					if EvoSpatial.can_reach_for_conquest(deme, cand, state):
						other = cand
			else:
				other = EvoSpatial.social_target(deme, state)
				if other != null and action_type == "raid" and EvoSpatial.min_urban_distance(deme, other, state) > 2:
					if EvoPayoffs.closest_defender_field(deme, other, state) == null:
						other = null
			if other == null or other.population <= 0:
				deme.last_outcome = "Your %s was called off: no valid target." % action_type
				continue
			var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
			if action_type == "revolt":
				if rel.vassal_of != other.id or rel.vassal_turns <= 0:
					deme.last_outcome = "Your revolt against %s was called off: not a vassal." % other.name
					continue
				EvoBiophysHelpers.record_baldwin_action(deme, "revolt")
				_revolt(deme, other, rel, state, lang)
				continue
			var allied := rel.pact_turns > 0
			if (action_type == "betray") != allied or rel.truce_turns > 0:
				deme.last_outcome = "Your %s against %s was called off." % [action_type, other.name]
				continue
			if action_type == "conquer":
				_conquer(deme, other, rel, state, lang, income_by_deme)
			else:
				EvoBiophysHelpers.record_baldwin_action(deme, action_type)
				_raid(deme, other, rel, state, lang, action_type == "betray")


static func _warn_allies(
	attacker: EvoTypes.Deme,
	victim: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	surprise: bool = false,
	siege_alert: bool = false
) -> void:
	var warned: Dictionary = {attacker.id: true, victim.id: true}
	for pk in state.relations.keys():
		var ally_id := EvoRelationsStore.pair_partner(str(pk), victim.id)
		if ally_id == "" or warned.has(ally_id) or not state.demes.has(ally_id):
			continue
		var ally_rel: EvoTypes.Relation = state.relations[pk]
		var is_protector := ally_rel.pact_turns > 0 or (ally_rel.vassal_turns > 0 and ally_rel.vassal_of == ally_id)
		if not is_protector:
			continue
		warned[ally_id] = true
		var ally: EvoTypes.Deme = state.demes[ally_id]
		EvoRelations.record_asymmetric(state, ally, attacker, -0.25, -0.10, "%s attacked %s's ally %s" % [attacker.name, ally.name, victim.name])
		if siege_alert:
			EvoRelations.remember(ally, state, "URGENT: %s besieged your ally %s at (%s)!" % [attacker.name, victim.name, victim.hex_id])
			EvoRelations.add_social_memory(ally, state, "URGENT: %s besieged your ally %s at (%s)!" % [attacker.name, victim.name, victim.hex_id])
		else:
			EvoRelations.remember(ally, state, "%s attacked your ally %s." % [attacker.name, victim.name])
			EvoRelations.add_social_memory(ally, state, "%s attacked your ally %s." % [attacker.name, victim.name])
	if surprise:
		for neighbor in EvoSpatial.contact_demes(victim, state):
			if warned.has(neighbor.id):
				continue
			warned[neighbor.id] = true
			EvoRelations.record_asymmetric(state, neighbor, attacker, -0.30, -0.05, "%s treacherously betrayed %s" % [attacker.name, victim.name])
			EvoRelations.remember(neighbor, state, "%s treacherously betrayed %s!" % [attacker.name, victim.name])
			EvoRelations.add_social_memory(neighbor, state, "%s treacherously betrayed %s!" % [attacker.name, victim.name])


static func _posture_phrase(posture: String) -> String:
	if posture == "mobilized_garrison":
		return "mobilized garrison"
	if posture == "patrol_fields":
		return "field patrols"
	return "unprotected fields"


static func _emit_ally_support(
	state: EvoTypes.WorldState,
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	combat_hex: String
) -> void:
	for entry in EvoPayoffs.combat_allies(attacker, defender.id, defender, state):
		var ally: EvoTypes.Deme = entry["deme"]
		var ally_hex := EvoBiophysHelpers.closest_urban_hex_to(ally, defender, state)
		EvoTypes.push_event(state, "ally_support", ally_hex, combat_hex, ally.id, defender.id, roundf(float(entry["power"])), 0, {"role": "flank", "supported_deme": attacker.id})
	for entry in EvoPayoffs.combat_allies(defender, attacker.id, defender, state):
		var ally: EvoTypes.Deme = entry["deme"]
		var ally_hex := EvoBiophysHelpers.closest_urban_hex_to(ally, defender, state)
		EvoTypes.push_event(state, "ally_support", ally_hex, combat_hex, ally.id, defender.id, roundf(float(entry["power"])), 0, {"role": "defend", "supported_deme": defender.id})


static func _revolt(
	vassal: EvoTypes.Deme,
	overlord: EvoTypes.Deme,
	rel: EvoTypes.Relation,
	state: EvoTypes.WorldState,
	lang: String
) -> void:
	var grievance := rel.get_grievance(vassal.id)
	var odds := EvoPayoffs.revolt_odds(vassal, overlord, state, grievance)
	var won := state.rng.randf() < float(odds["p_win"])
	var a_loss := mini(vassal.population, int(odds["attacker_loss_win"]) if won else int(odds["attacker_loss_lose"]))
	var d_loss := mini(overlord.population, int(odds["defender_loss_win"]) if won else int(odds["defender_loss_lose"]))
	vassal.population -= a_loss
	overlord.population -= d_loss
	var loot := 0.0
	if won:
		loot = minf(float(odds["loot"]), overlord.energy_reserves)
		overlord.energy_reserves -= loot
		vassal.energy_reserves += loot
		vassal.last_outcome = "You revolted against %s and won independence (+%d food, -%d pop)." % [overlord.name, int(loot), a_loss]
		EvoRelations.add_social_memory(vassal, state, "Revolted and broke free from %s (+%d loot)." % [overlord.name, int(loot)])
		EvoRelations.add_social_memory(overlord, state, "Vassal %s revolted and defeated your garrison (-%d food)." % [vassal.name, int(loot)])
	else:
		vassal.last_outcome = "You revolted and broke free from %s, though your strike was repelled (-%d pop)." % [overlord.name, a_loss]
		EvoRelations.add_social_memory(vassal, state, "Broke vassalage with %s in a bloody revolt (-%d pop)." % [overlord.name, a_loss])
		EvoRelations.add_social_memory(overlord, state, "Vassal %s revolted and cast off your rule." % vassal.name)

	EvoRelations.start_feud(rel, EvoPayoffs.FEUD_AFTER_WAR)
	EvoRelations.record_asymmetric(state, vassal, overlord, -0.40, -0.60, "%s revolted against %s" % [vassal.name, overlord.name])
	rel.adjust_grievance(vassal.id, -0.35)
	rel.adjust_grievance(overlord.id, 0.35)
	EvoCulture.evolve_ethos(vassal, "martial", 0.08)
	EvoCulture.evolve_ethos(vassal, "communal", 0.03)
	EvoRelations.remember(vassal, state, "You revolted against overlord %s (-%d pop)." % [overlord.name, a_loss])
	EvoRelations.remember(overlord, state, "Vassal %s revolted against you (-%d pop)." % [vassal.name, d_loss])
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(vassal, overlord, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(overlord, vassal, state)
	_emit_ally_support(state, vassal, overlord, to_hex)
	EvoBiophysHelpers.push_flow(state, vassal, overlord, "war", 0.9)
	EvoTypes.push_event(state, "revolt", from_hex, to_hex, vassal.id, overlord.id, loot, a_loss + d_loss, {"won": won})
	var params := {"actor": vassal.name, "target": overlord.name, "hex": overlord.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-revolt-%d-%s-%s" % [state.generation, vassal.id, overlord.id],
		"revolt",
		lang,
		"chronicle_revolt",
		params,
		vassal.hex_id,
		vassal,
		overlord.hex_id,
		overlord,
		vassal.last_reason
	)


static func _raid(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	rel: EvoTypes.Relation,
	state: EvoTypes.WorldState,
	lang: String,
	surprise: bool
) -> void:
	var odds := EvoPayoffs.raid_odds(attacker, defender, state, surprise)
	var border_only := bool(odds["border_only"])
	var p_win := float(odds["p_win"])
	var has_cb := attacker.casus_belli.has(defender.id)
	var provoked := rel.feud_turns > 0 or has_cb
	if has_cb:
		attacker.casus_belli.erase(defender.id)
	var won := state.rng.randf() < p_win
	var verb := "betrayed" if surprise else "raided"
	var loot := 0.0
	var a_loss := mini(attacker.population, int(odds["attacker_loss_win"]) if won else int(odds["attacker_loss_lose"]))
	var d_loss := mini(defender.population, int(odds["defender_loss_win"]) if won else int(odds["defender_loss_lose"]))
	attacker.population -= a_loss
	defender.population -= d_loss
	var origin_hex := EvoBiophysHelpers.closest_urban_hex_to(attacker, defender, state)
	var target_hex := EvoBiophysHelpers.closest_urban_hex_to(defender, attacker, state)
	var border_field := EvoPayoffs.closest_defender_field(attacker, defender, state) if border_only else null
	if border_only and border_field != null:
		target_hex = border_field.id
	if not surprise and not (defender.defense_tier >= 3 and border_field == null):
		_emit_ally_support(state, attacker, defender, target_hex)
	var ptag := EvoRelations.posture_tag(attacker)
	if won:
		var granary_loot := 0.0 if border_only else minf(float(odds["granary_loot"]), defender.energy_reserves)
		defender.energy_reserves = maxf(0.0, defender.energy_reserves - granary_loot)
		var field_res := _pillage_field(attacker, defender, state, surprise, p_win, origin_hex)
		var field_hex := str(field_res["hex_id"])
		var scorched := bool(field_res["scorched"])
		if border_only and field_hex != "":
			target_hex = field_hex
		loot = granary_loot + float(field_res["plunder"])
		attacker.energy_reserves += loot
		var field_note_att := ""
		var field_note_def := ""
		if field_hex != "":
			if scorched:
				field_note_att = ", scorching crops at %s" % field_hex
				field_note_def = " and burned your crops at %s (3 turns ruined)" % field_hex
			else:
				field_note_att = " (their %s saved crops at %s from burning)" % [_posture_phrase(defender.defense_posture), field_hex]
				field_note_def = " (your %s saved crops at %s from burning)" % [_posture_phrase(defender.defense_posture), field_hex]
		attacker.last_outcome = "You %s %s and won: +%d food, lost %d, they lost %d%s." % [verb, defender.name, int(loot), a_loss, d_loss, field_note_att]
		EvoRelations.remember(attacker, state, "You %s %s (+%d food, -%d pop%s)%s." % [verb, defender.name, int(loot), a_loss, field_note_att, ptag])
		EvoRelations.remember(defender, state, "%s %s you: -%d food, -%d people%s." % [attacker.name, verb, int(loot), d_loss, field_note_def])
		EvoRelations.add_social_memory(attacker, state, "You %s %s (+%d loot)." % [verb, defender.name, int(loot)])
		EvoRelations.add_social_memory(defender, state, "%s %s you (-%d food, -%d pop)." % [attacker.name, verb, int(loot), d_loss])
		EvoCulture.evolve_ethos(attacker, "martial", 0.06)
		EvoCulture.evolve_ethos(attacker, "communal", -0.04)
		EvoCulture.evolve_ethos(defender, "martial", 0.05)
	else:
		attacker.last_outcome = "You %s %s but were repelled by their %s: lost %d people." % [verb, defender.name, _posture_phrase(defender.defense_posture), a_loss]
		EvoRelations.remember(attacker, state, "Your %s on %s was repelled by their %s (-%d pop)%s." % ["betrayal" if surprise else "raid", defender.name, _posture_phrase(defender.defense_posture), a_loss, ptag])
		EvoRelations.remember(defender, state, "Your %s repelled %s's %s (they lost %d)." % [_posture_phrase(defender.defense_posture), attacker.name, "betrayal" if surprise else "raid", a_loss])
		EvoRelations.add_social_memory(attacker, state, "Your %s on %s failed (-%d pop)." % ["betrayal" if surprise else "raid", defender.name, a_loss])
		EvoRelations.add_social_memory(defender, state, "Repelled %s's %s." % [attacker.name, "betrayal" if surprise else "raid"])
		EvoCulture.evolve_ethos(defender, "martial", 0.04)
		EvoCulture.evolve_ethos(defender, "communal", 0.04)

	EvoRelations.start_feud(rel, EvoPayoffs.FEUD_AFTER_BETRAYAL if surprise else EvoPayoffs.FEUD_AFTER_RAID)
	EvoRelations.record_asymmetric(
		state, attacker, defender,
		-0.50 if surprise else -0.30,
		-1.00 if surprise else -0.55,
		"%s %s %s" % [attacker.name, verb, defender.name]
	)
	rel.adjust_grievance(defender.id, 0.55 if surprise else 0.30)
	EvoRelations.adjust_reputation(attacker, -0.5 if surprise else (0.0 if provoked else -0.08))
	_warn_allies(attacker, defender, state, surprise)
	if surprise:
		state.disused_connections.append({
			"from_hex_id": attacker.hex_id,
			"to_hex_id": defender.hex_id,
			"from_deme_id": attacker.id,
			"to_deme_id": defender.id,
			"age": 1,
			"broken_gen": state.generation
		})

	if won:
		var event_type := "betrayal" if surprise else "raid"
		EvoBiophysHelpers.push_flow(state, attacker, defender, event_type, 1.0 if surprise else clampf(loot / 32.0, 0.5, 1.0))
		EvoTypes.push_event(state, event_type, origin_hex, target_hex, attacker.id, defender.id, loot, a_loss + d_loss)
		var params := {"raider": attacker.name, "betrayer": attacker.name, "victim": defender.name, "loot": str(int(loot)), "hex": target_hex}
		EvoBiophysHelpers.chronicle(
			state,
			"chronicle-%s-%d-%s-%s" % [event_type, state.generation, attacker.id, defender.id],
			event_type,
			lang,
			"chronicle_" + event_type,
			params,
			origin_hex,
			attacker,
			target_hex,
			defender,
			attacker.last_reason
		)
	else:
		var repel_meta := {"surprise": true} if surprise else {}
		EvoBiophysHelpers.push_flow(state, attacker, defender, "raid_repelled", 0.75)
		EvoTypes.push_event(state, "raid_repelled", origin_hex, target_hex, attacker.id, defender.id, 0.0, a_loss + d_loss, repel_meta)
		var repel_params := {"raider": attacker.name, "defender": defender.name, "casualties": str(a_loss + d_loss), "hex": target_hex}
		EvoBiophysHelpers.chronicle(
			state,
			"chronicle-raid-repel-%d-%s-%s" % [state.generation, defender.id, attacker.id],
			"raid_repelled",
			lang,
			"chronicle_raid_repelled",
			repel_params,
			target_hex,
			defender,
			origin_hex,
			attacker,
			attacker.last_reason
		)


static func _pillage_field(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	surprise: bool,
	p_win: float,
	origin_hex: String = ""
) -> Dictionary:
	var field := EvoPayoffs.closest_defender_field(attacker, defender, state)
	if field == null:
		return {"plunder": 0.0, "scorched": false, "hex_id": ""}
	var plunder := minf(field.current_resources, EvoPayoffs.field_plunder_amount(field, defender, surprise))
	field.current_resources = maxf(0.0, field.current_resources - plunder)
	var scorched := (
		defender.defense_posture == "open_harvest"
		or surprise
		or (defender.defense_posture == "patrol_fields" and p_win >= 0.72)
	)
	if scorched:
		field.owner_deme_id = ""
		field.land_use = "wild"
		field.ruin_turns = 3
		field.has_ruins = true
		var from_hex := origin_hex if origin_hex != "" else attacker.hex_id
		EvoTypes.push_event(state, "pillage", from_hex, field.id, attacker.id, defender.id, plunder, 0)
	return {"plunder": plunder, "scorched": scorched, "hex_id": field.id}


static func _conquer(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	rel: EvoTypes.Relation,
	state: EvoTypes.WorldState,
	lang: String,
	income_by_deme: Dictionary
) -> void:
	var odds := EvoPayoffs.conquest_odds(attacker, defender, state)
	var troops := int(odds["troops"])
	if attacker.population - troops < EvoPayoffs.MIN_VIABLE_POP:
		attacker.last_outcome = "Your conquest of %s was called off: too few defenders left at home." % defender.name
		return
	EvoBiophysHelpers.record_baldwin_action(attacker, "conquer")
	var has_cb := attacker.casus_belli.has(defender.id)
	var provoked := rel.feud_turns > 0 or has_cb
	if has_cb:
		attacker.casus_belli.erase(defender.id)
	var origin_hex := EvoBiophysHelpers.closest_urban_hex_to(attacker, defender, state)
	var target_cell := EvoBiophysHelpers.closest_defender_urban_cell(attacker, defender, state)
	var target_hex := target_cell.id
	var params := {"attacker": attacker.name, "defender": defender.name, "hex": target_hex}
	var ptag := EvoRelations.posture_tag(attacker)

	# Turn 1 of 2-turn siege against fortified settlements not yet besieged by this attacker
	var valid_siege := defender.under_siege_turns > 0 and defender.besieged_by_id == attacker.id
	if defender.defense_tier >= 1 and not valid_siege:
		defender.under_siege_turns = 1
		defender.besieged_by_id = attacker.id
		defender.defense_tier = maxi(0, defender.defense_tier - 1)
		var siege_a_loss := mini(attacker.population, maxi(1, int(roundf(float(troops) * 0.08))))
		var siege_d_loss := mini(defender.population, maxi(1, int(roundf(float(defender.population) * 0.06))))
		attacker.population -= siege_a_loss
		defender.population -= siege_d_loss
		EvoRelations.start_feud(rel, EvoPayoffs.FEUD_AFTER_WAR)
		EvoRelations.record_asymmetric(state, attacker, defender, -0.35, -0.65, "%s laid siege to %s" % [attacker.name, defender.name])
		rel.adjust_grievance(defender.id, 0.40)
		EvoRelations.adjust_reputation(attacker, 0.0 if provoked else -0.10)
		_warn_allies(attacker, defender, state, false, true)
		attacker.last_outcome = "You placed %s under siege, breaching their walls (-%d pop); assault again to conquer!" % [defender.name, siege_a_loss]
		EvoRelations.remember(attacker, state, "You besieged %s at %s, breaching walls (-%d pop)%s." % [defender.name, target_hex, siege_a_loss, ptag])
		EvoRelations.remember(defender, state, "%s laid siege to you at %s! Walls damaged (-%d pop)." % [attacker.name, target_hex, siege_d_loss])
		EvoRelations.add_social_memory(attacker, state, "Laid siege to %s's walls at (%s)." % [defender.name, target_hex])
		EvoRelations.add_social_memory(defender, state, "UNDER SIEGE by %s at (%s)! Walls weakened." % [attacker.name, target_hex])
		EvoBiophysHelpers.push_flow(state, attacker, defender, "siege", 0.95)
		EvoTypes.push_event(state, "siege", origin_hex, target_hex, attacker.id, defender.id, float(defender.defense_tier), siege_a_loss + siege_d_loss, {"siege_stage": "start"})
		var siege_params := {"actor": attacker.name, "target": defender.name, "hex": target_hex}
		EvoBiophysHelpers.chronicle(
			state,
			"chronicle-siege-start-%d-%s-%s" % [state.generation, attacker.id, defender.id],
			"siege",
			lang,
			"chronicle_siege_started",
			siege_params,
			origin_hex,
			attacker,
			target_hex,
			defender,
			attacker.last_reason
		)
		return

	defender.under_siege_turns = 0
	defender.besieged_by_id = ""
	EvoRelations.start_feud(rel, EvoPayoffs.FEUD_AFTER_WAR)
	EvoRelations.record_asymmetric(state, attacker, defender, -0.40, -0.80, "%s attacked %s to conquer it" % [attacker.name, defender.name])
	rel.adjust_grievance(defender.id, 0.50)
	EvoRelations.adjust_reputation(attacker, 0.0 if provoked else -0.15)
	_warn_allies(attacker, defender, state)
	_emit_ally_support(state, attacker, defender, target_hex)
	var attacker_old_pop := attacker.population
	attacker.population -= troops

	if state.rng.randf() < float(odds["p_win"]):
		var a_loss := int(odds["attacker_loss_win"])
		var d_loss := mini(defender.population, int(odds["defender_loss_win"]))
		defender.population -= d_loss
		var rations := roundf(minf(attacker.energy_reserves * 0.25, float(troops) * 1.2))
		attacker.energy_reserves = maxf(0.0, attacker.energy_reserves - rations)
		var loot := roundf(defender.energy_reserves * 0.5)
		defender.energy_reserves -= loot
		var captured_tier := maxi(0, defender.defense_tier - 1)
		var warband := EvoSettlementPhase.occupy_conquered_hex(
			attacker, defender, troops - a_loss, rations + loot, captured_tier, state, income_by_deme, attacker_old_pop
		)
		if defender.population >= EvoPayoffs.MIN_VIABLE_POP:
			EvoRelations.start_feud(EvoRelationsStore.get_relation(state, warband.id, defender.id), EvoPayoffs.FEUD_AFTER_WAR)
		EvoCulture.evolve_ethos(attacker, "martial", 0.08)
		EvoCulture.evolve_ethos(attacker, "communal", -0.05)
		EvoCulture.evolve_ethos(defender, "martial", 0.06)
		attacker.last_outcome = "You conquered %s's hex %s: %d warriors now hold it with %d food." % [defender.name, target_hex, warband.population, int(warband.energy_reserves)]
		EvoRelations.remember(attacker, state, "You conquered %s's hex %s (%d warriors, %d rations+loot)%s." % [defender.name, target_hex, warband.population, int(warband.energy_reserves), ptag])
		EvoRelations.remember(warband, state, "Your warriors took hex %s from %s." % [target_hex, defender.name])
		EvoRelations.remember(defender, state, "%s conquered your district %s; %d of your people died." % [attacker.name, target_hex, d_loss])
		EvoRelations.add_social_memory(attacker, state, "Conquered %s's hex (%s)." % [defender.name, target_hex])
		EvoRelations.add_social_memory(defender, state, "%s conquered your hex (%s) (-%d pop)." % [attacker.name, target_hex, d_loss])
		EvoBiophysHelpers.push_flow_hexes(state, origin_hex, target_hex, "war", 1.0, attacker.id, warband.id)
		EvoTypes.push_event(state, "war", origin_hex, target_hex, attacker.id, defender.id, loot, a_loss + d_loss)
		params["casualties"] = str(a_loss + d_loss)
		params["loot"] = str(int(loot))
		EvoBiophysHelpers.chronicle(
			state,
			"chronicle-war-win-%d-%s-%s" % [state.generation, attacker.id, defender.id],
			"war",
			lang,
			"chronicle_war_victory",
			params,
			origin_hex,
			attacker,
			target_hex,
			defender,
			attacker.last_reason
		)
		return

	var lost := int(odds["attacker_loss_lose"])
	var d_lost := mini(defender.population, int(odds["defender_loss_lose"]))
	attacker.population += troops - lost
	defender.population -= d_lost
	EvoCulture.evolve_ethos(defender, "martial", 0.05)
	EvoCulture.evolve_ethos(defender, "communal", 0.04)
	params["casualties"] = str(lost)
	attacker.last_outcome = "Your assault on %s failed: %d warriors died." % [defender.name, lost]
	EvoRelations.remember(attacker, state, "Your invasion of %s failed (-%d warriors)%s." % [defender.name, lost, ptag])
	EvoRelations.remember(defender, state, "You repelled %s's invasion (they lost %d)." % [attacker.name, lost])
	EvoRelations.add_social_memory(attacker, state, "Your invasion of %s failed (-%d warriors)." % [defender.name, lost])
	EvoRelations.add_social_memory(defender, state, "Repelled %s's invasion at (%s)." % [attacker.name, target_hex])
	EvoBiophysHelpers.push_flow(state, attacker, defender, "war", 0.85)
	EvoTypes.push_event(state, "war_repelled", origin_hex, target_hex, attacker.id, defender.id, 0.0, lost + d_lost)
	if defender.defense_tier >= 1:
		EvoBiophysHelpers.push_flow(state, attacker, defender, "siege", 0.9)
		EvoTypes.push_event(state, "siege", origin_hex, target_hex, attacker.id, defender.id, float(defender.defense_tier), lost + d_lost, {"siege_stage": "assault_repelled"})
		EvoBiophysHelpers.chronicle(
			state,
			"chronicle-siege-%d-%s-%s" % [state.generation, defender.id, attacker.id],
			"siege",
			lang,
			"chronicle_siege",
			params,
			target_hex,
			defender,
			origin_hex,
			attacker,
			attacker.last_reason
		)
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-war-repel-%d-%s-%s" % [state.generation, defender.id, attacker.id],
		"war",
		lang,
		"chronicle_war_repelled",
		params,
		target_hex,
		defender,
		origin_hex,
		attacker,
		attacker.last_reason
	)
