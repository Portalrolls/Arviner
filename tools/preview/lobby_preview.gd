extends Node
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var lobby = load("res://scenes/main.tscn").instantiate()
	add_child(lobby)
	await get_tree().create_timer(1.5).timeout
	for sec in args:
		lobby._show_section(sec)
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lobby_%s.png" % sec)
	get_tree().quit()
