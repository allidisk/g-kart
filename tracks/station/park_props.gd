class_name ParkProps
extends RefCounted
## The ballpark the track wraps round: the diamond (infield dirt, bases,
## mound, chalk lines, foul poles), packed bleachers outside the warning
## track, the home grandstand over the locker room, light towers, the
## scoreboard and the distance markers on the outfield fence.

var sc: StationScenery
var t: StationTrack
var half := 8.0
var home := Vector3.ZERO
## Toward centre field.
var cf := Vector3.FORWARD


func build(scenery: StationScenery) -> void:
	sc = scenery
	t = sc.t
	half = sc.half
	home = StationTrack.napkin(722, 880)
	cf = (StationTrack.napkin(505, 730) - home).normalized()
	_diamond()
	_bleachers()
	_grandstand()
	_fence_markers()
	_light_towers()
	_scoreboard()


func _m(c: Color, gloss := 0.3, emission := 0.0, outline := 3.0) -> ShaderMaterial:
	return Toon.mat(c, outline, gloss, emission)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _add(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D, node_name := "", shadow := true) -> MeshInstance3D:
	var mi := Toon.add(parent, mesh, mat, xf, node_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Basis with +Z toward centre field.
func _field_basis() -> Basis:
	return Basis(Vector3.UP.cross(cf).normalized(), Vector3.UP, cf)


# --- The diamond -------------------------------------------------------------------

func _diamond() -> void:
	var root := Node3D.new()
	root.name = "Diamond"
	root.transform = Transform3D(_field_basis(), home)
	sc.add_child(root)
	var dirt := _flat(Color("c98a55"))
	var infield_grass := _flat(Color("4fa63e"))
	var chalk := _flat(Color("f7f5ee"))
	var base_d := 13.0   # home to first base (cartoon-sized)
	# Outfield mowing stripes (light / dark), out to the fence.
	for k in 7:
		if k % 2 == 1:
			continue
		var stripe := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(6.0, 60.0)
		stripe.mesh = pm
		stripe.material_override = _flat(Color("57b146"))
		stripe.position = Vector3(-18.0 + k * 6.0, 0.004, 28.0)
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(stripe)
	# Infield dirt: a big fan from home, with the grass square inside.
	var fan := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := base_d * 1.55
	var steps := 24
	for k in steps:
		var a0 := lerpf(-PI * 0.25, PI * 0.25, float(k) / steps)
		var a1 := lerpf(-PI * 0.25, PI * 0.25, float(k + 1) / steps)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * r, 0, cos(a1) * r))
		st.add_vertex(Vector3(sin(a0) * r, 0, cos(a0) * r))
	fan.mesh = st.commit()
	fan.material_override = dirt
	fan.position.y = 0.008
	root.add_child(fan)
	var sq := base_d * 0.72
	_add(root, Toon.box(Vector3(sq, 0.01, sq)), infield_grass, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.012, base_d * 0.707)), "InfieldGrass", false)
	# Circles of dirt at home and the mound.
	_add(root, Toon.tube(2.6, 2.6, 0.01, 24), dirt, Transform3D(Basis(), Vector3(0, 0.016, 0)), "", false)
	_add(root, Toon.tube(1.8, 2.2, 0.35, 20), dirt, Transform3D(Basis(), Vector3(0, 0.12, base_d * 0.68)), "Mound", false)
	_add(root, Toon.box(Vector3(0.6, 0.04, 0.15)), chalk, Transform3D(Basis(), Vector3(0, 0.32, base_d * 0.68)), "Rubber", false)
	# Bases and home plate.
	var bases := [Vector3(base_d * 0.707, 0, base_d * 0.707), Vector3(0, 0, base_d * 1.414), Vector3(-base_d * 0.707, 0, base_d * 0.707)]
	for b: Vector3 in bases:
		_add(root, Toon.box(Vector3(0.55, 0.1, 0.55)), _m(Color.WHITE, 0.2, 0.0, 2.0), Transform3D(Basis(Vector3.UP, PI * 0.25), b + Vector3.UP * 0.05), "Base")
	_add(root, Toon.tube(0.35, 0.35, 0.04, 5), _m(Color.WHITE, 0.2, 0.0, 2.0), Transform3D(Basis(Vector3.UP, PI * 0.1), Vector3(0, 0.03, 0)), "HomePlate")
	# Chalk foul lines out to the fence, and the foul poles.
	for s: float in [-1.0, 1.0]:
		var dir := Vector3(s * 0.707, 0, 0.707)
		var reach := _reach(root.transform, dir)
		_add(root, Toon.box(Vector3(0.12, 0.01, reach)), chalk, Transform3D(Basis(Vector3.UP, s * PI * 0.25), dir * reach * 0.5 + Vector3.UP * 0.02), "FoulLine", false)
		var pole_at := dir * (reach + 0.5)
		_add(root, Toon.tube(0.12, 0.15, 14.0, 8), _m(Color("ffd23f"), 0.4), Transform3D(Basis(), pole_at + Vector3.UP * 7.0), "FoulPole")
		_add(root, Toon.box(Vector3(0.05, 6.0, 0.9)), _m(Color("ffd23f"), 0.3), Transform3D(Basis(Vector3.UP, s * PI * 0.25 + PI * 0.5), pole_at + Vector3(0, 9.0, 0) + Vector3(-s, 0, 0) * 0.0), "", false)
	# Batter's boxes and the on-deck circles.
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.box(Vector3(0.9, 0.01, 1.6)), chalk, Transform3D(Basis(), Vector3(s * 0.9, 0.02, 0.1)), "", false)
		_add(root, Toon.box(Vector3(0.8, 0.01, 1.5)), dirt, Transform3D(Basis(), Vector3(s * 0.9, 0.021, 0.1)), "", false)
		_add(root, Toon.tube(0.8, 0.8, 0.01, 16), _flat(Color("d9a072")), Transform3D(Basis(), Vector3(s * 7.0, 0.015, -3.5)), "", false)


