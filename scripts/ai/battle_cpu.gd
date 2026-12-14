class_name BattleCPU
extends Node
## A CPU player for Battle.
## Kart Hockey: most of a team go after the pucks: they swing round behind
## one, lined up with a rival net, then drive through it (a shot); one per
## net of theirs hangs back in front of it and clears any puck that gets
## close.
## Hot Loot: go for the loot; holding it, run for open space away from
## rivals; a teammate has it, go after whoever's chasing them.
## Knockout: get an item, then hunt the nearest rival (weakest first).
## Picks up item boxes on the way and uses items on rivals nearby.

enum Role { ATTACK, DEFEND }

## Getting lined up: how far behind the puck to aim for, and how well lined
## up (cos of the angle) is enough to go for the shot.
const BEHIND := 4.5
const LINED_UP := 0.94
## A puck this close to your own net needs clearing.
const DANGER := 38.0
const STUCK_SPEED := 1.5
const STUCK_TIME := 0.7
const REVERSE_TIME := 0.9
const PROGRESS_EVERY := 2.0
## Further than this from the net, a CPU dribbles the puck (gentler pushes).
const DRIBBLE_FROM := 35.0

var difficulty := KartCPU.Difficulty.NORMAL
var role := Role.ATTACK

@onready var kart: Kart = get_parent()
var _race: Race
var _rules: BattleRules
var _hockey: KartHockey
## Defender: the net it minds.
var _guard := -1
var _flee_to := Vector3.INF
var _flee_t := 0.0
var _prey: Kart
var _prey_t := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _rev_steer := 0.0
var _hold := 0.0          # how long it's held its current item
var _noise := 0.0
var _noise_t := 0.0
var _rng := RandomNumberGenerator.new()
var _log := OS.get_cmdline_user_args().has("--cpulog")
var _log_t := 0.0
var _prog_t := 0.0
var _prog_pos := Vector3.ZERO
var _sitting := false   # (a defender parked in front of its net)
var _dribble := false
## The kart this CPU is going after (Knockout prey, the loot's holder...), if any.
var _aim_kart: Kart
var _nav: BattleNav
var _path := PackedVector3Array()
var _path_goal := Vector3.INF
var _path_t := 0.0
var _route_t := 0.0
var _route_to := Vector3.ZERO
var _no_hit: Array[RID] = []
# Test stats (--cpulog): kart bumps (new contacts), seconds touching a wall, seconds crawling.
var _bumps := 0
var _was_bumping := false
var _wall_t := 0.0
var _crawl_t := 0.0
var _stat_done := false
## --cpuwatch=<driver id>: that CPU prints what it's doing every few frames.
var _watch := false
var _watch_n := 0
var _mode := ""
var _last_pos := Vector3.ZERO
var _turning := false     # mid three-point turn (keep backing round till it's ahead)
var _touch := 9.0         # seconds since it last scraped something solid


func _ready() -> void:
	_rng.randomize()
	_race = kart.get_parent() as Race
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cpuwatch=") and kart.has_meta("def") and (kart.get_meta("def") as CharacterDef).id == a.trim_prefix("--cpuwatch="):
			_watch = true


