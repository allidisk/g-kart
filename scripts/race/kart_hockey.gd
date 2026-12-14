class_name KartHockey
extends BattleRules
## Kart Hockey (Battle mode, on the rink arena): a net in each corner. Four
## teams of three get a net each; two teams of six get the two nets at their
## end. Drive into a puck to shove it (it takes your speed), knock it with
## items, and get it into a rival's net. A goal counts for the team of
## whoever touched the puck last (an own goal counts for nobody). Most goals
## at the buzzer wins; a tie at the top goes to overtime, where the next goal
## that puts one team in front wins.

const PUCKS := 3
## Seconds before a scored puck is dropped again.
const REDROP := 2.5
## Kart body as a capsule (half length along the kart, radius), for touching pucks.
const KART_HALF := 0.9
const KART_R := 0.95
## A shove sends the puck off at the kart's speed times this, plus a bit.
const SHOT_MULT := 1.3
const SHOT_ADD := 3.0
## Share of a nose shot's direction taken from where the kart points.
const AIM_ASSIST := 0.75

signal scored(team: int, net: int, by: Kart)

var track: Track
## The arena's nets.
var nets: ArenaNets
var pucks: Array[HockeyPuck] = []
var _drops: Array = []    # [seconds left, puck]
var _hit_sound := {}      # HockeyPuck -> seconds before it clacks again
## Online guests: each puck's last word from the host [position, velocity, on the ice, age].
var _net_puck: Array = []
var _net_frame := 0


func title() -> String:
	return "Kart Hockey"


func unit() -> String:
	return "goals"


func overtime_text() -> String:
	return "Next goal wins"


## Which team net `i` belongs to (two teams: each has the nets at its end).
func net_team(i: int) -> int:
	return i if sides >= 4 else i % 2


## Team `t`'s nets.
func nets_of(t: int) -> Array[int]:
	var out: Array[int] = []
	for i in nets.size():
		if net_team(i) == t:
			out.append(i)
	return out


func _start() -> void:
	track = race.track
	nets = track.get("arena_nets")
	for i in nets.size():
		nets.paint(i, side_colors[net_team(i)])
	var spots: Array = track.call("puck_spots") if track.has_method("puck_spots") else [Vector2.ZERO, Vector2(-23, -21), Vector2(22, 22)]
	for i in PUCKS:
		var pk := HockeyPuck.new()
		pk.name = "Puck%d" % i
		if track.has_method("puck_ground"):   # (a non-flat arena: it rides its ramps)
			pk.ground = Callable(track, "puck_ground")
			for b: Node in track.call("puck_ignore"):
				pk.add_collision_exception_with(b)
		add_child(pk)
		var s: Vector2 = spots[i % spots.size()]
		pk.global_position = track.to_global(Vector3(s.x, HockeyPuck.RIDE_Y, s.y))
		for k in race.karts:
			pk.add_collision_exception_with(k)
		for stop in nets.kart_stops:
			pk.add_collision_exception_with(stop)
		if not auth:   # (online guests: the host's pucks, shown where it says)
			pk.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			pk.freeze = true
		pucks.append(pk)
		_net_puck.append([pk.global_position, Vector3.ZERO, true, 0.0])


func _physics_process(delta: float) -> void:
	for pk: HockeyPuck in _hit_sound.keys():
		_hit_sound[pk] = float(_hit_sound[pk]) - delta
	if race.online:
		if auth:
			_net_frame += 1
			if _net_frame % 2 == 0 and not race.waiting:
				var out: Array = []
				for pk in pucks:
					out.append([pk.global_position, pk.linear_velocity, pk.visible])
				Online.send(0, &"pucks", out, false)
		else:
			_net_follow(delta)
	super(delta)


# --- Online ----------------------------------------------------------------------------

func _net_start() -> void:
	if auth:
		return
	_net_on(&"pucks", func(_from: int, d: Array) -> void:
		for i in mini(d.size(), _net_puck.size()):
			var e: Array = d[i]
			var was: Array = _net_puck[i]
			# A sharp change of speed: it's been hit (the clack, here too).
			if (e[1] as Vector3).distance_to(was[1] as Vector3) > 8.0 and bool(e[2]):
				Sfx.at(pucks[i], "puck_hit")
			_net_puck[i] = [e[0], e[1], e[2], 0.0])
	_net_on(&"goal", func(_from: int, d: Array) -> void:
		var i := int(d[0])
		if i >= 0 and i < pucks.size() and race.state != "finished":
			_goal(pucks[i], int(d[1]), kart_at(int(d[2]))))


