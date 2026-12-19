class_name Humanoid
extends Node3D
## Procedural articulated soldier: used by bots, the lobby turntable and the rig dummies.
## Rigged with joint nodes, hit-zone areas, a full anatomical skeleton for X-ray, and a procedural locomotion cycle.

signal zone_hit(zone: String)

const ZONES := ["HEAD", "TORSO", "L_ARM", "R_ARM", "L_LEG", "R_LEG"]
const UPPER := 0.30
const FORE := 0.29

var pelvis: Node3D
var spine: Node3D
var chest: Node3D
var neck: Node3D
var head: Node3D
var sh_l: Node3D
var sh_r: Node3D
var el_l: Node3D
var el_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var kn_l: Node3D
var kn_r: Node3D
var an_l: Node3D
var an_r: Node3D
var weapon: Node3D
var weapon_id := ""
var weapon_mount: Node3D

var team_color := Color(0.25, 0.4, 0.8)
var outfit := 0
var body_meshes: Array = []            # [MeshInstance3D, original material]
var bones := {}                        # zone -> Array[MeshInstance3D]
var bone_mats := {}                    # zone -> ShaderMaterial
var bone_root: Node3D
var ghost_mat: ShaderMaterial
var hit_areas: Array = []
var xray_t := 0.0
var xray_zone := ""
var xray_total := 2.0
var dead := false

# locomotion state (fed by owner)
var move_speed := 0.0
var move_dir_local := Vector3.ZERO
var crouch := 0.0
var aim := 1.0
var lean := 0.0
var phase := 0.0
var look_pitch := 0.0
var breathe_t := 0.0
var flinch := Vector3.ZERO
var flinch_target := Vector3.ZERO
var firing_kick := 0.0
var muzzle_flash: Node3D
var _fall_tween: Tween
var wounds := {}
var owner_actor: Node = null
var is_display := false                # lobby: relaxed idle pose


