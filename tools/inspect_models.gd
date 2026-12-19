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
