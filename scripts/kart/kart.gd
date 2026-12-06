class_name Kart
extends CharacterBody3D
## Arcade kart physics. Something else (KartPlayerInput, KartAutopilot)
## sets throttle / steer / drift_held every frame; the kart does the rest.
##
## Drifting: press drift to hop. Hold it with a direction held to start a
## drift that way. Steer into the drift to tighten it, away to widen it. The
## longer you drift (and the tighter), the higher the mini-turbo tier; let go
## to cash it in as a boost. Forward is -Z; the origin sits on the ground.

signal boosted(tier: int)
## Something happened that makes a noise (KartAudio): "hop", "land",
## "tier_up", "spin", "boost", "bump", "wall", "kart_hit".
signal sound_event(name: String)

const GRAVITY := 34.0
const HOP_SPEED := 4.6
const DRIFT_MIN_SPEED := 8.0
const DRIFT_START_WINDOW := 0.35
## Seconds of drifting to reach tier 1, 2, 3.
const TIER_CHARGE := [0.0, 0.85, 1.8, 2.9]
## Boost seconds each tier gives.
const TIER_BOOST := [0.0, 0.55, 1.0, 1.6]
const BOOST_SPEED := 1.32
const OFFROAD_SPEED := 0.5
## Drift turn rate, as a share of full steering: steering out (widest),
## and steering in (tightest). Hands off sits halfway.
const DRIFT_TURN_WIDE := 0.2
const DRIFT_TURN_TIGHT := 0.95
## How fast a drift eases into its turn (share of full steering per second),
## so it doesn't snap round the moment it starts.
const DRIFT_TURN_RAMP := 2.5
## Visual nose-in angle while drifting (radians).
const DRIFT_ANGLE := 0.3

@export var max_speed := 24.0
@export var acceleration := 13.0
## Turn rate in radians per second at full steer.
@export var handling := 2.0
@export var weight := 3.0
## Grip in corners (from handling): how little speed a hard turn or a drift
## costs, and how fast drifts charge. 0..1.
var grip_stat := 0.5
## How far bumps, shocks and blasts throw you (light karts fly, heavy ones shrug).
var knock := 1.0
## Top-speed multiplier on grass and dirt (heavy karts plough through).
var offroad_mult := OFFROAD_SPEED

# Controls (set by an input node every frame).
var throttle := 0.0
var steer := 0.0
var drift_held := false
## Held in place (race countdown): engine revs but the kart doesn't move.
var frozen := false

var speed := 0.0
var heading := 0.0
var drifting := false
var drift_dir := 0
var drift_charge := 0.0
var drift_tier := 0
var boost_time := 0.0
var spin_time := 0.0
## Held in place (e.g. chomped by Plant Bait): no steering, no throttle.
var hold_time := 0.0
## Skidding (e.g. over chips): wobbly steering and less top speed.
var skid_time := 0.0
## Slowed down (e.g. sprouts clinging on): top speed times slow_mult.
var slow_time := 0.0
var slow_mult := 1.0
## In slow motion (Slow-Mo Replay): this kart's whole world runs at SLOWMO speed.
var slowmo_time := 0.0
## Blinded (Sonar Pulse): the player sees sonar vision; CPUs drive sloppily.
var blind_time := 0.0
const SLOWMO := 0.4
## Crossed the line (drivers strike their victory pose).
var finished := false
var airborne := false
var offroad := false
var surface := "road"
var ground_normal := Vector3.UP

var body: KartBody
var driver: Driver
## The driver's sounds from their home game (VoiceBank).
var voice: CharacterVoice
## Who's driving and what they built (KartParts ids).
var character: CharacterDef
var parts := {}
var visual: Node3D
var spawn_transform := Transform3D.IDENTITY