## How far from home (in the diamond's own space) a line in `dir` runs before
## it meets the outfield fence (the road's left edge), less a little.
func _reach(xf: Transform3D, dir: Vector3) -> float:
	var world_dir := xf.basis * dir
	var d := 6.0
	while d < 120.0:
		var p := home + world_dir * d
		if not sc.clear_of_road(p, 1.2):
			return d - 1.0
		d += 0.5
	return 60.0


# --- Bleachers ---------------------------------------------------------------------

## Stepped bleachers outside the warning track, full of fans.
func _bleachers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fans: Array[Transform3D] = []
	var fan_cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var shirt := [StationScenery.HOME_A, StationScenery.HOME_A, Color("f4f1e8"), Color("e8423a"), Color("ffd23f"), Color("2fbf71"), Color("ff7a1a"), Color("8a5cc8")]
	var rows := 9
	var step := 1.3
	var rise := 0.6
	for run: PackedInt32Array in sc.runs(["park"]):
		for r in rows:
			var l0 := half + 0.4 + r * step
			var l1 := l0 + step
			var y := 1.3 + r * rise
			var seat := StationScenery.HOME_A if r % 2 == 0 else Color("d8dde6")
			sc.band(st, run, l0, y - rise, l0, y, StationScenery.NAVY.lightened(0.15))
			sc.band(st, run, l0, y, l1, y, seat)
			# Fans along the row.
			for k in range(1, run.size() - 1):
				if rng.randf() < 0.42:
					var p := sc.at(run[k], l0 + step * 0.45, y)
					var inward := -t.rights[run[k]]
					var b := Basis(Vector3.UP.cross(inward).normalized(), Vector3.UP, inward)
					fans.append(Transform3D(b, p))
					fan_cols.append(shirt[rng.randi() % shirt.size()])
		# Back wall.
		var top := 1.3 + (rows - 1) * rise
		var back := half + 0.4 + rows * step
		sc.band(st, run, back, -0.2, back, top + 2.2, StationScenery.NAVY)
		sc.band(st, run, back, top + 2.2, back + 0.5, top + 2.2, StationScenery.GOLD)
	st.generate_normals()
	var mi := _add(sc, st.commit(), sc.vc_mat(), Transform3D.IDENTITY, "Bleachers", false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_crowd(fans, fan_cols, "BleacherFans")


## A crowd of simple fans (a body and a head each), drawn as two MultiMeshes.
func _crowd(at: Array[Transform3D], cols: Array[Color], node_name: String) -> void:
	if at.is_empty():
		return
	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 0.95
	var head := SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	var skin := [Color("f2c9a0"), Color("c68a5c"), Color("8d5a3b"), Color("ffd9b8"), Color("a86f48")]
	var rng := RandomNumberGenerator.new()
	rng.seed = at.size()
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body if part == 0 else head
		mm.instance_count = at.size()
		for k in at.size():
			var bob := Vector3.UP * (0.55 if part == 0 else 1.2)
			mm.set_instance_transform(k, Transform3D(at[k].basis, at[k].origin + bob))
			mm.set_instance_color(k, cols[k] if part == 0 else skin[rng.randi() % skin.size()])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = node_name + ("Bodies" if part == 0 else "Heads")
		mmi.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sc.add_child(mmi)


## The home grandstand, built over the locker-room tunnel and facing the
## field, with a press box on top.
func _grandstand() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fans: Array[Transform3D] = []
	var fan_cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var rows := 8
	var step := 1.3
	var rise := 0.55
	var base_y := 0.9
	var shirt := [StationScenery.HOME_A, StationScenery.HOME_A, StationScenery.HOME_A, Color("f4f1e8"), Color("ffd23f")]
	for run: PackedInt32Array in sc.runs(["locker"]):
		# Rows climb from the field (outside, left) up over the tunnel roof.
		var front := half + StationScenery.WALL_T + rows * step
		for r in rows:
			var l0 := -(front - r * step)
			var l1 := l0 + step
			var y := base_y + r * rise
			sc.band(st, run, l0, y - rise if r > 0 else -0.2, l0, y, StationScenery.NAVY.lightened(0.15))
			sc.band(st, run, l0, y, l1, y, StationScenery.HOME_A if r % 2 == 0 else Color("d8dde6"))
			for k in range(1, run.size() - 1):
				if rng.randf() < 0.5:
					var p := sc.at(run[k], l0 + step * 0.45, y)
					var inward := t.rights[run[k]] * -1.0
					var b := Basis(Vector3.UP.cross(inward).normalized(), Vector3.UP, inward)
					fans.append(Transform3D(b, p))
					fan_cols.append(shirt[rng.randi() % shirt.size()])
		# Over the tunnel: a deck, then the press box.
		var deck_y := base_y + rows * rise
		var l_end := half + StationScenery.WALL_T + 0.5
		sc.band(st, run, -(half + StationScenery.WALL_T), deck_y, l_end, deck_y, Color("8c8f99"))
		sc.band(st, run, l_end, StationScenery.LOCKER_H, l_end, deck_y + 3.5, StationScenery.NAVY)
		var mid := run[run.size() / 2]
		var box_xf := Transform3D(sc.face_in(mid, 1.0).rotated(Vector3.UP, PI), sc.at(mid, half * 0.5, deck_y + 1.6))
		var press := _add(sc, Toon.soft_box(Vector3(14.0, 3.2, 4.0), 6.0), _m(Color("f4f1e8"), 0.3), box_xf, "PressBox")
		_add(press, Toon.box(Vector3(12.0, 1.2, 0.1)), _m(Color("8fd3ff"), 0.9, 0.15), Transform3D(Basis(), Vector3(0, 0.2, -2.02)), "", false)
		sc.label(press, "CHANNEL G SPORTS", 0.008, StationScenery.HOME_A, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.3, -2.05)), Color.WHITE, 140)
	st.generate_normals()
	_add(sc, st.commit(), sc.vc_mat(), Transform3D.IDENTITY, "Grandstand")
	_crowd(fans, fan_cols, "GrandstandFans")


