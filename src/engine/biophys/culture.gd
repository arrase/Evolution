class_name EvoCulture
extends RefCounted

## Trait compatibility, trust-gated horizontal cultural diffusion, and living ethos drift.

const DIFFUSION_MIN_TRUST := 0.35
const DIFFUSION_MIN_TRADES := 3


static func can_acquire_trait(deme: EvoTypes.Deme, trait_id: String, traits_catalog: Dictionary) -> bool:
	if deme.cultural_trait_ids.has(trait_id) or deme.biological_trait_ids.has(trait_id):
		return false
	var tdef: EvoTypes.TraitDef = traits_catalog[trait_id]
	for existing_id in deme.biological_trait_ids + deme.cultural_trait_ids:
		var existing: EvoTypes.TraitDef = traits_catalog[existing_id]
		if tdef.mutually_exclusive_with.has(existing_id) or existing.mutually_exclusive_with.has(trait_id):
			return false
	return true


static func evolve_ethos(deme: EvoTypes.Deme, axis: String, delta: float) -> void:
	if not deme.ethos.has(axis):
		return
	deme.ethos[axis] = snappedf(clampf(float(deme.ethos[axis]) + delta, -1.0, 1.0), 0.0001)


## The receiver adopts the first compatible donor tradition only after sustained trusted trade.
static func diffuse(donor: EvoTypes.Deme, receiver: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	if not EvoCatalog.deme_has_cultural_capacity(receiver, state.traits_catalog):
		return
	var rel := EvoTypes.get_relation(state, donor.id, receiver.id)
	if rel.trust < DIFFUSION_MIN_TRUST or rel.trade_count < DIFFUSION_MIN_TRADES:
		return
	var cohesion := EvoPayoffs.vector(receiver, state).social_cohesion
	for tid in donor.cultural_trait_ids:
		var tdef: EvoTypes.TraitDef = state.traits_catalog[tid]
		if not can_acquire_trait(receiver, tid, state.traits_catalog) or cohesion < tdef.vector.transmission_threshold:
			continue
		receiver.cultural_trait_ids.append(tid)
		var from_hex := EvoSettlementPhase.closest_urban_hex_to(donor, receiver, state)
		var to_hex := EvoSettlementPhase.closest_urban_hex_to(receiver, donor, state)
		EvoSettlementPhase.push_flow(state, donor, receiver, "symbiosis", 0.7)
		EvoTypes.push_event(state, "symbiosis", from_hex, to_hex, donor.id, receiver.id, 1.0, 0, {"trait_id": tid})
		var tname := EvoI18n.trait_name(lang, tdef)
		var is_en := lang == "en"
		var entry := EvoTypes.ChronicleEntry.new()
		entry.id = "chronicle-symbiosis-%d-%s-%s" % [state.generation, receiver.id, tid]
		entry.generation = state.generation
		entry.event_type = "symbiosis"
		entry.title = ("%s adopted %s" if is_en else "%s adoptó %s") % [receiver.name, tname]
		entry.causal_explanation = (
			"%s acquired %s through sustained trade with %s." % [receiver.name, tname, donor.name]
			if is_en
			else "%s adquirió %s mediante comercio sostenido con %s." % [receiver.name, tname, donor.name]
		)
		entry.hex_id = receiver.hex_id
		entry.target_hex_id = donor.hex_id
		entry.deme_id = receiver.id
		entry.target_deme_id = donor.id
		entry.actor_name = receiver.name
		entry.target_name = donor.name
		entry.lineage_id = receiver.lineage_id
		entry.trait_id = tid
		state.chronicle.append(entry)
		EvoRelations.remember(receiver, state, "Adopted the %s tradition from %s." % [tdef.name, donor.name])
		EvoRelations.add_social_memory(receiver, state, "Adopted %s through trusted trade with %s." % [tdef.name, donor.name])
		return
