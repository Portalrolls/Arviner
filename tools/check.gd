extends Node
## Loads every script and scene; prints failures. Run scene tools/check.tscn headless.
func _ready() -> void:
	var bad := 0
	for dir in ["res://scripts", "res://scenes", "res://tools/preview"]:
		bad += _scan(dir)
	print("CHECK DONE, failures: ", bad)
	get_tree().quit(1 if bad > 0 else 0)

func _scan(dir: String) -> int:
	var bad := 0
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			var r = load(dir + "/" + f)
			if r == null:
				print("FAIL ", dir + "/" + f)
				bad += 1
	for sub in d.get_directories():
		bad += _scan(dir + "/" + sub)
	return bad