func build(p_team: Color, p_outfit: int = 0) -> void:
	team_color = p_team
	outfit = p_outfit
	var camo := Gfx.pbr("fabric_camo", 0.5, Color(1, 1, 1) if outfit == 0 else Color(0.9, 0.85, 0.8), 0.0, 1.0, 1.0, false)
	var dark := Gfx.pbr("fabric_dark", 0.4, Color(0.75, 0.75, 0.78), 0.0, 1.0, 1.0)
	var skin := Gfx.pbr("skin", 0.4, Color(1, 0.92, 0.85), 0.0, 0.85, 0.6)
	var leather := Gfx.pbr("leather", 0.3, Color(0.7, 0.7, 0.7), 0.0, 1.0, 1.0)
	var rubber := Gfx.pbr("rubber", 0.3)
	var team_tint := Gfx.flat(team_color, 0.0, 0.7)
	if outfit == 2:
		camo = Gfx.pbr("fabric_dark", 0.5, Color(0.55, 0.6, 0.7))
	var black_ops := outfit == 3
	if black_ops:
		camo = Gfx.pbr("fabric_dark", 0.45, Color(1.6, 1.6, 1.7), 0.0, 0.95, 1.0)
		dark = Gfx.pbr("fabric_dark", 0.35, Color(1.15, 1.15, 1.2), 0.0, 0.85, 1.0)
		skin = Gfx.pbr("fabric_dark", 0.2, Color(1.1, 1.1, 1.15), 0.0, 1.0, 1.0)   # balaclava
		leather = Gfx.pbr("leather", 0.3, Color(0.35, 0.35, 0.37), 0.0, 0.8, 1.0)
	pelvis = Node3D.new()
	pelvis.name = "Pelvis"
	pelvis.position = Vector3(0, 0.96, 0)
	add_child(pelvis)
	_part(pelvis, Gfx.rbox(Vector3(0.34, 0.2, 0.2), 0.04, 3), camo, Vector3(0, 0.0, 0))
	# belt
	_part(pelvis, Gfx.rbox(Vector3(0.36, 0.05, 0.22), 0.015, 2), leather, Vector3(0, 0.09, 0))
	_part(pelvis, Gfx.rbox(Vector3(0.07, 0.1, 0.05), 0.01, 2), dark, Vector3(0.17, 0.0, -0.06))
	# legs
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * side, -0.06, 0)
		pelvis.add_child(hip)
		_part(hip, Gfx.rbox(Vector3(0.17, 0.46, 0.18), 0.05, 3), camo, Vector3(0, -0.21, 0), "L_LEG" if side < 0 else "R_LEG")
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.44, 0)
		hip.add_child(knee)
		_part(knee, Gfx.rbox(Vector3(0.14, 0.44, 0.15), 0.045, 3), camo, Vector3(0, -0.21, 0))
		_part(knee, Gfx.rbox(Vector3(0.1, 0.1, 0.06), 0.03, 2), dark, Vector3(0, 0.0, -0.09))   # kneepad
		var ankle := Node3D.new()
		ankle.position = Vector3(0, -0.43, 0)
		knee.add_child(ankle)
		_part(ankle, Gfx.rbox(Vector3(0.12, 0.1, 0.3), 0.03, 3), leather, Vector3(0, -0.03, -0.06))
		_part(ankle, Gfx.rbox(Vector3(0.125, 0.025, 0.31), 0.01, 2), rubber, Vector3(0, -0.085, -0.06))
		_part(ankle, Gfx.rbox(Vector3(0.13, 0.1, 0.16), 0.03, 2), leather, Vector3(0, 0.05, 0.0))
		if side < 0:
			hip_l = hip; kn_l = knee; an_l = ankle
		else:
			hip_r = hip; kn_r = knee; an_r = ankle
	# spine / torso
	spine = Node3D.new()
	spine.position = Vector3(0, 0.1, 0)
	pelvis.add_child(spine)
	_part(spine, Gfx.rbox(Vector3(0.34, 0.26, 0.2), 0.05, 3), camo, Vector3(0, 0.12, 0), "TORSO")
	chest = Node3D.new()
	chest.position = Vector3(0, 0.25, 0)
	spine.add_child(chest)
	_part(chest, Gfx.rbox(Vector3(0.4, 0.3, 0.24), 0.06, 3), camo, Vector3(0, 0.1, 0), "TORSO")
	# plate carrier + pouches
	_part(chest, Gfx.rbox(Vector3(0.42, 0.34, 0.27), 0.04, 3), dark, Vector3(0, 0.09, -0.005), "TORSO")
	_part(chest, Gfx.rbox(Vector3(0.3, 0.22, 0.03), 0.01, 2), team_tint, Vector3(0, 0.12, -0.145))
	for i in 3:
		_part(chest, Gfx.rbox(Vector3(0.08, 0.11, 0.05), 0.012, 2), leather, Vector3(-0.1 + i * 0.1, -0.02, -0.15))
	_part(chest, Gfx.rbox(Vector3(0.3, 0.3, 0.06), 0.02, 2), dark, Vector3(0, 0.1, 0.15))
	# neck + head
	neck = Node3D.new()
	neck.position = Vector3(0, 0.28, 0)
	chest.add_child(neck)
	_part(neck, Gfx.lathe([Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.05, 0.08), Vector2(0.0, 0.08)], 10), skin, Vector3(0, 0, 0), "HEAD")
	head = Node3D.new()
	head.position = Vector3(0, 0.09, 0)
	neck.add_child(head)
	_part(head, Gfx.rbox(Vector3(0.16, 0.22, 0.2), 0.07, 4), skin, Vector3(0, 0.08, 0), "HEAD")
	# helmet / cap
	var helm := Gfx.sphere(head, Vector3(0, 0.12, 0.005), 0.125, dark, Vector3(1.0, 0.85, 1.12), 20)
	_register(helm, dark, "HEAD")
	_part(head, Gfx.rbox(Vector3(0.2, 0.025, 0.1), 0.01, 2), dark, Vector3(0, 0.11, -0.12), "HEAD")
	_part(head, Gfx.rbox(Vector3(0.14, 0.05, 0.02), 0.01, 2), Gfx.flat(Color(0.05, 0.06, 0.07), 0.2, 0.2), Vector3(0, 0.07, -0.105), "HEAD")  # goggles
	if black_ops:
		_black_ops_kit(chest, head, pelvis, dark, leather, rubber)
	# arms
	for side in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0.24 * side, 0.2, 0)
		chest.add_child(sh)
		_part(sh, _sph(0.075), camo, Vector3.ZERO)
		_part(sh, Gfx.rbox(Vector3(0.11, UPPER, 0.11), 0.04, 3), camo, Vector3(0, -UPPER * 0.5, 0), "L_ARM" if side < 0 else "R_ARM")
		var el := Node3D.new()
		el.position = Vector3(0, -UPPER, 0)
		sh.add_child(el)
		_part(el, Gfx.rbox(Vector3(0.095, FORE, 0.095), 0.035, 3), camo, Vector3(0, -FORE * 0.5, 0), "L_ARM" if side < 0 else "R_ARM")
		_part(el, Gfx.rbox(Vector3(0.1, 0.07, 0.1), 0.03, 2), dark, Vector3(0, -FORE + 0.04, 0), "L_ARM" if side < 0 else "R_ARM")
		_part(el, Gfx.rbox(Vector3(0.085, 0.1, 0.04), 0.015, 2), dark, Vector3(0, -FORE - 0.04, 0), "L_ARM" if side < 0 else "R_ARM")
		_part(el, Gfx.rbox(Vector3(0.09, 0.1, 0.06), 0.02, 2), dark, Vector3(0, -FORE - 0.03, 0.0), "L_ARM" if side < 0 else "R_ARM")
		if side < 0:
			sh_l = sh; el_l = el
		else:
			sh_r = sh; el_r = el
	weapon_mount = Node3D.new()
	weapon_mount.name = "WeaponMount"
	chest.add_child(weapon_mount)
	_build_skeleton()
	_build_hitboxes()
	ghost_mat = Gfx.shader_mat("res://shaders/xray_ghost.gdshader", {"fade": 0.0})
	ghost_mat.render_priority = -1


