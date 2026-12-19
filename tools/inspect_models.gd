extends SceneTree

func _initialize() -> void:
	var manifest_path := "res://assets/models/polyhaven/manifest.json"
	if not FileAccess.file_exists(manifest_path):
		print("[MODEL_INSPECT] manifest missing; asset fetch step did not run")
		quit()
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not parsed is Dictionary:
		push_error("[MODEL_INSPECT] invalid manifest")
		quit(1)
		return
	var models: Dictionary = parsed.get("models", {})
	for asset_id in models:
		var scene_path: String = models[asset_id].get("scene", "")
		print("[MODEL_INSPECT] ", asset_id, " -> ", scene_path)
		if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
			push_error("[MODEL_INSPECT] missing imported scene: " + scene_path)
			continue
		var packed = load(scene_path)
		if not packed is PackedScene:
			push_error("[MODEL_INSPECT] asset is not a PackedScene: " + scene_path)
			continue
		var root: Node = packed.instantiate()
		_dump_node(root, 0)
		root.free()

	# Exercise the first-person pistol assembly, not just the raw GLTF import.
	var pistol := WeaponModels.build("pistol")
	for required_node in ["Muzzle", "Eject", "Sight", "RightGrip", "LeftGrip", "MagWell", "Slide", "Mag"]:
		if pistol.get_node_or_null(required_node) == null:
			push_error("[MODEL_INSPECT] pistol rig missing node: " + required_node)
	if pistol.get_node_or_null("PolyHavenServicePistol") == null:
		print("[MODEL_INSPECT] pistol uses procedural fallback (model asset unavailable)")
	else:
		print("[MODEL_INSPECT] pistol rig uses imported Service Pistol with slide + magazine nodes")
	pistol.free()

	# Exercise the imported machete and its first-person grip markers.
	var knife := WeaponModels.build("knife")
	if knife.get_node_or_null("PolyHavenMachete") == null:
		push_error("[MODEL_INSPECT] imported machete viewmodel did not instantiate")
	if knife.get_node_or_null("Tip") == null or knife.get_node_or_null("RightGrip") == null:
		push_error("[MODEL_INSPECT] machete viewmodel is missing melee markers")
	knife.free()

	var grenade_path := "res://assets/models/polyhaven/stick_grenade/model.gltf"
	if not ResourceLoader.exists(grenade_path) or not (load(grenade_path) is PackedScene):
		push_error("[MODEL_INSPECT] stick grenade model did not import")
	var grenade_instance = preload("res://scripts/weapons/grenade.gd").new()
	root.add_child(grenade_instance)
	if grenade_instance.get_node_or_null("PolyHavenStickGrenade") == null:
		push_error("[MODEL_INSPECT] grenade gameplay visual did not instantiate")
	grenade_instance.free()

	# Exercise the imported barrel model through the same map helper used by gameplay.
	var map := MapBase.new()
	map.geo = NavigationRegion3D.new()
	map.add_child(map.geo)
	root.add_child(map)
	map.barrel(Vector3.ZERO)
	if map.geo.get_child_count() != 1:
		push_error("[MODEL_INSPECT] imported barrel prop did not instantiate")
	map.crate(Vector3(2, 0, 0), 1.0, 0.0, 0)
	if map.geo.get_child_count() != 2:
		push_error("[MODEL_INSPECT] imported military crate did not instantiate")
	var cart := map.imported_prop("industrial_storage_cart", Vector3(4, 0, 0), Vector3(1.55, 1.4, 1.05), "metal")
	if cart == null:
		push_error("[MODEL_INSPECT] industrial storage cart did not instantiate")
	if map.generator_prop(Vector3(6, 0, 0)) == null:
		push_error("[MODEL_INSPECT] portable generator prop did not instantiate")
	if map.flood_light(Vector3(8, 0, 0)) == null:
		push_error("[MODEL_INSPECT] single floodlight prop did not instantiate")
	if map.security_camera(Vector3(10, 4, 0)) == null:
		push_error("[MODEL_INSPECT] security camera prop did not instantiate")
	if map.imported_visual("old_gas_mask", Vector3(12, 1.8, 0), Vector3.ONE * 0.8) == null:
		push_error("[MODEL_INSPECT] hanging gas mask prop did not instantiate")
	map.free()

	# Exercise the breakable-glass scene setup and its shader resource.
	var glass = preload("res://scripts/world/breakable_glass.gd").new()
	glass.setup(Vector2(2.4, 1.1))
	if glass.get_node_or_null("GlassSurface") == null or glass.get_node_or_null("GlassCollision") == null:
		push_error("[MODEL_INSPECT] breakable glass setup is incomplete")
	glass.free()
	quit()


func _dump_node(node: Node, depth: int) -> void:
	var prefix := "  ".repeat(depth)
	print("[MODEL_INSPECT] ", prefix, node.name, " <", node.get_class(), ">")
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh:
			print("[MODEL_INSPECT] ", prefix, "  AABB=", mesh_node.get_aabb())
			print("[MODEL_INSPECT] ", prefix, "  transform=", mesh_node.transform)
			print("[MODEL_INSPECT] ", prefix, "  surfaces=", mesh_node.mesh.get_surface_count())
	for child in node.get_children():
		_dump_node(child, depth + 1)
