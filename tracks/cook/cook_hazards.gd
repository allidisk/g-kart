extends Node3D
## The Cooking Show's gimmicks, straight from Tingot Clicker's microgames.
## Nothing here is solid: the CPUs can't dodge, so everything hits and clears.
##   CHOP!   three giant knives chop half the chopping board each, taking
##           turns: one side, then the other. Under one when it lands, you're
##           squashed flat for a moment.
##   sauce   the spill keeps you sliding the way you were going.
##   FLIP!   the frying pan tosses everyone over the lit burner (trick for a
##           boost). Come down short and it's hot: you hop and skid.
##   CATCH!  tomatoes rain on the lane after the oven; a shadow grows where
##           each will land. Don't catch one.
##
## Everything runs off the race's clock, so it's the same for everyone online.

const H := CookTrack.H
## z, side (+1 = right of the road), seconds into the cycle.
const KNIVES := [[132.0, 1.0, 0.0], [112.0, -1.0, 0.9], [92.0, 1.0, 1.8]]
const CHOP_CYCLE := 2.7
## In a cycle: it hangs up, shakes (a warning), comes down, stays, lifts.
const CHOP_SHAKE := 1.2
const CHOP_DOWN := 1.75
const CHOP_LIFT := 2.2
## x, z, radius of each blob of the spill.
const SAUCE := [Vector3(300, 33, 7.0), Vector3(291, 37, 6.0), Vector3(281, 32, 7.4), Vector3(271, 36, 5.5)]
const PAN := Vector2(226, 34)
const PAN_R := 13.0
const BURNER := Vector2(196, 34)
const BURNER_R := 9.0
const TOSS_UP := 10.0
const TOSS_FLOAT := 1.7
## Tomatoes: where along the lane (x), and the seconds between one and the next there.
const DROPS := [72.0, 102.0, 132.0, 162.0, 192.0]
const DROP_CYCLE := 2.6
const DROP_FALL := 1.5   # (its shadow shows from the start; it lands here)
const DROP_R := 2.3

var race: Node
var track: CookTrack
var _t := 0.0
var _knives: Array[Node3D] = []
var _was_down: Array[bool] = [true, true, true]
var _pan: Node3D
var _pancake: Node3D
var _toss := 99.0
var _tomatoes: Array[Dictionary] = []
var _slide := {}
var _cool := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: CookTrack) -> void:
	track = t
	for k: Array in KNIVES:
		_knife(float(k[0]), float(k[1]))
	var red := Toon.mat(Color("c8241a"), 0.0, 0.7)
	for s: Vector3 in SAUCE:
		_flat(s.z, 0.05, red, Vector3(s.x, H + 0.17, s.y))
	_build_pan()
	_flat(BURNER_R, 0.06, Toon.mat(Color("15161d"), 2.0), Vector3(BURNER.x, H + 0.16, BURNER.y))
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.5, 0.42, 0.12)
	for k in 4:
		var ring := TorusMesh.new()
		ring.inner_radius = 1.2 + k * 2.0
		ring.outer_radius = 2.2 + k * 2.0
		ring.rings = 40
		Toon.add(self, ring, hot, Transform3D(Basis.from_scale(Vector3(1, 0.25, 1)), Vector3(BURNER.x, H + 0.22, BURNER.y)))
	for i in DROPS.size():
		_build_tomato()


func _flat(r: float, h: float, m: Material, at: Vector3) -> MeshInstance3D:
	return Toon.add(self, Toon.tube(r, r, h, 32), m, Transform3D(Basis(), at))


