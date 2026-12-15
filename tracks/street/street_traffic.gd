extends Node3D
## Main Street's traffic: cars, pickups and the odd bus or garbage truck,
## driving the town's streets both ways (right-hand traffic) on three stretches
## of the lap. Each one pulls out of a driveway (a lot, a garage, the bus
## depot) with its blinker on, keeps its lane, follows well back from whoever's
## ahead, and turns off into another driveway further on, signalling first.
## A car stuck behind something slow overtakes when the other lane's clear:
## left blinker, out, past, right blinker, back in.
##
## Kart-game rules (the user's, 2026-12-15): not too many (pinball); nothing
## spawns where the start line can see it; nothing moves before GO; the lanes
## sit far enough apart, and cars far enough apart in a lane, that a kart can
## weave through even when both lanes are full.
##
## Online: the cars run on the race clock in fixed steps from a fixed seed and
## never react to karts, so every machine sees the same traffic.

const LANE := 4.6            # m from the middle of the road (cars 2 m wide: a 7 m gap between lanes)
const DRIVEWAY := 15.0       # m out from the middle: where driveways start
const TURN_LEN := 16.0       # m along the road it takes to pull out / turn off
const FOLLOW := 27.0         # m nose-to-nose (about 22 m clear) that cars keep behind each other
const STEP := 1.0 / 60.0
const HIT_COOL := 1.6
## Stretches with traffic: [from, to] (map points along the lap), how many cars
## each way at most, and where each way's driveways sit (side of the race's
## road: 1 right, -1 left; right-hand traffic pulls out and turns off on its
## own right).
const STRETCHES := [
	{"a": Vector2(193, 38), "b": Vector2(297, 30), "max": 1, "small": true, "first": 14.0},
	{"a": Vector2(241, 170), "b": Vector2(274, 262), "max": 1},
	{"a": Vector2(286, 334), "b": Vector2(122, 334), "max": 2},
]
const KINDS := {
	"sedan": {"len": 4.4, "wide": 2.0, "speed": [12.0, 14.5], "odds": 6},
	"pickup": {"len": 5.0, "wide": 2.1, "speed": [11.5, 13.5], "odds": 3},
	"bus": {"len": 10.5, "wide": 2.5, "speed": [7.5, 8.5], "odds": 1},
	"garbage": {"len": 8.0, "wide": 2.5, "speed": [7.0, 8.0], "odds": 1},
}
const PAINTS := ["3a5fa8", "c23b30", "e4dcc2", "4c7d4a", "2d2f36", "e8a22e", "7a8a96"]

var track: StreetTrack
var race: Node
## Each car: Dictionary (see _make).
var cars: Array[Dictionary] = []
var _routes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _steps := 0
var _cool := {}
var _start_eyes: Array[Vector3] = []
var _log := OS.get_cmdline_user_args().has("--racelog")
var _mats := {}
var _seeded := false
var _frames := 0


func build(t: StreetTrack) -> void:
	track = t
	_rng.seed = 1215
	# Where anyone could be looking from before GO: the whole grid, from kart
	# height up to the chase camera, either side of the road.
	for back: float in [-4.0, -22.0, -42.0]:
		for lane: float in [-6.0, 0.0, 6.0]:
			for up: float in [1.2, 4.0]:
				_start_eyes.append(t.point_at(back, lane) + Vector3.UP * up)
	for s: Dictionary in STRETCHES:
		var a := t.off_near(s.a.x, s.a.y)
		var b := t.off_near(s.b.x, s.b.y)
		if b < a:
			b += t.length()
		# With the race (+1): out of the right-hand driveway at a, off at b.
		# Against it (-1): out of the left-hand one at b, off at a.
		for dir: int in [1, -1]:
			_routes.append({"from": a if dir > 0 else b, "to": b if dir > 0 else a, "dir": dir, "s": STRETCHES.find(s), "max": int(s.max), "wait": float(s.get("first", _rng.randf_range(2.0, 6.0))), "small": bool(s.get("small", false)), "seed": not s.has("first")})


