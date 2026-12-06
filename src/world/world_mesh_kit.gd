class_name EvoWorldMeshKit
extends RefCounted

# Thin compatibility facade forwarding to src/world/meshes/{mesh_primitives, nature_meshes, settlement_meshes, interaction_meshes}.gd.

static var _cache: Dictionary = EvoMeshPrimitives._cache


static func clear_cache() -> void:
	EvoMeshPrimitives.clear_cache()


static func make_vertex_color_material(roughness: float = 0.82, metallic: float = 0.0, cull_disabled: bool = false) -> StandardMaterial3D:
	return EvoMeshPrimitives.make_vertex_color_material(roughness, metallic, cull_disabled)


static func get_mountain_peak_mesh(variant: int = 0) -> ArrayMesh:
	return EvoNatureMeshes.get_mountain_peak_mesh(variant)


static func get_rock_cluster_mesh(variant: int = 0) -> ArrayMesh:
	return EvoNatureMeshes.get_rock_cluster_mesh(variant)


static func get_broadleaf_tree_mesh(variant: int = 0) -> ArrayMesh:
	return EvoNatureMeshes.get_broadleaf_tree_mesh(variant)


static func get_acacia_tree_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_acacia_tree_mesh()


static func get_pine_tree_mesh(variant: int = 0) -> ArrayMesh:
	return EvoNatureMeshes.get_pine_tree_mesh(variant)


static func get_cactus_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_cactus_mesh()


static func get_coastal_reeds_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_coastal_reeds_mesh()


static func get_ruins_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_ruins_mesh()


static func get_crop_patch_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_crop_patch_mesh()


static func get_windmill_tower_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_windmill_tower_mesh()


static func get_windmill_blades_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_windmill_blades_mesh()


static func get_pasture_pen_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_pasture_pen_mesh()


static func get_watchtower_mesh() -> ArrayMesh:
	return EvoNatureMeshes.get_watchtower_mesh()


static func get_tent_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_tent_mesh()


static func get_campfire_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_campfire_mesh()


static func get_cottage_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_cottage_mesh()


static func get_granary_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_granary_mesh()


static func get_longhouse_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_longhouse_mesh()


static func get_market_pavilion_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_market_pavilion_mesh()


static func get_citadel_keep_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_citadel_keep_mesh()


static func get_sanctuary_arch_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_sanctuary_arch_mesh()


static func get_observatory_dome_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_observatory_dome_mesh()


static func get_plaza_disk_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_plaza_disk_mesh()


static func get_wall_segment_mesh(tier: int = 1) -> ArrayMesh:
	return EvoSettlementMeshes.get_wall_segment_mesh(tier)


static func get_wall_tower_mesh(tier: int = 1) -> ArrayMesh:
	return EvoSettlementMeshes.get_wall_tower_mesh(tier)


static func get_wall_gate_mesh(tier: int = 1) -> ArrayMesh:
	return EvoSettlementMeshes.get_wall_gate_mesh(tier)


static func get_flagpole_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_flagpole_mesh()


static func get_banner_cloth_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_banner_cloth_mesh()


static func get_villager_mesh() -> ArrayMesh:
	return EvoSettlementMeshes.get_villager_mesh()


static func get_caravan_cart_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_caravan_cart_mesh()


static func get_tribute_cart_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_tribute_cart_mesh()


static func get_settler_wagon_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_settler_wagon_mesh()


static func get_warband_unit_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_warband_unit_mesh()


static func get_raider_unit_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_raider_unit_mesh()


static func get_catapult_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_catapult_mesh()


static func get_boulder_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_boulder_mesh()


static func get_pact_arch_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_pact_arch_mesh()


static func get_road_lantern_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_road_lantern_mesh()


static func get_barricade_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_barricade_mesh()


static func get_bridge_segment_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_bridge_segment_mesh()


static func get_crown_tether_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_crown_tether_mesh()


static func get_shield_dome_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_shield_dome_mesh()


static func get_boundary_post_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_boundary_post_mesh()


static func get_orb_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_orb_mesh()


static func get_tactical_arrowhead_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_tactical_arrowhead_mesh()


static func get_envoy_figure_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_envoy_figure_mesh()


static func get_standard_bearer_mesh() -> ArrayMesh:
	return EvoInteractionMeshes.get_standard_bearer_mesh()
