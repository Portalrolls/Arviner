class_name Shop
extends RefCounted
## Armoury catalogue. Weapon items overlay the slot definition (see WeaponDefs.apply_loadout).

const ITEMS := [
	{"id": "carbine", "cat": "PRIMARY", "slot": 0, "name": "ARV-4 CARBINE", "price": 0, "desc": "Balanced automatic carbine. Standard issue.", "base": "carbine", "variant": ""},
	{"id": "smg", "cat": "PRIMARY", "slot": 0, "name": "ARV-2 SUPPRESSED SMG", "short": "SMG", "price": 900, "base": "carbine", "variant": "smg",
		"desc": "Compact and fast firing with a suppressor. Weak at range.",
		"stats": {"mag": 32, "reserve": 192, "interval": 0.062, "damage": 21.0, "range": 90.0, "spread_hip": 0.95, "spread_ads": 0.18, "recoil_pitch": 0.38, "recoil_yaw": 0.24, "kick": 0.014, "ads_fov": 68.0, "reload_time": 1.9, "tactical_reload": 1.5, "flash": 0.45}},
	{"id": "dmr", "cat": "PRIMARY", "slot": 0, "name": "ARV-7 MARKSMAN RIFLE", "short": "MARKSMAN", "price": 1800, "base": "carbine", "variant": "dmr",
		"desc": "Semi-automatic, scoped, heavy hitting. Long reload.",
		"stats": {"mag": 10, "reserve": 60, "interval": 0.24, "damage": 58.0, "range": 260.0, "auto": false, "modes": ["SEMI"], "spread_hip": 1.6, "spread_ads": 0.03, "recoil_pitch": 1.25, "recoil_yaw": 0.3, "kick": 0.038, "ads_fov": 38.0, "reload_time": 2.7, "tactical_reload": 2.2}},
	{"id": "pistol", "cat": "SIDEARM", "slot": 1, "name": "ARV-9 SERVICE PISTOL", "price": 0, "desc": "Reliable 15 round sidearm.", "base": "pistol", "variant": ""},
	{"id": "magnum", "cat": "SIDEARM", "slot": 1, "name": "ARV-44 MAGNUM", "short": "MAGNUM", "price": 700, "base": "pistol", "variant": "magnum",
		"desc": "Six rounds, huge stopping power, heavy recoil.",
		"stats": {"mag": 6, "reserve": 36, "interval": 0.4, "damage": 66.0, "range": 130.0, "recoil_pitch": 2.3, "recoil_yaw": 0.5, "kick": 0.05, "reload_time": 2.4, "tactical_reload": 2.0, "flash": 1.3}},
	{"id": "knife", "cat": "MELEE", "slot": 3, "name": "FIELD KNIFE", "price": 0, "desc": "Standard utility blade.", "base": "knife", "variant": ""},
	{"id": "machete", "cat": "MELEE", "slot": 3, "name": "JUNGLE MACHETE", "short": "MACHETE", "price": 400, "base": "knife", "variant": "machete",
		"desc": "Long reach and heavy cuts, slower swing.",
		"stats": {"damage": 58.0, "back_damage": 130.0, "range": 2.0, "interval": 0.62}},
	{"id": "tanto", "cat": "MELEE", "slot": 3, "name": "BLACK TANTO", "short": "TANTO", "price": 600, "base": "knife", "variant": "tanto",
		"desc": "Fast, lethal from behind.", "stats": {"damage": 50.0, "back_damage": 150.0, "interval": 0.4}},
	{"id": "karambit", "cat": "MELEE", "slot": 3, "name": "KARAMBIT", "short": "KARAMBIT", "price": 1000, "base": "knife", "variant": "karambit",
		"desc": "Curved blade, extremely fast slashes.", "stats": {"damage": 42.0, "back_damage": 125.0, "range": 1.6, "interval": 0.3}},
	{"id": "plates", "cat": "GEAR", "name": "CERAMIC PLATES", "price": 800, "desc": "Incoming damage reduced by 20 percent.", "gear": "armor"},
	{"id": "bandages", "cat": "GEAR", "name": "TRAUMA KIT", "price": 500, "desc": "One extra bandage in every category (4 each).", "gear": "bandage"},
	{"id": "frags", "cat": "GEAR", "name": "FRAG PACK", "price": 400, "desc": "Two extra grenades each life.", "gear": "frag"},
	{"id": "c4_fast", "cat": "GEAR", "name": "QUICK-SET C4", "price": 600, "desc": "Plant 40 percent faster (bomb mode).", "gear": "fast_plant"},
	{"id": "defuse_kit", "cat": "GEAR", "name": "DEFUSE KIT", "price": 600, "desc": "Defuse 40 percent faster (bomb mode).", "gear": "fast_defuse"},
]


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it.id == id:
			return it
	return {}


static func in_category(cat: String) -> Array:
	return ITEMS.filter(func(i): return i.cat == cat)
