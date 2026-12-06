class_name EvoHexTerrain3D
extends Node3D

const TERRAIN_SHADER: Shader = preload("res://src/world/shaders/terrain_3d.gdshader")
const WATER_SHADER: Shader = preload("res://src/world/shaders/water_3d.gdshader")

const INNER_RADIUS: float = 0.87
const OUTER_RADIUS: float = 0.99
const SKIRT_BOTTOM_RADIUS: float = 1.004
const APRON_OUTER_RADIUS: float = 2.05
const CROWN_DROP: float = 0.008
const BEVEL_DROP: float = 0.06
const OCEAN_SIZE: float = 120.0
const OCEAN_SUBDIVS: int = 48
const OCEAN_FLOOR_Y: float = -1.6

const BIOME_INDEX: Dictionary = {
	"tropical_forest": 0,
	"savanna": 1,
	"arid_steppe": 2,
	"tundra": 3,
	"high_mountain": 4,
	"coastal_shallows": 5,
	"ocean": 6
}

const GOLD_HIGHLIGHT := Color("#F2C97D")

var _terrain_mesh_inst := MeshInstance3D.new()
var _terrain_mat := ShaderMaterial.new()
var _water_mesh_inst := MeshInstance3D.new()
var _water_mat := ShaderMaterial.new()
var _ocean_floor_inst := MeshInstance3D.new()

var _mountain_multis: Array[MultiMeshInstance3D] = []
var _prop_mat: StandardMaterial3D

var _selected_ring := MeshInstance3D.new()
var _selected_ring_mat := StandardMaterial3D.new()
var _hover_ring := MeshInstance3D.new()
var _hover_ring_mat := StandardMaterial3D.new()
var _brush_rings: MultiMeshInstance3D
var _brush_rings_mat := StandardMaterial3D.new()

var _hex_ids_ordered: Array[String] = []
var _hex_index_by_id: Dictionary = {}
var _hex_data_img: Image = null
var _hex_data_tex: ImageTexture = null

var _geometry_hash_a: int = 0
var _geometry_hash_b: int = 0
var _geometry_built: bool = false
var _active_lens: String = "biome"
var _selected_hex_id: String = ""
var _hover_hex_id: String = ""
var _brush_hex_ids: Array[String] = []
var _selected_ring_base_y: float = 0.0
var _pulse_time: float = 0.0


func _init() -> void:
	name = "HexTerrain3D"
	_setup_terrain_node()
	_setup_mountain_nodes()
	_setup_ocean_nodes()
	_setup_selection_rings()


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if not _selected_ring.visible:
		return
	_pulse_time += delta
	var wave := 0.5 + 0.5 * sin(_pulse_time * 3.6)
	_selected_ring.position.y = _selected_ring_base_y + wave * 0.014
	var gain := 1.32 + wave * 0.34
	_selected_ring_mat.albedo_color = Color(
		GOLD_HIGHLIGHT.r * gain,
		GOLD_HIGHLIGHT.g * gain,
		GOLD_HIGHLIGHT.b * gain,
		0.95
	)


# ============================================================================
# PUBLIC API
# ============================================================================

func rebuild(
	state: EvoTypes.WorldState,
	active_lens: String = "biome",
	selected_hex_id: String = "",
	selected_deme_id: String = "",
	highlighted_lineage_id: String = "",
	hover_hex_id: String = "",
	brush_hex_ids: Array[String] = []
) -> void:
	_active_lens = active_lens
	_selected_hex_id = selected_hex_id

	_water_mesh_inst.position.y = EvoWorldCoords.WATER_Y
	_terrain_mat.set_shader_parameter("water_level_y", EvoWorldCoords.WATER_Y)

	var index_changed := _sync_hex_index(state)
	var fp := _compute_geometry_fingerprint(state)
	if index_changed or not _geometry_built or fp.x != _geometry_hash_a or fp.y != _geometry_hash_b:
		_geometry_hash_a = fp.x
		_geometry_hash_b = fp.y
		_geometry_built = true
		_build_terrain_mesh(state)
		_rebuild_mountains(state)

	update_lens(state, active_lens, selected_deme_id, highlighted_lineage_id)
	update_selection(state, selected_hex_id, hover_hex_id, brush_hex_ids)


