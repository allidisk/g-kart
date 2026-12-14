extends Node3D
## Windmill Pasture's gimmicks.
##   gusts     the wind blows across the bridges, on and off. The long grass
##             along the edges leans over first.
##   Fluffbuds (Small Round World's easy enemy) potter about on the second
##             planet's road. Hit one: it bursts into fluff and you spin out.
##             It's back a few seconds later.
##   Leap Star flings everyone across to the granary's world.
##   the ramp  off its top, between the two turning sails.
##   planks    are missing on the broken bridge: fast enough and you clatter
##             over the hole; hop it and you don't lose a thing.
##
## The wind and the Fluffbuds run off the race's clock, so they're the same for
## everyone online.

## Bridge, from and to (shares of its length), which way (+1 = to the right),
## seconds into the round.
const GUSTS := [[0, 0.08, 0.44, 1.0, 0.0], [0, 0.56, 0.92, -1.0, 2.5], [1, 0.2, 0.8, 1.0, 1.2], [2, 0.26, 0.74, -1.0, 3.2]]
const CALM := 2.4
const WARN := 1.0
const BLOW := 1.6
const PUSH := 4.6
## How much of it the CPUs feel (they don't see it coming).
const CPU_PUSH := 0.5
## Fluffbuds: map point on the road, how far right of its middle.
const FLUFFBUDS := [[Vector2(205, 203), -3.5], [Vector2(214, 205), 4.0], [Vector2(228, 203), -1.0], [Vector2(239, 197), 4.5], [Vector2(246, 182), -3.5]]
const FLUFF_SIZE := 2.9
const FLUFF_R := 1.9
const GROW_BACK := 6.0
const FLUFF := Color(0.97, 0.93, 0.8)
const CORE := Color(0.55, 0.74, 0.46)

var race: Node
var track: PastureTrack
var _t := 0.0
var _gusts: Array[Dictionary] = []
var _buds: Array[Dictionary] = []
var _cool := {}
var _aim := {}   # kart -> [heading to turn to, seconds left]
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: PastureTrack) -> void:
	track = t
	for g: Array in GUSTS:
		_build_gust(g)
	for b: Array in FLUFFBUDS:
		_build_fluffbud(b)


# --- Building --------------------------------------------------------------------------