## A knife hinged at the road's edge, its blade reaching to the middle.
func _knife(z: float, side: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(327 + side * 9.5, H + 0.4, z)
	root.rotation.y = 0.0 if side < 0.0 else PI
	add_child(root)
	Toon.add(root, Toon.box(Vector3(2.4, 2.2, 3.4)), Toon.mat(Color("5a3320"), 4.0), Transform3D(Basis(), Vector3(-0.6, 0.6, 0)))
	var arm := Node3D.new()
	arm.position.y = 1.2
	root.add_child(arm)
	# The blade: edge down, belly curving up to the tip, with a bright ground edge.
	Toon.add(arm, _plate(PackedVector2Array([Vector2(0.5, -1.2), Vector2(6.5, -1.2), Vector2(8.6, -0.5), Vector2(9.8, 0.9), Vector2(8.0, 2.2), Vector2(0.5, 2.6)]), 0.4), Toon.mat(Color("c3ccd8"), 4.0, 0.6))
	Toon.add(arm, _plate(PackedVector2Array([Vector2(0.6, -1.16), Vector2(6.5, -1.16), Vector2(8.6, -0.45), Vector2(8.2, 0.1), Vector2(6.2, -0.6), Vector2(0.6, -0.6)]), 0.46), Toon.mat(Color.WHITE, 0.0))
	Toon.add(arm, Toon.capsule(1.1, 9.0), Toon.mat(Color("2b2b38"), 4.0), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-4.0, 1.2, 0)))
	for k in 3:
		Toon.add(arm, Toon.tube(0.3, 0.3, 2.3, 10), Toon.mat(Color("aeb8c6"), 0.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.8 - k * 2.0, 1.2, 0)))
	_knives.append(arm)


## A flat plate `thick` across z, from an outline in x/y (anticlockwise).
static func _plate(pts: PackedVector2Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := thick * 0.5
	var tris := Geometry2D.triangulate_polygon(pts)
	for t in range(0, tris.size(), 3):
		var a := pts[tris[t]]
		var b := pts[tris[t + 1]]
		var c := pts[tris[t + 2]]
		if (b - a).cross(c - a) > 0.0:   # (Godot's front faces go clockwise)
			var s := b
			b = c
			c = s
		for p: Vector2 in [a, b, c]:
			st.add_vertex(Vector3(p.x, p.y, h))
		for p: Vector2 in [a, c, b]:
			st.add_vertex(Vector3(p.x, p.y, -h))
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		for v: Vector3 in [Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, -h)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _build_pan() -> void:
	_pan = Node3D.new()
	_pan.position = Vector3(PAN.x, H + 0.1, PAN.y)
	add_child(_pan)
	Toon.add(_pan, Toon.tube(PAN_R - 0.6, PAN_R + 0.8, 0.5, 40), Toon.mat(Color("474b5c"), 4.0, 0.3), Transform3D(Basis(), Vector3(0, 0.25, 0)))
	Toon.add(_pan, Toon.tube(PAN_R - 1.6, PAN_R - 1.6, 0.05, 40), Toon.mat(Color("2c2f3c"), 0.0, 0.4), Transform3D(Basis(), Vector3(0, 0.52, 0)))
	Toon.add(_pan, Toon.capsule(1.6, 30.0), Toon.mat(Color("1b1b24"), 4.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.12), Vector3(0, 2.4, PAN_R + 14.0)))
	_pancake = Node3D.new()
	_pancake.position.y = 0.6
	_pan.add_child(_pancake)
	Toon.add(_pancake, Toon.tube(7.4, 7.8, 0.35, 36), Toon.mat(Color("d98e3a"), 3.0), Transform3D(Basis(), Vector3(0, 0.1, 0)))
	Toon.add(_pancake, Toon.tube(6.6, 6.6, 0.4, 36), Toon.mat(Color("f2bd62"), 0.0), Transform3D(Basis(), Vector3(0, 0.1, 0)))
	# What you drive over (it stays still while the pan tips).
	var hull := PackedVector3Array()
	for k in 24:
		var a := Vector2.from_angle(TAU * k / 24.0)
		hull.append(Vector3(a.x * (PAN_R + 2.2), 0.0, a.y * (PAN_R + 2.2)))
		hull.append(Vector3(a.x * (PAN_R - 1.5), 0.5, a.y * (PAN_R - 1.5)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	body.add_child(cs)
	body.position = _pan.position
	add_child(body)


func _build_tomato() -> void:
	var fall := Node3D.new()
	add_child(fall)
	Toon.add(fall, Toon.ball(1.7), Toon.mat(Color("e0382a"), 4.0, 0.4), Transform3D(Basis.from_scale(Vector3(1, 0.88, 1)), Vector3(0, 1.5, 0)))
	for k in 5:
		var a := TAU * k / 5.0
		Toon.add(fall, Toon.ball(1.0, 6, 10), Toon.mat(Color("3f8a3a"), 2.0), Transform3D(Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(0.6, 0.12, 0.24)), Vector3(cos(a) * 0.5, 2.95, sin(a) * 0.5)))
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.02, 0.01, 0.03, 0.6)
	var shadow := _flat(DROP_R, 0.02, sm, Vector3.ZERO)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var splat := Node3D.new()
	add_child(splat)
	var red := Toon.mat(Color("d8281e"), 0.0, 0.5)
	Toon.add(splat, Toon.tube(1.9, 2.0, 0.06, 20), red)
	for k in 7:
		var a := TAU * k / 7.0
		var r := 2.0 + 0.7 * fmod(k * 0.61, 1.0)
		Toon.add(splat, Toon.tube(0.6, 0.6, 0.06, 12), red, Transform3D(Basis(), Vector3(cos(a) * r, 0, sin(a) * r)))
	_tomatoes.append({"fall": fall, "shadow": shadow, "splat": splat, "n": -1, "hit": true, "at": Vector3.ZERO})


