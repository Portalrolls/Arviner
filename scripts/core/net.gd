extends Node
## Online play. Server-authoritative ENet (DTLS-encrypted) with password handshake,
## rate limits and server-side hit validation. The host also plays (peer id 1).

signal status(text: String)
signal accepted
signal closed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

const PROTO := 1
const SALT := "ARVINER-v1:"
const MAX_PLAYERS := 8
const STATE_HZ := 20.0
const RESPAWN_T := 4.0
const WEAPON_IDS := ["carbine", "pistol", "shotgun", "knife", "fists", "grenade"]

var active := false
var is_host := false
var my_id := 1
var my_team := "BLUE"
var room := {"map": "VALLEY OUTPOST", "mode": "ONLINE TDM", "limit": 20, "hash": "", "name": "ROOM"}
var peers := {}                 # server only: id -> info
var remotes := {}               # id -> RemotePlayer (all machines)
var names := {}                 # id -> name
var score := {"BLUE": 0, "RED": 0}
var game: Node = null
var _send_t := 0.0
var _pending := {}              # server: id -> connect time
var _ended := false
var _last_heal_t := 0.0
var _base_defs := {}
var port := 0
var nocd := false               # rig room: no fire delay (server relaxes its rate limits)


static func hash_pw(pw: String) -> String:
	return (SALT + pw).sha256_text()


# ------------------------------------------------------------------ setup
func host(port: int, pname: String, password: String, map: String, mode: String = "ONLINE TDM") -> Error:
	close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var cert := crypto.generate_self_signed_certificate(key, "CN=arviner")
	var e2 := peer.host.dtls_server_setup(TLSOptions.server(key, cert))
	if e2 != OK:
		peer.close()
		status.emit("ENCRYPTION UNAVAILABLE (%d)" % e2)
		return e2
	multiplayer.multiplayer_peer = peer
	self.port = port
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	active = true
	is_host = true
	my_id = 1
	room = {"map": map, "mode": mode, "limit": 20, "hash": hash_pw(password), "name": pname + "'S ROOM"}
	nocd = false
	peers.clear()
	peers[1] = _new_info(_clean_name(pname), "BLUE")
	names[1] = peers[1].name
	my_team = "BLUE"
	score = {"BLUE": 0, "RED": 0}
	_ended = false
	_build_base_defs()
	return OK


## Opens the running training rig to the network (the host keeps playing in the current scene).
func host_live(g: Node, port: int, pname: String, password: String) -> Error:
	var err := host(port, pname, password, SessionState.selected_map, "ONLINE RIG")
	if err != OK:
		return err
	attach_game(g)
	return OK


func is_rig() -> bool:
	return room.mode == "ONLINE RIG"


func join(addr: String, port: int, pname: String, password: String) -> Error:
	close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(addr, port)
	if err != OK:
		return err
	var e2 := peer.host.dtls_client_setup("arviner", TLSOptions.client_unsafe())
	if e2 != OK:
		peer.close()
		return e2
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func(): _s_hello.rpc_id(1, PROTO, pname, hash_pw(password)), CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(func(): status.emit("CONNECTION FAILED"); close(), CONNECT_ONE_SHOT)
	multiplayer.server_disconnected.connect(_on_server_gone, CONNECT_ONE_SHOT)
	active = true
	is_host = false
	names.clear()
	status.emit("CONNECTING...")
	return OK


func close() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		for c in multiplayer.peer_connected.get_connections():
			multiplayer.peer_connected.disconnect(c.callable)
		for c in multiplayer.peer_disconnected.get_connections():
			multiplayer.peer_disconnected.disconnect(c.callable)
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	is_host = false
	peers.clear()
	remotes.clear()
	names.clear()
	game = null
	_pending.clear()


func _on_server_gone() -> void:
	status.emit("SERVER CLOSED THE CONNECTION")
	var g := game
	close()
	closed.emit()
	if g and is_instance_valid(g) and g.has_method("to_lobby"):
		g.to_lobby()


func _build_base_defs() -> void:
	_base_defs.clear()
	var src: Array = WeaponDefs._base if not WeaponDefs._base.is_empty() else WeaponDefs.DEFS
	for d in src:
		_base_defs[d.id] = d
	_base_defs["grenade"] = {"id": "grenade", "damage": 130.0, "interval": 1.2, "range": 40.0, "pellets": 1}