func _physics_process(delta: float) -> void:
	if _race == null:
		return
	if _rules == null:
		_rules = _race.rules
		_hockey = _race.hockey
		if _rules == null:
			return
		if _hockey:
			# The team's last CPUs (never your kart on autopilot) mind the nets, one each.
			var mates := _hockey.members(_hockey.team(kart)).filter(func(o: Kart) -> bool: return not _race.is_local(o))
			var mine := _hockey.nets_of(_hockey.team(kart))
			var from_end := mates.size() - 1 - mates.find(kart)
			if not _race.is_local(kart) and from_end < mine.size() and mates.size() > mine.size():
				role = Role.DEFEND
				_guard = mine[from_end]
	if kart.rescue_time > 0.0:   # (knocked out / being put back)
		kart.throttle = 0.0
		kart.use_item = false
		return
	kart.drift_held = false
	if _log and _race.state == "racing":
		_stats(delta)
	elif _log and _race.state == "finished" and not _stat_done:
		_stat_done = true
		print("BSTAT %-11s bumps %3d  wall %5.1fs  crawl %5.1fs" % [kart.name.trim_prefix("Kart_"), _bumps, _wall_t, _crawl_t])
	if _race.state != "racing":
		kart.throttle = 0.0
		kart.steer = 0.0
		kart.use_item = false
		return
	# Easier CPUs aim a bit off, and wander.
	_noise_t -= delta
	if _noise_t <= 0.0:
		_noise_t = _rng.randf_range(0.6, 1.4)
		var spread: float = {KartCPU.Difficulty.EASY: 0.2, KartCPU.Difficulty.NORMAL: 0.07, KartCPU.Difficulty.HARD: 0.02}.get(difficulty, 0.15)
		_noise = _rng.randf_range(-spread, spread)
	# Stuck (on a wall, a net, another kart): back out for a moment.
	if _reverse > 0.0:
		_reverse -= delta
		if _watch and Engine.get_physics_frames() % 6 == 0:
			print("WATCH %6.2f %-14s spd %5.1f" % [_race.race_time, _mode, kart.speed])
		kart.throttle = -1.0
		kart.steer = _rev_steer
		kart.use_item = false
		return
	var real := _flat(kart.global_position - _last_pos).length() / maxf(delta, 0.001)
	_last_pos = kart.global_position
	var grinding := real < STUCK_SPEED * 2.0 or (_touch < 0.1 and real < 7.0)
	if grinding and kart.throttle > 0.3 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_stuck = 0.0
			_reverse = REVERSE_TIME
			_rev_steer = -signf(kart.steer) if absf(kart.steer) > 0.1 else (1.0 if _rng.randf() < 0.5 else -1.0)
			_mode = "REV-stuck"
			return
	else:
		_stuck = 0.0
	_touch += delta
	for i in kart.get_slide_collision_count():
		var c := kart.get_slide_collision(i)
		if not (c.get_collider() is Kart) and not (c.get_collider() is RigidBody3D) and absf(c.get_normal().y) < 0.6:
			_touch = 0.0
	var target := _plan()
	# Not getting any closer (scraping along something, wedged in a corner):
	# back out. Checked every couple of seconds against where it was.
	_prog_t += delta
	if _prog_t > PROGRESS_EVERY:
		var d := _flat((target[0] as Vector3) - kart.global_position).length()
		var moved := _flat(kart.global_position - _prog_pos).length()
		if d > 6.0 and moved < 6.0 and _touch < 0.6 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0 and not _sitting:
			_reverse = REVERSE_TIME
			_rev_steer = 1.0 if _rng.randf() < 0.5 else -1.0
			_mode = "REV-noprogress"
		_prog_t = 0.0
		_prog_pos = kart.global_position
	if _log:
		_log_t -= delta
		if _log_t <= 0.0:
			_log_t = 3.0
			var tl := _race.track.to_local(target[0] as Vector3)
			var ml := _race.track.to_local(kart.global_position)
			print("BCPU %6.1f %-11s %s me(%4d,%4d) -> (%4d,%4d) %s spd %4.1f" % [_race.race_time, kart.name.trim_prefix("Kart_"), "D" if role == Role.DEFEND else "A",
				ml.x, ml.z, tl.x, tl.z, "SHOT" if target[1] else "    ", kart.speed])
	_drive_to(target[0] as Vector3, bool(target[1]))
	_items(delta, bool(target[1]))
	if _watch:
		_watch_n += 1
		if _watch_n % 6 == 0:
			var ml := _race.track.to_local(kart.global_position)
			var tl := _race.track.to_local(target[0] as Vector3)
			var rl := _race.track.to_local(_route_to)
			print("WATCH %6.2f %-14s me(%5.1f,%5.1f) goal(%5.1f,%5.1f) route(%5.1f,%5.1f)%s spd %5.1f thr %4.1f str %4.1f item %s%s" % [_race.race_time, _mode, ml.x, ml.z, tl.x, tl.z, rl.x, rl.z, "P" if not _path.is_empty() else " ", kart.speed, kart.throttle, kart.steer, kart.item, "  WALL" if _touch < 0.05 else ""])