func update_lens(
	state: EvoTypes.WorldState,
	active_lens: String,
	selected_deme_id: String = "",
	highlighted_lineage_id: String = ""
) -> void:
	_active_lens = active_lens
	if _hex_index_by_id.size() != state.cells.size() or _hex_data_img == null:
		rebuild(state, active_lens, _selected_hex_id, selected_deme_id, highlighted_lineage_id)
		return

	EvoTerrainLensEncoder.encode_hex_data_image(
		_hex_data_img,
		_hex_ids_ordered,
		state,
		active_lens,
		_selected_hex_id,
		selected_deme_id,
		highlighted_lineage_id
	)
	_hex_data_tex.update(_hex_data_img)


func update_selection(
	state: EvoTypes.WorldState,
	selected_hex_id: String,
	hover_hex_id: String = "",
	brush_hex_ids: Array[String] = []
) -> void:
	_selected_hex_id = selected_hex_id
	_hover_hex_id = hover_hex_id
	_brush_hex_ids = brush_hex_ids.duplicate()

	if selected_hex_id != "" and state.cells.has(selected_hex_id):
		var pos := EvoWorldCoords.hex_id_to_world(state, selected_hex_id, 0.018)
		_selected_ring_base_y = pos.y
		_selected_ring.position = pos
		_selected_ring.visible = true
	else:
		_selected_ring.visible = false

	if hover_hex_id != "" and state.cells.has(hover_hex_id):
		_hover_ring.position = EvoWorldCoords.hex_id_to_world(state, hover_hex_id, 0.022)
		_hover_ring.visible = true
	else:
		_hover_ring.visible = false

	var valid_brush: Array[String] = []
	for bid in brush_hex_ids:
		if state.cells.has(bid):
			valid_brush.append(bid)

	var mm := _brush_rings.multimesh
	if valid_brush.is_empty():
		mm.instance_count = 0
		_brush_rings.visible = false
	else:
		mm.instance_count = valid_brush.size()
		var center_col := Color(1.48, 0.90, 0.14, 0.92)
		var outer_col := Color(0.16, 1.32, 1.18, 0.85)
		for i in range(valid_brush.size()):
			var bid := valid_brush[i]
			var bpos := EvoWorldCoords.hex_id_to_world(state, bid, 0.026)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, bpos))
			mm.set_instance_color(i, center_col if bid == hover_hex_id else outer_col)
		_brush_rings.visible = true


# ============================================================================
# SCENE SETUP
# ============================================================================

func _setup_terrain_node() -> void:
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain_mat.set_shader_parameter("water_level_y", EvoWorldCoords.WATER_Y)

	_terrain_mesh_inst.name = "TerrainMesh"
	_terrain_mesh_inst.material_override = _terrain_mat
	_terrain_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_terrain_mesh_inst)


func _setup_mountain_nodes() -> void:
	_prop_mat = EvoMeshPrimitives.make_vertex_color_material(0.86, 0.0)
	for v in range(3):
		var mmi := EvoMeshPrimitives.make_multimesh_node(
			"MountainPeaks%d" % v,
			EvoNatureMeshes.get_mountain_peak_mesh(v),
			_prop_mat,
			false,
			true
		)
		add_child(mmi)
		_mountain_multis.append(mmi)


func _setup_ocean_nodes() -> void:
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(OCEAN_SIZE, OCEAN_SIZE)
	water_plane.subdivide_width = OCEAN_SUBDIVS
	water_plane.subdivide_depth = OCEAN_SUBDIVS

	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("ripple_normal_tex", EvoMeshPrimitives.get_water_ripple_texture())

	_water_mesh_inst.name = "OceanSurface"
	_water_mesh_inst.mesh = water_plane
	_water_mesh_inst.material_override = _water_mat
	_water_mesh_inst.position = Vector3(0.0, EvoWorldCoords.WATER_Y, 0.0)
	_water_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water_mesh_inst)

	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(OCEAN_SIZE + 24.0, OCEAN_SIZE + 24.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#071626")
	floor_mat.roughness = 1.0
	floor_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_ocean_floor_inst.name = "OceanFloor"
	_ocean_floor_inst.mesh = floor_plane
	_ocean_floor_inst.material_override = floor_mat
	_ocean_floor_inst.position = Vector3(0.0, OCEAN_FLOOR_Y, 0.0)
	_ocean_floor_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ocean_floor_inst)