var _vertical := 0.0
var _was_drift_held := false
var _drift_turn := 0.0
var _hop_window := 0.0
var _was_on_floor := true
var _steer_smooth := 0.0
var _events: Array[String] = []
var _squash := 0.0
var _squash_v := 0.0
var _bump := 0.0
## Bump counts (for tuning logs).
## Items: what this kart holds ("" = nothing), seconds of roulette left
## before it can be used, and the use button (set by the player's input or
## the CPU; ItemSystem reads it).
var item := ""
var item_roll := 0.0
var use_item := false
## An item still running after use that wants the button (Captain's Whistle,
## Beat Boost): its id while it lasts, "" otherwise.
var item_active := ""
## A shove from outside (e.g. a Shockwave), on top of driving; fades out.
var push := Vector3.ZERO
var bumps_wall := 0
var bumps_kart := 0
var wall_frames := 0
var _visual_up := Vector3.UP
var _sparks: Array[CPUParticles3D] = []
var _flames: Array[CPUParticles3D] = []
## Revving on the spot (0..1): holding the throttle while frozen on the grid,
## or held in place (a stalled start). Spins the rear wheels, smokes the tyres,
## shakes and squats the kart.
var _rev := 0.0
var _smoke: Array[CPUParticles3D] = []

const TIER_COLORS := [Color.WHITE, Color("5ff3ff"), Color("ffb02e"), Color("ff5fd2")]


func _ready() -> void:
	add_to_group("karts")
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.02
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.7
	shape.shape = capsule
	shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.44, 0))
	add_child(shape)
	if body == null:
		_install_body(Color("ff7a1a"), Color("2b2f3a"))
	heading = rotation.y
	spawn_transform = global_transform


## Seats a character in a kart built from `kart_parts` (KartParts; empty =
## their signature build), in their colours, with driver + parts stats.
## Call before or after adding the kart to the tree.
func setup(def: CharacterDef, kart_parts := {}) -> void:
	character = def
	parts = KartParts.clean(kart_parts if not kart_parts.is_empty() else KartParts.signature(def.id))
	_apply_stats()
	_install_body(def.kart_paint, def.kart_trim)
	set_driver(def.make_driver())
	if voice == null:
		voice = CharacterVoice.new()
		voice.name = "Voice"
		add_child(voice)
	voice.id = def.id


## Swap parts (the build screen): rebuilds the kart's look and stats, keeps the driver.
func set_parts(kart_parts: Dictionary) -> void:
	parts = KartParts.clean(kart_parts)
	_apply_stats()
	if character:
		_install_body(character.kart_paint, character.kart_trim)


## Driver + parts stats (1-7) turned into handling numbers.
func _apply_stats() -> void:
	var s := KartParts.stats(character, parts)
	# Speed spreads less than it used to, so the other stats can keep up.
	max_speed = 24.9 + s.speed * 0.45
	acceleration = 7.0 + s.acceleration * 2.6
	handling = 1.55 + s.handling * 0.17
	grip_stat = (s.handling - 1.0) / 6.0
	weight = s.weight
	knock = 1.45 - s.weight * 0.11
	offroad_mult = 0.4 + s.weight * 0.03


func _install_body(paint: Color, trim: Color) -> void:
	if visual == null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
	if body:
		if driver and driver.get_parent():
			driver.get_parent().remove_child(driver)   # (keep the driver: they move to the new seat)
		visual.remove_child(body)
		body.queue_free()
	body = KartBody.new()
	body.paint = paint
	body.trim = trim
	body.parts = parts
	body.build()
	visual.add_child(body)
	if driver:
		driver.kart_body = body
		body.seat.add_child(driver)
	_sparks.clear()
	_flames.clear()
	_smoke.clear()
	_make_particles()


func set_driver(d: Driver) -> void:
	if driver:
		driver.queue_free()
	driver = d
	driver.kart_body = body
	body.seat.add_child(driver)


## Note an event for the driver's animation and the kart's sounds.
func _event(e: String) -> void:
	_events.append(e)
	sound_event.emit(e)


func spin_out(seconds := 1.2) -> void:
	spin_time = seconds
	drifting = false
	drift_tier = 0
	_event("spin")
	if voice:
		voice.say("hit")


func hold(seconds: float) -> void:
	hold_time = maxf(hold_time, seconds)
	speed = 0.0
	drifting = false
	drift_tier = 0
	_event("bump")


func skid(seconds: float) -> void:
	skid_time = maxf(skid_time, seconds)
	drifting = false
	drift_tier = 0
	_event("bump")


func give_boost(seconds: float) -> void:
	boost_time = maxf(boost_time, seconds)
	_event("boost")