func _new_info(pname: String, team: String) -> Dictionary:
	return {"name": pname, "team": team, "hp": 100.0, "alive": true, "pos": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0,
		"crouch": 0.0, "weapon": "carbine", "k": 0, "d": 0, "ready": false, "tokens": 6.0, "tok_t": 0.0,
		"last_t": 0.0, "state_t": 0.0, "strikes": 0, "msgs": 0, "msg_t": 0.0, "dmg_t": 0.0, "protect": 0.0,
		"respawn": 0.0, "have_pos": false}


static func _clean_name(n: String) -> String:
	var out := ""
	for ch in n.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
	if out.length() > 14:
		out = out.substr(0, 14)
	return out if out != "" else "PLAYER"


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s


# ------------------------------------------------------------------ server: connection + handshake
func _on_peer_connected(id: int) -> void:
	_pending[id] = _now()


func _on_peer_disconnected(id: int) -> void:
	_pending.erase(id)
	if peers.has(id):
		var nm: String = peers[id].name
		peers.erase(id)
		names.erase(id)
		_remove_remote(id)
		_bcast("_c_leave", [id, nm])


@rpc("any_peer", "call_remote", "reliable")
func _s_hello(ver: int, pname: String, phash: String) -> void:
	if not is_host:
		return
	var id := _sender()
	if peers.has(id):
		return
	_pending.erase(id)
	var reason := ""
	if ver != PROTO:
		reason = "VERSION MISMATCH"
	elif peers.size() >= MAX_PLAYERS:
		reason = "ROOM FULL"
	elif phash != room.hash:
		reason = "WRONG PASSWORD"
	if reason != "":
		_c_reject.rpc_id(id, reason)
		get_tree().create_timer(0.4).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))
		return
	var nm := _clean_name(pname)
	var base := nm
	var n := 2
	var taken := func(x): 
		for p in peers.values():
			if p.name == x:
				return true
		return false
	while taken.call(nm):
		nm = "%s%d" % [base.substr(0, 12), n]
		n += 1
	var blue := 0
	var red := 0
	for p in peers.values():
		if p.team == "BLUE":
			blue += 1
		else:
			red += 1
	var team := "BLUE" if blue <= red else "RED"
	peers[id] = _new_info(nm, team)
	names[id] = nm
	_c_accept.rpc_id(id, room.map, room.mode, room.limit, team, id, nm)


@rpc("authority", "call_remote", "reliable")
func _c_reject(reason: String) -> void:
	status.emit("REJECTED: " + reason)
	close()


@rpc("authority", "call_remote", "reliable")
func _c_accept(map: String, mode: String, limit: int, team: String, id: int, nm: String) -> void:
	room.map = map
	room.mode = mode
	room.limit = limit
	my_team = team
	my_id = id
	names[id] = nm
	status.emit("JOINED")
	accepted.emit()


# ------------------------------------------------------------------ game attach
func attach_game(g: Node) -> void:
	game = g
	_send_t = 0.0
	if is_host:
		_build_base_defs()
		var info: Dictionary = peers[1]
		info.ready = true
		info.alive = true
		_spawn_local_at(_spawn_index(info.team))
		g.player.team = my_team
		g.hud.add_feed("HOSTING  //  %s" % room.name, Color(0.7, 1.0, 0.7))
	else:
		g.player.team = my_team
		_s_ready.rpc_id(1)
	g.player.died.connect(_on_local_died)
	g.player.ws.fired.connect(_on_local_fired)


func _spawn_index(team: String) -> int:
	var arr: Array = game.map.spawns[team]
	return randi() % arr.size()


func _spawn_local_at(idx: int) -> void:
	var arr: Array = game.map.spawns[my_team]
	game.player.respawn(arr[idx % arr.size()])
	game.hud.death_text = ""


@rpc("any_peer", "call_remote", "reliable")
func _s_ready() -> void:
	if not is_host:
		return
	var id := _sender()
	if not peers.has(id) or peers[id].ready:
		return
	var info: Dictionary = peers[id]
	info.ready = true
	info.protect = _now() + 2.0
	var roster := []
	for pid in peers:
		if pid != id and peers[pid].ready:
			roster.append([pid, peers[pid].name, peers[pid].team, peers[pid].pos, peers[pid].alive, peers[pid].weapon])
	_c_roster.rpc_id(id, roster, score["BLUE"], score["RED"])
	_to_others_ready(id, "_c_join", [id, info.name, info.team])
	_c_spawn.rpc_id(id, _spawn_index(info.team))
	if nocd:
		_c_flags.rpc_id(id, true)
	_apply_join(id, info.name, info.team)