func _setup_selection_rings() -> void:
	_selected_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selected_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_selected_ring_mat.albedo_color = Color(GOLD_HIGHLIGHT.r * 1.45, GOLD_HIGHLIGHT.g * 1.45, GOLD_HIGHLIGHT.b * 1.45, 0.96)
	_selected_ring.name = "SelectedRing"
	_selected_ring.mesh = EvoMeshPrimitives.get_hex_bevel_ring_mesh(0.81, 0.875, 0.935, 0.052)
	_selected_ring.material_override = _selected_ring_mat
	_selected_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selected_ring.visible = false
	add_child(_selected_ring)

	_hover_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_ring_mat.albedo_color = Color(1.12, 1.22, 1.32, 0.84)
	_hover_ring.name = "HoverRing"
	_hover_ring.mesh = EvoMeshPrimitives.get_hex_bevel_ring_mesh(0.875, 0.915, 0.955, 0.036)
	_hover_ring.material_override = _hover_ring_mat
	_hover_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_ring.visible = false
	add_child(_hover_ring)

	_brush_rings_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brush_rings_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brush_rings_mat.vertex_color_use_as_albedo = true
	_brush_rings_mat.vertex_color_is_srgb = false
	_brush_rings = EvoMeshPrimitives.make_multimesh_node(
		"BrushRings",
		EvoMeshPrimitives.get_hex_bevel_ring_mesh(0.84, 0.895, 0.945, 0.044),
		_brush_rings_mat,
		true,
		false
	)
	add_child(_brush_rings)


# ============================================================================
# GEOMETRY FINGERPRINTING & BATCHED HEX TERRAIN MESH BUILDER
# ============================================================================

func _sync_hex_index(state: EvoTypes.WorldState) -> bool:
	var same_keys := _hex_ids_ordered.size() == state.cells.size() and _hex_data_img != null
	if same_keys:
		for hex_id in _hex_ids_ordered:
			if not state.cells.has(hex_id):
				same_keys = false
				break
	if same_keys:
		return false

	_hex_ids_ordered.clear()
	_hex_index_by_id.clear()
	for k in state.cells.keys():
		_hex_ids_ordered.append(str(k))
	_hex_ids_ordered.sort()

	var count := maxi(1, _hex_ids_ordered.size())
	for i in range(_hex_ids_ordered.size()):
		_hex_index_by_id[_hex_ids_ordered[i]] = i

	if _hex_data_img == null or _hex_data_img.get_width() != count:
		_hex_data_img = Image.create(count, 3, false, Image.FORMAT_RGBAF)
		_hex_data_tex = ImageTexture.create_from_image(_hex_data_img)
		_terrain_mat.set_shader_parameter("hex_data_tex", _hex_data_tex)
	return true


func _compute_geometry_fingerprint(state: EvoTypes.WorldState) -> Vector2i:
	var h1: int = roundi(state.sea_level * 10000.0) * 1000003 ^ state.cells.size()
	var h2: int = state.cells.size() * 2654435761 ^ roundi(state.sea_level * 10000.0)
	for i in range(_hex_ids_ordered.size()):
		var cell: EvoTypes.HexCell = state.cells[_hex_ids_ordered[i]]
		var b_idx: int = int(BIOME_INDEX[cell.biome])
		var alt_i: int = roundi(cell.altitude * 10000.0)
		var word: int = ((cell.q + 128) << 20) ^ ((cell.r + 128) << 12) ^ (b_idx << 8) ^ alt_i
		h1 = (h1 * 31 + word) & 0x7fffffff
		h2 = (h2 * 131 + word + i) & 0x7fffffff
	return Vector2i(h1, h2)


