extends Node3D
## Share Bowl's gimmicks.
##   bubbles    big bubbles float up out of the water and drift across the road
##              round the bulb. Touch one: it pops and bounces you up and aside.
##   ice cubes  slide down the corkscrew from the ice nubs. Hit one and you
##              spin out; it shatters, and another drops a few seconds later.
##   the glide  off the ramp over the red rim, down into the bowl: a set path,
##              the same for everyone, so nobody misses the bowl.
##
## All of it runs off the race's clock, so it's the same for everyone online.

## Bubbles: how far round the ring (0..1), seconds into their cycle.
const BUBBLES := [[0.12, 0.0], [0.3, 1.4], [0.5, 2.6], [0.68, 0.7], [0.86, 2.0]]
const BUBBLE_CYCLE := 3.6
const BUBBLE_CROSS := 2.8
const BUBBLE_R := 2.3
## Ice: how far up the neck each drops from (0..1), seconds into its cycle.
const ICE := [[0.62, 0.0], [0.95, 4.5]]
const ICE_SPEED := 11.0
const ICE_RUN := 95.0
const ICE_CYCLE := 11.0
const ICE_R := 2.4
const ICE_SIZE := 2.8

var race: Node
var track: BowlTrack
var _t := 0.0
var _bubbles: Array[Dictionary] = []
var _ice: Array[Dictionary] = []
var _cool := {}
## Karts on the glide from the rim to the bowl: kart -> [seconds in, seconds it takes, start, lane].
var _rides := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: BowlTrack) -> void:
	track = t
	var glass: ShaderMaterial = ShaderMaterial.new()
	glass.shader = preload("res://tracks/bowl/bowl_glass.gdshader")
	glass.set_shader_parameter("base_alpha", 0.2)
	glass.set_shader_parameter("edge_alpha", 0.75)
	glass.set_shader_parameter("tint", Color(0.8, 0.97, 1.0))
	# (The ring is split by the start line: the second run is the end of the lap.)
	var ring_offs: Array[float] = []
	for i in t.points.size():
		if t.zones[i] == "ring":
			ring_offs.append(i * t.length() / t.points.size())
	for b: Array in BUBBLES:
		var off: float = ring_offs[clampi(int(float(b[0]) * ring_offs.size()), 0, ring_offs.size() - 1)]
		var node := MeshInstance3D.new()
		node.mesh = Toon.ball(BUBBLE_R, 12, 20)
		node.material_override = glass
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("fly_through", true)
		add_child(node)
		var shine := MeshInstance3D.new()
		shine.mesh = Toon.ball(0.45, 6, 8)
		shine.material_override = SoftToon.glow(Color.WHITE, 0.6)
		shine.position = Vector3(-0.9, 1.1, -0.9)
		node.add_child(shine)
		_bubbles.append({"node": node, "off": off, "start": b[1], "gone": -1})
	var ice_mat := ShaderMaterial.new()
	ice_mat.shader = preload("res://tracks/bowl/bowl_glass.gdshader")
	ice_mat.set_shader_parameter("base_alpha", 0.55)
	ice_mat.set_shader_parameter("edge_alpha", 0.45)
	ice_mat.set_shader_parameter("tint", Color(0.86, 0.97, 1.0))
	var neck := t.span_of("neck")
	for c: Array in ICE:
		var top := lerpf(neck.x, neck.y, c[0]) * t.length() / t.points.size()
		var node := MeshInstance3D.new()
		node.mesh = Toon.soft_box(Vector3.ONE * ICE_SIZE, 6.0)
		node.material_override = ice_mat
		node.set_meta("fly_through", true)
		add_child(node)
		_ice.append({"node": node, "top": top, "start": c[1], "lane": 2.5 if _ice.size() % 2 == 0 else -2.5, "smash": -1})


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
	_run_bubbles(now, karts)
	_run_ice(now, karts)
	_fly(delta)
	if race == null:
		return
	var info: Dictionary = race.get("info")
	for k: Kart in karts:
		if k.remote or k.rescue_time > 0.0 or k.carried or not info.has(k):
			continue
		var off: float = info[k].offset
		if off < 0.0:
			continue
		if off > track.lip_off - 6.0 and off < track.lip_off + 2.0 and _ready_for(k, "lip", 3.0):
			_take_off(k, off)


## Off the ramp over the rim: picked up (nothing can touch you on the way)
## and carried down a set path to the bowl's shelf, keeping your lane a little.
const GLIDE_TIME := 1.9
const GLIDE_ARC := 10.0


func _take_off(k: Kart, off: float) -> void:
	var here := track.to_local(k.global_position)
	var i := track.sample_at(off)
	var lane := clampf((here - track.points[i]).dot(track.rights[i]), -4.5, 4.5)
	k.pick_up()
	_rides[k] = [0.0, GLIDE_TIME, here, lane]
	Sfx.at(k, "trick", 2.0)
	if _log:
		print("LEAP %s lane=%.1f" % [k.name, lane])