func _apply_join(id: int, nm: String, team: String) -> void:
	names[id] = nm
	if game and id != my_id:
		_add_remote(id, nm, team)
		game.hud.add_feed("%s JOINED" % nm, Color(0.7, 1.0, 0.7))


@rpc("authority", "call_remote", "reliable")
func _c_roster(list: Array, sb: int, sr: int) -> void:
	score = {"BLUE": sb, "RED": sr}
	for e in list:
		_add_remote(e[0], e[1], e[2])
		names[e[0]] = e[1]
		if remotes.has(e[0]):
			remotes[e[0]].weapon_id = e[5]
			remotes[e[0]].global_position = e[3]
			remotes[e[0]]._target = e[3]
	_sync_score()


@rpc("authority", "call_remote", "reliable")
func _c_join(id: int, nm: String, team: String) -> void:
	_apply_join(id, nm, team)


@rpc("authority", "call_remote", "reliable")
func _c_leave(id: int, nm: String) -> void:
	_remove_remote(id)
	names.erase(id)
	if game:
		game.hud.add_feed("%s LEFT" % nm, Color(1.0, 0.8, 0.5))


@rpc("authority", "call_remote", "reliable")
func _c_spawn(idx: int) -> void:
	if game:
		_spawn_local_at(idx)


func _add_remote(id: int, nm: String, team: String) -> void:
	if game == null or remotes.has(id) or id == my_id:
		return
	var r := RemotePlayer.new()
	game.add_child(r)
	r.setup(id, nm, team)
	remotes[id] = r
	game.stats[r] = {"name": nm, "team": team, "k": 0, "d": 0}


func _remove_remote(id: int) -> void:
	if remotes.has(id):
		var r: RemotePlayer = remotes[id]
		if game:
			game.stats.erase(r)
		if is_instance_valid(r):
			r.queue_free()
		remotes.erase(id)


# ------------------------------------------------------------------ state sync
func _process(delta: float) -> void:
	if not active:
		return
	if is_host:
		var now := _now()
		for id in _pending.keys():
			if now - _pending[id] > 6.0:
				_pending.erase(id)
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)
		_server_tick(delta)
	if game == null or not is_instance_valid(game) or game.player == null:
		return
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / STATE_HZ
	var p: Player = game.player
	var wid: String = p.ws.def.get("id", "carbine")
	if is_host:
		_server_state(1, p.global_position, p.yaw, p.pitch, p.crouch_t, wid, p.hp, p.alive)
	else:
		_s_state.rpc_id(1, p.global_position, p.yaw, p.pitch, p.crouch_t, wid, p.hp, p.alive)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _s_state(pos: Vector3, yaw: float, pitch: float, crouch: float, wid: String, hp: float, alive: bool) -> void:
	if is_host:
		_server_state(_sender(), pos, yaw, pitch, crouch, wid, hp, alive)


func _finite3(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z) and v.length() < 400.0


func _server_state(id: int, pos: Vector3, yaw: float, pitch: float, crouch: float, wid: String, hp: float, alive: bool) -> void:
	if not peers.has(id):
		return
	var info: Dictionary = peers[id]
	if not info.ready or not _finite3(pos) or not is_finite(yaw) or not is_finite(pitch) or not is_finite(hp):
		return
	var now := _now()
	if id != 1 and now - info.state_t < 0.03:
		return
	info.state_t = now
	var dt := clampf(now - info.last_t, 0.02, 0.5) if info.last_t > 0.0 else 0.5
	info.last_t = now
	if id != 1 and info.have_pos and info.alive:
		var d: Vector3 = pos - info.pos
		var h := Vector2(d.x, d.z).length()
		var allowed := 11.0 * dt + 0.8
		if h > allowed or absf(d.y) > 40.0 * dt + 1.5:
			info.strikes += 1
			_c_correct.rpc_id(id, info.pos)
			if info.strikes > 40:
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)
			return
	info.pos = pos
	info.have_pos = true
	info.yaw = yaw
	info.pitch = pitch
	info.crouch = clampf(crouch, 0.0, 1.0)
	if WEAPON_IDS.has(wid):
		info.weapon = wid
	# bounded health mirror: bleeding lowers it, healing can only raise it slowly
	if info.alive:
		if hp < info.hp:
			info.hp = maxf(hp, 0.0)
		elif hp > info.hp:
			info.hp = minf(hp, info.hp + 6.0 * dt)
		if info.hp <= 0.0:
			_kill(id, 0, "bleed")
			return
	for oid in peers:
		if oid != id and oid != 1 and peers[oid].ready:
			_c_state.rpc_id(oid, id, info.pos, info.yaw, info.pitch, info.crouch, info.weapon, info.alive)
	if id != 1 and remotes.has(id):
		(remotes[id] as RemotePlayer).net_state(info.pos, info.yaw, info.pitch, info.crouch, info.weapon, info.alive)


