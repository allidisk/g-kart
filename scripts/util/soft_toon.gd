class_name SoftToon
extends RefCounted
## Small Round World's soft toon look (its scripts/world/toon.gd): flat
## colours, two-tone shading and no ink outline. Used by the drivers from that
## game. Materials are shared.

static var _cache := {}


static func mat(color: Color) -> StandardMaterial3D:
	var key := "m" + color.to_html()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.roughness = 1.0
		_cache[key] = m
	return _cache[key]


static func glow(color: Color, energy := 1.5) -> StandardMaterial3D:
	var key := "g%s%s" % [color.to_html(), energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]


static func part(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	return Toon.add(parent, mesh, mat(color), Transform3D(Basis(), at))


## The plump five-pointed star (Leap Stars): outline in the XY plane, puffed
## out to a point in front and behind.
static func star(outer: float, inner: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 10:
		var pts: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var a := PI / 2.0 + k * TAU / 10.0
			var r := outer if k % 2 == 0 else inner
			pts.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
		for v: Vector3 in [Vector3(0, 0, depth), pts[1], pts[0], Vector3(0, 0, -depth), pts[0], pts[1]]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
