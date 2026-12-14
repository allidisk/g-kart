class_name GrappleHook
extends Node3D
## Grappling Hook (Arena Cards): fired at the kart one place ahead. Once it
## catches, you're reeled in toward them while it holds them back a little,
## and you're slung past when you get there. With nobody in reach it bites
## into the road further on and pulls you along that far.
##
## The rope follows the road round corners, so it never cuts through walls.
## Online it runs on every machine: yours speeds you up, theirs slows them.

const REACH := 60.0          # how far off a kart can be (m)
const ROAD := 38.0           # with nobody in reach: how far up the road it bites
const FLY_SPEED := 95.0
const REEL_TIME := 2.6       # longest it holds on (s)
const ROAD_TIME := 1.2
const LEAST := 0.7           # ... and shortest (s): a kart right in front still gets held back
const TOW := 0.2             # extra top speed while reeling (on top of a boost)
const HOLD_BACK := 0.8       # the hooked kart's top speed meanwhile
const SLING := 0.9           # the boost as it lets go (s)
const LINKS := 18

var system: ItemSystem
var kart: Kart
var target: Kart
var _had_target := false
var _state := 0              # 0 flying out, 1 reeling, 2 done (rope whips back)
var _t := 0.0
var _out := 0.0              # how far the hook has flown (m)
var _anchor := Vector3.ZERO  # where it bites the road (no target)
var _bubble := false         # they had a bubble up as it was fired
var _hook: Node3D
var _links: Array[MeshInstance3D] = []