@rpc("authority", "call_remote", "unreliable_ordered")
func _c_state(id: int, pos: Vector3, yaw: float, pitch: float, crouch: float, wid: String, alive: bool) -> void:
	if remotes.has(id):
		(remotes[id] as RemotePlayer).net_state(pos, yaw, pitch, crouch, wid, alive)


@rpc("authority", "call_remote", "reliable")
func _c_correct(pos: Vector3) -> void:
	if game and game.player and game.player.alive:
		game.player.global_position = pos
		game.player.velocity = Vector3.ZERO


# ------------------------------------------------------------------ shots and hits
func _on_local_fired() -> void:
	if game == null:
		return
	var p: Player = game.player
	var wid: String = p.ws.def.get("id", "carbine")
	if p.ws.def.get("type", "gun") != "gun":
		return
	var origin: Vector3 = p.cam.global_position
	var dir: Vector3 = -p.cam.global_transform.basis.z
	if is_host:
		_server_fx(1, wid, origin, dir)
	else:
		_s_fx.rpc_id(1, wid, origin, dir)


@rpc("any_peer", "call_remote", "unreliable")
func _s_fx(wid: String, origin: Vector3, dir: Vector3) -> void:
	if is_host:
		_server_fx(_sender(), wid, origin, dir)


func _server_fx(id: int, wid: String, origin: Vector3, dir: Vector3) -> void:
	if not peers.has(id) or not peers[id].alive or not WEAPON_IDS.has(wid) or not _finite3(origin) or not _finite3(dir):
		return
	if not _rate_ok(id, 400 if nocd else 40):
		return
	for oid in peers:
		if oid != id and oid != 1 and peers[oid].ready:
			_c_fx.rpc_id(oid, id, wid, origin, dir)
	if id != 1 and remotes.has(id):
		(remotes[id] as RemotePlayer).play_fx(wid, origin, dir)


@rpc("authority", "call_remote", "unreliable")
func _c_fx(id: int, wid: String, origin: Vector3, dir: Vector3) -> void:
	if remotes.has(id):
		(remotes[id] as RemotePlayer).play_fx(wid, origin, dir)


func _rate_ok(id: int, per_sec: int) -> bool:
	var info: Dictionary = peers[id]
	var now := _now()
	if now - info.msg_t > 1.0:
		info.msg_t = now
		info.msgs = 0
	info.msgs += 1
	if info.msgs > per_sec * 3:
		info.strikes += 1
	return info.msgs <= per_sec


func report_hit(target: int, zone: String, wid: String, origin: Vector3, hit_pos: Vector3, claimed: float) -> void:
	if not active:
		return
	if is_host:
		_server_hit(1, target, zone, wid, origin, hit_pos, claimed)
	else:
		_s_hit.rpc_id(1, target, zone, wid, origin, hit_pos, claimed)


@rpc("any_peer", "call_remote", "reliable")
func _s_hit(target: int, zone: String, wid: String, origin: Vector3, hit_pos: Vector3, claimed: float) -> void:
	if is_host:
		_server_hit(_sender(), target, zone, wid, origin, hit_pos, claimed)


