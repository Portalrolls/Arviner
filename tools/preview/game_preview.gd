extends Node
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	SessionState.selected_map = a[0].replace("_", " ")
	SessionState.selected_mode = a[1].replace("_", " ")
	var g: Node = load("res://scenes/game.tscn").instantiate()
	add_child(g)
	await get_tree().create_timer(6.0).timeout
	var pl = g.player
	if g.bomb:
		pl.global_position = g.bomb.sites[0] + Vector3(0, 0.3, 0)
		Input.action_press("interact")
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/g_%s_plant.png" % a[0])
		await get_tree().create_timer(3.0).timeout
		print("STATE ", g.bomb.state, " site ", g.bomb.bomb_site)
		Input.action_release("interact")
		pl.rotation.y += 0.0
	Input.action_press("fire")
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/g_%s.png" % a[0])
	get_tree().quit()