func respawn() -> void:
	global_transform = spawn_transform
	heading = rotation.y
	speed = 0.0
	hold_time = 0.0
	skid_time = 0.0
	slow_time = 0.0
	slowmo_time = 0.0
	blind_time = 0.0
	_vertical = 0.0
	velocity = Vector3.ZERO
	drifting = false
	boost_time = 0.0
	spin_time = 0.0


func _physics_process(delta: float) -> void:
	# Slow-Mo Replay: this kart's clock runs slow (timers, steering, speed).
	var time_scale := 1.0
	if slowmo_time > 0.0:
		slowmo_time -= delta
		time_scale = SLOWMO
	delta *= time_scale
	if blind_time > 0.0:
		blind_time -= delta
	_probe_ground()
	var on_floor := is_on_floor()
	airborne = not on_floor
	if on_floor and not _was_on_floor:
		_event("land")
		_squash_v -= clampf(-_vertical * 0.5, 1.0, 6.0)
	if not on_floor and _was_on_floor and _vertical <= 0.0:
		_vertical = maxf(velocity.y, 0.0)  # carry ramp launch into the air

	# Hop and drift.
	var pressed := drift_held and not _was_drift_held
	_was_drift_held = drift_held
	if pressed and on_floor and spin_time <= 0.0 and not frozen:
		_vertical = HOP_SPEED
		_hop_window = DRIFT_START_WINDOW
		_event("hop")
		_squash_v += 3.0
	_hop_window = maxf(_hop_window - delta, 0.0)
	if not drifting and drift_held and _hop_window > 0.0 and absf(steer) > 0.3 and speed > DRIFT_MIN_SPEED:
		drifting = true
		drift_dir = int(signf(steer))
		drift_charge = 0.0
		drift_tier = 0
		_drift_turn = absf(steer) * 0.5   # (carry on from the steering you had)
	if drifting and (not drift_held or speed < DRIFT_MIN_SPEED * 0.6 or spin_time > 0.0):
		if drift_held == false and drift_tier > 0 and spin_time <= 0.0:
			give_boost(TIER_BOOST[drift_tier])
			if drift_tier >= 2 and voice:
				voice.say("boost")
			boosted.emit(drift_tier)
		drifting = false
		drift_dir = 0
		drift_tier = 0
		drift_charge = 0.0

	# Steering.
	var turn_input := steer
	if spin_time > 0.0 or frozen or hold_time > 0.0:
		turn_input = 0.0
	elif drifting:
		var s := clampf(steer * drift_dir, -1.0, 1.0)  # -1 widen, +1 tighten
		var k := (s + 1.0) * 0.5
		_drift_turn = move_toward(_drift_turn, lerpf(DRIFT_TURN_WIDE, DRIFT_TURN_TIGHT, k), DRIFT_TURN_RAMP * delta)
		turn_input = drift_dir * _drift_turn
		if on_floor:
			drift_charge += delta * lerpf(0.65, 1.35, k) * lerpf(0.75, 1.4, grip_stat)
		var tier := 0
		for i in range(3, 0, -1):
			if drift_charge >= TIER_CHARGE[i]:
				tier = i
				break
		if tier > drift_tier:
			drift_tier = tier
			_event("tier_up")
	if skid_time > 0.0:
		# Skidding: the wheel fights back and forth.
		turn_input = clampf(turn_input * 0.5 + sin(skid_time * 19.0) * 0.9, -1.4, 1.4)
	var grip := clampf(absf(speed) / 5.0, 0.0, 1.0)
	var turn := -turn_input * handling * grip * (1.0 if speed >= 0.0 else -1.0)
	if airborne:
		turn *= 0.55
	heading += turn * delta
	rotation = Vector3(0.0, heading, 0.0)
	_steer_smooth = move_toward(_steer_smooth, turn_input if spin_time <= 0.0 else 0.0, delta * 6.0)

	# Speed.
	var top := max_speed
	if offroad and boost_time <= 0.0:
		top *= offroad_mult
	if boost_time > 0.0:
		boost_time -= delta
		top *= BOOST_SPEED
	if skid_time > 0.0:
		skid_time -= delta
		top *= 0.7
	if slow_time > 0.0:
		slow_time -= delta
		top *= slow_mult
	if not drifting and boost_time <= 0.0 and on_floor:
		# Hard cornering scrubs speed; good handling keeps it.
		top *= 1.0 - absf(turn_input) * lerpf(0.2, 0.02, grip_stat)
	var thr := throttle if spin_time <= 0.0 and not frozen and hold_time <= 0.0 else 0.0
	if hold_time > 0.0:
		hold_time -= delta
		speed = 0.0
	elif spin_time > 0.0:
		spin_time -= delta
		speed = move_toward(speed, 0.0, 22.0 * delta)
	elif boost_time > 0.0:
		speed = move_toward(speed, top, acceleration * 3.0 * delta)
	elif thr > 0.05:
		var accel := acceleration * (1.0 - 0.5 * clampf(speed / top, 0.0, 1.0))  # punchy off the line
		speed = move_toward(speed, top * thr, accel * delta) if speed <= top else move_toward(speed, top, 18.0 * delta)
	elif thr < -0.05:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, 30.0 * delta)
		else:
			speed = move_toward(speed, -top * 0.35, acceleration * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, (5.0 if on_floor else 1.0) * delta)
	if drifting:
		speed = move_toward(speed, top * lerpf(0.89, 0.96, grip_stat), 3.0 * delta)  # drifting scrubs a little speed

	# Move.
	var fwd := -global_basis.z
	if on_floor:
		fwd = (fwd - ground_normal * fwd.dot(ground_normal)).normalized()
		if _vertical <= 0.0:
			_vertical = 0.0
	if _vertical > 0.0 or not on_floor:
		_vertical -= GRAVITY * delta
	velocity = fwd * speed + Vector3.UP * _vertical + push
	push = push.move_toward(Vector3.ZERO, 16.0 * delta)
	_was_on_floor = on_floor
	var before := speed
	velocity *= time_scale
	move_and_slide()
	velocity /= time_scale
	_hit_walls(fwd, before)

	if global_position.y < -30.0:
		respawn()
	_update_visual(delta)


