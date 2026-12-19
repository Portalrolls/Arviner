class_name HandRig
extends Node3D
## Gloved first-person hand with articulated fingers + forearm sleeve (2-bone IK from shoulder to wrist).
## Hand local space: wrist at origin, fingers extend -Z, palm faces -Y, thumb on -X (right hand). Left hand is mirrored via scale.x.

const UPPER_LEN := 0.34
const FORE_LEN := 0.33

var is_left := false
var fingers: Array = []        # [finger][joint] Node3D pivots
var thumb: Array = []
var hand_root: Node3D
var hand_pivot: Node3D
var upper_mesh: MeshInstance3D
var fore_mesh: MeshInstance3D
var elbow_pos := Vector3.ZERO
var shoulder := Vector3(0.2, -0.3, 0.3)
var pole := Vector3(0.45, -1.0, 0.35)
var glove_mat: Material
var sleeve_mat: Material
var wrist_node: Node3D
var skeleton_nodes: Array = []
var ghost_mat: ShaderMaterial
var ghost_meshes: Array = []
var normal_meshes: Array = []
var _xray := 0.0
var _curl_target := 0.0
var _curl := 0.0
var _spread := 0.0
var _thumb_curl := 0.3
var curl_speed := 14.0


func build(left: bool) -> void:
	is_left = left
	glove_mat = Gfx.pbr("leather", 0.12, Color(1.7, 1.7, 1.7), 0.0, 0.9, 1.2)
	var knuckle := Gfx.pbr("rubber", 0.05, Color(1.4, 1.4, 1.4), 0.0, 0.6, 1.0, false, 0.4)
	var fabric := Gfx.pbr("fabric_dark", 0.09, Color(1.6, 1.6, 1.7), 0.0, 1.0, 1.4)
	sleeve_mat = Gfx.pbr("fabric_camo", 0.3, Color(1.25, 1.25, 1.25), 0.0, 1.0, 1.0)
	ghost_mat = Gfx.shader_mat("res://shaders/xray_ghost.gdshader", {"fade": 0.0})
	hand_pivot = Node3D.new()
	hand_pivot.name = "HandPivot"
	add_child(hand_pivot)
	hand_root = Node3D.new()
	hand_root.name = "Hand"
	hand_pivot.add_child(hand_root)
	if left:
		hand_root.scale.x = -1.0
	# palm + back of hand
	var palm := Gfx.box(hand_root, Vector3(0, 0, -0.045), Vector3(0.082, 0.026, 0.085), glove_mat, 0.009)
	normal_meshes.append(palm)
	var back := Gfx.box(hand_root, Vector3(0, 0.0125, -0.047), Vector3(0.078, 0.008, 0.075), fabric, 0.004)
	normal_meshes.append(back)
	normal_meshes.append(Gfx.box(hand_root, Vector3(0, 0.017, -0.085), Vector3(0.07, 0.008, 0.016), knuckle, 0.004))  # knuckle guard
	for i in 4:
		normal_meshes.append(Gfx.box(hand_root, Vector3(-0.026 + i * 0.0175, 0.019, -0.088), Vector3(0.014, 0.007, 0.012), knuckle, 0.003))
	# velcro wrist strap
	normal_meshes.append(Gfx.box(hand_root, Vector3(0, 0.0, 0.004), Vector3(0.076, 0.03, 0.026), fabric, 0.008))
	normal_meshes.append(Gfx.box(hand_root, Vector3(0, 0.0165, 0.004), Vector3(0.05, 0.004, 0.02), Gfx.flat(Color(0.02, 0.02, 0.02), 0, 0.9), 0.001))
	# fingers: index..pinky
	var xs := [-0.0285, -0.0095, 0.0095, 0.0285]
	var lens := [[0.04, 0.025, 0.021], [0.044, 0.028, 0.022], [0.04, 0.026, 0.02], [0.032, 0.021, 0.018]]
	var radii := [0.0092, 0.0095, 0.009, 0.0082]
	for f in 4:
		var chain := []
		var parent: Node3D = hand_root
		var base := Vector3(xs[f], -0.0, -0.088)
		for j in 3:
			var pivot := Node3D.new()
			pivot.position = base if j == 0 else Vector3(0, 0, -lens[f][j - 1])
			parent.add_child(pivot)
			var seg := Gfx.box(pivot, Vector3(0, 0, -lens[f][j] * 0.5), Vector3(radii[f] * 2.0, radii[f] * 1.9, lens[f][j] - 0.001), glove_mat, 0.0042, Vector3.ZERO)
			normal_meshes.append(seg)
			var cap := Gfx.sphere(pivot, Vector3(0, 0, -lens[f][j]), radii[f] * 0.95, glove_mat, Vector3(1, 0.95, 0.8), 10)
			normal_meshes.append(cap)
			chain.append(pivot)
			parent = pivot
		fingers.append(chain)
	# thumb
	var tparent: Node3D = hand_root
	var tl := [0.034, 0.03]
	var tbase := Node3D.new()
	tbase.position = Vector3(-0.037, -0.002, -0.032)
	tbase.rotation_degrees = Vector3(0, 28, -8)
	hand_root.add_child(tbase)
	normal_meshes.append(Gfx.box(tbase, Vector3(0, 0, -0.012), Vector3(0.024, 0.022, 0.04), glove_mat, 0.008))
	thumb.append(tbase)
	tparent = tbase
	for j in 2:
		var tp := Node3D.new()
		tp.position = Vector3(0, 0, -0.03 if j == 0 else -tl[0])
		tparent.add_child(tp)
		normal_meshes.append(Gfx.box(tp, Vector3(0, 0, -tl[j] * 0.5), Vector3(0.019, 0.018, tl[j]), glove_mat, 0.0075))
		normal_meshes.append(Gfx.sphere(tp, Vector3(0, 0, -tl[j]), 0.0095, glove_mat, Vector3(1, 0.95, 0.8), 10))
		thumb.append(tp)
		tparent = tp
	# watch on left wrist
	if left:
		var band := Gfx.box(hand_root, Vector3(0, 0.0, 0.03), Vector3(0.062, 0.034, 0.012), Gfx.flat(Color(0.02, 0.02, 0.02), 0, 0.5), 0.004)
		var face := Gfx.box(hand_root, Vector3(0, 0.0215, 0.03), Vector3(0.036, 0.006, 0.03), Gfx.flat(Color(0.03, 0.03, 0.04), 0.6, 0.15), 0.003)
		var disp := Gfx.box(hand_root, Vector3(0, 0.0252, 0.03), Vector3(0.028, 0.0008, 0.021), Gfx.flat(Color(0.1, 0.8, 0.5), 0, 0.5, Color(0.1, 0.9, 0.6), 1.4), 0.0003)
		disp.name = "WatchFace"
	# sleeve segments
	var sleeve_cuff := Gfx.cyl_y(self, Vector3.ZERO, 0.038, 0.038, 0.05, sleeve_mat, 20)
	sleeve_cuff.name = "Cuff"
	upper_mesh = Gfx.cyl_y(self, Vector3.ZERO, 0.052, 0.045, UPPER_LEN, sleeve_mat, 20)
	fore_mesh = Gfx.cyl_y(self, Vector3.ZERO, 0.045, 0.036, FORE_LEN, sleeve_mat, 20)
	_build_skeleton()
	_build_ghost()
	set_pose_curl(0.0)


