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
const OCEAN_SUBDIVS: int = 96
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

const LENS_UNCLAIMED_SLATE := Color("#344150")
const LENS_HEALTH_IDLE := Color("#364656")
const GOLD_HIGHLIGHT := Color("#F2C97D")

var _terrain_mesh_inst := MeshInstance3D.new()
var _terrain_mat := ShaderMaterial.new()
var _water_mesh_inst := MeshInstance3D.new()
var _water_mat := ShaderMaterial.new()
var _ocean_floor_inst := MeshInstance3D.new()

var _mountain_multis: Array[MultiMeshInstance3D] = []
var _rock_multis: Array[MultiMeshInstance3D] = []
var _prop_mat: StandardMaterial3D

var _selected_ring := MeshInstance3D.new()
var _selected_ring_mat := StandardMaterial3D.new()
var _hover_ring := MeshInstance3D.new()
var _hover_ring_mat := StandardMaterial3D.new()
var _brush_rings := MultiMeshInstance3D.new()
var _brush_rings_mat := StandardMaterial3D.new()

var _hex_ids_ordered: Array[String] = []
var _hex_index_by_id: Dictionary = {}
var _hex_data_img: Image = null
var _hex_data_tex: ImageTexture = null

var _built_sea_level: float = -1.0
var _sea_level: float = 0.12
var _active_lens: String = "biome"
var _selected_hex_id: String = ""
var _hover_hex_id: String = ""
var _brush_hex_ids: Array[String] = []
var _selected_ring_base_y: float = 0.0
var _pulse_time: float = 0.0


func _init() -> void:
	name = "HexTerrain3D"
	_setup_terrain_node()
	_setup_mountain_and_rock_nodes()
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
	highlighted_lineage_id: String = ""
) -> void:
	_built_sea_level = state.sea_level
	_sea_level = state.sea_level
	_active_lens = active_lens
	_selected_hex_id = selected_hex_id

	_water_mesh_inst.position.y = EvoWorldCoords.WATER_Y
	_terrain_mat.set_shader_parameter("water_level_y", EvoWorldCoords.WATER_Y)
	_water_mat.set_shader_parameter("water_level_y", EvoWorldCoords.WATER_Y)

	_build_hex_index(state)
	_build_terrain_mesh(state)
	_rebuild_mountains_and_rocks(state)
	update_lens(state, active_lens, selected_deme_id, highlighted_lineage_id)
	update_selection(state, selected_hex_id, _hover_hex_id, _brush_hex_ids)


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

	var ref_deme_id := _resolve_diplomacy_ref_deme(state, selected_deme_id)
	var trade_partners: Dictionary = {}
	if active_lens == "diplomacy" and ref_deme_id != "":
		for flow: EvoTypes.HexEdgeFlow in state.active_flows:
			if flow.flow_type == "exchange":
				if flow.from_deme_id == ref_deme_id and flow.to_deme_id != "":
					trade_partners[flow.to_deme_id] = true
				elif flow.to_deme_id == ref_deme_id and flow.from_deme_id != "":
					trade_partners[flow.from_deme_id] = true

	var hex_count := _hex_ids_ordered.size()
	for i in range(hex_count):
		var hex_id := _hex_ids_ordered[i]
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		var is_water := EvoWorldCoords.is_water_cell(cell, state.sea_level)
		_write_cell_texels(
			i,
			state,
			cell,
			is_water,
			active_lens,
			ref_deme_id,
			highlighted_lineage_id,
			trade_partners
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
		var center_col := Color(1.48, 0.90, 0.14, 0.92) # HDR warm amber center
		var outer_col := Color(0.16, 1.32, 1.18, 0.85)  # HDR crisp teal footprint
		for i in range(valid_brush.size()):
			var bid := valid_brush[i]
			var bpos := EvoWorldCoords.hex_id_to_world(state, bid, 0.026)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, bpos))
			mm.set_instance_color(i, center_col if bid == hover_hex_id else outer_col)
		_brush_rings.visible = true