## Guests: each puck glides to where the host last said (a little ahead, by its speed).
func _net_follow(delta: float) -> void:
	for i in pucks.size():
		var pk := pucks[i]
		var e: Array = _net_puck[i]
		e[3] = float(e[3]) + delta
		var on := bool(e[2])
		var want: Vector3 = (e[0] as Vector3) + (e[1] as Vector3) * minf(float(e[3]), 0.2)
		if on != pk.visible or pk.global_position.distance_to(want) > 6.0:
			pk.global_position = want   # (back on at a faceoff: no sliding there)
		else:
			pk.global_position = pk.global_position.lerp(want, minf(delta * 18.0, 1.0))
		pk.visible = on


func _tick(delta: float) -> void:
	if not auth:
		return   # (online guests: the host does the pucks and goals)
	_kart_contacts()
	_check_goals()
	_escaped()
	for d: Array in _drops.duplicate():
		d[0] = float(d[0]) - delta
		if float(d[0]) <= 0.0:
			_drops.erase(d)
			_faceoff(d[1] as HockeyPuck)


# --- Karts and pucks ---------------------------------------------------------------

func _kart_contacts() -> void:
	for pk in pucks:
		if not pk.visible:
			continue
		var pp := pk.global_position
		var pv := pk.linear_velocity
		for k in race.karts:
			if k.rescue_time > 0.0 or absf(k.global_position.y - pp.y) > 2.5:
				continue
			# Nearest point on the kart's spine to the puck.
			var fwd := -k.global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var kp := k.global_position
			kp.y = pp.y
			var along := clampf((pp - kp).dot(fwd), -KART_HALF, KART_HALF)
			var near := kp + fwd * along
			var d := pp - near
			d.y = 0.0
			var dist := d.length()
			var reach := HockeyPuck.RADIUS + KART_R
			if dist >= reach:
				continue
			var n := d / dist if dist > 0.01 else fwd
			var sep := n   # (pushed out of the kart this way)
			# Off the nose: it goes where the kart points (mostly), so you can aim.
			if along > KART_HALF * 0.6 and n.dot(fwd) > 0.3:
				n = (n * (1.0 - AIM_ASSIST) + fwd * AIM_ASSIST).normalized()
			var kv := k.velocity
			kv.y = 0.0
			var push := kv.dot(n)
			var now := pv.dot(n)
			var out := maxf(now, push * SHOT_MULT + SHOT_ADD)
			# Keep the sideways part of the puck's own slide, plus a little of the kart's.
			var side := (pv - n * now) * 0.35 + (kv - n * push) * 0.15
			pk.shove(n * out + side, sep * (reach - dist))
			pv = n * out + side
			if _log and push > 8.0:
				_count_shot(k, pp, pv)
			if push > 1.0 or pk.last_touch == null:
				pk.last_touch = k
			if out > 8.0 and float(_hit_sound.get(pk, 0.0)) <= 0.0:
				_hit_sound[pk] = 0.25
				Sfx.at(pk, "puck_hit", 0.0 if out < 20.0 else 3.0)


## Items: knock every puck within `radius` of `p` away from it.
func knock(p: Vector3, radius: float, speed: float) -> void:
	if not auth:
		return   # (online: the same item's running on the host, and knocks its pucks)
	for pk in pucks:
		if not pk.visible:
			continue
		var away := pk.global_position - p
		away.y = 0.0
		var d := away.length()
		if d < radius + HockeyPuck.RADIUS:
			var dir := away / d if d > 0.01 else Vector3.FORWARD
			var v := pk.linear_velocity
			if v.dot(dir) < speed * 0.6:
				pk.shove(v * 0.3 + dir * speed * (1.0 - 0.4 * d / (radius + HockeyPuck.RADIUS)))
				Sfx.at(pk, "puck_hit")


# --- Goals -------------------------------------------------------------------------

func _check_goals() -> void:
	for pk in pucks:
		if not pk.visible:
			continue
		var lp := track.to_local(pk.global_position)
		for net in nets.size():
			if nets.in_net(net, lp):
				_goal(pk, net)
				break