## Where to go now: [world point, is it a shot (drive through hard)].
func _plan() -> Array:
	_aim_kart = null
	if _rules is HotLoot:
		return _plan_loot(_rules as HotLoot)
	if _rules is Knockout:
		return _plan_fight(_rules as Knockout)
	var me := kart.global_position
	var my_team := _hockey.team(kart)
	var own := _race.track.to_global(_hockey.nets.mouth(_guard if _guard >= 0 else _nearest_own_net(me), 0.0))
	_sitting = false
	# Defender: clear anything near our net, otherwise wait in front of it.
	if role == Role.DEFEND:
		var danger: HockeyPuck = null
		var dd := DANGER
		for pk in _hockey.pucks:
			if pk.visible and _flat(pk.global_position - own).length() < dd:
				dd = _flat(pk.global_position - own).length()
				danger = pk
		if danger:
			return _attack(danger, own)
		var post := _race.track.to_global(_hockey.nets.mouth(_guard, 9.0))
		if _flat(post - me).length() < 5.0:
			_sitting = true   # (there: sit and watch)
			return [me, false]
		return [post, false]
	# Attackers: an item box first if empty-handed and one's handy.
	if kart.item == "" and kart.item_roll <= 0.0:
		var box := _race.items.box_ahead(kart, 22.0)
		if box:
			return [box.global_position, false]
	# The best puck: close to me, and not one a teammate is nearer to.
	var best: HockeyPuck = null
	var bs := INF
	for pk in _hockey.pucks:
		if not pk.visible:
			continue
		var d := _flat(pk.global_position - me).length()
		for o in _hockey.members(my_team):
			if o != kart and _flat(pk.global_position - o.global_position).length() < d - 8.0:
				d += 30.0
				break
		if d < bs:
			bs = d
			best = pk
	if best == null:
		return [_race.track.to_global(Vector3.ZERO), false]
	# Already a scrum on it: don't pile in. Arm up, or wait a little way off
	# on our side of it for it to squirt out.
	if _closer_than(best.global_position, null) >= 3 and bs > 12.0:
		if kart.item == "" and kart.item_roll <= 0.0:
			var box := _nearest_box(45.0)
			if box:
				return [box.global_position, false]
		var back := _flat(own - best.global_position).normalized()
		var side := back.cross(Vector3.UP) * (1.0 if kart.get_instance_id() % 2 == 0 else -1.0)
		return [best.global_position + back * 13.0 + side * 7.0, false]
	return _attack(best, own)


## Line up behind `pk` towards the nearest rival net, then go through it.
func _attack(pk: HockeyPuck, own_net: Vector3) -> Array:
	var me := kart.global_position
	var pp := pk.global_position
	var my_team := _hockey.team(kart)
	var goal := Vector3.INF
	var gd := INF
	for i in _hockey.nets.size():
		if _hockey.net_team(i) == my_team:
			continue
		var m := _race.track.to_global(_hockey.nets.mouth(i, -1.5))
		var d := _flat(m - pp).length()
		if d < gd:
			gd = d
			goal = m
	var aim := _flat(goal - pp).normalized().rotated(Vector3.UP, _noise)
	own_net = _race.track.to_global(_hockey.nets.mouth(_nearest_own_net(pp), 0.0))
	# Right by our own net: just get it out of there, away from the net.
	if _flat(pp - own_net).length() < 16.0:
		aim = _flat(pp - own_net).normalized()
	# Behind or beside a net: drag it out sideways and round the front.
	var t := _hockey.track
	var lp := t.to_local(pp)
	for i in _hockey.nets.size():
		var q := _hockey.nets.xforms[i].affine_inverse() * lp
		if q.z < 1.0 and q.z > -ArenaNets.DEPTH - 7.0 and absf(q.x) < ArenaNets.MOUTH * 0.5 + 5.0:
			var s := signf(q.x) if absf(q.x) > 0.2 else 1.0
			aim = _flat(t.global_transform.basis * (_hockey.nets.xforms[i].basis.x * s + _hockey.nets.xforms[i].basis.z * 0.5)).normalized()
			break
	# Can't get behind it that way (the boards, a wall, a net): try other
	# angles; failing that, just drive into it.
	if _blocked(pp, -aim, BEHIND + 1.5):
		var found := false
		for turn: float in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
			var a := aim.rotated(Vector3.UP, turn)
			if not _blocked(pp, -a, BEHIND + 1.5):
				aim = a
				found = true
				break
		if not found:
			return [pp, true]
	var to_puck := _flat(pp - me)
	var lined := to_puck.normalized().dot(aim)
	if lined > LINED_UP and to_puck.length() < 30.0:
		_dribble = gd > DRIBBLE_FROM   # (far out: nudge it along rather than blast it)
		return [pp + aim * 1.5, true]
	# Come in along the shot line: aim for a point behind the puck that slides
	# in towards it as we close (so we arrive pointing the right way).
	var behind := pp - aim * clampf(to_puck.length() * 0.6, BEHIND, 16.0)
	# The puck's in the way of getting behind it: go round, wide.
	var to_behind := _flat(behind - me)
	if to_puck.length() < to_behind.length() and to_puck.normalized().dot(to_behind.normalized()) > 0.6:
		var side := aim.cross(Vector3.UP).normalized()
		if side.dot(to_puck) > 0.0:
			side = -side
		behind += side * (HockeyPuck.RADIUS + 4.5)
	# Lead a moving puck a little.
	behind += _flat(pk.linear_velocity) * clampf(to_behind.length() / 30.0, 0.0, 0.6)
	return [behind, false]