# --- Running ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	var now := _t
	if race and float(race.get("race_time")) > 0.0:
		now = race.get("race_time")
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	var karts: Array = race.get("karts") if race else []
	_run_knives(now, karts)
	_run_tomatoes(now, karts)
	_run_pan(delta)
	for k: Kart in karts:
		if k.remote or k.rescue_time > 0.0:
			_slide.erase(k)
			continue
		var p := track.to_local(k.global_position)
		var at := Vector2(p.x, p.z)
		var driving := p.y > H - 1.0 and p.y < H + 4.0 and not k.airborne
		_sauce(k, at, driving, delta)
		if not driving:
			continue
		if absf(at.x - PAN.x) < 3.0 and absf(at.y - PAN.y) < PAN_R and k.speed > 4.0 and _ready_for(k, "pan", 3.0):
			k.launch(TOSS_UP, TOSS_FLOAT)
			_toss = 0.0
			Sfx.at(_pan, "hook_catch", 0.0, 0.8)
			if _log:
				print("FLIP %s v=%.1f" % [k.name, k.speed])
		elif at.distance_to(BURNER) < BURNER_R - 0.5 and _ready_for(k, "hot", 1.2):
			k.skid(0.35)
			k.launch(5.0, 0.0)
			if _log:
				print("HOT %s" % k.name)


## The sauce: you keep going the way you were going.
func _sauce(k: Kart, at: Vector2, driving: bool, delta: float) -> void:
	var wet := false
	if driving:
		for s: Vector3 in SAUCE:
			wet = wet or at.distance_to(Vector2(s.x, s.y)) < s.z
	if not wet:
		_slide.erase(k)
		return
	var want := k.velocity - k.push
	want.y = 0.0
	var v: Vector3 = _slide.get(k, want)
	if k.wall_frames > 0:
		v = want
	v = v.move_toward(want, 16.0 * delta)
	_slide[k] = v
	k.push = Vector3(v.x - want.x, k.push.y, v.z - want.z)


