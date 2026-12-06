class_name EvoRelationsStore
extends RefCounted

## Canonical bilateral relation key/lookup/lifecycle helpers operating on WorldState.relations.


static func make_pair_key(id_a: String, id_b: String) -> String:
	return (id_a + "__" + id_b) if id_a < id_b else (id_b + "__" + id_a)


static func is_pact_active(state: EvoTypes.WorldState, id_a: String, id_b: String) -> bool:
	var key := make_pair_key(id_a, id_b)
	return state.relations.has(key) and (state.relations[key] as EvoTypes.Relation).pact_turns > 0


static func is_vendetta_active(state: EvoTypes.WorldState, id_a: String, id_b: String) -> bool:
	var key := make_pair_key(id_a, id_b)
	return state.relations.has(key) and (state.relations[key] as EvoTypes.Relation).feud_turns > 0


static func get_relation(state: EvoTypes.WorldState, id_a: String, id_b: String) -> EvoTypes.Relation:
	var low := id_a if id_a < id_b else id_b
	var high := id_b if id_a < id_b else id_a
	var key := low + "__" + high
	if not state.relations.has(key):
		var r := EvoTypes.Relation.new()
		r.id_a = low
		r.id_b = high
		state.relations[key] = r
	else:
		var existing: EvoTypes.Relation = state.relations[key]
		if existing.id_a == "":
			existing.id_a = low
			existing.id_b = high
	return state.relations[key]


static func pair_partner(pair_key: String, deme_id: String) -> String:
	var n := deme_id.length()
	var total := pair_key.length()
	if total <= n + 2:
		return ""
	if pair_key.begins_with(deme_id) and pair_key.substr(n, 2) == "__":
		return pair_key.substr(n + 2)
	if pair_key.ends_with(deme_id) and pair_key.substr(total - n - 2, 2) == "__":
		return pair_key.substr(0, total - n - 2)
	return ""


static func erase_deme_relations(state: EvoTypes.WorldState, deme_id: String) -> void:
	for pk in state.relations.keys():
		if pair_partner(str(pk), deme_id) != "":
			state.relations.erase(pk)
