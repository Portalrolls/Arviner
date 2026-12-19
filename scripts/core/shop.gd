class_name Shop
extends RefCounted
## Armoury catalogue. Weapon items overlay the slot definition (see WeaponDefs.apply_loadout).

const ITEMS := [
	{"id": "carbine", "cat": "PRIMARY", "slot": 0, "name": "ARV-4 CARBINE", "price": 0, "desc": "Сбалансированный автоматический карабин. Штатное оружие.", "base": "carbine", "variant": ""},
	{"id": "smg", "cat": "PRIMARY", "slot": 0, "name": "ARV-2 SUPPRESSED SMG", "short": "SMG", "price": 900, "base": "carbine", "variant": "smg",
		"desc": "Компактный и скорострельный, с глушителем. Слаб на дистанции.",
		"stats": {"mag": 32, "reserve": 192, "interval": 0.062, "damage": 21.0, "range": 90.0, "spread_hip": 0.95, "spread_ads": 0.18, "recoil_pitch": 0.38, "recoil_yaw": 0.24, "kick": 0.014, "ads_fov": 68.0, "reload_time": 1.9, "tactical_reload": 1.5, "flash": 0.45}},
	{"id": "dmr", "cat": "PRIMARY", "slot": 0, "name": "ARV-7 MARKSMAN RIFLE", "short": "MARKSMAN", "price": 1800, "base": "carbine", "variant": "dmr",
		"desc": "Полуавтомат с оптикой и сильным уроном. Долгая перезарядка.",
		"stats": {"mag": 10, "reserve": 60, "interval": 0.24, "damage": 58.0, "range": 260.0, "auto": false, "modes": ["SEMI"], "spread_hip": 1.6, "spread_ads": 0.03, "recoil_pitch": 1.25, "recoil_yaw": 0.3, "kick": 0.038, "ads_fov": 38.0, "reload_time": 2.7, "tactical_reload": 2.2}},
	{"id": "battle", "cat": "PRIMARY", "slot": 0, "name": "ARV-5 BATTLE RIFLE", "short": "BATTLE", "price": 1400, "base": "carbine", "variant": "battle",
		"desc": "Тяжёлый патрон, 20 в магазине. Бьёт сильно, отдача заметная.",
		"stats": {"mag": 20, "reserve": 100, "interval": 0.11, "damage": 38.0, "range": 180.0, "spread_hip": 1.5, "spread_ads": 0.1, "recoil_pitch": 0.95, "recoil_yaw": 0.35, "kick": 0.03, "ads_fov": 56.0, "reload_time": 2.5, "tactical_reload": 2.0, "flash": 1.2}},
	{"id": "lmg", "cat": "PRIMARY", "slot": 0, "name": "ARV-9 SQUAD LMG", "short": "LMG", "price": 2200, "base": "carbine", "variant": "lmg",
		"desc": "Коробка на 100 патронов, подавляющий огонь. Медленно перезаряжается, тяжёлый.",
		"stats": {"mag": 100, "reserve": 200, "interval": 0.074, "damage": 24.0, "range": 150.0, "spread_hip": 1.8, "spread_ads": 0.3, "recoil_pitch": 0.5, "recoil_yaw": 0.4, "kick": 0.026, "ads_fov": 66.0, "reload_time": 5.2, "tactical_reload": 4.6, "flash": 1.1, "weight": 1.6}},
	{"id": "pistol", "cat": "SIDEARM", "slot": 1, "name": "ARV-9 SERVICE PISTOL", "price": 0, "desc": "Надёжный пистолет на 15 патронов.", "base": "pistol", "variant": ""},
	{"id": "magnum", "cat": "SIDEARM", "slot": 1, "name": "ARV-44 MAGNUM", "short": "MAGNUM", "price": 700, "base": "pistol", "variant": "magnum",
		"desc": "Шесть патронов, огромная убойность, сильная отдача.",
		"stats": {"mag": 6, "reserve": 36, "interval": 0.4, "damage": 66.0, "range": 130.0, "recoil_pitch": 2.3, "recoil_yaw": 0.5, "kick": 0.05, "reload_time": 2.4, "tactical_reload": 2.0, "flash": 1.3}},
	{"id": "mpistol", "cat": "SIDEARM", "slot": 1, "name": "ARV-18 MACHINE PISTOL", "short": "MP-18", "price": 800, "base": "pistol", "variant": "mpistol",
		"desc": "Автоматический пистолет, 20 патронов. Слабый урон, очень быстрый.",
		"stats": {"mag": 20, "reserve": 100, "interval": 0.065, "damage": 17.0, "range": 55.0, "auto": true, "modes": ["AUTO", "SEMI"], "spread_hip": 1.5, "spread_ads": 0.4, "recoil_pitch": 0.45, "recoil_yaw": 0.4, "kick": 0.016, "reload_time": 1.7, "tactical_reload": 1.3}},
	{"id": "shotgun", "cat": "HEAVY", "slot": 2, "name": "KB-12 BREACH SHOTGUN", "short": "SHOTGUN", "price": 0, "base": "shotgun", "variant": "",
		"desc": "Помповый дробовик. 7 патронов, 9 дробин по 11 урона."},
	{"id": "auto12", "cat": "HEAVY", "slot": 2, "name": "KB-16 AUTO SHOTGUN", "short": "AUTO-12", "price": 1500, "base": "shotgun", "variant": "auto12",
		"desc": "Полуавтоматический дробовик, 12 патронов, слабее по дробине.",
		"stats": {"mag": 12, "reserve": 48, "interval": 0.3, "damage": 7.5, "pellets": 8, "auto": false, "modes": ["SEMI"], "spread_hip": 3.6, "spread_ads": 2.6, "recoil_pitch": 1.9, "recoil_yaw": 0.5, "kick": 0.05, "reload_time": 0.65, "tactical_reload": 0.65, "flash": 1.5}},
	{"id": "slug", "cat": "HEAVY", "slot": 2, "name": "KB-8 SLUG GUN", "short": "SLUG", "price": 1100, "base": "shotgun", "variant": "slug",
		"desc": "Пуля вместо дроби: 5 патронов, 95 урона, точный на дистанции.",
		"stats": {"mag": 5, "reserve": 25, "interval": 1.0, "damage": 95.0, "pellets": 1, "range": 110.0, "spread_hip": 1.4, "spread_ads": 0.08, "recoil_pitch": 4.0, "recoil_yaw": 0.7, "kick": 0.08, "ads_fov": 60.0, "reload_time": 0.9, "tactical_reload": 0.9, "flash": 1.8}},
	{"id": "knife", "cat": "MELEE", "slot": 3, "name": "FIELD KNIFE", "price": 0, "desc": "Штатный нож.", "base": "knife", "variant": ""},
	{"id": "machete", "cat": "MELEE", "slot": 3, "name": "JUNGLE MACHETE", "short": "MACHETE", "price": 400, "base": "knife", "variant": "machete",
		"desc": "Длинный клинок и тяжёлые удары, медленный замах.",
		"stats": {"damage": 58.0, "back_damage": 130.0, "range": 2.0, "interval": 0.62}},
	{"id": "tanto", "cat": "MELEE", "slot": 3, "name": "BLACK TANTO", "short": "TANTO", "price": 600, "base": "knife", "variant": "tanto",
		"desc": "Быстрый, смертелен в спину.", "stats": {"damage": 50.0, "back_damage": 150.0, "interval": 0.4}},
	{"id": "karambit", "cat": "MELEE", "slot": 3, "name": "KARAMBIT", "short": "KARAMBIT", "price": 1000, "base": "knife", "variant": "karambit",
		"desc": "Изогнутое лезвие, очень быстрые удары.", "stats": {"damage": 42.0, "back_damage": 125.0, "range": 1.6, "interval": 0.3}},
	{"id": "plates", "cat": "GEAR", "name": "Керамические пластины", "price": 800, "desc": "Получаемый урон меньше на 20 процентов.", "gear": "armor"},
	{"id": "bandages", "cat": "GEAR", "name": "Травматологический набор", "price": 500, "desc": "Лишний бинт в каждой зоне (по 4).", "gear": "bandage"},
	{"id": "frags", "cat": "GEAR", "name": "Осколочные гранаты", "price": 400, "desc": "Две дополнительные гранаты за жизнь.", "gear": "frag"},
	{"id": "c4_fast", "cat": "GEAR", "name": "Быстрая закладка C4", "price": 600, "desc": "Закладка быстрее на 40 процентов (режим бомбы).", "gear": "fast_plant"},
	{"id": "defuse_kit", "cat": "GEAR", "name": "Набор сапёра", "price": 600, "desc": "Разминирование быстрее на 40 процентов (режим бомбы).", "gear": "fast_defuse"},
]


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it.id == id:
			return it
	return {}


static func in_category(cat: String) -> Array:
	return ITEMS.filter(func(i): return i.cat == cat)