func _run_knives(now: float, karts: Array) -> void:
	const UP := 1.15
	for i in KNIVES.size():
		var u := fposmod(now - float(KNIVES[i][2]), CHOP_CYCLE)
		var angle := UP
		if u >= CHOP_LIFT:
			angle = UP * smoothstep(CHOP_LIFT, CHOP_CYCLE, u)
		elif u >= CHOP_DOWN:
			angle = 0.0
		elif u >= CHOP_DOWN - 0.12:
			angle = UP * (CHOP_DOWN - u) / 0.12
		elif u >= CHOP_SHAKE:
			angle = UP + 0.12 + sin(u * 70.0) * 0.05
		_knives[i].rotation.z = angle
		var down := u >= CHOP_DOWN and u < CHOP_LIFT
		if down and not _was_down[i]:
			Sfx.at(_knives[i], "chomp", 2.0)
			for k: Kart in karts:
				if k.remote or k.rescue_time > 0.0:
					continue
				var p := track.to_local(k.global_position)
				var out := (p.x - 327.0) * float(KNIVES[i][1])
				if out > -0.6 and out < 9.0 and absf(p.z - float(KNIVES[i][0])) < 2.2 and p.y > H - 1.0 and p.y < H + 2.5:
					k.flatten(1.4)
					if _log:
						print("CHOP %s" % k.name)
		_was_down[i] = down


## Where tomato number `n` lands at spot `i`: the same on everyone's machine.
static func _drop_spot(i: int, n: int) -> Vector3:
	var a := fposmod(sin(i * 12.99 + n * 78.23) * 43758.55, 1.0)
	var b := fposmod(sin(i * 39.35 + n * 11.13) * 24634.63, 1.0)
	return Vector3(float(DROPS[i]) + (a - 0.5) * 18.0, 0.2, 125.0 + (b - 0.5) * 12.5)


func _run_tomatoes(now: float, karts: Array) -> void:
	for i in _tomatoes.size():
		var d := _tomatoes[i]
		var clock := now + i * DROP_CYCLE * 0.4
		var n := floori(clock / DROP_CYCLE)
		var u := clock - n * DROP_CYCLE
		if n != int(d["n"]):
			d["n"] = n
			d["hit"] = false
			d["at"] = _drop_spot(i, n)
		var at: Vector3 = d["at"]
		var fall: Node3D = d["fall"]
		var shadow: Node3D = d["shadow"]
		var splat: Node3D = d["splat"]
		var falling := u < DROP_FALL
		fall.visible = falling
		shadow.visible = falling
		splat.visible = not falling
		if falling:
			var f := u / DROP_FALL
			fall.position = at + Vector3.UP * 34.0 * (1.0 - f * f)
			fall.rotation.z = (1.0 - f) * 5.0
			shadow.position = at
			shadow.scale = Vector3(0.25 + 0.75 * f, 1.0, 0.25 + 0.75 * f)
			continue
		var gone := 1.0 - smoothstep(0.75, 1.0, (u - DROP_FALL) / (DROP_CYCLE - DROP_FALL))
		var wide := maxf(minf((u - DROP_FALL) / 0.08 + 0.3, 1.0) * gone, 0.01)
		splat.position = at
		splat.scale = Vector3(wide, 1.0, wide)
		if not bool(d["hit"]):
			d["hit"] = true
			Sfx.at(splat, "chips_slip")
			for k: Kart in karts:
				if k.remote or k.rescue_time > 0.0:
					continue
				var p := track.to_local(k.global_position)
				if Vector2(p.x - at.x, p.z - at.z).length() < DROP_R + 0.5 and p.y < 2.5:
					k.spin_out(0.9)
					if _log:
						print("SPLAT %s" % k.name)


## The pan tips up and flips its pancake whenever it tosses someone.
func _run_pan(delta: float) -> void:
	_toss += delta
	_pan.rotation.z = -sin(clampf(_toss / 0.35, 0.0, 1.0) * PI) * 0.16
	var f := clampf(_toss / 1.1, 0.0, 1.0)
	_pancake.position.y = 0.6 + sin(f * PI) * 12.0
	_pancake.rotation.z = f * TAU


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