## Our net nearest `p` (Kart Hockey).
func _nearest_own_net(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in _hockey.nets_of(_hockey.team(kart)):
		var d := _flat(_race.track.to_global(_hockey.nets.mouth(i, 0.0)) - p).length()
		if d < bd:
			bd = d
			best = i
	return best


## Hot Loot.
func _plan_loot(r: HotLoot) -> Array:
	var me := kart.global_position
	var h := r.holder
	if h == kart:
		return [_flee_point(), false]
	if h and _race.same_team(h, kart):
		# A teammate has it: go after the rival closest to them.
		var chaser := _nearest_rival(h.global_position)
		if chaser:
			_aim_kart = chaser
			return [chaser.global_position + _flat(chaser.velocity) * 0.3, true]
		return [h.global_position, false]
	if h:
		# A rival has it: chase them down (and hit them with something).
		# Empty-handed, or with three closer already on it: arm up first
		# rather than join the pile.
		var crowd := _closer_than(h.global_position, h) >= 3
		if (kart.item == "" and kart.item_roll <= 0.0) or crowd:
			var box := _nearest_box(60.0) if kart.item == "" else null
			if box:
				return [box.global_position, false]
			if crowd:
				return [_flank(h), false]
		_aim_kart = h
		var lead := clampf(_flat(h.global_position - me).length() / 40.0, 0.0, 0.8)
		return [h.global_position + _flat(h.velocity) * lead, true]
	# Loose: go and get it.
	var lp := r.loose_pos
	var far := _closer_than(lp, null) >= 2
	if kart.item == "" and kart.item_roll <= 0.0 and (far or _flat(lp - me).length() > 30.0):
		var box := _nearest_box(50.0)
		if box:
			return [box.global_position, false]
	if far:
		return [lp + _flat(me - lp).normalized() * 12.0, false]   # (close by, ready to pounce)
	return [lp, true]


## How many other karts (not `but`, not knocked out) are nearer `p` than this one.
func _closer_than(p: Vector3, but: Kart) -> int:
	var mine := _flat(p - kart.global_position).length()
	var n := 0
	for o in _race.karts:
		if o == kart or o == but or o.rescue_time > 0.0:
			continue
		if _flat(p - o.global_position).length() < mine:
			n += 1
	return n


## A spot off to one side of `h`, a throw away, to cut it off from there.
func _flank(h: Kart) -> Vector3:
	var to := _flat(kart.global_position - h.global_position)
	var side := to.normalized().cross(Vector3.UP) * (1.0 if kart.get_instance_id() % 2 == 0 else -1.0)
	return h.global_position + to.normalized() * 14.0 + side * 10.0


## Holding the loot: somewhere open, away from every rival. Picked from the
## arena's spawn and item spots, now and then (or when it gets there).
func _flee_point() -> Vector3:
	_flee_t -= get_physics_process_delta_time()
	var me := kart.global_position
	if _flee_to != Vector3.INF and _flee_t > 0.0 and _flat(_flee_to - me).length() > 8.0:
		return _flee_to
	_flee_t = 1.5
	var spots: Array[Vector3] = []
	var t := _race.track
	if t.has_method("item_spots"):
		for p: Vector3 in t.call("item_spots"):
			spots.append(t.to_global(p))
	for s in 12:
		var sides := maxi(_rules.sides, 1)
		spots.append((t.global_transform * (t.call("battle_spawn", s % sides, floori(s / float(sides)), _rules.teams) as Transform3D)).origin)
	var best := me
	var bs := -INF
	for p in spots:
		var d_me := _flat(p - me).length()
		if d_me < 10.0:
			continue
		var safe := INF
		for o in _race.karts:
			if o != kart and not _race.same_team(o, kart) and o.rescue_time <= 0.0:
				safe = minf(safe, _flat(p - o.global_position).length())
		# Don't run through them to get there: rivals near the way count too.
		var dir := _flat(p - me).normalized()
		for o in _race.karts:
			if o != kart and not _race.same_team(o, kart):
				var to := _flat(o.global_position - me)
				if to.dot(dir) > 0.0 and to.length() < d_me and absf(to.dot(dir.cross(Vector3.UP))) < 8.0:
					safe -= 25.0
		var s2 := safe - d_me * 0.25
		if s2 > bs:
			bs = s2
			best = p
	_flee_to = best
	return best


## Knockout: arm up, then hunt.
func _plan_fight(r: Knockout) -> Array:
	var me := kart.global_position
	if kart.item == "" and kart.item_roll <= 0.0:
		var box := _nearest_box(70.0)
		if box:
			return [box.global_position, false]
	# Pick a target now and then: near, weak, and not just respawned.
	_prey_t -= get_physics_process_delta_time()
	if _prey == null or _prey_t <= 0.0 or _prey.rescue_time > 0.0:
		_prey_t = 2.0
		_prey = null
		var bs := INF
		for o in _race.karts:
			if o == kart or _race.same_team(o, kart) or o.rescue_time > 0.0:
				continue
			var s := _flat(o.global_position - me).length() + float(r.hearts.get(o, 3)) * 8.0
			if r._spawn.has(o):
				s += 40.0
			if s < bs:
				bs = s
				_prey = o
	if _prey == null:
		return [_race.track.to_global(Vector3.ZERO), false]
	_aim_kart = _prey
	var lead := clampf(_flat(_prey.global_position - me).length() / 40.0, 0.0, 0.7)
	return [_prey.global_position + _flat(_prey.velocity) * lead, true]


## The nearest box not taken, within `reach`.
func _nearest_box(reach: float) -> ItemBox:
	var best: ItemBox = null
	var bd := reach
	for b in _race.items.boxes:
		if b.taken:
			continue
		var d := _flat(b.global_position - kart.global_position).length()
		if d < bd:
			bd = d
			best = b
	return best


## The rival kart nearest `p` (not knocked out).
func _nearest_rival(p: Vector3) -> Kart:
	var best: Kart = null
	var bd := INF
	for o in _race.karts:
		if o == kart or _race.same_team(o, kart) or o.rescue_time > 0.0:
			continue
		var d := _flat(o.global_position - p).length()
		if d < bd:
			bd = d
			best = o
	return best


func _drive_to(goal: Vector3, shot: bool) -> void:
	var fwd := _flat(-kart.global_basis.z).normalized()
	var p := _route(goal)
	_mode = "DRV"
	var to := _flat(p - kart.global_position)
	var dist := to.length()
	if _sitting or dist < 0.5:
		kart.throttle = -0.5 if kart.speed > 1.0 else 0.0   # (brake to a stop)
		kart.steer = 0.0
		return
	var ang := fwd.signed_angle_to(to / dist, Vector3.UP)   # + = target to the left
	var steer := clampf(-ang * 2.4, -1.0, 1.0)
	# Close, and behind us: too tight to turn round forwards. Back round,
	# but only from a crawl (at speed, a full-lock turn forwards is quicker
	# than stamping on the brakes), and keep at it till the goal's ahead.
	if _turning and (absf(ang) < 1.1 or dist > 14.0):
		_turning = false
	if not _turning and absf(ang) > 2.2 and dist < 9.0 and absf(kart.speed) < 6.0:
		_turning = true
	if _turning:
		kart.throttle = -0.9
		_mode = "3PT"
		kart.steer = clampf(ang * 2.4, -1.0, 1.0)
		return
	if absf(ang) > 1.6 and kart.speed > 6.0 and not shot:
		kart.steer = -signf(ang)
		kart.throttle = 0.35
		_mode = "SWING"
		return
	# Something solid dead ahead (boards, a wall, a net): steer off it.
	var space := kart.get_world_3d().direct_space_state
	var from := kart.global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * minf(8.0, dist))
	q.exclude = [kart.get_rid()]
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and not (hit.collider is Kart):
		var n: Vector3 = hit.normal
		var away := signf(fwd.cross(n).y)
		steer = clampf(steer - away * 0.8, -1.0, 1.0)
	# Other karts in the way: go round them (not into them), unless it's
	# the one we're after and we mean to get close.
	var slow := 1.0
	for o in _race.karts:
		if o == kart or o.rescue_time > 0.0:
			continue
		# Where it'll be next to us in a moment (so karts coming at us count).
		var d := _flat(o.global_position - kart.global_position + (o.velocity - kart.velocity) * 0.35)
		if _flat(o.global_position - kart.global_position).length() > 16.0:
			continue
		var dl := d.length()
		if dl > 9.0 or dl < 0.1:
			continue
		var ahead := d.dot(fwd) / dl
		if ahead < 0.55:
			continue
		if o == _aim_kart and (_close_item() or dl > 7.0):
			continue
		var lat := d.dot(fwd.cross(Vector3.UP))   # + = it's on our right
		steer = clampf(steer + (-1.0 if lat > 0.0 else 1.0) * 0.9 * (1.0 - dl / 9.0) * ahead, -1.0, 1.0)
		if dl < 4.0 and ahead > 0.85:
			slow = minf(slow, 0.5)
	kart.steer = steer
	var pace: float = {KartCPU.Difficulty.EASY: 0.85, KartCPU.Difficulty.NORMAL: 0.94, KartCPU.Difficulty.HARD: 1.0}.get(difficulty, 0.94)
	var t := pace
	if absf(ang) > 1.7 and dist < 12.0 and not shot:
		t = 0.45   # (tight turn round: slow right down)
	elif absf(ang) > 1.0 and dist < 6.0:
		t = 0.6
	if shot and _dribble:
		t = minf(t, 0.7)
	if role == Role.DEFEND and not shot and dist < 6.0:
		t = minf(t, 0.4)
	# Closing on the kart we're after, with something to throw: hang back
	# and line up rather than ram it.
	if _aim_kart and not _close_item() and _flat(_aim_kart.global_position - kart.global_position).length() < 7.0:
		t = minf(t, 0.55)
	kart.throttle = t * slow