func _build_gust(g: Array) -> void:
	var span := track.bridges[g[0]]
	var a := int(lerpf(span.x, span.y, g[1]))
	var b := int(lerpf(span.x, span.y, g[2]))
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://tracks/pasture/pasture_grass.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = a
	var tufts: Array[Transform3D] = []
	var half := track.road_width * 0.5
	for i in range(a, b + 1):
		for side: float in [-1.0, 1.0]:
			for k in 2:
				var p := track.points[i].lerp(track.points[(i + 1) % track.points.size()], k * 0.5 + rng.randf() * 0.3)
				p += track.rights[i] * side * (half + rng.randf_range(-0.5, 0.35))
				tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.3, 2.0)), p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = (load("res://tracks/pasture/pasture_scenery.gd") as GDScript).call("grass_tuft")
	mm.instance_count = tufts.size()
	for k in tufts.size():
		mm.set_instance_transform(k, tufts[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = grass
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# Pale streaks of air, seen only while it blows.
	var mid := (a + b) / 2
	var way := track.rights[mid] * float(g[3])
	grass.set_shader_parameter("way", way)
	var air := Node3D.new()
	air.transform = Transform3D(Basis.looking_at(way), track.points[mid])
	add_child(air)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 1.0, 1.0, 0.0)
	var long := (b - a) * track.length() / track.points.size()
	var streaks: Array[Node3D] = []
	for k in 16:
		var s := Toon.add(air, Toon.box(Vector3(0.1, 0.1, rng.randf_range(3.0, 6.5))), mat, Transform3D(Basis(), Vector3((rng.randf() - 0.5) * long, rng.randf_range(0.8, 7.0), rng.randf_range(-16.0, 16.0))))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streaks.append(s)
	_gusts.append({"from": a, "to": b, "way": way, "start": g[4], "grass": grass, "air": air, "mat": mat, "streaks": streaks, "on": false})


func _build_fluffbud(b: Array) -> void:
	var off := track.off_near(b[0])
	var root := Node3D.new()
	root.scale = Vector3.ONE * FLUFF_SIZE
	add_child(root)
	var body := Node3D.new()
	root.add_child(body)
	SoftToon.part(body, Toon.ball(0.36), CORE, Vector3(0, 0.5, 0)).scale = Vector3(1.0, 0.9, 1.0)
	var fuzz := SurfaceTool.new()
	fuzz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 34:
		var y := 1.0 - 2.0 * (i + 0.5) / 34.0
		var ring := sqrt(1.0 - y * y)
		var dir := Vector3(cos(i * 2.39996) * ring, y, sin(i * 2.39996) * ring)
		if dir.z < -0.62 and absf(dir.y) < 0.5 or dir.y < -0.75:
			continue   # (the face; underneath, by the feet)
		fuzz.append_from(Toon.ball(0.15 + 0.03 * (i % 2), 7, 12), 0, Transform3D(Basis(), Vector3(0, 0.5, 0) + dir * Vector3(0.36, 0.33, 0.36)))
	Toon.add(body, fuzz.commit(), SoftToon.mat(FLUFF))
	for i in 3:
		var tilt := Vector3(cos(TAU * i / 3.0 + 0.4) * 0.35, 1.0, sin(TAU * i / 3.0 + 0.4) * 0.35).normalized()
		SoftToon.part(body, Toon.tube(0.012, 0.012, 0.3, 6), FLUFF.darkened(0.15), Vector3(0, 0.84, 0) + tilt * 0.15).quaternion = Quaternion(Vector3.UP, tilt)
		SoftToon.part(body, Toon.ball(0.07, 6, 10), Color.WHITE, Vector3(0, 0.84, 0) + tilt * 0.32)
	for side: float in [-1.0, 1.0]:
		SoftToon.part(body, Toon.ball(0.1, 8, 12), Color.WHITE, Vector3(0.15 * side, 0.6, -0.42))
		SoftToon.part(body, Toon.ball(0.055, 8, 12), Color(0.1, 0.08, 0.15), Vector3(0.15 * side, 0.6, -0.5))
		SoftToon.part(body, Toon.box(Vector3(0.16, 0.035, 0.04)), Color(0.3, 0.38, 0.22), Vector3(0.15 * side, 0.74, -0.46)).rotation.z = 0.35 * side
		SoftToon.part(root, Toon.ball(0.13, 8, 12), CORE.darkened(0.25), Vector3(0.2 * side, 0.08, 0)).scale = Vector3(1.0, 0.6, 1.4)
	_buds.append({"root": root, "body": body, "off": off, "lane": b[1], "gone": 0.0, "phase": _buds.size() * 1.9})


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
	_run_gusts(now, delta, karts)
	_run_fluffbuds(now, delta, karts)
	_turn_in_the_air(delta)
	if race == null:
		return
	var info: Dictionary = race.get("info")
	for k: Kart in karts:
		if k.remote or k.rescue_time > 0.0 or k.carried or not info.has(k):
			continue
		var off: float = info[k].offset
		if off < 0.0:
			continue
		var y := track.to_local(k.global_position).y
		for hop: Array in [["star", track.star_off, track.star_land], ["lip", track.lip_off, track.lip_land]]:
			if off > float(hop[1]) - 3.5 and off < float(hop[1]) + 1.0 and k.speed > 4.0 and y > track.point_at(hop[1]).y - 3.0 and _ready_for(k, hop[0], 3.0):
				_fling(k, off, hop[2], hop[0] == "star")
		_planks(k, off)


## Off a Leap Star or the ramp's end: fast enough, high enough and the right
## way to come down on the road at `to`, whatever the kart.
func _fling(k: Kart, off: float, to: float, star: bool) -> void:
	var here := track.to_local(k.global_position)
	var i := track.sample_at(off)
	var lane := clampf((here - track.points[i]).dot(track.rights[i]), -6.5, 6.5)
	var land := track.point_at(to + 4.0, lane * 0.75)
	var v := k.max_speed * Kart.BOOST_SPEED
	k.speed = v
	var flat := Vector2(land.x - here.x, land.z - here.z)
	var t := flat.length() / v
	k.launch((land.y + 0.4 - here.y) / t + 0.5 * PastureTrack.FLOAT_G * t, t + 0.4)
	_aim[k] = [atan2(-flat.x, -flat.y), 0.3]
	if star:
		Sfx.at(k, "leap_launch")
		StarPieces.sparkle(self, k.global_position, 26, 8.0, LeapRide.GOLD)
	if _log:
		print("%s %s v=%.1f t=%.2f" % ["STAR" if star else "LEAP", k.name, v, t])


## Swings a flung kart round to face where it's going.
func _turn_in_the_air(delta: float) -> void:
	for k: Kart in _aim.keys():
		var a: Array = _aim[k]
		if not is_instance_valid(k) or float(a[1]) <= 0.0:
			_aim.erase(k)
			continue
		k.heading = lerp_angle(k.heading, a[0], minf(delta / float(a[1]), 1.0))
		a[1] = float(a[1]) - delta


func _planks(k: Kart, off: float) -> void:
	var i := track.sample_at(off)
	var lat := (track.to_local(k.global_position) - track.points[i]).dot(track.rights[i])
	# The CPUs see a hole coming, mostly, and hop it.
	var soon := track.sample_at(off + maxf(k.speed, 5.0) * 0.11)
	if _is_cpu(k) and track.holes.has(soon) and not k.airborne and lat * float(track.holes[soon]) > -0.5 and _ready_for(k, "hop", 0.6):
		if (hash(k.name) + soon + int(_t)) % 4 != 0:
			k.set("_vertical", Kart.HOP_SPEED)
	if track.holes.has(i) and lat * float(track.holes[i]) > 0.6 and not k.airborne and _ready_for(k, "hole", 1.0):
		k.skid(0.45)
		Sfx.at(k, "chomp", -4.0)
		if _log:
			print("HOLE %s" % k.name)


func _is_cpu(k: Kart) -> bool:
	return not bool(race.call("is_local", k))


func _run_gusts(now: float, delta: float, karts: Array) -> void:
	for g in _gusts:
		var u := fposmod(now + float(g["start"]), CALM + WARN + BLOW) - CALM
		var blow := u - WARN
		var force := clampf(minf(blow / 0.25, (BLOW - blow) / 0.3), 0.0, 1.0) if blow > 0.0 else 0.0
		var lean := 0.0
		if u > 0.0:
			lean = maxf(0.5 * clampf(u / 0.4, 0.0, 1.0) * clampf((WARN + BLOW - u) / 0.4, 0.0, 1.0), force)
		var grass: ShaderMaterial = g["grass"]
		grass.set_shader_parameter("lean", lean)
		var mat: StandardMaterial3D = g["mat"]
		mat.albedo_color.a = 0.5 * force
		(g["air"] as Node3D).visible = force > 0.0
		if force > 0.0:
			if not bool(g["on"]):
				Sfx.at(g["air"], "gust", 2.0)
			for s: Node3D in g["streaks"]:
				s.position.z -= delta * 44.0
				if s.position.z < -18.0:
					s.position.z += 36.0
		g["on"] = force > 0.0
		if force <= 0.0 or race == null:
			continue
		var info: Dictionary = race.get("info")
		var way: Vector3 = track.global_basis * (g["way"] as Vector3)
		for k: Kart in karts:
			if k.remote or k.carried or k.rescue_time > 0.0 or not info.has(k):
				continue
			var i := track.sample_at(maxf(float(info[k].offset), 0.0))
			if i < int(g["from"]) or i > int(g["to"]):
				continue
			var strong := PUSH * force * (CPU_PUSH if _is_cpu(k) else 1.0)
			var have := k.push.dot(way)
			if have < strong:
				k.push += way * minf(strong - have, 34.0 * delta)


func _run_fluffbuds(now: float, delta: float, karts: Array) -> void:
	for b in _buds:
		var root: Node3D = b["root"]
		var body: Node3D = b["body"]
		var t := now + float(b["phase"])
		# Pottering from side to side.
		var off := float(b["off"]) + sin(t * 0.43) * 1.6
		var lane := float(b["lane"]) + sin(t * 0.7) * 1.3
		var i := track.sample_at(off)
		var p := track.point_at(off, lane) + Vector3.UP * 0.05
		root.position = p
		var ahead := Vector3.UP.cross(track.rights[i])
		root.rotation.y = atan2(ahead.x, ahead.z) + sin(t * 0.7) * 0.5   # (facing who's coming)
		var step := sin(t * 9.0)
		body.position.y = 0.04 * absf(step)
		body.rotation.z = 0.08 * step
		if float(b["gone"]) > 0.0:
			b["gone"] = float(b["gone"]) - delta
			var back := clampf(1.0 - float(b["gone"]) / 0.4, 0.0, 1.0)
			root.visible = back > 0.0
			root.scale = Vector3.ONE * FLUFF_SIZE * maxf(back, 0.02)
			continue
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var d := track.to_local(k.global_position) - p
			if absf(d.y) < 1.8 and Vector2(d.x, d.z).length() < FLUFF_R:
				b["gone"] = GROW_BACK
				root.visible = false
				_burst(track.to_global(p + Vector3.UP * 1.4))
				k.spin_out(0.9)
				if _log:
					print("FLUFF %s" % k.name)
				break


## A cloud of fluff.
func _burst(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = 26
	puff.lifetime = 1.1
	puff.mesh = Toon.ball(0.42, 6, 10)
	puff.material_override = SoftToon.mat(FLUFF)
	puff.direction = Vector3.UP
	puff.spread = 85.0
	puff.initial_velocity_min = 4.0
	puff.initial_velocity_max = 11.0
	puff.damping_min = 5.0
	puff.damping_max = 9.0
	puff.gravity = Vector3(0, -1.5, 0)
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.5, 0.9))
	shrink.add_point(Vector2(1, 0))
	puff.scale_amount_curve = shrink
	add_child(puff)
	puff.global_position = at
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	Sfx.at(puff, "fluff_pop", 2.0)


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