func _build_skeleton() -> void:
	var bone_mat := Gfx.shader_mat("res://shaders/xray_bone.gdshader", {"fade": 1.0})
	# metacarpals + phalanges (thin capsules), carpals
	for i in 4:
		var mc := Gfx.mi(hand_root, _bone(0.0035, 0.07), bone_mat, Vector3([-0.0285, -0.0095, 0.0095, 0.0285][i], 0, -0.052), Vector3(90, 0, 0))
		skeleton_nodes.append(mc)
		for j in 3:
			var pv: Node3D = fingers[i][j]
			var ln: float = 0.03 - j * 0.004
			var ph := Gfx.mi(pv, _bone(0.0028 - j * 0.0003, ln), bone_mat, Vector3(0, 0, -ln * 0.5), Vector3(90, 0, 0))
			skeleton_nodes.append(ph)
	for tv in [thumb[1], thumb[2]]:
		skeleton_nodes.append(Gfx.mi(tv, _bone(0.0035, 0.03), bone_mat, Vector3(0, 0, -0.015), Vector3(90, 0, 0)))
	skeleton_nodes.append(Gfx.mi(hand_root, _bone(0.012, 0.03, true), bone_mat, Vector3(0, 0, -0.008), Vector3(90, 0, 0)))
	for n in skeleton_nodes:
		n.visible = false
	# forearm radius+ulna drawn in update (attached to fore_mesh)
	for off in [-0.008, 0.008]:
		var b := Gfx.mi(fore_mesh, _bone(0.0065, FORE_LEN * 0.95), bone_mat, Vector3(off, 0, 0))
		b.visible = false
		skeleton_nodes.append(b)
	var hum := Gfx.mi(upper_mesh, _bone(0.0095, UPPER_LEN * 0.95), bone_mat)
	hum.visible = false
	skeleton_nodes.append(hum)