func set_sea_level(sea_level: float) -> void:
	_sea_level = sea_level
	var water_y := EvoWorldCoords.WATER_Y
	if _built_sea_level >= 0.0:
		water_y = EvoWorldCoords.WATER_Y + clampf((sea_level - _built_sea_level) * 0.55, -0.25, 0.25)
	_water_mesh_inst.position.y = water_y
	_terrain_mat.set_shader_parameter("water_level_y", water_y)
	_water_mat.set_shader_parameter("water_level_y", water_y)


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


func _setup_mountain_and_rock_nodes() -> void:
	_prop_mat = EvoWorldMeshKit.make_vertex_color_material(0.86, 0.0)

	for v in range(3):
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MountainPeaks%d" % v
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = EvoWorldMeshKit.get_mountain_peak_mesh(v)
		mmi.multimesh = mm
		mmi.material_override = _prop_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visible = false
		add_child(mmi)
		_mountain_multis.append(mmi)

	for v in range(2):
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "RockClusters%d" % v
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = EvoWorldMeshKit.get_rock_cluster_mesh(v)
		mmi.multimesh = mm
		mmi.material_override = _prop_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visible = false
		add_child(mmi)
		_rock_multis.append(mmi)


func _setup_ocean_nodes() -> void:
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(OCEAN_SIZE, OCEAN_SIZE)
	water_plane.subdivide_width = OCEAN_SUBDIVS
	water_plane.subdivide_depth = OCEAN_SUBDIVS

	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("water_level_y", EvoWorldCoords.WATER_Y)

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
	_selected_ring.mesh = _build_hex_ring_mesh(0.81, 0.875, 0.935, 0.052)
	_selected_ring.material_override = _selected_ring_mat
	_selected_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selected_ring.visible = false
	add_child(_selected_ring)

	_hover_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_ring_mat.albedo_color = Color(1.12, 1.22, 1.32, 0.84)
	_hover_ring.name = "HoverRing"
	_hover_ring.mesh = _build_hex_ring_mesh(0.875, 0.915, 0.955, 0.036)
	_hover_ring.material_override = _hover_ring_mat
	_hover_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_ring.visible = false
	add_child(_hover_ring)

	_brush_rings_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brush_rings_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brush_rings_mat.vertex_color_use_as_albedo = true
	_brush_rings_mat.vertex_color_is_srgb = false
	var brush_mm := MultiMesh.new()
	brush_mm.transform_format = MultiMesh.TRANSFORM_3D
	brush_mm.use_colors = true
	brush_mm.mesh = _build_hex_ring_mesh(0.84, 0.895, 0.945, 0.044)
	_brush_rings.name = "BrushRings"
	_brush_rings.multimesh = brush_mm
	_brush_rings.material_override = _brush_rings_mat
	_brush_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brush_rings.visible = false
	add_child(_brush_rings)


# ============================================================================
# BATCHED HEX TERRAIN MESH BUILDER (1 SINGLE ARRAYMESH / 1 DRAW CALL)
# ============================================================================

func _build_hex_index(state: EvoTypes.WorldState) -> void:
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