func _goal(pk: HockeyPuck, net: int, scorer: Kart = null) -> void:
	var by := pk.last_touch if auth else scorer
	if auth and race.online:
		Online.send(0, &"goal", [pucks.find(pk), net, idx(by)])
	var t := team(by) if by else -1
	var nt := net_team(net)
	var own := t == nt or t < 0
	if not own:
		award(by, 1.0)
	pk.visible = false
	if auth:
		pk.process_mode = Node.PROCESS_MODE_DISABLED
		pk.global_position = track.to_global(Vector3(0, -20, 0))
		_drops.append([REDROP, pk])
	else:
		_net_puck[pucks.find(pk)][2] = false
	Sfx.ui("goal")
	race.call("_cheer", 1.0)
	var who := name_of(by)
	if race.hud:
		if own:
			race.hud.call("_show_callout", "OWN GOAL!", side_colors[nt], 150, 2.0, "%s net" % side_names[nt])
		else:
			race.hud.call("_show_callout", "GOAL!", side_colors[t], 190, 2.0, "%s for %s" % [who, side_names[t]])
	if by and not own:
		by.voice.say("attack")
		if by.driver:
			by.driver.gloat()
			by.driver.express("happy", 2.0)
		for k in members(nt):
			if k.driver:
				k.driver.express("sad", 1.5)
	if _log:
		print("GOAL %6.2f %-8s into %-6s by %s  %s" % [race.race_time, side_names[t] if t >= 0 else "-", side_names[nt], who, score_text()])
	scored.emit(t, net, by)


## A puck goes back on: at centre ice, or the nearest free faceoff dot.
func _faceoff(pk: HockeyPuck) -> void:
	var spots: Array = track.call("faceoff_spots") if track.has_method("faceoff_spots") else [Vector2.ZERO, Vector2(-23, -21), Vector2(22, 22), Vector2(-23, 22), Vector2(22, -21)]
	var at: Vector2 = spots[0]
	for s: Vector2 in spots:
		var clear := true
		for k in race.karts:
			var lp := track.to_local(k.global_position)
			if Vector2(lp.x, lp.z).distance_to(s) < 4.0:
				clear = false
		for o in pucks:
			if o != pk and o.visible:
				var lo := track.to_local(o.global_position)
				if Vector2(lo.x, lo.z).distance_to(s) < 4.0:
					clear = false
		if clear:
			at = s
			break
	pk.process_mode = Node.PROCESS_MODE_INHERIT
	pk.visible = true
	pk.last_touch = null
	pk.teleport(track.to_global(Vector3(at.x, 0, at.y)), Vector3.ZERO)


func _end_log() -> String:
	return "  (%s)" % shot_stats()


# --- Test stats (--racelog) ------------------------------------------------------------

var _shots := 0
var _on_target := 0


## A real hit on a puck: would it reach a rival's mouth in a straight line?
func _count_shot(k: Kart, p: Vector3, v: Vector3) -> void:
	_shots += 1
	var lp := track.to_local(p)
	var lv := track.global_transform.basis.inverse() * v
	for i in nets.size():
		if net_team(i) == team(k):
			continue
		var n := nets.xforms[i]
		var q := n.affine_inverse() * lp
		var qv := n.basis.inverse() * lv
		if q.z > 0.0 and qv.z < -0.1:
			var t := -q.z / qv.z
			var x := q.x + qv.x * t
			if absf(x) < ArenaNets.MOUTH * 0.5 and t * qv.length() < 70.0:
				_on_target += 1
				return


func shot_stats() -> String:
	return "shots %d, on target %d" % [_shots, _on_target]


## A puck that has somehow got out past the walls (squeezed through a gap,
## shoved through a net's back) goes straight back on at a faceoff spot.
func _escaped() -> void:
	if not track.has_method("wall_outlines"):
		return
	var all: Array = track.call("wall_outlines")
	if all.is_empty():
		return
	var outline: PackedVector2Array = all[0]
	for pk in pucks:
		if not pk.visible:
			continue
		var lp := track.to_local(pk.global_position)
		if not Geometry2D.is_point_in_polygon(Vector2(lp.x, lp.z), outline):
			if _log:
				print("PUCKOUT %s at (%.0f, %.0f)" % [pk.name, lp.x, lp.z])
			_faceoff(pk)