func _build_terrain_mesh(state: EvoTypes.WorldState) -> void:
	var st := EvoMeshPrimitives.begin()
	var tex_w := float(maxi(1, _hex_ids_ordered.size()))
	var sea_level := state.sea_level

	var land_centers: Array[Vector2] = []
	for hex_id in _hex_ids_ordered:
		var c: EvoTypes.HexCell = state.cells[hex_id]
		if not EvoWorldCoords.is_water_cell(c, sea_level):
			var p := EvoWorldCoords.hex_to_xz(c.q, c.r)
			land_centers.append(Vector2(p.x, p.z))

	for idx in range(_hex_ids_ordered.size()):
		var hex_id := _hex_ids_ordered[idx]
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		var tex_u := (float(idx) + 0.5) / tex_w
		var is_water := EvoWorldCoords.is_water_cell(cell, sea_level)
		var center_xz := EvoWorldCoords.hex_to_xz(cell.q, cell.r)
		var biome_code := float(int(BIOME_INDEX[cell.biome])) / 8.0

		if is_water:
			_append_water_seabed_hex(st, center_xz, tex_u, land_centers)
		else:
			_append_land_hex_column(st, state, cell, center_xz, tex_u, biome_code, sea_level)

	_terrain_mesh_inst.mesh = EvoMeshPrimitives.finish(st)