func _ready() -> void:
	_hook = ItemModels.grapple()
	add_child(_hook)
	var mesh := Toon.tube(0.085, 0.085, 1.0, 6)
	for i in LINKS:
		var mi := Toon.add(self, mesh, Toon.mat(Color("3b3550") if i % 2 == 0 else Color("6c5a94"), 1.5))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_links.append(mi)
	_had_target = target != null
	if target:
		_bubble = system.has_bubble(target)
	elif system.race.battle:
		# Straight ahead to the first solid thing.
		var from := kart.global_position + Vector3.UP * 0.8
		var to := from + ItemSystem._flat_forward(kart) * ROAD * 0.7
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.exclude = [kart.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_anchor = hit.position if not hit.is_empty() else system.ground_below(to)
	else:
		_anchor = system.track_point(system.track_offset(kart.global_position) + ROAD, 0.0) + Vector3.UP * 0.2


func _from() -> Vector3:
	return kart.global_position + Vector3.UP * 1.15 + ItemSystem._flat_forward(kart) * 0.9


func _to() -> Vector3:
	return target.global_position + Vector3.UP * 0.9 if target else _anchor


## The rope's path: a straight line bent along the road between its two ends
## (nothing to bend for close by, or in an arena). LINKS + 1 points.
func _path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var bend := not system.race.battle and a.distance_to(b) > 9.0
	var oa := 0.0
	var gap := 0.0
	if bend:
		oa = system.track_offset(a)
		gap = fposmod(system.track_offset(b) - oa, system.race.track.length())
		bend = gap < REACH * 1.8
	var ta := system.track_point(oa, 0.0) if bend else a
	var tb := system.track_point(oa + gap, 0.0) if bend else b
	for i in LINKS + 1:
		var s := float(i) / LINKS
		var p := a.lerp(b, s)
		if bend:
			p = system.track_point(oa + gap * s, 0.0) + (a - ta).lerp(b - tb, s)
		out.append(p)
	return out


## The kart or whoever it's after has left the race (online).
func _lost() -> bool:
	return not is_instance_valid(kart) or (_had_target and not is_instance_valid(target))


func _physics_process(delta: float) -> void:
	if _lost():
		queue_free()
		return
	_t += delta
	var gone := kart.carried or kart.rescue_time > 0.0 or (_had_target and (target.carried or target.rescue_time > 0.0))
	match _state:
		0:
			_out += FLY_SPEED * delta
			if gone or _t > 1.5:
				_let_go(false)
			elif _out >= _from().distance_to(_to()):
				_catch()
		1:
			_reel(gone)
		2:
			if _t > 0.22:
				queue_free()


func _catch() -> void:
	_t = 0.0
	if _had_target:
		# (Their own machine settles it; everyone else goes by what they can see.)
		var blocked := system.guard(target, kart.global_position)
		if not blocked:
			if target.remote:
				blocked = _bubble or system.has_bubble(target)
			else:
				blocked = not system.strike(target, kart, false)
		if blocked:
			Sfx.at(_hook, "hook_miss")
			_let_go(false)
			return
		if target.driver:
			target.driver.express("shocked", 1.2)
		system._gloat(kart, target)
	_state = 1
	Sfx.at(_hook, "hook_catch", 0.0, 1.0, true)
	if not kart.remote:
		kart.give_boost(0.2)
	if system._log:
		print("HOOK %6.2f %s -> %s" % [system.race.race_time, ItemSystem._id(kart), ItemSystem._id(target) if _had_target else "road"])


func _reel(gone: bool) -> void:
	var to := _to() - kart.global_position
	to.y = 0.0
	var d := to.length()
	# Past them already (a boost while reeling): the rope mustn't trail behind.
	var passed := to.dot(ItemSystem._flat_forward(kart)) < -0.2 * d and (d < 12.0 or system.race.battle)
	if _had_target and not system.race.battle:
		passed = float(system.race.info[target].progress) < float(system.race.info[kart].progress)
	if gone or kart.spin_time > 0.0 or kart.hold_time > 0.0:
		_let_go(false)
		return
	if passed or (_t > LEAST and d < (4.0 if _had_target else 5.0)) or _t > (REEL_TIME if _had_target else ROAD_TIME):
		_let_go(true)
		return
	if not kart.remote:
		kart.boost_time = maxf(kart.boost_time, 0.12)
		kart.tow = TOW
	if _had_target and not target.remote:
		target.slow_mult = minf(target.slow_mult, HOLD_BACK) if target.slow_time > 0.0 else HOLD_BACK
		target.slow_time = maxf(target.slow_time, 0.1)


## Unhooked: `sling` you on past, or just let it whip back.
func _let_go(sling: bool) -> void:
	if _state == 2:
		return
	if system._log and _state == 1:
		print("UNHOOK %6.2f %s %s after %.1f s" % [system.race.race_time, ItemSystem._id(kart), "slung" if sling else "dropped", _t])
	_state = 2
	_t = 0.0
	if not kart.remote:
		kart.tow = 0.0
		if sling:
			kart.give_boost(SLING)
	if sling and kart.driver:
		kart.driver.express("happy", 1.2)


func _exit_tree() -> void:
	if is_instance_valid(kart) and not kart.remote:
		kart.tow = 0.0


func _process(_delta: float) -> void:
	if _lost():
		return
	var a := _from()
	var b := _to()
	var pts := _path(a, b)
	# How much of the rope is out, and how slack it is.
	var reach := 1.0
	var slack := 0.0
	if _state == 0:
		reach = clampf(_out / maxf(a.distance_to(b), 0.1), 0.02, 1.0)
		slack = 0.35
	elif _state == 2:
		reach = clampf(1.0 - _t / 0.2, 0.02, 1.0)
		slack = 0.6
	var drawn := PackedVector3Array()
	for i in LINKS + 1:
		var s := float(i) / LINKS
		var f := s * reach * LINKS
		var k := mini(int(f), LINKS - 1)
		var p := pts[k].lerp(pts[k + 1], f - k)
		# Loose rope snakes; a taut one just hums a little.
		p.y += sin(s * 14.0 + _t * 34.0) * (slack * 0.5 + 0.03) * sin(s * PI)
		drawn.append(p)
	for i in LINKS:
		var d := drawn[i + 1] - drawn[i]
		var l := d.length()
		_links[i].visible = l > 0.01
		if l > 0.01:
			_links[i].global_transform = Transform3D(ItemModels._along(d, Vector3.ZERO).basis * Basis.from_scale(Vector3(1.0, l, 1.0)), (drawn[i] + drawn[i + 1]) * 0.5)
	var tip := drawn[LINKS]
	var dir := tip - drawn[LINKS - 1]
	if dir.length() > 0.001 and absf(dir.normalized().y) < 0.98:
		_hook.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis.from_scale(Vector3.ONE * 1.5), tip)
	_hook.visible = _state != 2 or _t < 0.15
