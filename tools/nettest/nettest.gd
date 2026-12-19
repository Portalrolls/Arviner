extends Node
# usage: -- host|client PASSWORD
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Net.status.connect(func(s): print("[", a[0], "] status: ", s))
	Net.accepted.connect(func(): print("[", a[0], "] ACCEPTED map=", Net.room.map))
	if a[0] == "host":
		print("host err=", Net.host(27999, "HOSTY", "pw1", "VALLEY OUTPOST"))
		await get_tree().create_timer(40.0).timeout
	else:
		print("join err=", Net.join("127.0.0.1", 27999, "CLIENTY", a[1]))
		await get_tree().create_timer(5.0).timeout
	Net.close()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
