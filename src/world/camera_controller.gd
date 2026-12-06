class_name EvoCameraController
extends EvoCameraRig3D


func fit_world(
	state: EvoTypes.WorldState,
	right_inset_px: float = 340.0,
	immediate: bool = false
) -> void:
	if state == null:
		reset_camera(immediate)
		return
	var bounds := EvoWorldCoords.map_bounds_xz(state)
	fit_map_bounds(bounds[0], bounds[1], right_inset_px, immediate)