## Some already out on the road at the start, wherever the start line can't see
## them. (On the first physics frame: the buildings have to be in the world to
## block the view.)
func _seed() -> void:
	_seeded = true
	for r: Dictionary in _routes:
		if not bool(r.seed):
			continue
		var span := absf(float(r.to) - float(r.from))
		for n in int(r.max):
			var f := (n + 0.5) / float(r.max) * 0.8 + 0.1
			var off := float(r.from) + (float(r.to) - float(r.from)) * f
			if span < 60.0:
				continue
			var c := _make(r)
			var at := track.point_at(off, LANE * float(r.dir))
			var fw := track.transform_at(off).basis.z
			var ok := true
			for e: float in [-0.5, 0.5]:
				for h: float in [0.4, 3.2 if c.kind in ["bus", "garbage"] else 1.7]:
					ok = ok and _hidden(at + fw * c.len * e + Vector3.UP * h)
			if not ok:
				cars.erase(c)
				c.node.queue_free()
				continue
			if OS.get_cmdline_user_args().has("--racelog"):
				print("TRAFFICSEED %s at %s" % [c.kind, track.to_global(at).round()])
			c.off = off
			c.phase = "drive"
			c.lane = LANE * float(r.dir)
			_place(c)


## Can't be seen from the start line (a building in the way, or far off)?
func _hidden(local: Vector3) -> bool:
	var to := track.global_transform * local
	for eye in _start_eyes:
		var from := track.global_transform * eye
		if from.distance_to(to) > 260.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not (hit.collider as Node).name.begins_with("Bldg"):
			return false
	return true


func _make(r: Dictionary) -> Dictionary:
	var total := 0
	for k: String in KINDS:
		total += int(KINDS[k].odds)
	var roll := _rng.randi_range(1, total)
	if bool(r.small):
		roll = _rng.randi_range(1, int(KINDS.sedan.odds) + int(KINDS.pickup.odds))
	var kind := "sedan"
	for k: String in KINDS:
		roll -= int(KINDS[k].odds)
		if roll <= 0:
			kind = k
			break
	var info: Dictionary = KINDS[kind]
	var paint := Color(PAINTS[_rng.randi_range(0, PAINTS.size() - 1)])
	var node := StreetCar.make(kind, paint)
	add_child(node)
	var c := {
		"kind": kind, "node": node, "route": r, "dir": int(r.dir),
		"off": float(r.from), "lane": DRIVEWAY * float(r.dir), "phase": "out_of",
		"t": 0.0, "want": _rng.randf_range(info.speed[0], info.speed[1]), "speed": 0.0,
		"len": float(info.len), "wide": float(info.wide), "blink": 0, "blink_t": 0.0,
		"pass": "", "pass_t": 0.0, "blocked_t": 0.0, "passing_who": null, "brake": false,
	}
	c.speed = c.want
	node.add_to_group("cpu_avoid")
	node.set_meta("half", Vector2(c.wide * 0.5, c.len * 0.5))
	cars.append(c)
	return c


func _physics_process(_delta: float) -> void:
	_frames += 1
	if not _seeded and _frames > 2:
		_seed()
	if race == null:
		return
	if str(race.get("state")) == "countdown":
		_blink_all()
		return
	var target := int(float(race.get("race_time")) / STEP)
	var n := 0
	while _steps < target and n < 8:
		_step(STEP)
		_steps += 1
		n += 1
	for c in cars:
		_place(c)
	_hits()


func _step(dt: float) -> void:
	for r in _routes:
		r.wait = float(r.wait) - dt
		var count := 0
		for c in cars:
			if c.route == r:
				count += 1
		if count < int(r.max) and float(r.wait) <= 0.0 and _clear(r, float(r.from), 0.0):
			_make(r)
			r.wait = _rng.randf_range(5.0, 11.0)
	var gone: Array[Dictionary] = []
	for c in cars:
		_drive(c, dt)
		if c.phase == "gone":
			gone.append(c)
	for c in gone:
		(c.node as Node).queue_free()
		cars.erase(c)


## Nobody (going this way) near the start of a route?
func _clear(r: Dictionary, off: float, _x: float) -> bool:
	for c in cars:
		if int(c.route.s) == int(r.s) and c.pass != "":
			return false   # (someone's out passing on this street: wait)
		if int(c.dir) == int(r.dir) and absf(float(c.off) - off) < FOLLOW + 6.0:
			return false
	return true