## Use what it's holding: attacks on a rival in front, a blast on one
## close by, a boost when lined up for a shot; anything else after a while.
func _items(delta: float, shot: bool) -> void:
	# Items go off on the press: a tap, then let go (held down, nothing
	# happens again).
	var was := kart.use_item
	kart.use_item = false
	if was:
		return
	if kart.item_active == "star_pieces":
		# Keep throwing while someone's lined up (and not faster than a hand would).
		_hold += delta
		if _hold > 0.3 and (_lined_up(32.0) or _hold > 3.5):
			kart.use_item = true
			_hold = 0.0
		return
	if kart.item == "" or kart.item_roll > 0.0:
		_hold = 0.0
		return
	_hold += delta
	var id := kart.item
	var fwd := _flat(-kart.global_basis.z).normalized()
	var front := INF
	var near := INF
	var behind := INF
	for o in _race.karts:
		if o == kart or _race.same_team(o, kart):
			continue
		var to := _flat(o.global_position - kart.global_position)
		var d := to.length()
		near = minf(near, d)
		if d > 0.1 and to.normalized().dot(fwd) > 0.85:
			front = minf(front, d)
		if d > 0.1 and to.normalized().dot(fwd) < -0.7:
			behind = minf(behind, d)
	var go := false
	match id:
		"spikeball", "paper_plane", "sprout_swarm", "star_pieces", "grappling_hook":
			go = front < 32.0
		"chain_lightning":
			go = front < 40.0 or near < 18.0
		"shockwave", "captains_whistle":
			go = near < 11.0
		"emergency_beverage", "beat_boost", "double_or_nothing":
			go = shot
		"bag_of_chips", "plant_bait":
			go = behind < 16.0
		"aero_bubble":
			go = true
		_:
			go = _hold > 1.5
	# Holding the loot: boost away when they're close.
	if _rules is HotLoot and (_rules as HotLoot).holder == kart and id in ["emergency_beverage", "beat_boost", "double_or_nothing"]:
		go = near < 30.0
	if _hold > 9.0:
		go = true
	if go and _rng.randf() < (0.35 if difficulty == KartCPU.Difficulty.EASY else 1.0):
		kart.use_item = true
		_hold = 0.0
		if _log:
			print("BCPU %s uses %s" % [kart.name, id])


