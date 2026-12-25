extends Node3D
## What moves (or trips you up) in Hop's Library, all on the song's beat:
##   spills      Hop's mopping: you skid.
##   dust bunnies  hop across the aisle, turn about, a hop a beat. Hit one: it
##               bursts and you spin out.
##   the leap    off the end of the bookcase onto the reading table. (The gaps
##               between the cupboards give you a little hop over.)
##   smudges     sticky patches on the table.
##   waxed floor quicker, but you slide; the floor buffer goes round on it.
##   trash piles slow you down and scatter.
##   lamps       swing low over the road, one bar there and back.
##   book cart   rolls to and fro by the last bend, the cat asleep on top. The
##               book pile springs you up at it: if it's there, it throws you
##               over the bend; if it isn't, you're on the floor.
## It all runs off the race's clock (so does the music: RaceMusic "on_beat").

const T := preload("res://tracks/library/library_track.gd")
const P := preload("res://tracks/library/library_scenery.gd")

const SPILLS := [Vector2(146, 226.6), Vector2(118, 233.4), Vector2(90, 226.4)]
const SPILL_R := 3.3
## Dust bunnies: map z, the beat they hop on (0 or 1 of two), where they start.
const BUNNIES := [[178.0, 0, 0], [163.0, 1, 2], [148.0, 0, 3], [133.0, 1, 1], [118.0, 0, 2], [103.0, 1, 0]]
const HOP_LANES := [-4.8, -1.6, 1.6, 4.8]
const SMUDGES := [Vector2(328, 40.5), Vector2(349, 61), Vector2(329, 82)]
const TRASH := [Vector2(134, 170.6), Vector2(157, 177.4), Vector2(180, 170.4)]
const BUFFER_AT := Vector2(176, 107)
const BUFFER_R := 10.0
const BUFFER_BEATS := 8.0
const LAMPS := [[Vector2(216, 172.2), 0.0], [Vector2(246, 173.0), 2.0]]
const LAMP_LONG := 24.0
const LAMP_SWING := 0.42
const SPRING := Rect2(291.5, 180.0, 9.0, 8.5)
const CART_Z := 190.5
const CART := Vector3(15.0, 6.0, 9.0)
const CART_X := Vector2(309.0, 337.0)
const CART_BEATS := 12.0
const HOME := Vector2(325, 228.0)
const WAX_PUSH := 3.5