func _append_land_hex_column(
	st: SurfaceTool,
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	center_xz: Vector3,
	tex_u: float,
	biome_code: float,
	sea_level: float
) -> void:
	var y_center := EvoWorldCoords.cell_top_y(cell, sea_level)
	var y_inner := y_center - CROWN_DROP
	var y_outer := y_inner - BEVEL_DROP
	var y_bot := EvoWorldCoords.SEA_FLOOR_Y

	var inner_pts := EvoWorldCoords.hex_corners_xz(Vector3(center_xz.x, y_inner, center_xz.z), INNER_RADIUS)
	var outer_pts := EvoWorldCoords.hex_corners_xz(Vector3(center_xz.x, y_outer, center_xz.z), OUTER_RADIUS)
	var unit_pts := EvoWorldCoords.hex_corners_xz(Vector3.ZERO, 1.0)

	var edge_is_water: Array[bool] = [false, false, false, false, false, false]
	var edge_is_void: Array[bool] = [false, false, false, false, false, false]
	var edge_skirt_bot_y: Array[float] = [y_bot, y_bot, y_bot, y_bot, y_bot, y_bot]
	var edge_emit_skirt: Array[bool] = [true, true, true, true, true, true]

	for e in range(6):
		var nid := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e])
		if not state.cells.has(nid):
			edge_is_water[e] = true
			edge_is_void[e] = true
		else:
			var nb: EvoTypes.HexCell = state.cells[nid]
			if EvoWorldCoords.is_water_cell(nb, sea_level):
				edge_is_water[e] = true
			else:
				var nb_y_outer := EvoWorldCoords.cell_top_y(nb, sea_level) - CROWN_DROP - BEVEL_DROP
				if nb_y_outer >= y_outer:
					edge_emit_skirt[e] = false
				else:
					edge_skirt_bot_y[e] = maxf(y_bot, nb_y_outer - 0.04)

	var sand_inner: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var sand_outer: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in range(6):
		var touches_water := edge_is_water[(i + 5) % 6] or edge_is_water[i]
		if touches_water:
			sand_outer[i] = 1.0 if y_center < 0.72 else 0.45
			if y_center < 0.34:
				sand_inner[i] = 0.48
			elif y_center < 0.65:
				sand_inner[i] = 0.20

	var v_center := Vector3(center_xz.x, y_center, center_xz.z)
	var c_center := Color(0.0, 0.0, biome_code, 0.0)
	var uv2_top := Vector2(tex_u, 0.0)
	var uv2_bevel := Vector2(tex_u, 0.5)
	var uv2_cliff := Vector2(tex_u, 1.0)

	for i in range(6):
		var n := (i + 1) % 6
		var uv_in_i := Vector2(unit_pts[i].x * INNER_RADIUS, unit_pts[i].z * INNER_RADIUS)
		var uv_in_n := Vector2(unit_pts[n].x * INNER_RADIUS, unit_pts[n].z * INNER_RADIUS)
		var uv_out_i := Vector2(unit_pts[i].x * OUTER_RADIUS, unit_pts[i].z * OUTER_RADIUS)
		var uv_out_n := Vector2(unit_pts[n].x * OUTER_RADIUS, unit_pts[n].z * OUTER_RADIUS)

		var c_in_i := Color(sand_inner[i], 0.0, biome_code, 0.0)
		var c_in_n := Color(sand_inner[n], 0.0, biome_code, 0.0)
		var c_out_i := Color(sand_outer[i], 0.0, biome_code, 0.0)
		var c_out_n := Color(sand_outer[n], 0.0, biome_code, 0.0)
		var c_cliff_i := Color(sand_outer[i], 0.0, biome_code, 1.0)
		var c_cliff_n := Color(sand_outer[n], 0.0, biome_code, 1.0)

		EvoMeshPrimitives.tri_uv2(st, v_center, inner_pts[i], inner_pts[n], c_center, c_in_i, c_in_n, Vector2.ZERO, uv_in_i, uv_in_n, uv2_top)
		EvoMeshPrimitives.quad_uv2(st, inner_pts[n], inner_pts[i], outer_pts[i], outer_pts[n], c_in_n, c_in_i, c_out_i, c_out_n, uv_in_n, uv_in_i, uv_out_i, uv_out_n, uv2_bevel)

		if edge_emit_skirt[i]:
			var sb_y := edge_skirt_bot_y[i]
			var bot_i := Vector3(center_xz.x + unit_pts[i].x * SKIRT_BOTTOM_RADIUS, sb_y, center_xz.z + unit_pts[i].z * SKIRT_BOTTOM_RADIUS)
			var bot_n := Vector3(center_xz.x + unit_pts[n].x * SKIRT_BOTTOM_RADIUS, sb_y, center_xz.z + unit_pts[n].z * SKIRT_BOTTOM_RADIUS)
			EvoMeshPrimitives.quad_uv2(st, outer_pts[n], outer_pts[i], bot_i, bot_n, c_cliff_n, c_cliff_i, c_cliff_i, c_cliff_n, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_cliff)

		if edge_is_void[i]:
			var ap_in_i := Vector3(center_xz.x + unit_pts[i].x * OUTER_RADIUS, -0.06, center_xz.z + unit_pts[i].z * OUTER_RADIUS)
			var ap_in_n := Vector3(center_xz.x + unit_pts[n].x * OUTER_RADIUS, -0.06, center_xz.z + unit_pts[n].z * OUTER_RADIUS)
			var ap_mid_i := Vector3(center_xz.x + unit_pts[i].x * 1.42, -0.48, center_xz.z + unit_pts[i].z * 1.42)
			var ap_mid_n := Vector3(center_xz.x + unit_pts[n].x * 1.42, -0.48, center_xz.z + unit_pts[n].z * 1.42)
			var ap_out_i := Vector3(center_xz.x + unit_pts[i].x * APRON_OUTER_RADIUS, OCEAN_FLOOR_Y + 0.02, center_xz.z + unit_pts[i].z * APRON_OUTER_RADIUS)
			var ap_out_n := Vector3(center_xz.x + unit_pts[n].x * APRON_OUTER_RADIUS, OCEAN_FLOOR_Y + 0.02, center_xz.z + unit_pts[n].z * APRON_OUTER_RADIUS)
			var c_ap := Color(1.0, 1.0, 6.0 / 8.0, 0.0)
			EvoMeshPrimitives.quad_uv2(st, ap_in_n, ap_in_i, ap_mid_i, ap_mid_n, c_ap, c_ap, c_ap, c_ap, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_top)
			EvoMeshPrimitives.quad_uv2(st, ap_mid_n, ap_mid_i, ap_out_i, ap_out_n, c_ap, c_ap, c_ap, c_ap, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_top)


func _sample_seabed_y(wx: float, wz: float, land_centers: Array[Vector2]) -> float:
	if land_centers.is_empty():
		return OCEAN_FLOOR_Y + 0.02
	var min_d_sq := INF
	for lc: Vector2 in land_centers:
		var dx := wx - lc.x
		var dz := wz - lc.y
		var d_sq := dx * dx + dz * dz
		if d_sq < min_d_sq:
			min_d_sq = d_sq
	var d := sqrt(min_d_sq)
	var organic := sin(wx * 1.37 + wz * 0.89) * 0.07 + cos(wx * 0.71 - wz * 1.53) * 0.05
	var t := clampf((d + organic - 0.90) / 1.85, 0.0, 1.0)
	var smooth_t := t * t * (3.0 - 2.0 * t)
	return lerpf(-0.07, OCEAN_FLOOR_Y + 0.02, smooth_t)


