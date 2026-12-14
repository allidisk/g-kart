class_name LeapRide
extends Node3D
## Leap Star (Small Round World): a big golden star scoops your kart up,
## winds up, and flies you in a high arc along the road, over everyone, to
## drop you further on at a run. Nothing can touch you on the way.
##
## It follows the road (so laps count and it never cuts through scenery) and
## stays under whatever's overhead. Your own machine flies you; on the others
## the star just rides along under your kart.

const WINDUP := 0.35
const SPEED := 68.0         # along the road (m/s)
const NEAREST := 110.0      # how far it takes you, at least ... (m)
const FURTHEST := 230.0     # ... and at most
const HEIGHT := 15.0
const END_BOOST := 1.1
const GOLD := Color("ffd24d")

var system: ItemSystem
var kart: Kart
## How far to fly (m), and how high. Worked out by whoever used it (plan).
var dist := NEAREST
var high := HEIGHT
var _t := -WINDUP
var _time := 1.0
var _off := 0.0
var _lane := 0.0
var _base := 0.0            # the kart's height over the road as it's picked up
var _spark := 0.0
var _star: Node3D


## The lowest arc (m), under a ceiling.
const LOWEST := 1.2


## How far and how high a leap from `k` should go: {dist, high}.
static func plan(sys: ItemSystem, k: Kart) -> Dictionary:
	var race := sys.race
	var t := race.track
	var off := sys.track_offset(k.global_position)
	var front := sys.leader(k)
	var gap := float(race.info[front].progress) - float(race.info[k].progress) if front else 0.0
	# Most of the way to the leader (who's driving on meanwhile), within limits.
	var d := clampf(gap * 0.7 + 60.0, NEAREST, FURTHEST)
	if t.is_open():
		d = clampf(d, 10.0, maxf(t.open_finish - t.open_unwrap(off) - 12.0, 10.0))
	# Never set down over a jump's gap: on to solid road past it.
	var n := t.points.size()
	for tries in 30:
		var clear := true
		for m: float in [-8.0, -4.0, 0.0, 6.0, 12.0]:
			if t.is_gap(int(fposmod(off + d + m, t.length()) / t.length() * n) % n):
				clear = false
		if clear:
			break
		d += 4.0
	# Room overhead: tunnels and roofs keep it low.
	var h := HEIGHT
	var space := sys.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for o in race.karts:
		ex.append(o.get_rid())
	for i in range(1, 30):
		var s := i / 30.0
		var p := sys.track_point(off + d * s, 0.0) + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * (HEIGHT + 4.0))
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			h = minf(h, maxf((hit.position as Vector3).y - p.y - 1.6, 0.8) / maxf(_arc(s), 0.25))
	# Not everything overhead is solid (the decorated ceilings aren't): the
	# measured room (Headroom), less enough for the kart and the camera over it.
	var m := 4.0
	while m < d - 4.0:
		var room := 99.0
		for o: float in [-4.0, 0.0, 4.0]:
			# (A start banner you're past in a blink doesn't count: three in a row do.)
			var run := 0.0
			for e: float in [-2.0, 0.0, 2.0]:
				run = maxf(run, Headroom.at(race.track_id, t.length(), off + m + o + e))
			room = minf(room, run)
		if room < 20.0:
			h = minf(h, maxf(room - 4.4, LOWEST) / maxf(_arc(m / d), 0.25))
		m += 2.0
	return {"dist": d, "high": maxf(h, LOWEST)}


## The arc's height at `s` (0..1 of the way): up fast, round, down.
static func _arc(s: float) -> float:
	return pow(sin(clampf(s, 0.0, 1.0) * PI), 0.8)


func _ready() -> void:
	_time = dist / SPEED
	_star = ItemModels.leap_star()
	add_child(_star)
	_star.scale = Vector3.ONE * 0.05
	create_tween().tween_property(_star, "scale", Vector3.ONE * 1.1, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	kart.item_active = "leap_star"
	kart.pick_up()
	_off = system.track_offset(kart.global_position)
	_lane = clampf(system.lane_of(kart.global_position, _off), -6.0, 6.0)
	_base = clampf(kart.global_position.y - system.track_point(_off, _lane).y, 0.0, 6.0)
	if kart.driver:
		kart.driver.express("happy", _time + 1.0)
	global_position = kart.global_position


func _physics_process(delta: float) -> void:
	if not is_instance_valid(kart):
		queue_free()
		return
	var was := _t
	_t += delta
	if was < 0.0 and _t >= 0.0:
		Sfx.at(kart, "leap_launch", 3.0 if system.race.is_local(kart) else 0.0, 1.0, true)
		StarPieces.sparkle(system, kart.global_position, 26, 8.0, GOLD)
	# Bursts out of the blocks, floats over the top, rushes down.
	var x := clampf(_t / _time, 0.0, 1.0)
	var s := x + 0.35 * sin(TAU * x) / TAU
	var off := fposmod(_off + dist * s, system.race.track.length())
	kart.carried_off = off
	if not kart.remote:
		_fly(delta, s, off)
	if _t >= _time:
		_land()


func _fly(delta: float, s: float, off: float) -> void:
	var lane := _lane * (1.0 - smoothstep(0.2, 0.9, s))
	var p := system.track_point(off, lane)
	var lift := clampf(1.0 + _t / WINDUP, 0.0, 1.0) * 0.7   # (up off the road as it winds up)
	p.y += _arc(s) * high + lerpf(_base + lift, 0.1, s)
	var was := kart.global_position
	kart.global_position = p
	kart.velocity = (p - was) / maxf(delta, 0.001) if _t > 0.0 else Vector3.ZERO
	kart.speed = kart.max_speed   # (wheels turning, and off at a run when it lands)
	var way := system.track_point(off, lane).direction_to(system.track_point(off + 3.0, lane))
	kart.heading = lerp_angle(kart.heading, atan2(-way.x, -way.z), minf(delta * 7.0, 1.0))
	kart.rotation = Vector3(0.0, kart.heading, 0.0)


func _land() -> void:
	kart.item_active = ""
	kart.put_down()
	if not kart.remote:
		kart.give_boost(END_BOOST)
		if system._log:
			print("LEAPT %6.2f %s %.0f m, %.0f high, to %s" % [system.race.race_time, ItemSystem._id(kart), dist, high, kart.global_position.round()])
	Sfx.at(kart, "leap_land")
	StarPieces.sparkle(system, kart.global_position + Vector3.UP * 0.3, 26, 7.0, GOLD)
	set_physics_process(false)
	set_process(false)
	var tw := create_tween()
	tw.tween_property(_star, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	if is_physics_processing() and is_instance_valid(kart) and kart.carried:
		kart.put_down()
		kart.item_active = ""


func _process(delta: float) -> void:
	if not is_instance_valid(kart):
		return
	global_position = kart.global_position + Vector3.DOWN * 0.3
	rotation.y = kart.heading
	# Spins up as it winds up, then turns lazily under you.
	var rate := lerpf(4.0, 16.0, clampf(1.0 + _t / WINDUP, 0.0, 1.0)) if _t < 0.0 else 5.0
	_star.rotate_y(delta * rate)
	_spark -= delta
	if _t > 0.0 and _spark <= 0.0:
		_spark = 0.05
		StarPieces.sparkle(system, global_position, 3, 1.5, GOLD)