func _drive(c: Dictionary, dt: float) -> void:
	var dir := int(c.dir)
	var r: Dictionary = c.route
	var home := LANE * dir
	var to_end := (float(r.to) - float(c.off)) * dir
	var want: float = c.want
	# Whoever's ahead in my lane (or the lane I'm in now).
	var ahead: Variant = null
	var gap := INF
	for o in cars:
		if o == c:
			continue
		var d := (float(o.off) - float(c.off)) * dir
		if d <= 0.0 or d > 80.0:
			continue
		if absf(float(o.lane) - float(c.lane)) > 3.0:
			continue
		if int(o.dir) != dir:
			continue
		if d < gap:
			gap = d
			ahead = o
	if ahead != null and gap < FOLLOW + 10.0:
		var keep: float = ahead.speed + (gap - FOLLOW) * 0.6
		want = clampf(keep, 0.0, want)
	# Someone coming at me in my lane (out passing): stop and let them back in.
	for o in cars:
		if int(o.dir) != dir and int(o.route.s) == int(r.s) and absf(float(o.lane) - float(c.lane)) < 3.2:
			var d := (float(o.off) - float(c.off)) * dir
			if d > 0.0 and d < 60.0:
				want = 0.0
	c.brake = want < float(c.speed) - 0.5
	c.speed = move_toward(float(c.speed), want if c.pass != "out" else float(c.want) + 5.0, (6.0 if want < float(c.speed) else 3.0) * dt)
	c.off = float(c.off) + float(c.speed) * dt * dir
	match str(c.phase):
		"out_of":   # pulling out of the driveway, left blinker on
			c.t = float(c.t) + float(c.speed) * dt / TURN_LEN
			c.lane = lerpf(DRIVEWAY * dir, home, smoothstep(0.0, 1.0, float(c.t)))
			c.blink = -1 if c.t < 0.8 else 0
			if c.t >= 1.0:
				c.phase = "drive"
				c.lane = home
				c.blink = 0
		"drive":
			_overtake(c, ahead, gap, to_end, dt)
			if to_end < TURN_LEN + 30.0 and c.pass == "":
				c.blink = 1   # (turning off soon: right blinker)
			if to_end < TURN_LEN and c.pass == "":
				c.phase = "into"
				c.t = 0.0
		"into":     # turning off into the driveway
			c.t = float(c.t) + float(c.speed) * dt / TURN_LEN
			c.lane = lerpf(home, DRIVEWAY * dir, smoothstep(0.0, 1.0, float(c.t)))
			c.blink = 1
			if c.t >= 1.0:
				c.phase = "gone"


## Overtaking: stuck behind someone slow for a bit, the other lane clear well
## ahead, and not about to turn off? Signal, pull out, pass, signal, pull in.
func _overtake(c: Dictionary, ahead: Variant, gap: float, to_end: float, dt: float) -> void:
	var dir := int(c.dir)
	var home := LANE * dir
	match str(c.pass):
		"":
			var slow: bool = ahead != null and gap < FOLLOW + 8.0 and float(ahead.want) < float(c.want) - 2.0
			c.blocked_t = float(c.blocked_t) + dt if slow else 0.0
			if c.blocked_t > 1.5 and to_end > 85.0 and _oncoming_clear(c, 140.0):
				c.pass = "signal"
				c.pass_t = 0.0
				c.passing_who = ahead
		"signal":   # left blinker for a moment first
			c.blink = -1
			c.pass_t = float(c.pass_t) + dt
			if c.pass_t > 1.6:
				if _oncoming_clear(c, 120.0):
					c.pass = "out"
					c.pass_t = 0.0
					if _log:
						print("TRAFFICPASS %s signalled %.1f s, pulling out at %.0f" % [c.kind, 1.6, float(c.off)])
				else:
					c.pass = ""
					c.blink = 0
		"out":
			c.blink = -1 if float(c.pass_t) < 0.8 else 0
			c.pass_t = float(c.pass_t) + dt
			c.lane = move_toward(float(c.lane), -home, LANE * 2.0 / 1.6 * dt)
			var who: Variant = c.passing_who
			var past := who == null or not cars.has(who) or (float(c.off) - float(who.off)) * dir > float(c.len) * 0.5 + float(who.len) * 0.5 + 10.0
			if past and is_equal_approx(float(c.lane), -home):
				c.pass = "back"
				c.pass_t = 0.0
		"back":     # right blinker, then back into the lane
			c.blink = 1
			c.pass_t = float(c.pass_t) + dt
			if c.pass_t > 1.0:
				c.lane = move_toward(float(c.lane), home, LANE * 2.0 / 1.6 * dt)
				if is_equal_approx(float(c.lane), home):
					c.pass = ""
					c.blink = 0
					c.blocked_t = 0.0