func _bone(r: float, length: float, wide: bool = false) -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = length
	m.radial_segments = 8
	m.rings = 2
	return m


func _build_ghost() -> void:
	# ghost overlay copies for gloves/sleeve; uses material_overlay on the originals
	pass


func set_xray(amount: float) -> void:
	_xray = amount
	ghost_mat.set_shader_parameter("fade", amount)
	var on := amount > 0.02
	for n in normal_meshes:
		(n as MeshInstance3D).material_overlay = ghost_mat if on else null
		(n as MeshInstance3D).transparency = clampf(amount * 0.9, 0.0, 0.92)
	for t in [upper_mesh, fore_mesh, get_node("Cuff")]:
		(t as MeshInstance3D).material_overlay = ghost_mat if on else null
		(t as MeshInstance3D).transparency = clampf(amount * 0.9, 0.0, 0.92)
	for n in skeleton_nodes:
		(n as Node3D).visible = on


func flash_hurt(amount: float) -> void:
	for n in skeleton_nodes:
		var mi := n as MeshInstance3D
		var mat := mi.material_override as ShaderMaterial
		if mat:
			mat.set_shader_parameter("hurt", amount)


func set_pose_curl(c: float, thumb_c: float = -1.0) -> void:
	_curl_target = clampf(c, 0.0, 1.0)
	_thumb_curl = _curl_target * 0.8 if thumb_c < 0.0 else thumb_c


func set_spread(s: float) -> void:
	_spread = s


func snap_curl() -> void:
	_curl = _curl_target
	_apply_curl()


func _process(delta: float) -> void:
	_curl = move_toward(_curl, _curl_target, delta * curl_speed)
	_apply_curl()


func _apply_curl() -> void:
	# palm faces -Y so positive rotation about X tips fingertips toward -Y when negative z forward:
	for f in fingers.size():
		var chain: Array = fingers[f]
		var k := 1.0 - 0.06 * f
		chain[0].rotation.x = -deg_to_rad(88.0 * _curl * k + 4.0)
		chain[1].rotation.x = -deg_to_rad(100.0 * _curl * k + 6.0)
		chain[2].rotation.x = -deg_to_rad(72.0 * _curl * k + 4.0)
		chain[0].rotation.y = deg_to_rad((f - 1.5) * 4.0 * _spread)
	thumb[0].rotation_degrees = Vector3(-10.0 - 18.0 * _thumb_curl, 28.0 - 24.0 * _thumb_curl, -8.0)
	thumb[1].rotation.x = -deg_to_rad(10.0 + 32.0 * _thumb_curl)
	thumb[2].rotation.x = -deg_to_rad(8.0 + 38.0 * _thumb_curl)


## Solve arm IK so the wrist sits at `wrist_pos` (in this node's parent space) with orientation `wrist_basis`.
func solve(wrist_pos: Vector3, wrist_basis: Basis) -> void:
	var s := shoulder
	var to := wrist_pos - s
	var d := clampf(to.length(), 0.05, UPPER_LEN + FORE_LEN - 0.002)
	var dir := to.normalized()
	var a := (UPPER_LEN * UPPER_LEN - FORE_LEN * FORE_LEN + d * d) / (2.0 * d)
	var h := sqrt(maxf(UPPER_LEN * UPPER_LEN - a * a, 0.0))
	var pol := pole - dir * pole.dot(dir)
	if pol.length() < 0.001:
		pol = Vector3.DOWN
	pol = pol.normalized()
	elbow_pos = s + dir * a + pol * h
	var wp := s + dir * d if to.length() > d else wrist_pos
	# hand
	hand_pivot.transform = Transform3D(wrist_basis, wp)
	_place_segment(upper_mesh, s, elbow_pos)
	_place_segment(fore_mesh, elbow_pos, wp)
	var cuff := get_node("Cuff") as MeshInstance3D
	_place_segment(cuff, wp + (elbow_pos - wp).normalized() * 0.0, wp + (elbow_pos - wp).normalized() * 0.05)


func _place_segment(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dir := (b - a)
	var len := dir.length()
	if len < 0.0001:
		return
	var y := dir / len
	var up_ref := Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
	var x := up_ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	# mesh axis is +Y with top at +Y: put top (smaller radius) toward b => y points a->b
	m.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
