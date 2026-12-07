class_name EvoGroundInfrastructure3D
extends Node3D

# Layer A persistent grounded diplomatic & economic infrastructure:
# union avenues, pact roads + arches, vassal milestones (batched MultiMesh) + carts,
# feud roads + barricades, trade/aid/tribute roads, disused stones, and rural boundary posts.

const CATEGORIES: Array[String] = ["conflict", "diplomacy", "economy", "ecology"]

static var _vc_mat_rough: StandardMaterial3D = null
static var _vc_mat_metal: StandardMaterial3D = null
static var _post_mat: StandardMaterial3D = null

var _ground_groups: Dictionary = {} # category -> Node3D
var _vassal_nodes: Array[Node3D] = [] # visible in diplomacy OR economy
var _ground_movers: Array[Dictionary] = []


static func clear_cache() -> void:
	_vc_mat_rough = null
	_vc_mat_metal = null
	_post_mat = null


static func get_rough_material() -> StandardMaterial3D:
	if _vc_mat_rough == null:
		_vc_mat_rough = EvoMeshPrimitives.make_vertex_color_material(0.84, 0.0, false)
	return _vc_mat_rough


static func get_metal_material() -> StandardMaterial3D:
	if _vc_mat_metal == null:
		_vc_mat_metal = EvoMeshPrimitives.make_vertex_color_material(0.38, 0.38, false)
	return _vc_mat_metal


static func _get_post_material() -> StandardMaterial3D:
	if _post_mat == null:
		_post_mat = EvoMeshPrimitives.make_vertex_color_material(0.70, 0.08, false)
	return _post_mat


func _init() -> void:
	name = "Layer1GroundInfrastructure"


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_ground_groups.clear()
	_vassal_nodes.clear()
	_ground_movers.clear()


func rebuild(state: EvoTypes.WorldState, layer_b_cart_pairs: Dictionary) -> void:
	clear()

	var road_sts: Dictionary = {}
	var bridges_by_cat: Dictionary = {}
	for cat in CATEGORIES:
		var grp := Node3D.new()
		grp.name = "Ground_%s" % cat
		add_child(grp)
		_ground_groups[cat] = grp

		road_sts[cat] = EvoMeshPrimitives.begin()
		bridges_by_cat[cat] = [] as Array[Transform3D]

	var pact_arches: Array[Transform3D] = []
	var barricades: Array[Transform3D] = []
	var broken_stones: Array[Transform3D] = []
	var post_xforms: Array[Transform3D] = []
	var post_colors: Array[Color] = []

	var vassal_road_st := EvoMeshPrimitives.begin()
	var vassal_bridges: Array[Transform3D] = []
	var vassal_plinths: Array[Transform3D] = []
	var vassal_crowns: Array[Transform3D] = []
	var vassal_cart_routes: Array[PackedVector3Array] = []
	var handled_vassal_pairs: Dictionary = {}

	_build_union_avenues(state, road_sts["diplomacy"], bridges_by_cat["diplomacy"])
	_build_bilateral_relations(
		state,
		layer_b_cart_pairs,
		road_sts,
		bridges_by_cat,
		pact_arches,
		barricades,
		vassal_road_st,
		vassal_bridges,
		vassal_plinths,
		vassal_crowns,
		vassal_cart_routes,
		handled_vassal_pairs
	)
	_build_active_flow_roads(state, layer_b_cart_pairs, handled_vassal_pairs, road_sts, bridges_by_cat)
	_build_disused_roads(state, road_sts["conflict"], bridges_by_cat["conflict"], broken_stones)
	_build_rural_boundaries(state, road_sts["economy"], bridges_by_cat["economy"], post_xforms, post_colors)

	var rough_mat := get_rough_material()
	var metal_mat := get_metal_material()
	var bridge_mesh := EvoInteractionMeshes.get_bridge_segment_mesh()

	for cat in CATEGORIES:
		var grp: Node3D = _ground_groups[cat]
		var road_mesh := EvoMeshPrimitives.finish(road_sts[cat])
		if road_mesh.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = road_mesh
			mi.material_override = rough_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(mi)
		_add_static_mm(grp, "Bridges_" + cat, bridge_mesh, rough_mat, bridges_by_cat[cat])

	var vassal_mesh := EvoMeshPrimitives.finish(vassal_road_st)
	if vassal_mesh.get_surface_count() > 0 or not vassal_bridges.is_empty() or not vassal_plinths.is_empty() or not vassal_cart_routes.is_empty():
		var vr_holder := Node3D.new()
		vr_holder.name = "VassalInfrastructure"
		add_child(vr_holder)
		_vassal_nodes.append(vr_holder)
		if vassal_mesh.get_surface_count() > 0:
			var vmi := MeshInstance3D.new()
			vmi.mesh = vassal_mesh
			vmi.material_override = rough_mat
			vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vr_holder.add_child(vmi)
		_add_static_mm(vr_holder, "VassalBridges", bridge_mesh, rough_mat, vassal_bridges)
		_add_static_mm(vr_holder, "VassalPlinths", EvoInteractionMeshes.get_pedestal_mesh(), rough_mat, vassal_plinths)
		_add_static_mm(vr_holder, "VassalCrowns", EvoInteractionMeshes.get_crown_tether_mesh(), metal_mat, vassal_crowns)
		for pts: PackedVector3Array in vassal_cart_routes:
			_spawn_ground_cart(vr_holder, pts, "tribute", 0.22, 0.10)

	_add_static_mm(_ground_groups["diplomacy"], "PactArches", EvoInteractionMeshes.get_pact_arch_mesh(), rough_mat, pact_arches)
	_add_static_mm(_ground_groups["conflict"], "FeudBarricades", EvoInteractionMeshes.get_barricade_mesh(), rough_mat, barricades)
	_add_static_mm(_ground_groups["conflict"], "DisusedStones", EvoNatureMeshes.get_ruins_mesh(), rough_mat, broken_stones)
	_add_static_mm(_ground_groups["economy"], "BoundaryPosts", EvoInteractionMeshes.get_boundary_post_mesh(), _get_post_material(), post_xforms, post_colors)