func _build_terrain_mesh(state: EvoTypes.WorldState) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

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

	st.generate_normals()
	_terrain_mesh_inst.mesh = st.commit()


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
	var bot_pts := EvoWorldCoords.hex_corners_xz(Vector3(center_xz.x, y_bot, center_xz.z), SKIRT_BOTTOM_RADIUS)
	var unit_pts := EvoWorldCoords.hex_corners_xz(Vector3.ZERO, 1.0)

	var edge_is_water: Array[bool] = [false, false, false, false, false, false]
	var edge_is_void: Array[bool] = [false, false, false, false, false, false]
	for e in range(6):
		var nid := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e])
		if not state.cells.has(nid):
			edge_is_water[e] = true
			edge_is_void[e] = true
		elif EvoWorldCoords.is_water_cell(state.cells[nid], sea_level):
			edge_is_water[e] = true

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

		# Crowned top face (clockwise from +Y)
		_emit_tri(st, v_center, inner_pts[i], inner_pts[n], c_center, c_in_i, c_in_n, Vector2.ZERO, uv_in_i, uv_in_n, uv2_top)
		# Sloping beveled rim (0.87 -> 0.99, dropping 0.06)
		_emit_quad(st, inner_pts[n], inner_pts[i], outer_pts[i], outer_pts[n], c_in_n, c_in_i, c_out_i, c_out_n, uv_in_n, uv_in_i, uv_out_i, uv_out_n, uv2_bevel)
		# Stratified cliff skirt down to SEA_FLOOR_Y
		_emit_quad(st, outer_pts[n], outer_pts[i], bot_pts[i], bot_pts[n], c_cliff_n, c_cliff_i, c_cliff_i, c_cliff_n, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_cliff)

		# Submerged sandy shoal apron along outer map perimeter fading smoothly into the abyssal ocean floor
		if edge_is_void[i]:
			var ap_in_i := Vector3(center_xz.x + unit_pts[i].x * OUTER_RADIUS, -0.06, center_xz.z + unit_pts[i].z * OUTER_RADIUS)
			var ap_in_n := Vector3(center_xz.x + unit_pts[n].x * OUTER_RADIUS, -0.06, center_xz.z + unit_pts[n].z * OUTER_RADIUS)
			var ap_mid_i := Vector3(center_xz.x + unit_pts[i].x * 1.42, -0.48, center_xz.z + unit_pts[i].z * 1.42)
			var ap_mid_n := Vector3(center_xz.x + unit_pts[n].x * 1.42, -0.48, center_xz.z + unit_pts[n].z * 1.42)
			var ap_out_i := Vector3(center_xz.x + unit_pts[i].x * APRON_OUTER_RADIUS, OCEAN_FLOOR_Y + 0.02, center_xz.z + unit_pts[i].z * APRON_OUTER_RADIUS)
			var ap_out_n := Vector3(center_xz.x + unit_pts[n].x * APRON_OUTER_RADIUS, OCEAN_FLOOR_Y + 0.02, center_xz.z + unit_pts[n].z * APRON_OUTER_RADIUS)
			var c_ap := Color(1.0, 1.0, 6.0 / 8.0, 0.0)
			_emit_quad(st, ap_in_n, ap_in_i, ap_mid_i, ap_mid_n, c_ap, c_ap, c_ap, c_ap, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_top)
			_emit_quad(st, ap_mid_n, ap_mid_i, ap_out_i, ap_out_n, c_ap, c_ap, c_ap, c_ap, uv_out_n, uv_out_i, uv_out_i, uv_out_n, uv2_top)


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
	# Organic shoal undulation so turquoise coastal lagoons flow naturally around islands with ZERO hex stepping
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
	# Continuous smooth seabed mesh (full radius = 1.003) seamlessly meeting adjacent ocean hexes & outer abyssal floor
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

		_emit_tri(st, v_center, mid_pts[i], mid_pts[n], c_seabed, c_seabed, c_seabed, Vector2.ZERO, uv_m_i, uv_m_n, uv2_top)
		_emit_quad(st, mid_pts[n], mid_pts[i], outer_pts[i], outer_pts[n], c_seabed, c_seabed, c_seabed, c_seabed, uv_m_n, uv_m_i, uv_o_i, uv_o_n, uv2_top)


# ============================================================================
# 3D MOUNTAIN PEAKS & ROCK CLUSTERS
# ============================================================================