## A rival just about dead ahead, within `reach`.
func _lined_up(reach: float) -> bool:
	var fwd := _flat(-kart.global_basis.z).normalized()
	for o in _race.karts:
		if o == kart or _race.same_team(o, kart) or o.spin_time > 0.0:
			continue
		var to := _flat(o.global_position - kart.global_position)
		var d := to.length()
		if d > 1.0 and d < reach and fwd.angle_to(to / d) < clampf(1.8 / d, 0.06, 0.5):
			return true
	return false


## Something solid within `reach` of `from` going `dir` (karts don't count).
func _blocked(from: Vector3, dir: Vector3, reach: float) -> bool:
	var a := from + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(a, a + dir * reach)
	q.collision_mask = 1
	var hit := kart.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and not (hit.collider is Kart)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Holding something you use up close (a blast round you), not something you throw.
func _close_item() -> bool:
	return kart.item in ["shockwave", "captains_whistle"]


## Where to steer to get to `goal`: straight there if nothing's in the way,
## else the furthest point along a path round things that's in plain view.
func _route(goal: Vector3) -> Vector3:
	var dt := get_physics_process_delta_time()
	if _nav == null:
		_nav = BattleNav.for_race(_race)
		for o in _race.karts:
			_no_hit.append(o.get_rid())
	_route_t -= dt
	_path_t -= dt
	if _route_t > 0.0 and _path_goal.distance_to(goal) < 3.0:
		return _route_to if not _path.is_empty() else goal
	_route_t = 0.12
	var me := kart.global_position
	if _clear(me, goal):
		_path = PackedVector3Array()
		_path_goal = goal
		return goal
	if _path.is_empty() or _path_t <= 0.0 or _path_goal.distance_to(goal) > 4.0:
		_path = _nav.path(me, goal)
		_path_goal = goal
		_path_t = 0.5
	if _path.size() < 2:
		return goal
	# Drop the points we've passed, then look as far along as we can see.
	var nearest := 0
	var nd := INF
	for i in _path.size():
		var d := _flat(_path[i] - me).length()
		if d < nd:
			nd = d
			nearest = i
	var pick := mini(nearest + 1, _path.size() - 1)
	for i in range(nearest + 1, _path.size()):
		var d := _flat(_path[i] - me).length()
		if d > 18.0:
			break
		if _clear(me, _path[i]):
			pick = i
	_route_to = _path[pick]
	_route_to.y = me.y
	return _route_to