func apply_filter(active_filter: String) -> void:
	for cat in _ground_groups.keys():
		(_ground_groups[cat] as Node3D).visible = (active_filter == "all" or active_filter == str(cat))
	var show_vassal := (active_filter == "all" or active_filter == "diplomacy" or active_filter == "economy")
	for vn in _vassal_nodes:
		vn.visible = show_vassal


func update_movers(anim_time: float, in_tree: bool) -> void:
	for mover in _ground_movers:
		var node: Node3D = mover["node"]
		if in_tree and not node.is_visible_in_tree():
			continue
		var pts: PackedVector3Array = mover["points"]
		var u := fposmod(anim_time * float(mover["speed"]) + float(mover["phase"]), 1.0)
		var pos := EvoRouteGeometry.sample_polyline_pos(pts, u)
		var dir := EvoRouteGeometry.sample_polyline_dir(pts, u)
		pos.y += absf(sin(anim_time * 11.0 + float(mover["phase"]) * 8.0)) * float(mover["bob_amp"])
		var sc := float(mover["base_scale"])
		node.transform = Transform3D(EvoRouteGeometry.safe_looking_at(dir).scaled_local(Vector3.ONE * sc), pos)


func _build_union_avenues(
	state: EvoTypes.WorldState,
	diplomacy_st: SurfaceTool,
	diplomacy_bridges: Array[Transform3D]
) -> void:
	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0 or deme.urban_hex_ids.size() <= 1:
			continue
		for i in range(deme.urban_hex_ids.size()):
			var ha := deme.urban_hex_ids[i]
			if not state.cells.has(ha):
				continue
			var ca: EvoTypes.HexCell = state.cells[ha]
			for j in range(i + 1, deme.urban_hex_ids.size()):
				var hb := deme.urban_hex_ids[j]
				if not state.cells.has(hb):
					continue
				var cb: EvoTypes.HexCell = state.cells[hb]
				if HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r) != 1:
					continue
				var route := EvoRouteGeometry.sample_route_with_bridges(state, ha, hb, 0.0, 0.24, 0.24)
				EvoRouteGeometry.append_road_strip(diplomacy_st, route["points"], route["water"], 0.23, Color("#d4bc80"), Color("#967028"))
				for bx: Transform3D in route["bridges"]:
					diplomacy_bridges.append(bx)


