class_name ArenaNets
extends Node3D
## Kart Hockey's nets, for any battle arena: the arena says where they go
## (track-local transforms: origin on the middle of the goal line, +Z out of
## the mouth, +X across it) and this builds them, as Bingit Hockey's nets
## are: translucent netting, a frame and crease in the team colour, and an
## invisible stop a little way into the mouth so karts can nose in but not
## wedge themselves inside (pucks go through it: KartHockey exempts them).
## Arenas only build them for Kart Hockey.

const MOUTH := 11.0
const DEPTH := 4.5
const HEIGHT := 2.8
const COLORS := [Color("e0281e"), Color("3356e0"), Color("ff8c12"), Color("6cc43a")]

var xforms: Array[Transform3D] = []
var kart_stops: Array[StaticBody3D] = []


## Builds a net at each of `at` (track-local), as a child of `track`.
static func make(track: Node3D, at: Array[Transform3D]) -> ArenaNets:
	var n := ArenaNets.new()
	n.name = "Nets"
	n.xforms = at
	track.add_child(n)
	for i in at.size():
		n._build_net(i)
	return n


func size() -> int:
	return xforms.size()


## Repaints net `i`'s frame and crease (its team's colour for this game).
func paint(i: int, col: Color) -> void:
	var n := get_node_or_null("Net%d" % i)
	if n == null:
		return
	var frame := Toon.mat(col, 3.0, 0.4)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Crease":
			(mi.material_override as StandardMaterial3D).albedo_color = Color(col, 0.45)
		elif mi.material_override is ShaderMaterial:
			mi.material_override = frame


## True if track-local `p` is inside net `i` (over the goal line, between the posts).
func in_net(i: int, p: Vector3) -> bool:
	var q := xforms[i].affine_inverse() * p
	return q.z < -0.9 and q.z > -DEPTH and absf(q.x) < MOUTH * 0.5


## Middle of net `i`'s mouth, a little out in front (track-local).
func mouth(i: int, out := 1.0) -> Vector3:
	return xforms[i].origin + xforms[i].basis.z * out


static func _bouncy(b: float) -> PhysicsMaterial:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = b
	return pm


func _build_net(i: int) -> void:
	var n := Node3D.new()
	n.name = "Net%d" % i
	n.transform = xforms[i]
	add_child(n)
	var col: Color = COLORS[i % COLORS.size()]
	var frame := Toon.mat(col, 3.0, 0.4)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = Color(1, 1, 1, 0.38)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var w := MOUTH * 0.5
	var t := 0.3
	# Netting: sides, back and roof (solid to pucks and karts).
	var parts := [
		[Vector3(t, HEIGHT, DEPTH), Vector3(-w - t * 0.5, HEIGHT * 0.5, -DEPTH * 0.5)],
		[Vector3(t, HEIGHT, DEPTH), Vector3(w + t * 0.5, HEIGHT * 0.5, -DEPTH * 0.5)],
		[Vector3(MOUTH + t * 2.0, HEIGHT, t), Vector3(0, HEIGHT * 0.5, -DEPTH - t * 0.5)],
		[Vector3(MOUTH + t * 2.0, t, DEPTH + t), Vector3(0, HEIGHT + t * 0.5, -DEPTH * 0.5 - t * 0.5)]]
	for p: Array in parts:
		var b := StaticBody3D.new()
		b.set_meta("surface", "wall")
		b.physics_material_override = _bouncy(0.2)
		b.position = p[1]
		n.add_child(b)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = p[0]
		cs.shape = bs
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.material_override = mesh_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)
	# An invisible stop a little way into the mouth: karts can nose in, not
	# wedge themselves inside (pucks go through: KartHockey exempts them).
	var stop := StaticBody3D.new()
	stop.name = "KartStop"
	stop.set_meta("surface", "wall")
	stop.position = Vector3(0, HEIGHT * 0.5, -1.4)
	n.add_child(stop)
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(MOUTH, HEIGHT, 0.3)
	scs.shape = sbs
	stop.add_child(scs)
	kart_stops.append(stop)
	# Team-coloured frame: posts and crossbar in front of the netting.
	for s: float in [-1.0, 1.0]:
		var post := StaticBody3D.new()
		post.set_meta("surface", "wall")
		post.physics_material_override = _bouncy(0.6)
		post.position = Vector3(s * (w + 0.25), HEIGHT * 0.5 + 0.2, 0.25)
		n.add_child(post)
		var pcs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.25
		cyl.height = HEIGHT + 0.4
		pcs.shape = cyl
		post.add_child(pcs)
		Toon.add(post, Toon.tube(0.25, 0.25, HEIGHT + 0.4, 12), frame)
	Toon.add(n, Toon.tube(0.25, 0.25, MOUTH + 1.0, 12), frame,
		Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, HEIGHT + 0.4, 0.25)), "Crossbar")
	# The crease in front, in the team colour (raised clear of the ice).
	var crease := StandardMaterial3D.new()
	crease.albedo_color = Color(col, 0.45)
	crease.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crease.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := w + 1.0
	for k in 16:
		var a0 := PI * k / 16.0
		var a1 := PI * (k + 1) / 16.0
		st.add_vertex(Vector3(0, 0.1, 0.4))
		st.add_vertex(Vector3(cos(a1) * r, 0.1, 0.4 + sin(a1) * r * 0.55))
		st.add_vertex(Vector3(cos(a0) * r, 0.1, 0.4 + sin(a0) * r * 0.55))
	var cm := Toon.add(n, st.commit(), crease, Transform3D.IDENTITY, "Crease")
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF




## Net spots tucked right into the four corners of a square-cornered room
## `half` across (track-local, centred on the origin), each facing out of its
## corner at 45°: the back of the net touches both walls, so there's no pocket
## behind it for pucks and karts to get stuck in. Order: NW, NE, SW, SE.
static func corners(half: Vector2) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var back := MOUTH * 0.5 + 0.3         # (back corners on the walls, frame and all)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner := Vector3(c.x * half.x, 0.0, c.y * half.y)
		var z := Vector3(-c.x, 0.0, -c.y).normalized()
		var x := Vector3.UP.cross(z).normalized()
		out.append(Transform3D(Basis(x, Vector3.UP, z), corner + z * (back + DEPTH + 0.3)))
	return out


## For nets from corners(): fills the little triangle between each net's
## back and its corner, so nothing can wedge in there.
func fill_corners() -> void:
	var w := MOUTH * 0.5 + 0.3
	var y := HEIGHT + 0.6
	for i in xforms.size():
		var tri := [Vector3(-w, 0, -DEPTH - 0.3), Vector3(w, 0, -DEPTH - 0.3), Vector3(0, 0, -DEPTH - 0.3 - w - 1.0)]
		var pts := PackedVector3Array()
		for p: Vector3 in tri:
			pts.append(p)
			pts.append(p + Vector3.UP * y)
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var b := StaticBody3D.new()
		b.name = "CornerFill%d" % i
		b.set_meta("surface", "wall")
		b.physics_material_override = _bouncy(0.4)
		b.transform = xforms[i]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		b.add_child(cs)
		add_child(b)


## Where kart `idx` of side `team` starts, in front of the net spots `at`
## (track-local; used for every battle game, nets or not): three side by
## side, facing the middle. Four teams: a spot each; two teams: two spots
## each (team + 2); free-for-all (teams 0): three at each spot.
static func spawn(at: Array[Transform3D], team: int, idx: int, teams := 4) -> Transform3D:
	var net := team
	if teams == 2:
		net = team + 2 * floori(idx / 3.0)
		idx = idx % 3
	elif teams <= 0:
		net = team % 4
		idx = floori(team / 4.0)
	var n := at[net % at.size()]
	var out := n.basis.z
	var across := n.basis.x
	var p := n.origin + out * 15.0 + across * (float(idx) - 1.0) * 5.5 + Vector3.UP * 0.3
	var face := -Vector3(n.origin.x, 0.0, n.origin.z).normalized()
	return Transform3D(Basis.looking_at(face if face.length() > 0.1 else out), p)