func _fly(delta: float) -> void:
	for k: Kart in _rides.keys():
		var r: Array = _rides[k]
		if not is_instance_valid(k) or k.rescue_time > 0.0:
			_rides.erase(k)
			continue
		r[0] = float(r[0]) + delta
		var x := clampf(float(r[0]) / float(r[1]), 0.0, 1.0)
		var from: Vector3 = r[2]
		var lane := float(r[3]) * 0.6
		var to := track.point_at(track.land_off + 6.0, lane) + Vector3.UP * 0.4
		# Out over the rim first, then curving down into the bowl.
		var s := x * x * (3.0 - 2.0 * x) * 0.35 + x * 0.65
		var p := from.lerp(to, s)
		p.y = lerpf(from.y, to.y, x * x) + GLIDE_ARC * 4.0 * x * (1.0 - x)
		var was := k.global_position
		var at := track.to_global(p)
		k.global_position = at
		k.velocity = (at - was) / maxf(delta, 0.001)
		k.speed = k.max_speed
		k.carried_off = lerpf(track.lip_off, track.land_off + 6.0, x)
		var way := track.global_basis * (to - from)
		k.heading = lerp_angle(k.heading, atan2(-way.x, -way.z), minf(delta * 6.0, 1.0))
		k.rotation = Vector3(0.0, k.heading, 0.0)
		if x >= 1.0:
			_rides.erase(k)
			k.put_down()
			var ahead := track.point_at(track.land_off + 9.0) - track.point_at(track.land_off + 6.0)
			ahead = track.global_basis * ahead
			k.heading = atan2(-ahead.x, -ahead.z)
			k.rotation = Vector3(0.0, k.heading, 0.0)
			k.give_boost(0.9)
			Sfx.at(k, "land", 2.0)


## Each bubble rises out of the water by the inside rail, drifts across the
## road and floats off over the outside one. Popped ones wait for the next.
func _run_bubbles(now: float, karts: Array) -> void:
	var half := track.road_width * 0.5
	for b in _bubbles:
		var node: MeshInstance3D = b["node"]
		var u := fposmod(now + float(b["start"]), BUBBLE_CYCLE)
		var round_ := floori((now + float(b["start"])) / BUBBLE_CYCLE)
		var f := u / BUBBLE_CROSS
		if f > 1.0 or int(b["gone"]) == round_:
			node.visible = false
			continue
		node.visible = true
		# Up out of the water (inside), across, and up and away (outside).
		var lane := lerpf(-half - 3.0, half + 3.0, f)
		var rise := -7.0 * (1.0 - smoothstep(0.0, 0.22, f)) + 1.0 * sin(f * TAU * 2.0) + 9.0 * smoothstep(0.82, 1.0, f)
		var p := track.point_at(float(b["off"]), lane) + Vector3.UP * (BUBBLE_R + 0.4 + rise)
		node.position = p
		var wob := 1.0 + 0.06 * sin(now * 7.0 + float(b["off"]))
		node.scale = Vector3(wob, 2.0 - wob, wob) * clampf(f * 6.0, 0.2, 1.0)
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var d := track.to_local(k.global_position) + Vector3.UP * 0.8 - p
			if d.length() < BUBBLE_R + 1.2:
				b["gone"] = round_
				node.visible = false
				_pop(track.to_global(p))
				if not k.remote:
					var i := track.sample_at(float(b["off"]))
					var side := signf((track.to_local(k.global_position) - p).dot(track.rights[i]))
					k.push += track.global_basis * track.rights[i] * side * 7.0
					if not k.airborne:
						k.launch(7.5, 0.35)
				if _log:
					print("BUBBLE %s" % k.name)
				break


func _pop(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = 16
	puff.lifetime = 0.6
	puff.mesh = Toon.ball(0.3, 6, 8)
	puff.material_override = SoftToon.glow(Color(0.85, 0.98, 1.0), 0.5)
	puff.direction = Vector3.UP
	puff.spread = 180.0
	puff.initial_velocity_min = 5.0
	puff.initial_velocity_max = 10.0
	puff.gravity = Vector3(0, -6.0, 0)
	puff.scale_amount_min = 0.4
	puff.scale_amount_max = 1.0
	add_child(puff)
	puff.global_position = at
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	Sfx.at(puff, "bubble_pop", 2.0)


## Ice cubes slide down the corkscrew (against the traffic), wobbling.
func _run_ice(now: float, karts: Array) -> void:
	for c in _ice:
		var node: MeshInstance3D = c["node"]
		var u := fposmod(now + float(c["start"]), ICE_CYCLE)
		var round_ := floori((now + float(c["start"])) / ICE_CYCLE)
		var run := u * ICE_SPEED
		if run > ICE_RUN or int(c["smash"]) == round_:
			node.visible = false
			continue
		node.visible = true
		var off := float(c["top"]) - run
		var lane := float(c["lane"]) + sin(u * 1.3) * 1.5
		var p := track.point_at(off, lane) + Vector3.UP * (ICE_SIZE * 0.5)
		# (Drops onto the road from the nub at first.)
		p.y += 10.0 * (1.0 - smoothstep(0.0, 0.5, u))
		node.position = p
		node.rotation = Vector3(0.0, u * 2.4 + float(c["top"]), 0.12 * sin(u * 8.0))
		node.scale = Vector3.ONE * (1.0 - smoothstep(ICE_RUN - 10.0, ICE_RUN, run) * 0.6)
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var d := track.to_local(k.global_position) - p
			if absf(d.y) < 2.4 and Vector2(d.x, d.z).length() < ICE_R:
				c["smash"] = round_
				node.visible = false
				_shatter(track.to_global(p))
				if not k.remote:
					k.spin_out(0.9)
				if _log:
					print("ICE %s" % k.name)
				break


func _shatter(at: Vector3) -> void:
	var bits := CPUParticles3D.new()
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.amount = 18
	bits.lifetime = 0.9
	bits.mesh = Toon.box(Vector3.ONE * 0.5)
	bits.material_override = SoftToon.glow(Color(0.85, 0.97, 1.0), 0.4)
	bits.direction = Vector3.UP
	bits.spread = 70.0
	bits.initial_velocity_min = 4.0
	bits.initial_velocity_max = 9.0
	bits.gravity = Vector3(0, -20.0, 0)
	bits.angular_velocity_min = -400.0
	bits.angular_velocity_max = 400.0
	add_child(bits)
	bits.global_position = at
	bits.emitting = true
	bits.finished.connect(bits.queue_free)
	Sfx.at(bits, "crystal_break", -4.0)


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