func _build_bilateral_relations(
	state: EvoTypes.WorldState,
	layer_b_cart_pairs: Dictionary,
	road_sts: Dictionary,
	bridges_by_cat: Dictionary,
	pact_arches: Array[Transform3D],
	barricades: Array[Transform3D],
	vassal_road_st: SurfaceTool,
	vassal_bridges: Array[Transform3D],
	vassal_plinths: Array[Transform3D],
	vassal_crowns: Array[Transform3D],
	vassal_cart_routes: Array[PackedVector3Array],
	handled_vassal_pairs: Dictionary
) -> void:
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if not state.demes.has(rel.id_a) or not state.demes.has(rel.id_b):
			continue
		var da: EvoTypes.Deme = state.demes[rel.id_a]
		var db: EvoTypes.Deme = state.demes[rel.id_b]
		if da.population <= 0 or db.population <= 0:
			continue
		var pair := EvoRouteGeometry.closest_urban_pair(state, da, db)
		var ha := pair[0]
		var hb := pair[1]
		if ha == hb:
			continue

		if rel.pact_turns > 0:
			var route := EvoRouteGeometry.sample_route_with_bridges(state, ha, hb, 0.0, 0.34, 0.34)
			EvoRouteGeometry.append_road_strip(road_sts["diplomacy"], route["points"], route["water"], 0.21, Color("#cfc7b8"), Color("#24785b"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["diplomacy"] as Array[Transform3D]).append(bx)
			var mid_pos := EvoRouteGeometry.sample_polyline_pos(route["points"], 0.5)
			var mid_dir := EvoRouteGeometry.sample_polyline_dir(route["points"], 0.5)
			pact_arches.append(Transform3D(EvoRouteGeometry.safe_looking_at(Vector3(mid_dir.x, 0.0, mid_dir.z)).scaled_local(Vector3.ONE * 1.65), mid_pos))

		if rel.vassal_of != "" and (rel.vassal_of == rel.id_a or rel.vassal_of == rel.id_b):
			var vassal_id := rel.id_b if rel.vassal_of == rel.id_a else rel.id_a
			var vpair := EvoRouteGeometry.closest_urban_pair(state, state.demes[vassal_id], state.demes[rel.vassal_of])
			var vpair_k := EvoRelationsStore.make_pair_key(vpair[0], vpair[1])
			var lat := EvoWorldCoords.lane_offset(vpair[0], vpair[1], 1, 0.16) if rel.pact_turns > 0 else 0.0
			var vroute := EvoRouteGeometry.sample_route_with_bridges(state, vpair[0], vpair[1], lat, 0.34, 0.34)
			EvoRouteGeometry.append_road_strip(vassal_road_st, vroute["points"], vroute["water"], 0.18, Color("#524b63"), Color("#b88e2c"))
			for bx: Transform3D in vroute["bridges"]:
				vassal_bridges.append(bx)
			handled_vassal_pairs[vpair_k] = true

			var spot := EvoRouteGeometry.pick_land_sample(vroute, 0.5)
			if bool(spot["valid"]):
				var pos: Vector3 = spot["pos"]
				var raw_dir: Vector3 = spot["dir"]
				var flat_dir := Vector3(raw_dir.x, 0.0, raw_dir.z)
				var dir := flat_dir.normalized() if flat_dir.length_squared() > 1e-6 else Vector3.FORWARD
				var right := Vector3(-dir.z, 0.0, dir.x).normalized()
				var m_pos := pos + right * 0.24
				vassal_plinths.append(Transform3D(Basis.IDENTITY, m_pos))
				vassal_crowns.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.45), m_pos + Vector3(0.0, 0.135, 0.0)))
			if not layer_b_cart_pairs.has(vpair_k):
				vassal_cart_routes.append(vroute["points"])

		if rel.feud_turns > 0:
			var lat_f := EvoWorldCoords.lane_offset(ha, hb, 0, 0.14) if rel.vassal_of != "" else 0.0
			var froute := EvoRouteGeometry.sample_route_with_bridges(state, ha, hb, lat_f, 0.34, 0.34)
			EvoRouteGeometry.append_road_strip(road_sts["conflict"], froute["points"], froute["water"], 0.19, Color("#342929"), Color("#9c2f3b"))
			for bx: Transform3D in froute["bridges"]:
				(bridges_by_cat["conflict"] as Array[Transform3D]).append(bx)
			_place_feud_barricades(froute, barricades)


