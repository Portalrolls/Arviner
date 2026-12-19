class_name WeaponDefs
extends RefCounted
## Static weapon data: ballistics, handling, viewmodel placement.

const SLOT_COUNT := 5

# hip: viewmodel offset (camera space) when not aiming. kick: viewmodel back-kick in metres.
static var DEFS: Array = [
	{
		"id": "carbine", "name": "ARV-4 CARBINE", "short": "CARBINE", "type": "gun", "auto": true,
		"mag": 30, "reserve": 150, "interval": 0.082, "damage": 27.0, "range": 140.0, "bullet_speed": 820.0, "pellets": 1,
		"spread_hip": 1.25, "spread_ads": 0.14, "recoil_pitch": 0.55, "recoil_yaw": 0.22, "kick": 0.022,
		"ads_fov": 62.0, "ads_dist": 0.20, "hip": Vector3(0.115, -0.125, -0.27), "sound": "shot_carbine",
		"flash": 1.0, "reload_time": 2.3, "tactical_reload": 1.8, "eject": true, "weight": 0.9, "modes": ["AUTO", "SEMI"],
	},
	{
		"id": "pistol", "name": "ARV-9 SERVICE PISTOL", "short": "PISTOL", "type": "gun", "auto": false,
		"mag": 15, "reserve": 75, "interval": 0.15, "damage": 34.0, "range": 90.0, "bullet_speed": 360.0, "pellets": 1,
		"spread_hip": 1.0, "spread_ads": 0.2, "recoil_pitch": 0.9, "recoil_yaw": 0.3, "kick": 0.03,
		"ads_fov": 74.0, "ads_dist": 0.22, "hip": Vector3(0.1, -0.12, -0.26), "sound": "shot_pistol",
		"flash": 0.7, "reload_time": 1.9, "tactical_reload": 1.5, "eject": true, "weight": 0.5, "modes": ["SEMI"],
	},
	{
		"id": "shotgun", "name": "KB-12 BREACH SHOTGUN", "short": "SHOTGUN", "type": "gun", "auto": false,
		"mag": 7, "reserve": 35, "interval": 0.85, "damage": 11.0, "range": 40.0, "bullet_speed": 420.0, "pellets": 9,
		"spread_hip": 3.2, "spread_ads": 2.1, "recoil_pitch": 3.4, "recoil_yaw": 0.6, "kick": 0.07,
		"ads_fov": 76.0, "ads_dist": 0.23, "hip": Vector3(0.125, -0.13, -0.27), "sound": "shot_shotgun",
		"flash": 1.7, "reload_time": 0.8, "tactical_reload": 0.8, "eject": false, "weight": 1.4, "modes": ["PUMP"], "shell_reload": true,
	},
	{
		"id": "knife", "name": "FIELD KNIFE", "short": "KNIFE", "type": "melee",
		"interval": 0.5, "damage": 45.0, "back_damage": 120.0, "range": 1.7, "weight": 0.2,
		"hip": Vector3(0.12, -0.11, -0.25), "mag": 0, "reserve": 0,
	},
	{
		"id": "fists", "name": "BARE HANDS", "short": "HANDS", "type": "melee",
		"interval": 0.42, "damage": 16.0, "back_damage": 16.0, "range": 1.5, "weight": 0.0,
		"hip": Vector3(0.0, -0.1, -0.25), "mag": 0, "reserve": 0,
	},
]


static var _base: Array = []


## Rebuilds DEFS from pristine data, then overlays the equipped shop items (see Shop).
static func apply_loadout(loadout: Dictionary) -> void:
	if _base.is_empty():
		_base = DEFS.duplicate(true)
	DEFS = _base.duplicate(true)
	for slot_key in loadout:
		set_item(loadout[slot_key])


## Puts a shop weapon into its slot. Returns the slot, or -1 if the id is not a weapon.
static func set_item(item_id: String) -> int:
	if _base.is_empty():
		_base = DEFS.duplicate(true)
	var item: Dictionary = Shop.item(item_id)
	if item.is_empty() or not item.has("slot"):
		return -1
	var slot: int = item.slot
	var d: Dictionary = (_base[slot] as Dictionary).duplicate(true)
	for k in item.get("stats", {}):
		d[k] = item.stats[k]
	d["name"] = item.name
	d["short"] = item.get("short", item.name)
	d["variant"] = item.get("variant", "")
	DEFS[slot] = d
	return slot


static func get_def(slot: int) -> Dictionary:
	return DEFS[clampi(slot, 0, DEFS.size() - 1)]