## Nothing solid between `a` and `b` for a kart's width (other karts don't count).
func _clear(a: Vector3, b: Vector3) -> bool:
	var dir := _flat(b - a)
	if dir.length() < 0.5:
		return true
	var side := dir.normalized().cross(Vector3.UP) * 1.25   # (a kart and a bit: corners clipped at 0.9)
	var space := kart.get_world_3d().direct_space_state
	for s: float in [-1.0, 1.0]:
		var from := a + Vector3.UP * 1.0 + side * s
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(b.x, from.y, b.z) + side * s)
		q.collision_mask = 1
		q.exclude = _no_hit
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.5:   # (a ramp you can drive up is clear)
			return false
	return true


func _stats(delta: float) -> void:
	var bumping := false
	var walled := false
	for i in kart.get_slide_collision_count():
		var c := kart.get_slide_collision(i)
		if c.get_collider() is Kart:
			bumping = true
		elif absf(c.get_normal().y) < 0.6 and not (c.get_collider() is RigidBody3D):
			walled = true
	if bumping and not _was_bumping:
		_bumps += 1
	_was_bumping = bumping
	if walled:
		_wall_t += delta
	if absf(kart.speed) < 2.0 and kart.rescue_time <= 0.0 and not _sitting:
		_crawl_t += delta