func _probe_ground() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		surface = "air"
		ground_normal = Vector3.UP
		offroad = false
		return
	ground_normal = hit.normal
	var c: Object = hit.collider
	surface = str(c.get_meta("surface", "road")) if c else "road"
	offroad = surface == "offroad"
	if c and c.has_meta("boost") and is_on_floor():
		give_boost(float(c.get_meta("boost")))


func _hit_walls(fwd: Vector3, before: float) -> void:
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		if absf(sc.get_normal().y) <= 0.6 and not (sc.get_collider() is Kart):
			wall_frames += 1
			break
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue
		var into := -fwd.dot(n)
		if into > 0.25 and absf(before) > 4.0:
			var loss := into * 0.65
			if c.get_collider() is Kart:
				# Kart into kart: the lighter one comes off worse.
				loss *= clampf(1.0 + ((c.get_collider() as Kart).weight - weight) * 0.12, 0.4, 1.6)
			speed = before * (1.0 - loss)
			_bump = clampf(into, 0.3, 1.0)
			_event("bump")
			if c.get_collider() is Kart:
				bumps_kart += 1
				sound_event.emit("kart_hit")
				if voice:
					voice.say("bump")
			else:
				bumps_wall += 1
				sound_event.emit("wall")
			if drifting and into > 0.6:
				drifting = false
				drift_tier = 0
			break


