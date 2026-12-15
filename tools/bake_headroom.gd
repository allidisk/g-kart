extends Node
## Measures the headroom over every race track's road, for the Leap Star
## (LeapRide flies karts high along the road): how far up it's clear of
## anything you can see, ceilings, arches, doorways, hanging signs. Many of
## those are just for show, with nothing solid for the game to bump into, so
## it checks the triangles themselves. Writes scripts/track/headroom.gd.
##
## Run it again whenever a track's scenery or layout changes:
##   godot --path . res://tools/bake_headroom.tscn   [-- --only=<id>,<id>]

const STEP := 2.0
const LOW := 2.4
const TOP := 20.0
const LANES := [-1.6, 0.0, 1.6]

var _tris := {}   # Mesh -> TriangleMesh


func _ready() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	var rows := {}
	for id in TrackList.ids():
		if not only.is_empty() and not id in only:
			rows[id] = Headroom.ROOM.get(id, [0.0, []])
			continue
		rows[id] = await _measure(id)
		print("HEADROOM %-10s %s" % [id, _brief(rows[id][1])])
	var out := "class_name Headroom\nextends RefCounted\n## How far up it's clear over each track's road (m), every %d m round it.\n## Made by tools/bake_headroom.gd: don't edit by hand.\n\n## Track id -> [length it was measured at, heights].\nconst ROOM := {\n" % int(STEP)
	for id: String in rows:
		out += "\t\"%s\": [%.1f, %s],\n" % [id, rows[id][0], str(rows[id][1])]
	out += "}\nconst STEP := %.1f\n\n\n## Clear height over track `id` at `off` metres (a safe guess if the track's\n## changed since it was measured).\nstatic func at(id: String, length: float, off: float) -> float:\n\tvar r: Array = ROOM.get(id, [0.0, []])\n\tif absf(float(r[0]) - length) > 3.0:\n\t\treturn 7.0\n\tvar h: Array = r[1]\n\treturn float(h[int(fposmod(off, length) / STEP) %% h.size()])\n" % STEP
	var f := FileAccess.open("res://scripts/track/headroom.gd", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	get_tree().quit()


func _brief(h: Array) -> String:
	var low := h.filter(func(v: int) -> bool: return v < 18)
	return "%d spots, %d with something overhead, lowest %s" % [h.size(), low.size(), str(h.min())]


func _measure(id: String) -> Array:
	var t := TrackList.make(id)
	add_child(t)
	t.build()
	await get_tree().process_frame
	await get_tree().process_frame
	# Everything on show: [triangles, world -> its space, world box].
	var things := []
	var moving := t.get_node_or_null("Hazards") if id in ["cook", "pasture", "bowl"] else null   # (knives, tomatoes, gusts and Fluffbuds come and go)
	var turning := t.get_node_or_null("Room") if id == "bowl" else null   # (the dudes and their room turn round Share Bowl)
	for n: GeometryInstance3D in t.find_children("*", "GeometryInstance3D", true, false):
		if n.has_meta("fly_through"):
			continue
		if moving and moving.is_ancestor_of(n):
			continue
		if turning and turning.is_ancestor_of(n):
			continue
		if not n.is_visible_in_tree():
			continue
		if n is MeshInstance3D and n.mesh:
			if not _see_through(n, n.mesh):
				_add(things, n.mesh, n.global_transform)
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and not _see_through(n, n.multimesh.mesh):
			for i in n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count:
				_add(things, n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(i))
	var count := int(t.length() / STEP)
	var out := []
	for i in count:
		var a0 := i * STEP
		var room := TOP
		# (a little before and after, too: the bake and the flight needn't line up)
		var box := AABB(t.to_global(t.point_at(a0)), Vector3.ZERO)
		var lanes := []
		for l: float in LANES:
			var p := t.to_global(t.point_at(a0, l))
			var q := t.to_global(t.point_at(a0 + STEP + 0.2, l))
			lanes.append([p, q])
			box = box.expand(p).expand(q).expand(p + Vector3.UP * TOP).expand(q + Vector3.UP * TOP)
		for th: Array in things:
			if not (th[2] as AABB).intersects(box):
				continue
			for pq: Array in lanes:
				var up := _hit(th, pq[0] + Vector3.UP * LOW, pq[0] + Vector3.UP * TOP)
				if up < INF:
					room = minf(room, LOW + up * (TOP - LOW))
				var h := LOW
				while h < room:
					if _hit(th, pq[0] + Vector3.UP * h, pq[1] + Vector3.UP * h) < INF:
						room = h
						break
					h += 0.6
		out.append(int(room))
	var len := t.length()
	t.queue_free()
	await get_tree().process_frame
	return [len, out]


## Light beams, glows and the like: nothing to bump into.
func _see_through(n: GeometryInstance3D, mesh: Mesh) -> bool:
	var m: Material = n.material_override
	if m == null and mesh.get_surface_count() > 0:
		m = mesh.surface_get_material(0)
	if m is BaseMaterial3D:
		return m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD or (m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.albedo_color.a < 0.2)
	if m is ShaderMaterial and m.shader:
		return m.shader.code.contains("blend_add")
	return false


func _add(things: Array, mesh: Mesh, at: Transform3D) -> void:
	if absf(at.basis.determinant()) < 0.000001:
		return
	if not _tris.has(mesh):
		_tris[mesh] = mesh.generate_triangle_mesh()
	if _tris[mesh]:
		things.append([_tris[mesh], at.affine_inverse(), at * mesh.get_aabb()])


## How far along a -> b (0..1) it first touches (INF: it doesn't).
func _hit(th: Array, a: Vector3, b: Vector3) -> float:
	var la: Vector3 = (th[1] as Transform3D) * a
	var lb: Vector3 = (th[1] as Transform3D) * b
	var r: Dictionary = (th[0] as TriangleMesh).intersect_segment(la, lb)
	if r.is_empty():
		return INF
	return la.distance_to(r.position) / maxf(la.distance_to(lb), 0.0001)