func _rebuild_mountains_and_rocks(state: EvoTypes.WorldState) -> void:
	var peak_xforms: Array[Array] = [[], [], []]
	var rock_xforms: Array[Array] = [[], []]
	var sea_level := state.sea_level

	for hex_id in _hex_ids_ordered:
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if EvoWorldCoords.is_water_cell(cell, sea_level):
			continue
		var center_xz := EvoWorldCoords.hex_to_xz(cell.q, cell.r)
		var top_y := EvoWorldCoords.cell_top_y(cell, sea_level)
		var seed_val := _cell_hash(cell.q, cell.r, 17)

		if cell.biome == "high_mountain":
			var variant := seed_val % 3
			var yaw := _hash_float(seed_val, 3) * TAU
			var sx := lerpf(0.90, 1.02, _hash_float(seed_val, 7))
			var sy := lerpf(0.60, 0.78, _hash_float(seed_val, 11))
			var ox := (_hash_float(seed_val, 13) - 0.5) * 0.06
			var oz := (_hash_float(seed_val, 19) - 0.5) * 0.06
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
			peak_xforms[variant].append(Transform3D(basis, Vector3(center_xz.x + ox, top_y - 0.03, center_xz.z + oz)))

			# Flanking alpine boulders on outer ledge
			for k in range(2):
				var r_ang := yaw + 0.9 + float(k) * 2.8 + _hash_float(seed_val, 29 + k) * 0.6
				var r_dist := lerpf(0.56, 0.68, _hash_float(seed_val, 37 + k))
				var r_sc := lerpf(0.95, 1.28, _hash_float(seed_val, 43 + k))
				var rb := Basis(Vector3.UP, r_ang * 1.7).scaled(Vector3(r_sc, r_sc * 0.9, r_sc))
				rock_xforms[(seed_val + k) % 2].append(
					Transform3D(rb, Vector3(center_xz.x + cos(r_ang) * r_dist, top_y - 0.02, center_xz.z + sin(r_ang) * r_dist))
				)
			continue

		if not cell.deme_ids.is_empty() or cell.land_use != "wild":
			continue

		var is_steep := false
		for dir_idx in range(6):
			var nid := EvoWorldCoords.neighbor_id(cell, dir_idx)
			if state.cells.has(nid):
				var nb: EvoTypes.HexCell = state.cells[nid]
				if top_y - EvoWorldCoords.cell_top_y(nb, sea_level) >= 0.28:
					is_steep = true
					break

		if cell.biome == "arid_steppe" or cell.biome == "tundra" or is_steep:
			var count := 2 if (cell.biome == "arid_steppe" and seed_val % 2 == 0) else 1
			for k in range(count):
				var ang := _hash_float(seed_val, 53 + k * 7) * TAU
				var dist := lerpf(0.50, 0.66, _hash_float(seed_val, 61 + k * 7))
				var sc := lerpf(0.76, 1.16, _hash_float(seed_val, 71 + k * 7))
				var rb := Basis(Vector3.UP, ang * 2.1).scaled(Vector3(sc, sc * 0.85, sc))
				var rv := 0 if cell.biome == "arid_steppe" else ((seed_val + k) % 2)
				rock_xforms[rv].append(
					Transform3D(rb, Vector3(center_xz.x + cos(ang) * dist, top_y - 0.02, center_xz.z + sin(ang) * dist))
				)

	for v in range(3):
		_apply_multimesh_transforms(_mountain_multis[v], peak_xforms[v])
	for v in range(2):
		_apply_multimesh_transforms(_rock_multis[v], rock_xforms[v])


func _apply_multimesh_transforms(mmi: MultiMeshInstance3D, xforms: Array) -> void:
	var mm := mmi.multimesh
	if xforms.is_empty():
		mm.instance_count = 0
		mmi.visible = false
		return
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)
	mmi.visible = true


# ============================================================================
# PER-HEX LENS & ECOLOGICAL TEXTURE ENCODING
# ============================================================================