# --- Fence, lights, scoreboard -----------------------------------------------------

func _fence_markers() -> void:
	var idx := t.samples_in(["path", "park"])
	var marks := ["330", "365", "400", "365", "330"]
	for k in marks.size():
		var i := idx[int(lerpf(idx.size() * 0.12, idx.size() * 0.92, float(k) / (marks.size() - 1)))]
		# On the fence's field side, facing the diamond...
		var xf := Transform3D(sc.face_in(i, 1.0), sc.at(i, -(half + 0.52), 1.4))
		sc.label(sc, marks[k], 0.009, Color("f7f5ee"), xf, Color("16502e"), 160)
		# ...and on the track side.
		var xf2 := Transform3D(sc.face_in(i, -1.0), sc.at(i, -(half - 0.03), 1.4))
		sc.label(sc, marks[k], 0.009, Color("f7f5ee"), xf2, Color("16502e"), 160)


func _light_towers() -> void:
	var spots := [StationTrack.napkin(350, 760), StationTrack.napkin(345, 1060), StationTrack.napkin(640, 1100), StationTrack.napkin(640, 640)]
	var steel := _m(Color("8a93a3"), 0.5)
	var lamp := _m(Color("fffbe8"), 0.2, 1.0)
	for p: Vector3 in spots:
		if not sc.clear_of_road(p, 3.0):
			continue
		var root := Node3D.new()
		root.name = "LightTower"
		root.transform = Transform3D(sc.facing(p, home), p)
		sc.add_child(root)
		_add(root, Toon.tube(0.35, 0.6, 24.0, 8), steel, Transform3D(Basis(), Vector3(0, 12.0, 0)))
		_add(root, Toon.box(Vector3(5.0, 3.0, 0.5)), steel, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 24.5, 0.2)))
		for r in 3:
			for c in 5:
				_add(root, Toon.box(Vector3(0.75, 0.7, 0.1)), lamp, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(-2.0 + c * 1.0, 23.6 + r * 0.95, 0.5 + r * 0.33)), "", false)


