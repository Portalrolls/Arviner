extends Node
## Global session configuration chosen in the lobby and read by the match.

const MAPS := ["TRAINING RIG", "WAREHOUSE", "URBAN BLOCK", "INDUSTRIAL YARD", "VALLEY OUTPOST"]
const MODES := ["TRAINING RIG", "1V1 DUEL", "TEAM DEATHMATCH", "BOMB DEFUSAL"]
const PROFILE_PATH := "user://arviner_profile.cfg"
const DIFFICULTIES := ["Новичок", "Обычный", "Ветеран", "Элита"]

var selected_map := "TRAINING RIG"
var selected_mode := "TRAINING RIG"
var bots_per_team := 4
var difficulty := 1
var score_limit := 20
var mouse_sensitivity := 0.0022
var fov := 88.0
var master_volume := 0.8
var show_timestamp := true
var player_name := "OPERATOR"

var player_side := "ATTACK"    # bomb mode: ATTACK plants, DEFEND defuses
var rounds_to_win := 5
var credits := 2000
var owned: Array = ["carbine", "pistol", "knife"]
var loadout := {"PRIMARY": "carbine", "SIDEARM": "pistol", "MELEE": "knife"}
var fullscreen := false
var vsync := true
var fx_strength := 1.0                # bodycam filter intensity (0 = clean image)
var show_fps := false
var servers: Array = []               # saved servers: {"name","addr","port"}
var gear: Array = []                  # equipped gear item ids

var kills := 0
var deaths := 0
var team_score := {"BLUE": 0, "RED": 0}


func reset_match() -> void:
	kills = 0
	deaths = 0
	team_score = {"BLUE": 0, "RED": 0}


func difficulty_params() -> Dictionary:
	# reaction time (s), aim error (deg), accuracy, burst length, move speed mul, hp mul
	match difficulty:
		0: return {"react": 0.9, "aim": 4.2, "burst": 2, "speed": 0.85, "hp": 0.8, "dmg": 0.6}
		1: return {"react": 0.6, "aim": 2.8, "burst": 3, "speed": 1.0, "hp": 1.0, "dmg": 0.8}
		2: return {"react": 0.4, "aim": 1.8, "burst": 4, "speed": 1.08, "hp": 1.1, "dmg": 1.0}
		_: return {"react": 0.22, "aim": 1.0, "burst": 6, "speed": 1.15, "hp": 1.25, "dmg": 1.15}


func _ready() -> void:
	load_profile()
	apply_display()


func apply_display() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


func load_profile() -> void:
	var cf := ConfigFile.new()
	if cf.load(PROFILE_PATH) != OK:
		return
	credits = int(cf.get_value("p", "credits", credits))
	owned = cf.get_value("p", "owned", owned)
	loadout = cf.get_value("p", "loadout", loadout)
	gear = cf.get_value("p", "gear", gear)
	player_name = str(cf.get_value("p", "name", player_name))
	mouse_sensitivity = float(cf.get_value("p", "sens", mouse_sensitivity))
	fov = float(cf.get_value("p", "fov", fov))
	master_volume = float(cf.get_value("p", "vol", master_volume))
	show_timestamp = bool(cf.get_value("p", "stamp", show_timestamp))
	fullscreen = bool(cf.get_value("p", "fullscreen", fullscreen))
	vsync = bool(cf.get_value("p", "vsync", vsync))
	fx_strength = float(cf.get_value("p", "fx", fx_strength))
	show_fps = bool(cf.get_value("p", "fps", show_fps))
	servers = cf.get_value("p", "servers", servers)
	bots_per_team = int(cf.get_value("p", "bots", bots_per_team))
	difficulty = int(cf.get_value("p", "diff", difficulty))


func save_profile() -> void:
	var cf := ConfigFile.new()
	cf.set_value("p", "credits", credits)
	cf.set_value("p", "owned", owned)
	cf.set_value("p", "loadout", loadout)
	cf.set_value("p", "gear", gear)
	cf.set_value("p", "name", player_name)
	cf.set_value("p", "sens", mouse_sensitivity)
	cf.set_value("p", "fov", fov)
	cf.set_value("p", "vol", master_volume)
	cf.set_value("p", "stamp", show_timestamp)
	cf.set_value("p", "fullscreen", fullscreen)
	cf.set_value("p", "vsync", vsync)
	cf.set_value("p", "fx", fx_strength)
	cf.set_value("p", "fps", show_fps)
	cf.set_value("p", "servers", servers)
	cf.set_value("p", "bots", bots_per_team)
	cf.set_value("p", "diff", difficulty)
	cf.save(PROFILE_PATH)


func has_gear(g: String) -> bool:
	for id in gear:
		if Shop.item(id).get("gear", "") == g:
			return true
	return false


func add_credits(n: int) -> void:
	credits += n