func _write_cell_texels(
	idx: int,
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	is_water: bool,
	active_lens: String,
	ref_deme_id: String,
	highlighted_lineage_id: String,
	trade_partners: Dictionary
) -> void:
	var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
	var land_use_code := 0.5 if cell.land_use == "crops" else (1.0 if cell.land_use == "pasture" else 0.0)
	var ruins_code := 1.0 if cell.has_ruins else 0.0

	var top_col: Color
	var lens_blend: float = 0.0
	var rim_col := Color.BLACK
	var rim_strength: float = 0.0

	if is_water:
		top_col = EvoUiStyle.BIOME_COLORS["ocean"]
		lens_blend = 0.0 if active_lens == "biome" else 0.35
	else:
		var biome_base: Color = EvoUiStyle.BIOME_COLORS[cell.biome]
		var owner_info := _resolve_cell_owner(state, cell)
		var owner_deme: EvoTypes.Deme = owner_info["deme"]
		var is_urban: bool = owner_info["is_urban"]

		match active_lens:
			"food":
				lens_blend = 1.0
				var rel_res := clampf(cell.current_resources / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
				var abs_res := clampf(cell.current_resources / 310.0, 0.0, 1.0)
				var food_score := clampf(rel_res * 0.42 + abs_res * 0.58, 0.0, 1.0)
				top_col = _food_heatmap_color(food_score)
				if k_ratio < 0.60:
					rim_col = EvoUiStyle.STATUS_DANGER
					rim_strength = 0.90
				elif k_ratio < 0.85:
					rim_col = EvoUiStyle.STATUS_WARN
					rim_strength = 0.54
				else:
					rim_col = top_col.lightened(0.20)
					rim_strength = 0.26

			"health":
				lens_blend = 1.0
				if owner_deme != null:
					var h_res := _health_lens_color(owner_deme, is_urban)
					top_col = h_res["fill"]
					rim_col = h_res["rim"]
					rim_strength = h_res["rim_strength"]
				else:
					top_col = LENS_HEALTH_IDLE.lerp(biome_base, 0.16)

			"diplomacy":
				lens_blend = 1.0
				if owner_deme != null:
					var d_res := _diplomacy_lens_color(state, owner_deme, is_urban, ref_deme_id, trade_partners)
					top_col = d_res["fill"]
					rim_col = d_res["rim"]
					rim_strength = d_res["rim_strength"]
				else:
					top_col = LENS_UNCLAIMED_SLATE.lerp(biome_base, 0.12)

			"territory":
				lens_blend = 1.0
				if owner_deme != null:
					var f_col := _resolve_deme_color(state, owner_deme)
					top_col = f_col if is_urban else f_col.lerp(biome_base, 0.24)
					rim_col = f_col.lightened(0.26)
					rim_strength = 0.72 if is_urban else 0.48
					if highlighted_lineage_id != "":
						if owner_deme.lineage_id == highlighted_lineage_id:
							rim_col = GOLD_HIGHLIGHT
							rim_strength = 1.0
						else:
							top_col = top_col.lerp(LENS_UNCLAIMED_SLATE, 0.52)
							rim_strength *= 0.35
				else:
					top_col = LENS_UNCLAIMED_SLATE.lerp(biome_base, 0.24)

			_: # "biome"
				lens_blend = 0.0
				top_col = biome_base
				if owner_deme != null:
					var f_col := _resolve_deme_color(state, owner_deme)
					rim_col = f_col
					rim_strength = 0.68 if is_urban else 0.36
					if highlighted_lineage_id != "" and owner_deme.lineage_id == highlighted_lineage_id:
						rim_col = GOLD_HIGHLIGHT
						rim_strength = 0.96

	var lin_top := top_col.srgb_to_linear()
	var lin_rim := rim_col.srgb_to_linear()
	_hex_data_img.set_pixel(idx, 0, Color(lin_top.r, lin_top.g, lin_top.b, lens_blend))
	_hex_data_img.set_pixel(idx, 1, Color(lin_rim.r, lin_rim.g, lin_rim.b, rim_strength))
	_hex_data_img.set_pixel(idx, 2, Color(k_ratio, land_use_code, ruins_code, 1.0))


func _food_heatmap_color(ratio: float) -> Color:
	var scarce: Color = EvoUiStyle.LENS_COLORS["food_scarce"]
	var moderate: Color = EvoUiStyle.LENS_COLORS["food_moderate"]
	var rich: Color = EvoUiStyle.LENS_COLORS["food_rich"]
	var abundant: Color = EvoUiStyle.LENS_COLORS["food_abundant"]
	if ratio < 0.35:
		return scarce.lerp(moderate, ratio / 0.35)
	if ratio < 0.72:
		return moderate.lerp(rich, (ratio - 0.35) / 0.37)
	return rich.lerp(abundant, (ratio - 0.72) / 0.28)


func _health_lens_color(deme: EvoTypes.Deme, is_urban: bool) -> Dictionary:
	var healthy: Color = EvoUiStyle.LENS_COLORS["health_healthy"]
	var susceptible: Color = EvoUiStyle.LENS_COLORS["health_susceptible"]
	var risk: Color = EvoUiStyle.LENS_COLORS["health_risk"]
	var epidemic: Color = EvoUiStyle.LENS_COLORS["health_epidemic"]
	var immune: Color = EvoUiStyle.LENS_COLORS["health_immune"]
	var fill: Color
	var rim: Color
	var rim_s: float
	if deme.infection_turns > 0:
		fill = epidemic
		rim = epidemic.lightened(0.35)
		rim_s = 0.95
	elif deme.immunity_turns > 0:
		fill = immune
		rim = immune.lightened(0.35)
		rim_s = 0.78
	elif deme.salubrity < 0.45:
		fill = risk.lerp(susceptible, clampf(deme.salubrity / 0.45, 0.0, 1.0))
		rim = risk.lightened(0.35)
		rim_s = 0.80
	elif deme.salubrity < 0.75:
		fill = susceptible.lerp(healthy, (deme.salubrity - 0.45) / 0.30)
		rim = susceptible.lightened(0.35)
		rim_s = 0.58
	else:
		fill = healthy.lerp(immune, clampf((deme.salubrity - 0.75) / 0.25, 0.0, 1.0))
		rim = healthy.lightened(0.35)
		rim_s = 0.62
	if not is_urban:
		fill = fill.lerp(LENS_HEALTH_IDLE, 0.28)
		rim_s *= 0.65
	return {"fill": fill, "rim": rim, "rim_strength": rim_s}


func _diplomacy_lens_color(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	is_urban: bool,
	ref_deme_id: String,
	trade_partners: Dictionary
) -> Dictionary:
	if ref_deme_id == "":
		var f_col := _resolve_deme_color(state, deme)
		var soft := f_col.lerp(LENS_UNCLAIMED_SLATE, 0.35 if is_urban else 0.55)
		return {"fill": soft, "rim": f_col.lightened(0.15), "rim_strength": 0.55 if is_urban else 0.32}

	var fill := Color("#64748B")
	var rim := Color("#94A3B8")
	var rim_s: float = 0.38

	if deme.id == ref_deme_id:
		fill = GOLD_HIGHLIGHT
		rim = Color("#FFF0BE")
		rim_s = 0.96
	else:
		var ref_deme: EvoTypes.Deme = state.demes[ref_deme_id]
		var pk := EvoTypes.make_pair_key(ref_deme_id, deme.id)
		var rel: EvoTypes.Relation = state.relations[pk] if state.relations.has(pk) else null
		var in_siege := deme.besieged_by_id == ref_deme_id or ref_deme.besieged_by_id == deme.id
		if in_siege or (rel != null and rel.feud_turns > 0):
			fill = EvoUiStyle.LENS_COLORS["diplomacy_feud"]
			rim = fill.lightened(0.32)
			rim_s = 0.90
		elif rel != null and (rel.vassal_of == ref_deme_id or rel.vassal_of == deme.id):
			fill = EvoUiStyle.LENS_COLORS["diplomacy_vassal"]
			rim = fill.lightened(0.32)
			rim_s = 0.84
		elif rel != null and rel.pact_turns > 0:
			fill = EvoUiStyle.LENS_COLORS["diplomacy_ally"]
			rim = fill.lightened(0.32)
			rim_s = 0.84
		elif trade_partners.has(deme.id) or (rel != null and rel.trade_count > 0):
			fill = EvoUiStyle.LENS_COLORS["diplomacy_trade"]
			rim = fill.lightened(0.32)
			rim_s = 0.78
		elif rel != null and rel.truce_turns > 0:
			fill = EvoUiStyle.LENS_COLORS["diplomacy_truce"]
			rim = fill.lightened(0.32)
			rim_s = 0.68
		elif rel != null and rel.trust >= 0.25:
			fill = (EvoUiStyle.LENS_COLORS["diplomacy_ally"] as Color).lightened(0.22)
			rim = fill.lightened(0.25)
			rim_s = 0.58
		elif rel != null and rel.trust <= -0.25:
			fill = EvoUiStyle.INTERACTION_COLORS["raid"]
			rim = fill.lightened(0.32)
			rim_s = 0.65

	if not is_urban:
		fill = fill.lerp(LENS_UNCLAIMED_SLATE, 0.24)
		rim_s *= 0.68
	return {"fill": fill, "rim": rim, "rim_strength": rim_s}


func _resolve_diplomacy_ref_deme(state: EvoTypes.WorldState, selected_deme_id: String) -> String:
	if selected_deme_id != "" and state.demes.has(selected_deme_id):
		return selected_deme_id
	if _selected_hex_id != "" and state.cells.has(_selected_hex_id):
		var c: EvoTypes.HexCell = state.cells[_selected_hex_id]
		if not c.deme_ids.is_empty() and state.demes.has(c.deme_ids[0]):
			return c.deme_ids[0]
	return ""


func _resolve_cell_owner(state: EvoTypes.WorldState, cell: EvoTypes.HexCell) -> Dictionary:
	if not cell.deme_ids.is_empty() and state.demes.has(cell.deme_ids[0]):
		return {"deme": state.demes[cell.deme_ids[0]], "is_urban": true}
	if cell.owner_deme_id != "" and (cell.land_use == "crops" or cell.land_use == "pasture") and state.demes.has(cell.owner_deme_id):
		return {"deme": state.demes[cell.owner_deme_id], "is_urban": false}
	return {"deme": null, "is_urban": false}


func _resolve_deme_color(state: EvoTypes.WorldState, deme: EvoTypes.Deme) -> Color:
	if deme.color != "":
		return Color.from_string(deme.color, Color("#E07A5F"))
	if state.strategies_catalog.has(deme.strategy_id):
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
		return Color.from_string(strat.color, Color("#E07A5F"))
	return Color("#E07A5F")


# ============================================================================
# GEOMETRY & HASH HELPERS
# ============================================================================

static func _emit_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	ca: Color,
	cb: Color,
	cc: Color,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	uv2: Vector2
) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.set_uv2(uv2)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.set_uv2(uv2)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.set_uv2(uv2)
	st.add_vertex(c)