func _scoreboard() -> void:
	var p := StationTrack.napkin(318, 905)
	if not sc.clear_of_road(p, 12.0):
		p = StationTrack.napkin(300, 905)
	var root := Node3D.new()
	root.name = "Scoreboard"
	root.transform = Transform3D(sc.facing(p, home), p)
	sc.add_child(root)
	var navy := _m(Color("16213f"), 0.3)
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.box(Vector3(0.8, 12.0, 0.8)), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(s * 7.0, 6.0, 0)))
	_add(root, Toon.box(Vector3(18.0, 9.0, 1.0)), navy, Transform3D(Basis(), Vector3(0, 15.0, 0)))
	_add(root, Toon.box(Vector3(18.4, 0.5, 1.2)), _m(StationScenery.GOLD), Transform3D(Basis(), Vector3(0, 19.6, 0)))
	sc.label(root, "CHANNEL G PARK", 0.014, Color("ffd23f"), Transform3D(Basis(), Vector3(0, 18.2, 0.52)), Color("0b1020"), 160)
	sc.label(root, "HOME", 0.009, Color.WHITE, Transform3D(Basis(), Vector3(-5.0, 15.6, 0.52)), Color("0b1020"), 140)
	sc.label(root, "AWAY", 0.009, Color.WHITE, Transform3D(Basis(), Vector3(-5.0, 13.0, 0.52)), Color("0b1020"), 140)
	sc.label(root, "3", 0.016, Color("ff9a3a"), Transform3D(Basis(), Vector3(5.5, 15.6, 0.52)), Color("0b1020"), 140)
	sc.label(root, "2", 0.016, Color("ff9a3a"), Transform3D(Basis(), Vector3(5.5, 13.0, 0.52)), Color("0b1020"), 140)
	for k in 9:
		_add(root, Toon.box(Vector3(0.7, 0.5, 0.1)), _m(Color("ffd23f") if k < 6 else Color("3a3f55"), 0.2, 0.8 if k < 6 else 0.0), Transform3D(Basis(), Vector3(-4.0 + k * 1.0, 11.2, 0.52)), "", false)