func _update_visual(delta: float) -> void:
	# Tilt to the ground, yaw into drifts, lean into turns, squash on landing.
	var up_target := global_basis.inverse() * (ground_normal if not airborne else Vector3.UP)
	_visual_up = _visual_up.lerp(up_target.normalized(), minf(delta * 10.0, 1.0)).normalized()
	var tilt := Quaternion.IDENTITY
	var axis := Vector3.UP.cross(_visual_up)
	if axis.length() > 0.0001:
		tilt = Quaternion(axis.normalized(), Vector3.UP.angle_to(_visual_up))
	var yaw := 0.0
	if drifting:
		yaw = -drift_dir * DRIFT_ANGLE
	if spin_time > 0.0:
		yaw = spin_time * 14.0
	_bump = move_toward(_bump, 0.0, delta * 3.0)
	var want_rev := (frozen or hold_time > 0.0) and throttle > 0.5 and not finished
	_rev = move_toward(_rev, 1.0 if want_rev else 0.0, delta * (3.5 if want_rev else 2.5))
	var roll := _steer_smooth * clampf(speed / max_speed, 0.0, 1.0) * 0.07 + (drift_dir * 0.06 if drifting else 0.0)
	_squash_v += (-260.0 * _squash - 14.0 * _squash_v) * delta
	_squash = clampf(_squash + _squash_v * delta, -0.25, 0.25)
	var target := Basis(tilt) * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -roll) * Basis(Vector3.RIGHT, 0.05 * _rev)   # (revving: squats, nose up)
	var cur := visual.basis.orthonormalized().get_rotation_quaternion()
	var q := cur.slerp(target.get_rotation_quaternion(), minf(delta * (30.0 if spin_time > 0.0 else 9.0), 1.0))
	var sy := 1.0 + _squash
	visual.basis = Basis(q).scaled(Vector3(1.0 / sqrt(sy), sy, 1.0 / sqrt(sy)))
	var ms := Time.get_ticks_msec()
	visual.position = Vector3(sin(ms * 0.06) * _bump * 0.04 + sin(ms * 0.11) * 0.014 * _rev, absf(sin(ms * 0.083)) * 0.012 * _rev, 0.0)
	body.animate(_steer_smooth, speed, delta, _rev)
	for s in _smoke:
		s.emitting = _rev > 0.3
		s.speed_scale = lerpf(0.7, 1.2, _rev)

	var tier_col: Color = TIER_COLORS[drift_tier]
	for s in _sparks:
		s.emitting = drifting and on_ground() and drift_tier > 0
		s.color = tier_col
	for f in _flames:
		f.emitting = boost_time > 0.0

	if driver:
		driver.drive({
			"steer": _steer_smooth,
			"throttle": throttle,
			"speed_ratio": speed / max_speed,
			"drifting": drifting,
			"drift_dir": drift_dir,
			"drift_tier": drift_tier,
			"boosting": boost_time > 0.0,
			"airborne": airborne,
			"spinning": spin_time > 0.0,
			"events": _events.duplicate(),
			"finished": finished,
		}, delta)
	_events.clear()


func on_ground() -> bool:
	return not airborne


func _make_particles() -> void:
	for m: Marker3D in [body.rear_wheel_l, body.rear_wheel_r]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 24
		p.lifetime = 0.35
		p.local_coords = false
		p.direction = Vector3(0, 1, 1)
		p.spread = 50.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, -12, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.0
		var mesh := Toon.box(Vector3(0.07, 0.07, 0.07))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		p.mesh = mesh
		m.add_child(p)
		_sparks.append(p)
	# Tyre smoke: pale puffs that billow up behind the rear wheels and fade.
	for m: Marker3D in [body.rear_wheel_l, body.rear_wheel_r]:
		var sm := CPUParticles3D.new()
		sm.emitting = false
		sm.amount = 22
		sm.lifetime = 0.9
		sm.local_coords = false
		sm.direction = Vector3(0, 0.5, 1)
		sm.spread = 35.0
		sm.initial_velocity_min = 1.2
		sm.initial_velocity_max = 2.8
		sm.gravity = Vector3(0, 1.4, 0)
		sm.damping_min = 1.5
		sm.damping_max = 2.5
		sm.scale_amount_min = 0.7
		sm.scale_amount_max = 1.1
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		sm.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.85))
		fade.set_color(1, Color(0.82, 0.84, 0.9, 0.0))
		sm.color_ramp = fade
		var puff := Toon.ball(0.2, 6, 8)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.vertex_color_use_as_albedo = true
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material = pm
		sm.mesh = puff
		m.add_child(sm)
		_smoke.append(sm)
	for m: Marker3D in [body.exhaust_l, body.exhaust_r]:
		var f := CPUParticles3D.new()
		f.emitting = false
		f.amount = 32
		f.lifetime = 0.22
		f.local_coords = false
		f.direction = Vector3(0, 0.3, 1)
		f.spread = 12.0
		f.initial_velocity_min = 3.0
		f.initial_velocity_max = 5.0
		f.gravity = Vector3.ZERO
		f.scale_amount_min = 0.5
		f.scale_amount_max = 0.9
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		f.scale_amount_curve = curve
		var grad := Gradient.new()
		grad.set_color(0, body.flame_colors[0])
		grad.set_color(1, body.flame_colors[1])
		f.color_ramp = grad
		var mesh := Toon.ball(0.12, 6, 8)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		f.mesh = mesh
		m.add_child(f)
		_flames.append(f)