static func _emit_quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	uv0: Vector2,
	uv1: Vector2,
	uv2_p: Vector2,
	uv3: Vector2,
	uv2_meta: Vector2
) -> void:
	_emit_tri(st, p0, p1, p2, c0, c1, c2, uv0, uv1, uv2_p, uv2_meta)
	_emit_tri(st, p0, p2, p3, c0, c2, c3, uv0, uv2_p, uv3, uv2_meta)


static func _build_hex_ring_mesh(r_in: float, r_mid: float, r_out: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_in := EvoWorldCoords.hex_corners_xz(Vector3(0.0, 0.0, 0.0), r_in)
	var p_mid := EvoWorldCoords.hex_corners_xz(Vector3(0.0, height, 0.0), r_mid)
	var p_out := EvoWorldCoords.hex_corners_xz(Vector3(0.0, 0.0, 0.0), r_out)
	var c_peak := Color.WHITE
	var c_edge := Color(0.84, 0.84, 0.84, 0.90)

	for i in range(6):
		var n := (i + 1) % 6
		# Inner rising bevel (inward + upward facing)
		_emit_quad(st, p_in[n], p_in[i], p_mid[i], p_mid[n], c_edge, c_edge, c_peak, c_peak, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
		# Outer falling bevel (outward + upward facing)
		_emit_quad(st, p_mid[n], p_mid[i], p_out[i], p_out[n], c_peak, c_peak, c_edge, c_edge, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

	st.generate_normals()
	return st.commit()


static func _cell_hash(q: int, r: int, salt: int) -> int:
	return absi((q * 73856093) ^ (r * 19349663) ^ (salt * 83492791))


static func _hash_float(seed_val: int, salt: int) -> float:
	var h := absi((seed_val * 2654435761) ^ (salt * 1597334677)) % 10000
	return float(h) / 10000.0
