class_name Gfx
extends RefCounted
## Procedural geometry + PBR material helpers shared by every model in the game.

const TEX_DIR := "res://assets/textures/"
static var _tex_cache := {}
static var _mat_cache := {}
static var _mesh_cache := {}


static func tex(tex_name: String) -> Texture2D:
	if _tex_cache.has(tex_name):
		return _tex_cache[tex_name]
	var t: Texture2D = null
	for ext in [".png", ".jpg", ".jpeg"]:
		var scanned: String = "res://assets/scanned/" + tex_name + str(ext)
		if ResourceLoader.exists(scanned):
			t = load(scanned)
			break
	if t == null:
		var path := TEX_DIR + tex_name + ".png"
		if ResourceLoader.exists(path):
			t = load(path)
	_tex_cache[tex_name] = t
	return t


## Triplanar PBR material built from the generated texture sets.
## tile = metres covered by one texture repeat.
static func pbr(set_name: String, tile: float = 1.0, tint: Color = Color.WHITE, metallic: float = 0.0,
		rough_mul: float = 1.0, normal_scale: float = 1.0, world: bool = false, clearcoat: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.3f|%s|%.2f|%.2f|%.2f|%s|%.2f" % [set_name, tile, tint.to_html(), metallic, rough_mul, normal_scale, world, clearcoat]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var a := tex(set_name + "_albedo")
	if a:
		m.albedo_texture = a
	m.albedo_color = tint
	var r := tex(set_name + "_rough")
	if r:
		m.roughness_texture = r
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = rough_mul
	var n := tex(set_name + "_normal")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = normal_scale
	# Fully metallic surfaces go black without strong environment reflections, so cap them.
	m.metallic = clampf(metallic, 0.0, 0.85)
	m.metallic_specular = 0.6
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.12
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE / maxf(tile, 0.001)
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


static func flat(color: Color, metallic: float = 0.0, rough: float = 0.6, emission: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var key := "flat|%s|%.2f|%.2f|%s|%.2f" % [color.to_html(true), metallic, rough, emission.to_html(), emit_energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = minf(metallic, 0.3)
	m.roughness = rough
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_energy
	_mat_cache[key] = m
	return m


static func shader_mat(path: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


# ---------------------------------------------------------------- meshes
static func rbox(size: Vector3, radius: float = 0.004, seg: int = 3) -> ArrayMesh:
	var key := "rbox|%s|%.4f|%d" % [str(size), radius, seg]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var half := size * 0.5
	var r := minf(radius, minf(half.x, minf(half.y, half.z)) * 0.95)
	var inner := half - Vector3(r, r, r)
	var coords := []
	for ax in 3:
		var h: float = half[ax]
		var i: float = inner[ax]
		var arr: Array[float] = []
		for k in range(seg + 1):
			arr.append(-h + r * float(k) / float(seg))
		for k in range(seg + 1):
			arr.append(i + r * float(k) / float(seg))
		coords.append(arr)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax in 3:
		for sgn in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var face_n := Vector3.ZERO
			face_n[ax] = sgn
			var cu: Array = coords[u]
			var cv: Array = coords[v]
			var grid := []
			for iu in cu.size():
				var row := []
				for iv in cv.size():
					var p := Vector3.ZERO
					p[ax] = sgn * half[ax]
					p[u] = cu[iu]
					p[v] = cv[iv]
					var q := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
					var d := p - q
					var nrm := face_n
					var pos := p
					if d.length() > 0.00001:
						nrm = d.normalized()
						pos = q + nrm * r
					row.append([pos, nrm])
				grid.append(row)
			for iu in range(cu.size() - 1):
				for iv in range(cv.size() - 1):
					var a: Array = grid[iu][iv]
					var b: Array = grid[iu + 1][iv]
					var c: Array = grid[iu + 1][iv + 1]
					var d2: Array = grid[iu][iv + 1]
					_tri(st, a, b, c, face_n)
					_tri(st, a, c, d2, face_n)
	var mesh := st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _tri(st: SurfaceTool, a: Array, b: Array, c: Array, ref_n: Vector3) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	var cr := (pb - pa).cross(pc - pa)
	if cr.length_squared() < 1e-14:
		return
	var verts := [a, b, c]
	if cr.dot(ref_n) < 0.0:
		verts = [a, c, b]
	for v in verts:
		var pos: Vector3 = v[0]
		st.set_normal(v[1])
		var ap := pos.abs()
		var uv := Vector2(pos.x + pos.z, pos.y + pos.z * 0.5)
		if absf(ref_n.x) > 0.5:
			uv = Vector2(pos.z, pos.y)
		elif absf(ref_n.y) > 0.5:
			uv = Vector2(pos.x, pos.z)
		else:
			uv = Vector2(pos.x, pos.y)
		st.set_uv(uv)
		st.add_vertex(pos)


## Surface of revolution. profile = Array[Vector2(radius, y)] bottom to top. Axis = +Y.
static func lathe(profile: Array, segments: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size() - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var tangent := Vector2(p1.x - p0.x, p1.y - p0.y)
		var n2 := Vector2(tangent.y, -tangent.x).normalized()
		for s in range(segments):
			var a0 := TAU * float(s) / segments
			var a1 := TAU * float(s + 1) / segments
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var v00 := d0 * p0.x + Vector3(0, p0.y, 0)
			var v10 := d1 * p0.x + Vector3(0, p0.y, 0)
			var v01 := d0 * p1.x + Vector3(0, p1.y, 0)
			var v11 := d1 * p1.x + Vector3(0, p1.y, 0)
			var n0 := (d0 * n2.x + Vector3(0, n2.y, 0)).normalized()
			var n1 := (d1 * n2.x + Vector3(0, n2.y, 0)).normalized()
			var uu0 := float(s) / segments
			var uu1 := float(s + 1) / segments
			var quad := [[v00, n0, Vector2(uu0, p0.y)], [v01, n0, Vector2(uu0, p1.y)], [v11, n1, Vector2(uu1, p1.y)], [v10, n1, Vector2(uu1, p0.y)]]
			var order := [0, 1, 2, 0, 2, 3]
			var flip := false
			var cr: Vector3 = (quad[1][0] - quad[0][0]).cross(quad[2][0] - quad[0][0])
			if cr.length_squared() < 1e-14:
				cr = (quad[2][0] - quad[0][0]).cross(quad[3][0] - quad[0][0])
			if cr.dot(quad[0][1]) < 0.0:
				flip = true
			if flip:
				order = [0, 2, 1, 0, 3, 2]
			for idx in order:
				var q: Array = quad[idx]
				st.set_normal(q[1])
				st.set_uv(q[2])
				st.add_vertex(q[0])
	return st.commit()


## Blade: points = Array of [z, top_y, bottom_y]; thickness at the spine.
static func blade(points: Array, thickness: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	var t2 := thickness * 0.5
	for i in range(n - 1):
		var p0: Array = points[i]
		var p1: Array = points[i + 1]
		var a0 := Vector3(-t2, p0[1], p0[0])
		var b0 := Vector3(t2, p0[1], p0[0])
		var c0 := Vector3(0, p0[2], p0[0])
		var a1 := Vector3(-t2, p1[1], p1[0])
		var b1 := Vector3(t2, p1[1], p1[0])
		var c1 := Vector3(0, p1[2], p1[0])
		_flat_quad(st, a0, a1, c1, c0, Vector3(-1, -0.2, 0))
		_flat_quad(st, c0, c1, b1, b0, Vector3(1, -0.2, 0))
		_flat_quad(st, b0, b1, a1, a0, Vector3(0, 1, 0))
	var f: Array = points[0]
	_flat_quad(st, Vector3(-t2, f[1], f[0]), Vector3(0, f[2], f[0]), Vector3(0, f[2], f[0]), Vector3(t2, f[1], f[0]), Vector3(0, 0, 1))
	st.generate_normals()
	return st.commit()


static func _flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ref_n: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	var order := [a, b, c, a, c, d]
	if cr.length_squared() < 1e-14:
		cr = (c - a).cross(d - a)
	if cr.dot(ref_n) < 0.0:
		order = [a, c, b, a, d, c]
	for v in order:
		st.set_uv(Vector2(v.z, v.y))
		st.add_vertex(v)


# ---------------------------------------------------------------- node helpers
static func mi(parent: Node, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation_degrees = rot_deg
	if node_name != "":
		n.name = node_name
	parent.add_child(n)
	return n


static func box(parent: Node, pos: Vector3, size: Vector3, mat: Material, radius: float = 0.003, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	return mi(parent, rbox(size, radius), mat, pos, rot_deg, node_name)


## Cylinder along Z (muzzle axis) between two z values.
static func cyl_z(parent: Node, x: float, y: float, z0: float, z1: float, r0: float, r1: float, mat: Material, segs: int = 20, node_name: String = "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r1
	m.bottom_radius = r0
	m.height = absf(z1 - z0)
	m.radial_segments = segs
	m.rings = 1
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = Vector3(x, y, (z0 + z1) * 0.5)
	# cylinder axis +Y -> -Z (rotate +90 deg about X maps +Y to +Z, so pick sign by direction)
	n.rotation_degrees = Vector3(-90, 0, 0) if z1 < z0 else Vector3(90, 0, 0)
	if z1 < z0:
		m.top_radius = r1
		m.bottom_radius = r0
	if node_name != "":
		n.name = node_name
	parent.add_child(n)
	return n


static func cyl_y(parent: Node, pos: Vector3, r0: float, r1: float, h: float, mat: Material, segs: int = 20) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return mi(parent, m, mat, pos)


static func sphere(parent: Node, pos: Vector3, r: float, mat: Material, scale_v: Vector3 = Vector3.ONE, segs: int = 20) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = segs / 2
	var n := mi(parent, m, mat, pos)
	n.scale = scale_v
	return n


static func marker(parent: Node, pos: Vector3, marker_name: String, rot_deg: Vector3 = Vector3.ZERO) -> Marker3D:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = pos
	m.rotation_degrees = rot_deg
	parent.add_child(m)
	return m


static func set_layers_recursive(node: Node, layers: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layers
	for c in node.get_children():
		set_layers_recursive(c, layers)