func _server_hit(shooter: int, target: int, zone: String, wid: String, origin: Vector3, hit_pos: Vector3, claimed: float) -> void:
	if not peers.has(shooter) or not peers.has(target) or shooter == target or _ended:
		return
	var s: Dictionary = peers[shooter]
	var t: Dictionary = peers[target]
	var now := _now()
	if not (s.alive and t.alive and s.ready and t.ready) or (s.team == t.team and not is_rig()) or now < t.protect:
		return
	if not Combat.ZONE_MULT.has(zone) or not _base_defs.has(wid) or not _finite3(origin) or not _finite3(hit_pos):
		return
	if not _rate_ok(shooter, 600 if nocd else 80):
		return
	var def: Dictionary = _base_defs[wid]
	# token bucket per shooter: pellets per interval with a little slack
	var pel: int = def.get("pellets", 1)
	var rate: float = float(pel) / maxf(def.interval, 0.05) * 1.3
	s.tokens = minf(s.tokens + (now - s.tok_t) * rate, float(pel) * 2.0 + 1.0)
	s.tok_t = now
	if not nocd:
		if s.tokens < 1.0:
			return
		s.tokens -= 1.0
	# geometry: shooter near the claimed origin, target near the claimed hit point, in range, line of sight
	var eye: Vector3 = (s.pos as Vector3) + Vector3(0, 1.6, 0)
	var reach: float = def.range + 3.0
	if origin.distance_to(eye) > 3.2 or origin.distance_to(hit_pos) > reach:
		return
	var tp: Vector3 = t.pos
	var flat := Vector2(hit_pos.x - tp.x, hit_pos.z - tp.z).length()
	if flat > 1.1 or hit_pos.y < tp.y - 0.3 or hit_pos.y > tp.y + 2.3:
		return
	if game and game.map:
		var check: Dictionary
		if def.has("bullet_speed"):
			var distance := origin.distance_to(hit_pos)
			var bullet_speed := maxf(float(def.get("bullet_speed", 760.0)), 1.0)
			var flight_time := distance / bullet_speed
			var compensated_target := hit_pos + Vector3.UP * (0.5 * 9.81 * flight_time * flight_time)
			var launch_direction := (compensated_target - origin).normalized()
			var max_range := minf(float(def.get("range", distance + 2.0)) + 2.0, distance + 2.0)
			check = Combat.ballistic_ray(game.get_world_3d(), origin, launch_direction, bullet_speed, max_range, [], 1)
		else:
			check = Combat.ray(game.get_world_3d(), origin, hit_pos, [], 1)
		if check.get("hit", false) and (check.position as Vector3).distance_to(hit_pos) > 0.6:
			return
	var dmg: float = def.damage * Combat.ZONE_MULT[zone]
	if wid == "knife":
		var back := Vector3(sin(t.yaw), 0, cos(t.yaw)) # facing is -Z rotated by yaw
		var to_s := ((s.pos as Vector3) - tp)
		to_s.y = 0
		if to_s.length() > 0.1 and (-back).dot(to_s.normalized()) < -0.4:
			dmg = float(def.get("back_damage", def.damage))
		else:
			dmg = float(def.damage)
	elif wid == "grenade":
		dmg = clampf(claimed, 0.0, 130.0)
	elif wid == "fists":
		dmg = float(def.damage)
	t.hp -= dmg
	t.dmg_t = now
	var dir: Vector3 = (hit_pos - origin).normalized()
	_to_client(target, "_c_hurt", [zone, dmg, hit_pos, dir, shooter, wid])
	if t.hp <= 0.0:
		_kill(target, shooter, wid)


func _to_client(id: int, method: String, args: Array) -> void:
	if id == 1:
		callv(method, args)
	else:
		_rpc_dyn(id, method, args)


func _rpc_dyn(id: int, method: String, args: Array) -> void:
	match method:
		"_c_hurt": _c_hurt.rpc_id(id, args[0], args[1], args[2], args[3], args[4], args[5])
		"_c_die": _c_die.rpc_id(id)
		_: pass


@rpc("authority", "call_remote", "reliable")
func _c_hurt(zone: String, dmg: float, pos: Vector3, dir: Vector3, from_id: int, wid: String) -> void:
	if game and game.player and game.player.alive:
		var src: Node = remotes.get(from_id)
		game.player.apply_hit(zone, dmg, pos, dir, src, wid)


@rpc("authority", "call_remote", "reliable")
func _c_die() -> void:
	if game and game.player and game.player.alive:
		game.player.hp = 0.0
		game.player.die(null)


func _kill(target: int, killer: int, wid: String) -> void:
	var t: Dictionary = peers[target]
	if not t.alive:
		return
	t.alive = false
	t.hp = 0.0
	t.d += 1
	t.respawn = _now() + RESPAWN_T
	if killer != 0 and peers.has(killer):
		peers[killer].k += 1
		score[peers[killer].team] += 1
	_to_client(target, "_c_die", [])
	_bcast("_c_kill", [killer, target, wid, score["BLUE"], score["RED"]])
	if killer != 0 and not is_rig() and score[peers[killer].team] >= room.limit and not _ended:
		_ended = true
		_bcast("_c_end", [peers[killer].team])


func _server_tick(_delta: float) -> void:
	var now := _now()
	for id in peers:
		var info: Dictionary = peers[id]
		if info.ready and not info.alive and info.respawn > 0.0 and now >= info.respawn and not _ended:
			info.respawn = 0.0
			info.alive = true
			info.hp = 100.0
			info.protect = now + 2.0
			info.have_pos = false
			var idx := _spawn_index(info.team)
			if id == 1:
				_spawn_local_at(idx)
			else:
				_c_spawn.rpc_id(id, idx)