func _black_ops_kit(chest_n: Node3D, head_n: Node3D, pelvis_n: Node3D, dark: Material, leather: Material, rubber: Material) -> void:
	var nvg_body := Gfx.flat(Color(0.03, 0.03, 0.035), 0.7, 0.35)
	var lens := Gfx.flat(Color(0.05, 0.4, 0.2), 0.3, 0.1, Color(0.1, 0.9, 0.4), 0.6)
	# helmet: shroud, rails, goggles mount, headset
	_part(head_n, Gfx.rbox(Vector3(0.1, 0.07, 0.05), 0.015, 2), nvg_body, Vector3(0, 0.205, -0.115), "HEAD")
	_part(head_n, Gfx.rbox(Vector3(0.02, 0.05, 0.05), 0.008, 2), nvg_body, Vector3(-0.03, 0.2, -0.155), "HEAD")
	var tube := Gfx.cyl_z(head_n, -0.03, 0.2, -0.17, -0.2, 0.018, 0.021, nvg_body, 14)
	body_meshes.append([tube, nvg_body])
	var glass := Gfx.cyl_z(head_n, -0.03, 0.2, -0.2, -0.2015, 0.016, 0.016, lens, 14)
	body_meshes.append([glass, lens])
	for sx in [-1, 1]:
		_part(head_n, Gfx.rbox(Vector3(0.03, 0.09, 0.075), 0.015, 3), nvg_body, Vector3(0.1 * sx, 0.07, 0.0), "HEAD")   # ear cups
		_part(head_n, Gfx.rbox(Vector3(0.01, 0.12, 0.02), 0.004, 2), dark, Vector3(0.082 * sx, 0.155, 0.0), "HEAD")      # helmet side rail
	_part(head_n, Gfx.rbox(Vector3(0.13, 0.085, 0.03), 0.02, 3), dark, Vector3(0, 0.02, -0.105), "HEAD")                # face covering
	_part(head_n, Gfx.rbox(Vector3(0.012, 0.025, 0.1), 0.004, 2), nvg_body, Vector3(0.09, 0.0, -0.06), "HEAD")          # mic boom
	# chest: radio, IFAK, magazine rows, admin panel, shoulder armour
	_part(chest_n, Gfx.rbox(Vector3(0.09, 0.17, 0.07), 0.015, 2), nvg_body, Vector3(-0.11, 0.1, 0.17), "TORSO")
	_part(chest_n, Gfx.rbox(Vector3(0.012, 0.2, 0.012), 0.004, 2), nvg_body, Vector3(-0.13, 0.28, 0.17), "TORSO")      # antenna
	_part(chest_n, Gfx.rbox(Vector3(0.12, 0.08, 0.04), 0.01, 2), dark, Vector3(0.1, 0.08, 0.17), "TORSO")
	for i in 4:
		_part(chest_n, Gfx.rbox(Vector3(0.06, 0.1, 0.045), 0.01, 2), dark, Vector3(-0.135 + i * 0.09, -0.065, -0.155), "TORSO")
	_part(chest_n, Gfx.rbox(Vector3(0.12, 0.05, 0.02), 0.008, 2), Gfx.flat(Color(0.18, 0.2, 0.15), 0.0, 0.9), Vector3(0, 0.2, -0.155), "TORSO")
	_part(chest_n, Gfx.rbox(Vector3(0.04, 0.14, 0.1), 0.012, 2), dark, Vector3(0.22, 0.17, 0.0), "TORSO")
	_part(chest_n, Gfx.rbox(Vector3(0.04, 0.14, 0.1), 0.012, 2), dark, Vector3(-0.22, 0.17, 0.0), "TORSO")
	# waist: drop holster, dump pouch, tourniquet
	_part(pelvis_n, Gfx.rbox(Vector3(0.05, 0.2, 0.08), 0.015, 2), nvg_body, Vector3(0.21, -0.14, -0.02), "R_LEG")
	_part(pelvis_n, Gfx.rbox(Vector3(0.1, 0.1, 0.06), 0.015, 2), dark, Vector3(-0.15, -0.02, 0.15), "TORSO")
	_part(pelvis_n, Gfx.rbox(Vector3(0.03, 0.06, 0.03), 0.008, 2), Gfx.flat(Color(0.8, 0.35, 0.1), 0.0, 0.7), Vector3(-0.18, -0.08, -0.09), "TORSO")
	# small backpack with glow strip
	_part(chest_n, Gfx.rbox(Vector3(0.3, 0.32, 0.12), 0.03, 3), dark, Vector3(0, 0.08, 0.21), "TORSO")
	_part(chest_n, Gfx.rbox(Vector3(0.28, 0.01, 0.01), 0.002, 1), Gfx.flat(Color(0.8, 0.8, 0.8), 0.0, 0.5, Color(0.3, 0.9, 1.0), 1.4), Vector3(0, 0.02, 0.275), "TORSO")


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, zone: String = "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	body_meshes.append([m, mat])
	return m