var race: Node
var track: T
var _t := 0.0
var _cool := {}
var _fly := {}
var _drift := {}    # kart -> which way it was really going, on the wax
var _bunnies: Array[Dictionary] = []
var _trash: Array[Dictionary] = []
var _buffer: Node3D
var _lamps: Array[Dictionary] = []
var _cart: AnimatableBody3D
var _cat: Node3D
var _spring: Node3D
var _spring_t := 9.0
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: T) -> void:
	track = t
	for s: Vector2 in SPILLS:
		_flat("spill", s, 0.12, 8.2)
	for s: Vector2 in SMUDGES:
		_flat("table_smudge", s, T.TABLE_H + 0.12, 7.0)
	for b: Array in BUNNIES:
		var root := Node3D.new()
		add_child(root)
		P.paper(root, "dust", 4.6, Transform3D.IDENTITY)
		_avoid(root, Vector2(1.9, 1.6))
		_bunnies.append({"root": root, "z": b[0], "off": b[1], "at": b[2], "gone": 0.0, "off_road": track.off_near(Vector2(24, b[0]))})
	for s: Vector2 in TRASH:
		var root := Node3D.new()
		root.transform = Transform3D(P.facing(s, s + Vector2(-1, 0.12)), T.at(s, 0.05))
		add_child(root)
		P.paper(root, "trash_pile", 4.6, Transform3D.IDENTITY)
		_avoid(root, Vector2(2.6, 1.6))
		_trash.append({"root": root, "at": s, "gone": 0.0})
	_buffer = Node3D.new()
	add_child(_buffer)
	P.paper(_buffer, "buffer", 15.0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	P.paper(_buffer, "buffer", 15.0, Transform3D(Basis(Vector3.UP, PI * 0.12), Vector3.ZERO))
	_avoid(_buffer, Vector2(2.8, 2.8))
	for l: Array in LAMPS:
		_build_lamp(l)
	_build_cart()


# --- Building --------------------------------------------------------------------------

func _avoid(n: Node3D, half: Vector2) -> void:
	n.set_meta("half", half)
	n.set_meta("vel", Vector3.ZERO)
	n.add_to_group("cpu_avoid")


## A cut-out lying on the floor (or the table), `wide` metres across.
func _flat(file: String, p: Vector2, y: float, wide: float) -> void:
	var t := P.tex(file)
	var q := PlaneMesh.new()
	q.size = Vector2(wide, wide * t.get_height() / t.get_width() * 1.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := Toon.add(self, q, m, Transform3D(Basis(), T.at(p, y)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_avoid(mi, Vector2(2.6, 2.6))   # (the computer drivers steer round them)
	var i := track.sample_at(track.off_near(p))
	mi.set_meta("lat", (mi.position - track.points[i]).dot(track.rights[i]))


func _build_lamp(l: Array) -> void:
	var i := track.sample_at(track.off_near(l[0]))
	var pivot := Node3D.new()
	# (Swings across the road: its local x is the road's right.)
	pivot.transform = Transform3D(Basis(track.rights[i], Vector3.UP, track.rights[i].cross(Vector3.UP)), track.points[i] + Vector3.UP * (LAMP_LONG + 1.5))
	add_child(pivot)
	for turn: float in [0.0, PI * 0.5]:
		P.paper(pivot, "lamp", LAMP_LONG, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), Vector2(0.5, 0.0))
	Toon.add(pivot, Toon.tube(0.3, 0.3, 78.0, 6), Toon.mat(P.INK, 0.0), Transform3D(Basis(), Vector3(0, 38.5, 0)))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.55)
	glow.light_energy = 2.2
	glow.omni_range = 22.0
	glow.position = Vector3(0, -LAMP_LONG + 1.0, 0)
	pivot.add_child(glow)
	var mark := Node3D.new()
	add_child(mark)
	_avoid(mark, Vector2(3.0, 1.6))
	_lamps.append({"pivot": pivot, "mark": mark, "i": i, "phase": l[1]})


func _build_cart() -> void:
	_cart = AnimatableBody3D.new()
	_cart.sync_to_physics = false
	_cart.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CART.x, 1.2, CART.z)
	cs.shape = box
	cs.position.y = CART.y - 0.6
	_cart.add_child(cs)
	add_child(_cart)
	var steel := Toon.mat(Color("7c8796"), 3.0)
	var dark := Toon.mat(P.INK, 2.0)
	for y: float in [CART.y - 0.4, 2.2]:
		Toon.add(_cart, Toon.box(Vector3(CART.x, 0.8, CART.z)), steel, Transform3D(Basis(), Vector3(0, y, 0)))
	var covers := [Color("d9544a"), Color("4f7fd0"), Color("e0b040"), Color("5a9c5a"), Color("7f5bb0"), Color("3aa6a0")]
	for k in 9:
		var h := 2.3 + 0.6 * fposmod(k * 0.37, 1.0)
		Toon.add(_cart, Toon.box(Vector3(1.2, h, CART.z - 1.8)), Toon.mat(covers[k % 6], 2.0), Transform3D(Basis(), Vector3(-5.6 + k * 1.4, 2.6 + h * 0.5, 0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(sx * (CART.x * 0.5 - 0.3), 0, sz * (CART.z * 0.5 - 0.3))
			Toon.add(_cart, Toon.box(Vector3(0.8, CART.y - 0.8, 0.8)), steel, Transform3D(Basis(), p + Vector3.UP * (CART.y * 0.5 + 0.4)))
			Toon.add(_cart, Toon.tube(0.9, 0.9, 0.6, 16), dark, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3.UP * 0.9))
	_cat = P.paper(_cart, "cat", 4.4, Transform3D(Basis(Vector3.UP, -PI * 0.35), Vector3(5.2, CART.y, -2.8)))
	# The pile that springs you up at it.
	_spring = Node3D.new()
	_spring.position = T.at(SPRING.get_center(), -0.05)
	add_child(_spring)
	for k in 3:
		Toon.add(_spring, Toon.box(Vector3(9.0 - k * 1.1, 0.5, 8.0 - k * 1.1)), Toon.mat(covers[(k * 2 + 1) % 6], 2.5), Transform3D(Basis(Vector3.UP, 0.1 * (k - 1)), Vector3(0, 0.25 + k * 0.5, 0)))
	Toon.add(_spring, Toon.box(Vector3(3.4, 0.05, 0.8)), Toon.mat(Color.WHITE, 0.0, 0.0, 0.6), Transform3D(Basis(Vector3.UP, -0.7), Vector3(1.1, 1.55, -1.1)))
	Toon.add(_spring, Toon.box(Vector3(3.4, 0.05, 0.8)), Toon.mat(Color.WHITE, 0.0, 0.0, 0.6), Transform3D(Basis(Vector3.UP, 0.7), Vector3(1.1, 1.55, 1.1)))


# --- Running ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	var now := _t
	if race and str(race.get("state")) != "countdown":
		now = race.get("race_time")
	var beat := T.beat_at(now)
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	var karts: Array = race.get("karts") if race else []
	_run_bunnies(beat, delta, karts)
	_run_trash(delta, karts)
	_run_buffer(beat, delta, karts)
	_run_lamps(beat, delta, karts)
	_run_cart(beat, delta)
	_steer_flights(delta)
	if race == null:
		return
	var info: Dictionary = race.get("info")
	for k: Kart in karts:
		if k.remote or k.rescue_time > 0.0 or k.carried or not info.has(k):
			continue
		var off: float = info[k].offset
		if off >= 0.0:
			_touch(k, track.to_local(k.global_position), off, delta)


func _touch(k: Kart, here: Vector3, off: float, delta: float) -> void:
	var i := track.sample_at(off)
	var lat := (here - track.points[i]).dot(track.rights[i])
	var map := T.to_map(here)
	if not k.airborne:
		if here.y < 1.0:
			for s: Vector2 in SPILLS:
				if map.distance_to(s) < SPILL_R and k.speed > 8.0 and _ready_for(k, "spill", 1.6):
					k.skid(0.8)
					Sfx.at(k, "chips_slip")
					_note("SPILL", k)
		elif absf(here.y - T.TABLE_H) < 1.0:
			for s: Vector2 in SMUDGES:
				if map.distance_to(s) < 3.0:
					k.speed = minf(k.speed, lerpf(k.speed, k.max_speed * 0.5, minf(delta * 5.0, 1.0)))
					if _ready_for(k, "smudge", 1.0):
						_note("SMUDGE", k)
		_slide(k, map, here, i, delta)
	else:
		_drift.erase(k)
	# Over the cracks between the cupboards, and the leap.
	for c: Array in track.cracks:
		if off > float(c[0]) - 1.6 and off < float(c[0]) + 1.5 and here.y > T.SHELF_H - 1.0 and k.speed > 4.0 and _ready_for(k, "crack", 0.6):
			_fling(k, here, track.point_at(float(c[1]) + 4.0, clampf(lat, -6.0, 6.0)) + Vector3.UP * 0.3, 0.42, "CRACK")
	if off > track.leap_off - 2.5 and off < track.leap_off + 1.0 and here.y > T.SHELF_H - 1.5 and k.speed > 3.0 and _ready_for(k, "leap", 2.0):
		Sfx.at(k, "pier_spring", -3.0)
		_fling(k, here, track.point_at(track.land_off + 6.0, clampf(lat, -5.0, 5.0) * 0.8) + Vector3.UP * 0.3, 1.45, "LEAP")
	# The book pile, and the cart.
	if SPRING.has_point(map) and here.y < 2.5 and k.speed > 5.0 and _ready_for(k, "spring", 1.5):
		_spring_t = 0.0
		Sfx.at(k, "pier_spring")
		_fling(k, here, T.at(Vector2(322, CART_Z), CART.y + 0.3), 0.85, "SPRING")
	var on := here - _cart.position
	if not k.airborne and absf(on.x) < CART.x * 0.5 + 0.8 and absf(on.z) < CART.z * 0.5 + 0.8 and absf(here.y - CART.y) < 1.2 and _ready_for(k, "cart", 1.5):
		_fling(k, here, T.at(HOME, 0.3), 1.2, "CART", atan2(1.0, 0.0))


## The waxed floor: a push along, and you keep sliding the way you were going.
func _slide(k: Kart, map: Vector2, here: Vector3, i: int, delta: float) -> void:
	if not T.WAX.has_point(map) or here.y > 1.5:
		_drift.erase(k)
		return
	var facing := Vector3(-sin(k.heading), 0, -cos(k.heading))
	var going: Vector3 = _drift.get(k, facing)
	var much := 1.0 if race.call("is_local", k) else 0.45
	going = going.slerp(facing, minf(delta * 2.6, 1.0)).normalized() if going.dot(facing) > -0.9 else facing
	_drift[k] = going
	var side := going - facing * going.dot(facing)
	var way := track.global_basis * Vector3.UP.cross(track.rights[i])
	var want := side * k.speed * 0.55 * much + way * WAX_PUSH
	k.push = k.push.move_toward(want, delta * 60.0)


## Throws a kart so it comes down at `to` (track space) in `time` s, whatever
## it's doing. `land`: the heading to swing round to on the way down.
func _fling(k: Kart, here: Vector3, to: Vector3, time: float, what: String, land := NAN) -> void:
	var flat := Vector2(to.x - here.x, to.z - here.z)
	var v := flat.length() / time
	k.speed = v
	k.launch((to.y - here.y) / time + 0.5 * Kart.GRAVITY * time, 0.02)
	k.boost_time = maxf(k.boost_time, time)
	k.push = Vector3.ZERO
	k.drifting = false
	_fly[k] = {"heading": atan2(-flat.x, -flat.y), "speed": v, "left": time + 0.25, "age": 0.0, "land": land, "time": time}
	_note(what, k)


func _steer_flights(delta: float) -> void:
	for k: Variant in _fly.keys():
		var f: Dictionary = _fly[k]
		if not is_instance_valid(k):
			_fly.erase(k)
			continue
		var kart := k as Kart
		f["age"] = float(f["age"]) + delta
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0 or float(f["age"]) > 0.15 and not kart.airborne or kart.rescue_time > 0.0 or kart.spin_time > 0.0 or kart.carried:
			if not is_nan(f["land"]) and kart.rescue_time <= 0.0:
				kart.heading = f["land"]
			_fly.erase(k)
			continue
		var to: float = f["heading"]
		if not is_nan(f["land"]) and float(f["age"]) > float(f["time"]) * 0.8:
			to = f["land"]
		kart.heading = lerp_angle(kart.heading, to, minf(delta * 14.0, 1.0))
		kart.speed = f["speed"]


func _run_bunnies(beat: float, delta: float, karts: Array) -> void:
	for b in _bunnies:
		# A hop every other beat, along the lanes and back.
		var u := (beat + float(b["off"])) * 0.5
		var n := floori(u)
		var f := clampf((u - n) * 2.0, 0.0, 1.0)
		var x0 := _lane(n + int(b["at"]))
		var x1 := _lane(n + 1 + int(b["at"]))
		var i := track.sample_at(b["off_road"])
		var root: Node3D = b["root"]
		var p := track.points[i] + track.rights[i] * lerpf(x0, x1, smoothstep(0.0, 1.0, f)) + Vector3.UP * (0.05 + sin(f * PI) * 2.0)
		root.set_meta("vel", (p - root.position) / maxf(delta, 0.001) if p.distance_to(root.position) < 2.0 else Vector3.ZERO)
		root.position = p
		root.rotation.y = atan2(-Vector3.UP.cross(track.rights[i]).x, -Vector3.UP.cross(track.rights[i]).z)
		var squash := 1.0 - 0.2 * float(f >= 1.0) * maxf(0.0, 1.0 - ((u - n) * 2.0 - 1.0) * 3.0)
		root.scale = Vector3(2.0 - squash, squash, 1.0) * _regrow(b, delta)
		if float(b["gone"]) > 0.0:
			continue
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var h := track.to_local(k.global_position) - p
			if absf(h.y) < 2.4 and Vector2(h.x, h.z).length() < 2.3:
				_burst_at(b, p + Vector3.UP * 1.5, Color("b4acbd"))
				k.spin_out(0.6)
				_note("BUNNY", k)
				break


## Lane n of a walk along HOP_LANES and back again.
static func _lane(n: int) -> float:
	var m := posmod(n, 6)
	return HOP_LANES[m if m < 4 else 6 - m]


## Popped things pop back up after a while: their size now (0..1).
func _regrow(b: Dictionary, delta: float) -> float:
	if float(b["gone"]) <= 0.0:
		return 1.0
	b["gone"] = float(b["gone"]) - delta
	var root: Node3D = b["root"]
	if float(b["gone"]) <= 0.0:
		root.add_to_group("cpu_avoid")
	var back := clampf(1.0 - float(b["gone"]) / 0.4, 0.0, 1.0)
	root.visible = back > 0.0
	return maxf(back, 0.02)


func _burst_at(b: Dictionary, p: Vector3, color: Color) -> void:
	b["gone"] = 4.0
	(b["root"] as Node3D).visible = false
	(b["root"] as Node3D).remove_from_group("cpu_avoid")
	Sfx.at(_burst(track.to_global(p), color, 16, 9.0, 0.5), "cheer_poof")


func _run_trash(delta: float, karts: Array) -> void:
	for b in _trash:
		var root: Node3D = b["root"]
		root.scale = Vector3.ONE * _regrow(b, delta)
		if float(b["gone"]) > 0.0:
			continue
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var h := track.to_local(k.global_position) - root.position
			if absf(h.y) < 2.2 and absf(h.x) < 2.0 and absf(h.z) < 3.2:
				_burst_at(b, root.position + Vector3.UP * 1.5, Color("ded6c4"))
				if not k.remote:
					k.speed *= 0.5
				_note("TRASH", k)
				break


func _run_buffer(beat: float, delta: float, karts: Array) -> void:
	var a := beat / BUFFER_BEATS * TAU
	var p := T.at(BUFFER_AT + Vector2(cos(a), sin(a)) * BUFFER_R, 0.05)
	_buffer.set_meta("vel", (p - _buffer.position) / maxf(delta, 0.001) if p.distance_to(_buffer.position) < 2.0 else Vector3.ZERO)
	_buffer.position = p
	_buffer.rotation = Vector3(0.0, 0.0, 0.07 * sin(beat * PI))
	for k: Kart in karts:
		if k.remote or k.rescue_time > 0.0 or k.carried or k.spin_time > 0.0:
			continue
		var h := track.to_local(k.global_position) - p
		if absf(h.y) < 3.0 and Vector2(h.x, h.z).length() < 3.3 and _ready_for(k, "buffer", 1.5):
			k.spin_out(0.7)
			Sfx.at(k, "bumper")
			_note("BUFFER", k)


func _run_lamps(beat: float, delta: float, karts: Array) -> void:
	for l in _lamps:
		var a := sin((beat + float(l["phase"])) * PI * 0.5) * LAMP_SWING
		var i: int = l["i"]
		var r := track.rights[i]
		(l["pivot"] as Node3D).basis = Basis(r.cross(Vector3.UP), a) * Basis(r, Vector3.UP, r.cross(Vector3.UP))
		var pivot: Vector3 = (l["pivot"] as Node3D).position
		var bulb := pivot + Basis(r.cross(Vector3.UP), a) * (Vector3.DOWN * (LAMP_LONG - 2.0))
		var mark: Node3D = l["mark"]
		var p := Vector3(bulb.x, 0.0, bulb.z)
		mark.set_meta("vel", (p - mark.position) / maxf(delta, 0.001) if p.distance_to(mark.position) < 3.0 else Vector3.ZERO)
		mark.position = p
		for k: Kart in karts:
			if k.remote or k.rescue_time > 0.0 or k.carried or k.spin_time > 0.0:
				continue
			var h := track.to_local(k.global_position) + Vector3.UP * 1.2 - bulb
			if absf(h.y) < 3.2 and Vector2(h.x, h.z).length() < 3.2 and _ready_for(k, "lamp", 1.5):
				k.spin_out(0.6)
				Sfx.at(k, "pier_clank")
				_note("LAMP", k)


func _run_cart(beat: float, delta: float) -> void:
	var a := beat / CART_BEATS * TAU
	var x := lerpf(CART_X.x, CART_X.y, 0.5 - 0.5 * cos(a))
	_cart.position = T.at(Vector2(x, CART_Z), 0.0)
	_cat.scale = Vector3(1.0, 1.0 + 0.04 * sin(beat * 0.6), 1.0)
	_spring_t += delta
	var f := 1.0 - 0.12 * pow(1.0 - fposmod(beat, 1.0), 2.0)
	if _spring_t < 0.5:
		f = 1.0 + 1.2 * sin(_spring_t / 0.5 * PI)
	_spring.scale = Vector3(1.0, f, 1.0)


func _burst(where: Vector3, color: Color, count: int, fast: float, size: float) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = count
	puff.lifetime = 0.8
	puff.mesh = Toon.ball(size, 5, 8)
	puff.material_override = Toon.mat(color, 0.0)
	puff.direction = Vector3.UP
	puff.spread = 80.0
	puff.initial_velocity_min = fast * 0.4
	puff.initial_velocity_max = fast
	puff.gravity = Vector3(0, -12, 0)
	add_child(puff)
	puff.global_position = where
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	return puff


func _note(what: String, k: Kart) -> void:
	if _log:
		print("%s %6.2f %s" % [what, float(race.get("race_time")), k.name])


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