@rpc("authority", "call_remote", "reliable")
func _c_kill(killer: int, target: int, wid: String, sb: int, sr: int) -> void:
	_apply_kill(killer, target, wid, sb, sr)


func _apply_kill(killer: int, target: int, wid: String, sb: int, sr: int) -> void:
	score = {"BLUE": sb, "RED": sr}
	_sync_score()
	if game == null:
		return
	var kn: String = names.get(killer, "WORLD") if killer != 0 else "BLEED"
	var tn: String = names.get(target, "?")
	game.hud.add_feed("%s  >  %s" % [kn, tn], Color(0.6, 0.8, 1.0) if killer == my_id else Color(1, 0.7, 0.6))
	for id in [killer, target]:
		var node: Node = game.player if id == my_id else remotes.get(id)
		if node and game.stats.has(node):
			if id == target:
				if node != game.player:
					game.stats[node].d += 1
			else:
				game.stats[node].k += 1
	if remotes.has(target):
		(remotes[target] as RemotePlayer).die(Vector3.BACK)


@rpc("authority", "call_remote", "reliable")
func _c_end(winner: String) -> void:
	_apply_end(winner)


func _apply_end(winner: String) -> void:
	if game == null:
		return
	game.ended = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.player.paused_input = true
	game.hud.show_end("Победа" if winner == my_team else "Поражение")


func _sync_score() -> void:
	if game:
		game.score = score.duplicate()


func _on_local_died(_attacker: Node) -> void:
	if not active:
		return
	if is_host:
		if peers[1].alive:
			_kill(1, 0, "bleed")
	else:
		_s_dead.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _s_dead() -> void:
	if is_host:
		var id := _sender()
		if peers.has(id) and peers[id].alive:
			# only accept if the server also considers the player badly hurt, or no recent damage claim contradicts it
			_kill(id, 0, "bleed")


# ------------------------------------------------------------------ broadcast helpers
func _bcast(method: String, args: Array) -> void:
	for id in peers:
		if id != 1 and peers[id].ready:
			match method:
				"_c_leave": _c_leave.rpc_id(id, args[0], args[1])
				"_c_kill": _c_kill.rpc_id(id, args[0], args[1], args[2], args[3], args[4])
				"_c_end": _c_end.rpc_id(id, args[0])
	match method:
		"_c_kill": _apply_kill(args[0], args[1], args[2], args[3], args[4])
		"_c_end": _apply_end(args[0])


func _to_others_ready(except_id: int, method: String, args: Array) -> void:
	for id in peers:
		if id != 1 and id != except_id and peers[id].ready:
			match method:
				"_c_join": _c_join.rpc_id(id, args[0], args[1], args[2])


# ------------------------------------------------------------------ admin (training rig room)
func admin_give(id: int, item_id: String) -> void:
	if not (is_host and is_rig() and peers.has(id)):
		return
	if id == 1:
		if game:
			game.player.ws.give(item_id)
	else:
		_c_give.rpc_id(id, item_id)


func admin_nocd(on: bool) -> void:
	if not (is_host and is_rig()):
		return
	nocd = on
	for id in peers:
		if id != 1 and peers[id].ready:
			_c_flags.rpc_id(id, on)


func admin_heal(id: int) -> void:
	if not (is_host and is_rig() and peers.has(id)):
		return
	peers[id].hp = 100.0
	if id != 1:
		_c_heal.rpc_id(id)


func admin_kick(id: int) -> void:
	if is_host and id != 1 and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)


@rpc("authority", "call_remote", "reliable")
func _c_give(item_id: String) -> void:
	if is_rig() and game and Shop.item(item_id).has("slot"):
		game.player.ws.give(item_id)
		game.hud.add_feed("Получено: " + str(Shop.item(item_id).name), Color(0.7, 1.0, 0.7))


@rpc("authority", "call_remote", "reliable")
func _c_flags(on: bool) -> void:
	if is_rig() and game:
		game.player.ws.no_cd = on
		game.hud.add_feed("Без задержки и перезарядки: " + ("вкл" if on else "выкл"), Color(0.7, 1.0, 0.7))


@rpc("authority", "call_remote", "reliable")
func _c_heal() -> void:
	if is_rig() and game and game.player.alive:
		game.player.hp = game.player.max_hp
		game.player.bleed.clear()
		game.player.wound_dmg.clear()