## No one coming the other way down the rest of the street (and no one else out passing)?
func _oncoming_clear(c: Dictionary, reach: float) -> bool:
	var dir := int(c.dir)
	for o in cars:
		if o == c or int(o.route.s) != int(c.route.s):
			continue
		if int(o.dir) != dir and o.phase != "gone" and (float(o.off) - float(c.off)) * dir > -10.0:
			return false   # (anyone at all coming the other way down the rest of the street)
		var d := (float(o.off) - float(c.off)) * dir
		if int(o.dir) != dir and d > -10.0 and d < reach:
			return false
		if int(o.dir) == dir and o.pass != "" and absf(d) < 60.0:
			return false
	return true


func _place(c: Dictionary) -> void:
	var node: Node3D = c.node
	var dir := int(c.dir)
	var off: float = c.off
	var p := track.point_at(off, float(c.lane))
	var q := track.point_at(off + dir * 2.0, float(c.lane))
	var fwd := Vector3(q.x - p.x, 0.0, q.z - p.z).normalized()
	# Changing lanes: nose a little toward where it's going.
	var lane_v := 0.0
	if c.phase == "out_of" or c.phase == "into":
		lane_v = (LANE - DRIVEWAY) * dir * (1.0 if c.phase == "out_of" else -1.0) / TURN_LEN
	elif c.pass == "out" and not is_equal_approx(float(c.lane), -LANE * dir):
		lane_v = -LANE * dir * 2.0 / (1.6 * maxf(float(c.speed), 1.0))
	elif c.pass == "back" and float(c.pass_t) > 1.0:
		lane_v = LANE * dir * 2.0 / (1.6 * maxf(float(c.speed), 1.0))
	var right := fwd.cross(Vector3.UP)
	var head := (fwd + right * lane_v * dir * 0.9).normalized()
	node.transform = Transform3D(Basis.looking_at(head, Vector3.UP), p)
	node.set_meta("vel", global_transform.basis * (fwd * float(c.speed) * (0.0 if race == null or str(race.get("state")) == "countdown" else 1.0)))
	StreetCar.lights(node, int(c.blink), float(race.get("race_time")) if race else 0.0, bool(c.brake))


func _blink_all() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for c in cars:
		StreetCar.lights(c.node, int(c.blink), t, false)


## Karts that run into a car bounce off it and spin.
func _hits() -> void:
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - get_physics_process_delta_time()
		if float(_cool[key]) <= 0.0:
			_cool.erase(key)
	for k: Kart in race.get("karts"):
		if k.remote or k.rescue_time > 0.0 or k.carried or _cool.has(k):
			continue
		var lp := to_local(k.global_position)
		for c in cars:
			var node: Node3D = c.node
			var rel := node.transform.affine_inverse() * lp
			var hx := float(c.wide) * 0.5 + 0.8
			var hz := float(c.len) * 0.5 + 0.9
			if absf(rel.x) > hx or absf(rel.z) > hz or rel.y < -1.0 or rel.y > 2.6:
				continue
			# Out the nearest side.
			var away := Vector3(signf(rel.x) * (hx - absf(rel.x) + 0.01), 0, 0) if hx - absf(rel.x) < hz - absf(rel.z) else Vector3(0, 0, signf(rel.z) * (hz - absf(rel.z) + 0.01))
			var push := (node.transform.basis * away).normalized()
			k.push += global_transform.basis * push * 12.0 * k.knock
			k.speed *= 0.4
			k.spin_out(0.9)
			Sfx.at(k, "kart_hit", 0.0, 1.0, true)
			_cool[k] = HIT_COOL
			if _log:
				print("TRAFFIC %.1f %s hit by %s at %s car dir=%d lane=%.1f phase=%s rel=%s" % [float(race.get("race_time")), k.name, c.kind, k.global_position.round(), c.dir, c.lane, c.phase, rel.round()])
			break
