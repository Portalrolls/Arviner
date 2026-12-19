class_name Combat
extends RefCounted
## Shared ballistics + damage helpers. Layers: 1 world, 2 actor bodies, 8 hitboxes (areas).

const ZONE_MULT := {"HEAD": 2.6, "TORSO": 1.0, "L_ARM": 0.65, "R_ARM": 0.65, "L_LEG": 0.75, "R_LEG": 0.75}
const MASK := 1 | 2 | 8


## Returns {hit, position, normal, collider, zone, actor} for a segment.
static func ray(world: World3D, from: Vector3, to: Vector3, exclude: Array = [], mask: int = MASK) -> Dictionary:
	var space := world.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var ex: Array[RID] = []
	for e in exclude:
		if e is RID:
			ex.append(e)
	q.exclude = ex
	var res := {"hit": false}
	for i in 4:
		var h := space.intersect_ray(q)
		if h.is_empty():
			return res
		var col: Object = h.collider
		if col is Area3D:
			if (col as Area3D).has_meta("zone"):
				var actor = (col as Area3D).get_meta("actor_path")
				var owner_actor = actor.owner_actor if actor else null
				res = {"hit": true, "position": h.position, "normal": h.normal, "collider": col,
					"zone": (col as Area3D).get_meta("zone"), "actor": owner_actor}
				return res
			ex.append(h.rid)
			q.exclude = ex
			continue
		if col is CharacterBody3D and col.has_method("zone_from_hit"):
			res = {"hit": true, "position": h.position, "normal": h.normal, "collider": col,
				"zone": col.zone_from_hit(h.position), "actor": col}
			return res
		if col is CharacterBody3D:
			# bots: ignore their capsule when hitboxes are used
			ex.append(h.rid)
			q.exclude = ex
			continue
		res = {"hit": true, "position": h.position, "normal": h.normal, "collider": col, "zone": "", "actor": null}
		return res
	return res


static func ballistic_ray(world: World3D, origin: Vector3, direction: Vector3, speed: float, max_range: float, exclude: Array = [], mask: int = MASK, gravity: float = 9.81) -> Dictionary:
	var velocity := direction.normalized() * maxf(speed, 1.0)
	var position := origin
	var travelled := 0.0
	var steps := 0
	while travelled < max_range and steps < 256:
		var segment := minf(6.0, max_range - travelled)
		var dt := segment / maxf(velocity.length(), 1.0)
		var next_position := position + velocity * dt + Vector3.DOWN * (0.5 * gravity * dt * dt)
		var hit := ray(world, position, next_position, exclude, mask)
		if hit.get("hit", false):
			hit["direction"] = (velocity + Vector3.DOWN * gravity * dt).normalized()
			hit["travel"] = travelled + position.distance_to(hit.position)
			return hit
		travelled += position.distance_to(next_position)
		position = next_position
		velocity.y -= gravity * dt
		steps += 1
	return {"hit": false, "position": position, "normal": Vector3.ZERO, "direction": velocity.normalized(), "travel": travelled}


static func exclusions(actor: Node) -> Array:
	var out: Array = []
	if actor is CollisionObject3D:
		out.append((actor as CollisionObject3D).get_rid())
	if actor.has_method("hit_rids"):
		out.append_array(actor.hit_rids())
	return out


static func spread_dir(basis: Basis, degrees: float) -> Vector3:
	var a := randf() * TAU
	var r := sqrt(randf()) * deg_to_rad(degrees)
	var d := Vector3(sin(r) * cos(a), sin(r) * sin(a), -cos(r))
	return (basis * d).normalized()


## Applies a resolved hit. Returns true if an actor was damaged.
static func apply(res: Dictionary, base_damage: float, dir: Vector3, attacker: Node, weapon_id: String) -> bool:
	if not res.get("hit", false):
		return false
	var actor = res.get("actor")
	if actor and is_instance_valid(actor) and actor.has_method("apply_hit"):
		var zone: String = res.zone
		var dmg: float = base_damage * ZONE_MULT.get(zone, 1.0)
		actor.apply_hit(zone, dmg, res.position, dir, attacker, weapon_id)
		return true
	var collider = res.get("collider")
	if is_instance_valid(collider) and collider.has_method("break_glass"):
		collider.break_glass(res.position, res.normal, dir)
	else:
		FX.impact(res.position, res.normal, collider)
	return false


## Noise event so bots can hear gunfire.
static func noise(tree: SceneTree, pos: Vector3, radius: float, source: Node) -> void:
	for b in tree.get_nodes_in_group("bots"):
		if b != source and b.has_method("hear") and b.global_position.distance_to(pos) < radius:
			b.hear(pos, source)


static func explode(tree: SceneTree, origin: Vector3, radius: float, max_damage: float, attacker: Node) -> void:
	FX.explosion(origin, radius)
	var world: World3D = (tree.current_scene as Node3D).get_world_3d()
	for a in tree.get_nodes_in_group("actors"):
		if not is_instance_valid(a) or not a.has_method("apply_hit") or not a.get("alive"):
			continue
		var tp: Vector3 = a.global_position + Vector3(0, 1.0, 0)
		var d := origin.distance_to(tp)
		if d > radius:
			continue
		var r := ray(world, origin + Vector3.UP * 0.2, tp, [], 1)
		var blocked: bool = r.get("hit", false) and (r.position as Vector3).distance_to(tp) > 0.8
		if blocked:
			continue
		var f := 1.0 - d / radius
		var zone := "TORSO"
		if d < 1.5:
			zone = ["TORSO", "L_LEG", "R_LEG", "L_ARM", "R_ARM"].pick_random()
		a.apply_hit(zone, max_damage * f * f * 1.2 + 6.0, tp, (tp - origin).normalized(), attacker, "grenade")
		if a.has_method("push"):
			a.push((tp - origin).normalized() * 9.0 * f)
	var p = tree.get_first_node_in_group("player")
	if p and p.has_method("shake"):
		var dd: float = p.global_position.distance_to(origin)
		p.shake(clampf(1.0 - dd / (radius * 3.0), 0.0, 1.0))
		if dd < radius * 1.5:
			Sfx.deafen(clampf(5.0 * (1.0 - dd / (radius * 1.5)) + 1.0, 1.0, 6.0))