func _register(m: MeshInstance3D, mat: Material, zone: String) -> void:
	body_meshes.append([m, mat])


# ------------------------------------------------------------------ skeleton for x-ray
func _bone_mat(zone: String) -> ShaderMaterial:
	if not bone_mats.has(zone):
		bone_mats[zone] = Gfx.shader_mat("res://shaders/xray_bone.gdshader", {"fade": 0.0, "hurt": 0.0})
	return bone_mats[zone]


func _bone(parent: Node3D, mesh: Mesh, pos: Vector3, zone: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _bone_mat(zone)
	m.position = pos
	m.rotation_degrees = rot
	m.visible = false
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	if not bones.has(zone):
		bones[zone] = []
	bones[zone].append(m)
	return m


func _cyl(r0: float, r1: float, h: float, seg: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sph(r: float, sy: float = 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * sy
	s.radial_segments = 12
	s.rings = 6
	return s


func _build_skeleton() -> void:
	# skull
	_bone(head, _sph(0.085, 1.15), Vector3(0, 0.1, 0.0), "HEAD")
	_bone(head, Gfx.rbox(Vector3(0.09, 0.05, 0.08), 0.015, 2), Vector3(0, 0.0, -0.03), "HEAD")      # jaw
	_bone(head, Gfx.rbox(Vector3(0.1, 0.03, 0.03), 0.01, 2), Vector3(0, 0.07, -0.075), "HEAD")      # brow
	for i in 3:
		_bone(neck, _cyl(0.02, 0.02, 0.025), Vector3(0, 0.0 + i * 0.03 - 0.02, 0.0), "HEAD")
	# spine & ribs & clavicles & pelvis (TORSO)
	for i in 5:
		_bone(spine, _cyl(0.026, 0.026, 0.035), Vector3(0, 0.01 + i * 0.05, 0.05), "TORSO")
	for i in 7:
		_bone(chest, _cyl(0.026, 0.026, 0.035), Vector3(0, -0.01 + i * 0.04, 0.05), "TORSO")
	for i in 6:
		var y := 0.22 - i * 0.045
		var wd := 0.12 + 0.05 * sin(float(i) / 5.0 * PI) + 0.01
		for s in [-1, 1]:
			var rib := _bone(chest, Gfx.rbox(Vector3(wd, 0.012, 0.012), 0.004, 1), Vector3(0.06 * s, y, -0.01), "TORSO", Vector3(0, 40 * s * -1, 0))
			rib.position.z = -0.02
		_bone(chest, Gfx.rbox(Vector3(0.025, 0.012, 0.012), 0.004, 1), Vector3(0, y, -0.085), "TORSO")
	_bone(chest, Gfx.rbox(Vector3(0.035, 0.18, 0.015), 0.005, 2), Vector3(0, 0.1, -0.095), "TORSO")   # sternum
	for s in [-1, 1]:
		_bone(chest, Gfx.rbox(Vector3(0.18, 0.02, 0.02), 0.006, 2), Vector3(0.1 * s, 0.24, -0.04), "TORSO", Vector3(0, 0, 0))
		_bone(pelvis, Gfx.rbox(Vector3(0.1, 0.12, 0.06), 0.03, 2), Vector3(0.09 * s, 0.01, 0.0), "TORSO")
	_bone(pelvis, Gfx.rbox(Vector3(0.1, 0.08, 0.05), 0.02, 2), Vector3(0, -0.03, 0.04), "TORSO")
	# limbs
	for side in [-1, 1]:
		var lz: String = "L_LEG" if side < 0 else "R_LEG"
		var az: String = "L_ARM" if side < 0 else "R_ARM"
		var hip: Node3D = hip_l if side < 0 else hip_r
		var kn: Node3D = kn_l if side < 0 else kn_r
		var an: Node3D = an_l if side < 0 else an_r
		var sh: Node3D = sh_l if side < 0 else sh_r
		var el: Node3D = el_l if side < 0 else el_r
		_bone(hip, _sph(0.04), Vector3(0, 0, 0), lz)
		_bone(hip, _cyl(0.022, 0.025, 0.42), Vector3(0, -0.21, 0), lz)         # femur
		_bone(kn, _sph(0.035), Vector3(0, 0, 0), lz)
		_bone(kn, _cyl(0.022, 0.018, 0.41), Vector3(0, -0.21, 0.0), lz)        # tibia
		_bone(kn, _cyl(0.011, 0.01, 0.4), Vector3(0.025, -0.21, 0.0), lz)      # fibula
		_bone(an, Gfx.rbox(Vector3(0.06, 0.04, 0.16), 0.015, 2), Vector3(0, -0.04, -0.05), lz)
		_bone(sh, _sph(0.032), Vector3(0, 0, 0), az)
		_bone(sh, _cyl(0.02, 0.022, UPPER - 0.03), Vector3(0, -UPPER * 0.5, 0), az)  # humerus
		_bone(el, _sph(0.026), Vector3(0, 0, 0), az)
		_bone(el, _cyl(0.014, 0.012, FORE - 0.03), Vector3(0, -FORE * 0.5, 0), az)    # radius
		_bone(el, _cyl(0.011, 0.011, FORE - 0.03), Vector3(0.022, -FORE * 0.5, 0), az)  # ulna
		_bone(el, Gfx.rbox(Vector3(0.07, 0.07, 0.02), 0.008, 1), Vector3(0, -FORE - 0.05, 0), az)
		for f in 4:
			_bone(el, _cyl(0.006, 0.005, 0.07), Vector3(-0.025 + f * 0.017, -FORE - 0.12, 0), az)


func _build_hitboxes() -> void:
	_add_area("HEAD", head, _sph_shape(0.13), Vector3(0, 0.1, 0))
	_add_area("TORSO", chest, _box_shape(Vector3(0.44, 0.38, 0.3)), Vector3(0, 0.06, 0))
	_add_area("TORSO", spine, _box_shape(Vector3(0.38, 0.28, 0.24)), Vector3(0, 0.1, 0))
	_add_area("TORSO", pelvis, _box_shape(Vector3(0.36, 0.2, 0.24)), Vector3(0, 0, 0))
	_add_area("L_ARM", sh_l, _caps(0.07, UPPER + 0.05), Vector3(0, -UPPER * 0.5, 0))
	_add_area("R_ARM", sh_r, _caps(0.07, UPPER + 0.05), Vector3(0, -UPPER * 0.5, 0))
	_add_area("L_ARM", el_l, _caps(0.065, FORE + 0.1), Vector3(0, -FORE * 0.5, 0))
	_add_area("R_ARM", el_r, _caps(0.065, FORE + 0.1), Vector3(0, -FORE * 0.5, 0))
	_add_area("L_LEG", hip_l, _caps(0.1, 0.46), Vector3(0, -0.21, 0))
	_add_area("R_LEG", hip_r, _caps(0.1, 0.46), Vector3(0, -0.21, 0))
	_add_area("L_LEG", kn_l, _caps(0.085, 0.5), Vector3(0, -0.22, 0))
	_add_area("R_LEG", kn_r, _caps(0.085, 0.5), Vector3(0, -0.22, 0))


func _sph_shape(r: float) -> Shape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


func _box_shape(sz: Vector3) -> Shape3D:
	var b := BoxShape3D.new()
	b.size = sz
	return b


func _caps(r: float, h: float) -> Shape3D:
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = h
	return c


func _add_area(zone: String, parent: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var a := Area3D.new()
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_meta("zone", zone)
	a.set_meta("actor_path", self)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	a.add_child(cs)
	a.position = pos
	parent.add_child(a)
	hit_areas.append(a)


# ------------------------------------------------------------------ weapon
func equip(id: String, variant: String = "") -> void:
	if weapon:
		weapon.queue_free()
		weapon = null
	weapon_id = id
	var slot := 0
	for i in WeaponDefs.DEFS.size():
		if WeaponDefs.DEFS[i].id == id:
			slot = i
	weapon = WeaponModels.build(id, variant)
	weapon_mount.add_child(weapon)
	weapon.position = Vector3(0.06, 0.08, -0.22) if id != "pistol" else Vector3(0.06, 0.1, -0.3)
	var fl := FX.build_flash_node(1.0 if id != "shotgun" else 1.5)
	var mz := weapon.get_node_or_null("Muzzle")
	if mz:
		mz.add_child(fl)
		muzzle_flash = fl
	Gfx.set_layers_recursive(weapon, 1)


func muzzle_global() -> Vector3:
	if weapon:
		var mz := weapon.get_node_or_null("Muzzle") as Node3D
		if mz:
			return mz.global_position
	return global_position + Vector3(0, 1.4, 0)


# ------------------------------------------------------------------ IK helpers
func _basis_down(dir: Vector3, hint: Vector3) -> Basis:
	var y := -dir.normalized()
	var x := hint.cross(y)
	if x.length() < 0.001:
		x = Vector3.RIGHT.cross(y)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z).orthonormalized()


func _solve_arm(sh: Node3D, el: Node3D, target: Vector3, pole: Vector3) -> void:
	var s := sh.position
	var d := target - s
	var dist := clampf(d.length(), 0.08, UPPER + FORE - 0.005)
	var dir := d.normalized()
	var along := (UPPER * UPPER - FORE * FORE + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var pp := (pole - dir * pole.dot(dir)).normalized()
	var e := s + dir * along + pp * h
	var bs := _basis_down(e - s, Vector3.RIGHT)
	sh.basis = bs
	var be := _basis_down((s + dir * dist) - e, Vector3.RIGHT)
	el.basis = bs.inverse() * be


func _update_arms() -> void:
	if weapon == null:
		_solve_arm(sh_l, el_l, Vector3(-0.22, -0.18, -0.02), Vector3(-0.3, -1, 0.2))
		_solve_arm(sh_r, el_r, Vector3(0.22, -0.18, -0.02), Vector3(0.3, -1, 0.2))
		return
	var inv := chest.global_transform.affine_inverse()
	var rg := weapon.get_node_or_null("RightGrip") as Node3D
	var lg := weapon.get_node_or_null("LeftGrip") as Node3D
	if rg:
		_solve_arm(sh_r, el_r, inv * rg.global_position, Vector3(0.6, -1, 0.1))
	if lg:
		_solve_arm(sh_l, el_l, inv * lg.global_position, Vector3(-0.6, -1, 0.1))
	elif weapon_id == "knife" or weapon_id == "fists":
		_solve_arm(sh_l, el_l, Vector3(-0.2, 0.0, -0.22), Vector3(-0.6, -1, 0.1))


# ------------------------------------------------------------------ per-frame pose
func _process(delta: float) -> void:
	if dead:
		return
	breathe_t += delta
	var spd := move_speed
	phase += delta * (spd * 1.55 + 0.0)
	var amp := clampf(spd / 3.0, 0.0, 1.0)
	var cr := crouch
	var sw := sin(phase * PI)
	# legs
	var stride := 0.55 * amp
	var lh := sw * stride
	var rh := -sw * stride
	var lk := maxf(0.0, -cos(phase * PI)) * 0.9 * amp if sw > -2 else 0.0
	var rk := maxf(0.0, cos(phase * PI)) * 0.9 * amp
	var cbend := cr * 1.0
	hip_l.rotation = Vector3(-lh - cbend * 0.8 * 0.5 * 1.0 - 0.0, 0, 0.02)
	hip_r.rotation = Vector3(-rh - cbend * 0.8 * 0.5 * 1.0, 0, -0.02)
	kn_l.rotation = Vector3(lk + cbend * 1.2 * 0.5 * 1.3, 0, 0)
	kn_r.rotation = Vector3(rk + cbend * 1.2 * 0.5 * 1.3, 0, 0)
	an_l.rotation = Vector3(-(lk * 0.3) + cbend * 0.3, 0, 0)
	an_r.rotation = Vector3(-(rk * 0.3) + cbend * 0.3, 0, 0)
	var bob := absf(sin(phase * PI)) * 0.03 * amp
	pelvis.position.y = lerpf(0.96, 0.62, cr) + bob - breathe_t * 0.0
	pelvis.position.z = cr * -0.04
	# torso: slight twist, lean, breathing
	var br := sin(breathe_t * 1.8) * 0.012
	flinch = flinch.lerp(flinch_target, clampf(delta * 18.0, 0.0, 1.0))
	flinch_target = flinch_target.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	spine.rotation = Vector3(cr * 0.25 + br + flinch.x, -sw * 0.05 * amp + flinch.y, -lean * 0.25 + flinch.z)
	chest.rotation = Vector3(br * 2.0 + look_pitch * 0.4 + firing_kick * 0.06, 0.0, 0.0)
	firing_kick = lerpf(firing_kick, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	neck.rotation.x = look_pitch * 0.5
	head.rotation.x = -0.0
	if is_display:
		pelvis.position.y += sin(breathe_t * 1.2) * 0.004
	_update_arms()
	# x-ray fade
	if xray_t > 0.0:
		xray_t -= delta
		var f := minf(clampf(xray_t / 0.5, 0.0, 1.0), clampf((xray_total - xray_t) / 0.15, 0.0, 1.0))
		_apply_xray(f)
		if xray_t <= 0.0:
			_end_xray()


func apply_flinch(zone: String, dmg: float) -> void:
	var k := clampf(dmg / 40.0, 0.2, 1.0)
	match zone:
		"HEAD": flinch_target += Vector3(-0.3, randf_range(-0.2, 0.2), 0) * k
		"TORSO": flinch_target += Vector3(-0.2, randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)) * k
		"L_ARM": flinch_target += Vector3(0, 0.2, 0.2) * k
		"R_ARM": flinch_target += Vector3(0, -0.2, -0.2) * k
		_: flinch_target += Vector3(0.1, 0, randf_range(-0.2, 0.2)) * k


# ------------------------------------------------------------------ x-ray
func show_xray(zone: String, seconds: float = 2.2) -> void:
	if dead and xray_t <= 0.0:
		pass
	xray_zone = zone
	if xray_t <= 0.0:
		_begin_xray()
	xray_t = seconds
	xray_total = seconds
	for z in bone_mats:
		bone_mats[z].set_shader_parameter("hurt", 1.0 if z == zone else 0.0)


func _begin_xray() -> void:
	for pair in body_meshes:
		var m: MeshInstance3D = pair[0]
		if is_instance_valid(m):
			m.material_override = ghost_mat
	for z in bones:
		for b in bones[z]:
			b.visible = true


func _apply_xray(f: float) -> void:
	ghost_mat.set_shader_parameter("fade", f)
	for z in bone_mats:
		bone_mats[z].set_shader_parameter("fade", f)
		if z == xray_zone:
			bone_mats[z].set_shader_parameter("hurt", f * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)))


func _end_xray() -> void:
	for pair in body_meshes:
		var m: MeshInstance3D = pair[0]
		if is_instance_valid(m):
			m.material_override = pair[1]
	for z in bones:
		for b in bones[z]:
			b.visible = false
	ghost_mat.set_shader_parameter("fade", 0.0)


# ------------------------------------------------------------------ death
func die(from_dir: Vector3 = Vector3.BACK) -> void:
	if dead:
		return
	dead = true
	for a in hit_areas:
		a.collision_layer = 0
	if muzzle_flash:
		muzzle_flash.visible = false
	var back := from_dir.dot(-global_transform.basis.z) < 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:x", (PI * 0.5 - 0.05) if not back else -(PI * 0.5 - 0.05), 0.75).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(pelvis, "position:y", 0.5, 0.6)
	tw.tween_property(hip_l, "rotation:x", -0.8, 0.5)
	tw.tween_property(hip_r, "rotation:x", 0.3, 0.5)
	tw.tween_property(kn_l, "rotation:x", 0.7, 0.5)
	tw.tween_property(kn_r, "rotation:x", 0.2, 0.5)
	tw.tween_property(sh_l, "rotation:z", -0.8, 0.5)
	tw.tween_property(sh_r, "rotation:z", 0.8, 0.5)
	if weapon:
		var wp := weapon
		var gt := wp.global_transform
		weapon_mount.remove_child(wp)
		get_parent().add_child(wp)
		wp.global_transform = gt
		weapon = null
		var tw2 := wp.create_tween().set_parallel(true)
		tw2.tween_property(wp, "global_position:y", 0.05, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw2.tween_property(wp, "rotation_degrees:x", 80.0, 0.6)