func _build_active_flow_roads(
	state: EvoTypes.WorldState,
	layer_b_cart_pairs: Dictionary,
	handled_vassal_pairs: Dictionary,
	road_sts: Dictionary,
	bridges_by_cat: Dictionary
) -> void:
	var directed_flows: Dictionary = {}
	for fl: EvoTypes.HexEdgeFlow in state.active_flows:
		if fl.from_hex_id == fl.to_hex_id or not state.cells.has(fl.from_hex_id) or not state.cells.has(fl.to_hex_id):
			continue
		if fl.flow_type in ["exchange", "trade", "cooperate", "aid", "tribute"]:
			directed_flows["%s>%s:%s" % [fl.from_hex_id, fl.to_hex_id, fl.flow_type]] = fl

	var handled_trade_pairs: Dictionary = {}
	for dkey in directed_flows.keys():
		var fl: EvoTypes.HexEdgeFlow = directed_flows[dkey]
		var pair_k := EvoRelationsStore.make_pair_key(fl.from_hex_id, fl.to_hex_id)
		var is_mutual := directed_flows.has("%s>%s:%s" % [fl.to_hex_id, fl.from_hex_id, fl.flow_type])
		var skip_cart := layer_b_cart_pairs.has(pair_k)

		if fl.flow_type in ["exchange", "trade"]:
			var lat := EvoWorldCoords.lane_offset(fl.from_hex_id, fl.to_hex_id, 0, 0.20) if is_mutual else 0.0
			var route := EvoRouteGeometry.sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, lat, 0.34, 0.34)
			if not handled_trade_pairs.has(pair_k):
				handled_trade_pairs[pair_k] = true
				EvoRouteGeometry.append_road_strip(road_sts["economy"], route["points"], route["water"], 0.17, Color("#a89880"), Color("#b87c28"))
				for bx: Transform3D in route["bridges"]:
					(bridges_by_cat["economy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["economy"], route["points"], "caravan", 0.22, 0.0 if fl.from_hex_id < fl.to_hex_id else 0.48)
		elif fl.flow_type in ["cooperate", "aid"]:
			var lat := EvoWorldCoords.lane_offset(fl.from_hex_id, fl.to_hex_id, 1, 0.16)
			var route := EvoRouteGeometry.sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, lat, 0.34, 0.34)
			EvoRouteGeometry.append_road_strip(road_sts["diplomacy"], route["points"], route["water"], 0.15, Color("#7eb0a8"), Color("#21887c"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["diplomacy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["diplomacy"], route["points"], "caravan", 0.26, 0.20)
		elif fl.flow_type == "tribute" and not handled_vassal_pairs.has(pair_k):
			var route := EvoRouteGeometry.sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, 0.0, 0.34, 0.34)
			EvoRouteGeometry.append_road_strip(road_sts["economy"], route["points"], route["water"], 0.17, Color("#524b63"), Color("#b88e2c"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["economy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["economy"], route["points"], "tribute", 0.22, 0.15)


func _build_disused_roads(
	state: EvoTypes.WorldState,
	conflict_st: SurfaceTool,
	conflict_bridges: Array[Transform3D],
	broken_stones: Array[Transform3D]
) -> void:
	for conn: Dictionary in state.disused_connections:
		var ha := str(conn.get("from_hex_id", ""))
		var hb := str(conn.get("to_hex_id", ""))
		if ha == "" or hb == "" or ha == hb or not state.cells.has(ha) or not state.cells.has(hb):
			continue
		var droute := EvoRouteGeometry.sample_route_with_bridges(state, ha, hb, EvoWorldCoords.lane_offset(ha, hb, 1, 0.18), 0.34, 0.34)
		EvoRouteGeometry.append_road_strip(conflict_st, droute["points"], droute["water"], 0.16, Color("#40373e"), Color("#8c3b50"), true)
		for bx: Transform3D in droute["bridges"]:
			conflict_bridges.append(bx)
		var ruin_spot := EvoRouteGeometry.pick_land_sample(droute, 0.5)
		if bool(ruin_spot["valid"]):
			var rdir: Vector3 = ruin_spot["dir"]
			var rot := EvoRouteGeometry.safe_looking_at(Vector3(rdir.x, 0.0, rdir.z))
			broken_stones.append(Transform3D(rot.scaled_local(Vector3.ONE * 0.85), ruin_spot["pos"]))


func _build_rural_boundaries(
	state: EvoTypes.WorldState,
	economy_st: SurfaceTool,
	economy_bridges: Array[Transform3D],
	post_xforms: Array[Transform3D],
	post_colors: Array[Color]
) -> void:
	for cell: EvoTypes.HexCell in state.cells.values():
		if cell.owner_deme_id == "" or cell.land_use not in ["crops", "pasture"]:
			continue
		if not state.demes.has(cell.owner_deme_id):
			continue
		var owner: EvoTypes.Deme = state.demes[cell.owner_deme_id]
		if owner.population <= 0:
			continue
		var fcol := EvoWorldCoords.resolve_deme_color(state, owner, Color("#d4a959"))
		var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level, 0.0)
		var corners := EvoWorldCoords.hex_corners_xz(center, EvoWorldCoords.HEX_RADIUS * 0.82)
		var placed_corner: Dictionary = {}
		for edge_idx in range(6):
			var nid := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[edge_idx])
			var same_realm := false
			if state.cells.has(nid):
				var ncell: EvoTypes.HexCell = state.cells[nid]
				same_realm = (ncell.owner_deme_id == owner.id or owner.urban_hex_ids.has(nid))
			if same_realm:
				continue
			for ci in [edge_idx, (edge_idx + 1) % 6]:
				if placed_corner.has(ci):
					continue
				placed_corner[ci] = true
				post_xforms.append(Transform3D(Basis.IDENTITY, corners[ci]))
				post_colors.append(fcol)

		var parent_hex := EvoRouteGeometry.closest_urban_to_hex(state, owner, cell.id)
		if parent_hex != cell.id and state.cells.has(parent_hex):
			var farm_route := EvoRouteGeometry.sample_route_with_bridges(state, cell.id, parent_hex, 0.0, 0.22, 0.34)
			EvoRouteGeometry.append_road_strip(economy_st, farm_route["points"], farm_route["water"], 0.10, Color("#755d40"), Color("#917755"))
			for bx: Transform3D in farm_route["bridges"]:
				economy_bridges.append(bx)


func _place_feud_barricades(route: Dictionary, barricades: Array[Transform3D]) -> void:
	var pts: PackedVector3Array = route["points"]
	var water: Array[bool] = route["water"]
	var n := pts.size()
	if n < 2:
		return
	for t_val in [0.44, 0.56]:
		var idx := clampi(int(round(t_val * float(n - 1))), 0, n - 1)
		if water[idx]:
			idx = clampi(int(round((0.18 if t_val < 0.5 else 0.82) * float(n - 1))), 0, n - 1)
			if water[idx]:
				continue
		var u := float(idx) / float(maxi(1, n - 1))
		var pos := EvoRouteGeometry.sample_polyline_pos(pts, u)
		var raw_dir := EvoRouteGeometry.sample_polyline_dir(pts, u)
		var dir := Vector3(raw_dir.x, 0.0, raw_dir.z).normalized() if Vector2(raw_dir.x, raw_dir.z).length_squared() > 1e-6 else Vector3.FORWARD
		var right := Vector3(-dir.z, 0.0, dir.x).normalized()
		var offset_s := -0.10 if t_val < 0.5 else 0.10
		var rot := EvoRouteGeometry.safe_looking_at(dir).rotated(Vector3.UP, 0.22 if t_val < 0.5 else -0.22)
		barricades.append(Transform3D(rot.scaled_local(Vector3.ONE * 1.25), pos + right * offset_s))


func _spawn_ground_cart(
	parent: Node3D,
	pts: PackedVector3Array,
	kind: String,
	speed: float,
	phase: float
) -> void:
	var cart := MeshInstance3D.new()
	cart.mesh = EvoInteractionMeshes.get_tribute_cart_mesh() if kind == "tribute" else EvoInteractionMeshes.get_caravan_cart_mesh()
	cart.material_override = get_metal_material() if kind == "tribute" else get_rough_material()
	cart.scale = Vector3.ONE * 1.45
	parent.add_child(cart)
	_ground_movers.append({
		"node": cart,
		"points": pts,
		"speed": speed,
		"phase": phase,
		"bob_amp": 0.014,
		"base_scale": 1.45
	})


static func _add_static_mm(
	parent: Node3D,
	node_name: String,
	mesh: ArrayMesh,
	material: Material,
	xforms: Array[Transform3D],
	colors: Array[Color] = []
) -> void:
	if xforms.is_empty():
		return
	var mmi := EvoMeshPrimitives.make_multimesh_node(node_name, mesh, material, not colors.is_empty(), true)
	EvoMeshPrimitives.apply_multimesh_transforms(mmi, xforms, colors)
	parent.add_child(mmi)
