class_name Toon
extends RefCounted
## Helpers for the cartoon look: cel-shaded materials with an ink outline,
## and quick ways to add shaped meshes to a node.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

static var _cache: Dictionary = {}


## A cel-shaded material. outline = ink width in pixels (0 = none).
static func mat(color: Color, outline := 3.0, gloss := 0.0, emission := 0.0, rim := 0.25) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s" % [color.to_html(), outline, gloss, emission, rim]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("rim_amount", rim)
	m.set_shader_parameter("emission_amount", emission)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	_cache[key] = m
	return m


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Transform3D.IDENTITY, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = at
	if not node_name.is_empty():
		mi.name = node_name
	parent.add_child(mi)
	return mi


static func ball(radius: float, rings := 12, segments := 24) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.rings = rings
	m.radial_segments = segments
	return m


static func tube(top: float, bottom: float, height: float, sides := 24) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	return m


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


## A rounded box (a "soft block"): a superellipsoid. power 2 = sphere,
## higher = boxier. Smooth normals so outlines stay unbroken.
static func soft_box(size: Vector3, power := 4.0, rings := 16, segments := 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := 2.0 / power
	for j in rings + 1:
		var v := PI * float(j) / rings - PI * 0.5
		for i in segments + 1:
			var u := TAU * float(i) / segments
			var cv := _sp(cos(v), e)
			var p := Vector3(cv * _sp(cos(u), e) * size.x * 0.5, _sp(sin(v), e) * size.y * 0.5, cv * _sp(sin(u), e) * size.z * 0.5)
			st.set_uv(Vector2(float(i) / segments, float(j) / rings))
			st.set_normal(_grad(p, size * 0.5, power))
			st.add_vertex(p)
	for j in rings:
		for i in segments:
			var a := j * (segments + 1) + i
			var b := a + segments + 1
			# Godot treats clockwise triangles as front faces.
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	return st.commit()


## A smooth lofted blob, built ring by ring from the bottom up. Each ring is
## [y, half_width, half_depth, z_offset] (forward is -Z, so a negative
## z_offset leans that ring forward). Rings with zero size close the ends.
## power: 2 = round cross-sections, higher = boxier.
## painter (optional): func(angle_deg, y) -> Color, for painted markings.
## Angle 0 = +X (the right side), 90 = +Z (back), 270 = -Z (front).
static func loft(rings: Array, power := 3.0, segments := 28, painter := Callable()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := 2.0 / power
	for r: Array in rings:
		for i in segments:
			var u := TAU * float(i) / segments
			if painter.is_valid():
				st.set_color(painter.call(rad_to_deg(u), float(r[0])))
			st.set_uv(Vector2(float(i) / segments, float(r[0])))
			st.add_vertex(Vector3(_sp(cos(u), e) * r[1], r[0], _sp(sin(u), e) * r[2] + r[3]))
	for j in rings.size() - 1:
		for i in segments:
			var a := j * segments + i
			var b := j * segments + (i + 1) % segments
			var c := (j + 1) * segments + (i + 1) % segments
			var d := (j + 1) * segments + i
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	return st.commit()


## A tube swept along a path (tails, curly legs, smiles). `radii` has one
## radius per point; a zero radius closes that end.
static func sweep(points: PackedVector3Array, radii: Array, sides := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_prev := Vector3.ZERO
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		# Carry the ring's frame along the path so it doesn't twist.
		var n := n_prev
		if n == Vector3.ZERO or absf(n.dot(t)) > 0.99:
			n = Vector3.UP if absf(t.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		n = (n - t * n.dot(t)).normalized()
		n_prev = n
		var b := n.cross(t)  # same winding as loft()
		var r: float = radii[i]
		for k in sides:
			var u := TAU * float(k) / sides
			st.add_vertex(points[i] + (n * cos(u) + b * sin(u)) * r)
	for i in points.size() - 1:
		for k in sides:
			var a := i * sides + k
			var bb := i * sides + (k + 1) % sides
			var c := (i + 1) * sides + (k + 1) % sides
			var d := (i + 1) * sides + k
			st.add_index(a)
			st.add_index(bb)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	return st.commit()


## Smooth a few control points into many (Catmull-Rom), for sweep().
static func smooth_path(ctrl: PackedVector3Array, per_span := 6) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in ctrl.size() - 1:
		var p0 := ctrl[maxi(i - 1, 0)]
		var p1 := ctrl[i]
		var p2 := ctrl[i + 1]
		var p3 := ctrl[mini(i + 2, ctrl.size() - 1)]
		for s in per_span:
			var f := float(s) / per_span
			out.append(p1.cubic_interpolate(p2, p0, p3, f))
	out.append(ctrl[ctrl.size() - 1])
	return out


## Surface normal of |x/a|^n + |y/b|^n + |z/c|^n = 1 at p.
static func _grad(p: Vector3, half: Vector3, n: float) -> Vector3:
	var g := Vector3(
		signf(p.x) * pow(absf(p.x / half.x), n - 1.0) / half.x,
		signf(p.y) * pow(absf(p.y / half.y), n - 1.0) / half.y,
		signf(p.z) * pow(absf(p.z / half.z), n - 1.0) / half.z)
	return g.normalized() if g.length() > 0.00001 else Vector3.UP


## Joins `parent`'s own mesh children into one mesh per material: the same
## look for far fewer draws. Only for pieces that never move on their own.
static func merge(parent: Node3D) -> void:
	var by := {}
	for ch in parent.get_children():
		var mi := ch as MeshInstance3D
		if mi and mi.material_override and mi.get_child_count() == 0:
			if not by.has(mi.material_override):
				by[mi.material_override] = []
			by[mi.material_override].append(mi)
	for m: Material in by:
		var list: Array = by[m]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var node_name := str(list[0].name)
		for mi: MeshInstance3D in list:
			parent.remove_child(mi)
			mi.free()
		add(parent, st.commit(), m, Transform3D.IDENTITY, node_name)


## A copy of `mesh` with `xf` baked into its vertices (so vertex-shader
## effects that depend on position, like the jelly bend, see the real height).
static func baked(mesh: Mesh, xf: Transform3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(mesh, 0, xf)
	return st.commit()


static func _sp(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)
