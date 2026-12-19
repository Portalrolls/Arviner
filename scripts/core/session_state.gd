extends Node
## Global session configuration chosen in the lobby and read by the match.

const MAPS := ["TRAINING RIG", "WAREHOUSE", "URBAN BLOCK", "INDUSTRIAL YARD"]
const MODES := ["TRAINING RIG", "1V1 DUEL", "TEAM DEATHMATCH"]
const DIFFICULTIES := ["ROOKIE", "REGULAR", "VETERAN", "ELITE"]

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