func _append_water_seabed_hex(
	st: SurfaceTool,
	center_xz: Vector3,
	tex_u: float,
	land_centers: Array[Vector2]
) -> void:
	var unit_pts := EvoWorldCoords.hex_corners_xz(Vector3.ZERO, 1.0)
	var y_center := _sample_seabed_y(center_xz.x, center_xz.z, land_centers)
	var mid_pts := PackedVector3Array()
	var outer_pts := PackedVector3Array()
	mid_pts.resize(6)
	outer_pts.resize(6)
	for i in range(6):
		var mx := center_xz.x + unit_pts[i].x * 0.55
		var mz := center_xz.z + unit_pts[i].z * 0.55
		var ox := center_xz.x + unit_pts[i].x * 1.003
		var oz := center_xz.z + unit_pts[i].z * 1.003
		mid_pts[i] = Vector3(mx, _sample_seabed_y(mx, mz, land_centers), mz)
		outer_pts[i] = Vector3(ox, _sample_seabed_y(ox, oz, land_centers), oz)

	var v_center := Vector3(center_xz.x, y_center, center_xz.z)
	var c_seabed := Color(0.0, 1.0, 6.0 / 8.0, 0.0)
	var uv2_top := Vector2(tex_u, 0.0)

	for i in range(6):
		var n := (i + 1) % 6
		var uv_m_i := Vector2(unit_pts[i].x * 0.55, unit_pts[i].z * 0.55)
		var uv_m_n := Vector2(unit_pts[n].x * 0.55, unit_pts[n].z * 0.55)
		var uv_o_i := Vector2(unit_pts[i].x, unit_pts[i].z)
		var uv_o_n := Vector2(unit_pts[n].x, unit_pts[n].z)

		EvoMeshPrimitives.tri_uv2(st, v_center, mid_pts[i], mid_pts[n], c_seabed, c_seabed, c_seabed, Vector2.ZERO, uv_m_i, uv_m_n, uv2_top)
		EvoMeshPrimitives.quad_uv2(st, mid_pts[n], mid_pts[i], outer_pts[i], outer_pts[n], c_seabed, c_seabed, c_seabed, c_seabed, uv_m_n, uv_m_i, uv_o_i, uv_o_n, uv2_top)


# ============================================================================
# 3D MOUNTAIN PEAKS
# ============================================================================

func _rebuild_mountains(state: EvoTypes.WorldState) -> void:
	var peak_xforms: Array[Array] = [[], [], []]
	var sea_level := state.sea_level

	for hex_id in _hex_ids_ordered:
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if cell.biome != "high_mountain" or EvoWorldCoords.is_water_cell(cell, sea_level):
			continue
		var center_xz := EvoWorldCoords.hex_to_xz(cell.q, cell.r)
		var top_y := EvoWorldCoords.cell_top_y(cell, sea_level)
		var seed_val := EvoWorldCoords.hex_hash(cell.q, cell.r, 17)
		var variant := seed_val % 3
		var yaw := EvoWorldCoords.hash_float(seed_val, 3) * TAU
		var sx := lerpf(0.90, 1.02, EvoWorldCoords.hash_float(seed_val, 7))
		var sy := lerpf(0.60, 0.78, EvoWorldCoords.hash_float(seed_val, 11))
		var ox := (EvoWorldCoords.hash_float(seed_val, 13) - 0.5) * 0.06
		var oz := (EvoWorldCoords.hash_float(seed_val, 19) - 0.5) * 0.06
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
		peak_xforms[variant].append(Transform3D(basis, Vector3(center_xz.x + ox, top_y - 0.03, center_xz.z + oz)))

	for v in range(3):
		EvoMeshPrimitives.apply_multimesh_transforms(_mountain_multis[v], peak_xforms[v])
