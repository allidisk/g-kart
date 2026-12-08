class_name HotLoot
extends BattleRules
## Hot Loot (Battle mode, Project Echo's museum): one stolen exhibit. Drive
## into it to grab it; every second you hold it counts for you (and your
## team). It's heavy: the holder is a bit slower. Get hit by an item and you drop it: it pops out of your kart and
## anyone can grab it. Most seconds at the buzzer wins.

## Grab reach (flat) and how high above the floor it floats when loose.
const GRAB_R := 2.8
const FLOAT_Y := 1.3
## Over the holder's kart (above the side marker).
const HELD_Y := 4.6
## A dropped loot flies out this fast, hops, then slides to a stop.
const DROP_SPEED := 11.0
const DROP_HOP := 7.0
const GRAVITY := 22.0
const SLIDE_DAMP := 2.6
## The kart that dropped it can't grab it back for this long; nobody can for the first bit.
const DROPPER_LOCK := 1.6
const ALL_LOCK := 0.35
## The holder's top speed (it's heavy): so the others can catch up.
const HOLD_SLOW := 0.88

var holder: Kart
## What it is in this arena ("the remote"), for the HUD and call-outs.
var prize := "the loot"
var loot: Node3D
## Loose: where it is and how it's moving (world).
var loose_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _flying := false
var _lock := {}          # Kart -> seconds before it can grab
var _all_lock := 0.0
var _t := 0.0
var _beam: MeshInstance3D
var _floor_y := 0.0
var _grabs := 0
## Online: counts the host's changes of holder (grab, drop, reset), so a
## guest can tell an old update from a new one.
var _seq := 0
var _drops := 0


func title() -> String:
	return str(race.track.call("loot_title")) if race.track.has_method("loot_title") else "Hot Loot"


func unit() -> String:
	return "seconds"


func overtime_text() -> String:
	return "Grab %s to win" % prize


func _start() -> void:
	loot = race.track.call("loot_model") if race.track.has_method("loot_model") else LootModel.make()
	if race.track.has_method("loot_name"):
		prize = str(race.track.call("loot_name"))
	loot.name = "Loot"
	add_child(loot)
	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.7
	cyl.bottom_radius = 0.7
	cyl.height = 40.0
	_beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.85, 0.25, 0.22)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	var spot: Vector3 = race.track.call("loot_spot") if race.track.has_method("loot_spot") else Vector3.ZERO
	_floor_y = race.track.to_global(spot).y
	_place_loose(race.track.to_global(spot))


func _place_loose(p: Vector3) -> void:
	holder = null
	loose_pos = p
	loose_pos.y = _ground(p) + FLOAT_Y
	_vel = Vector3.ZERO
	_flying = false
	if loot.get_parent() != self:
		loot.reparent(self, false)
	loot.global_position = loose_pos
	_beam.visible = true


func _physics_process(delta: float) -> void:
	_t += delta
	for k: Kart in _lock.keys():
		_lock[k] = float(_lock[k]) - delta
	_all_lock -= delta
	if holder == null:
		_move_loose(delta)
	else:
		loot.position = Vector3(0, HELD_Y + sin(_t * 3.0) * 0.15, 0)
	loot.rotation.y = _t * 1.6
	super(delta)


func _tick(delta: float) -> void:
	if holder:
		# Fell off, or got knocked out somehow: it goes back on its stand.
		if auth and holder.rescue_time > 0.0:
			var spot: Vector3 = race.track.call("loot_spot") if race.track.has_method("loot_spot") else Vector3.ZERO
			_drop_at(race.track.to_global(spot), false)
			return
		award(holder, delta)
		if holder.slow_time <= 0.05:   # (unless something's slowing it more already)
			holder.slow_time = 0.1
			holder.slow_mult = HOLD_SLOW
		return
	if not auth or (_flying and loose_pos.y > _ground(loose_pos) + FLOAT_Y + 0.05) or _all_lock > 0.0:
		return
	var best: Kart = null
	var bd := GRAB_R
	for k in race.karts:
		if k.rescue_time > 0.0 or float(_lock.get(k, 0.0)) > 0.0 or absf(k.global_position.y - loose_pos.y) > 3.0:
			continue
		var d := _flat(k.global_position - loose_pos).length()
		if d < bd:
			bd = d
			best = k
	if best:
		_grab(best)


func _grab(k: Kart) -> void:
	if auth and race.online:
		_seq += 1
		Online.send(0, &"grab", [idx(k), _seq])
	if holder and holder != k:   # (a guest catching up: someone else had it)
		var m := holder.get_node_or_null("TeamMarker") as Node3D
		if m:
			m.visible = true
	holder = k
	_flying = false
	_grabs += 1
	loot.reparent(k, false)
	_beam.visible = false
	var marker := k.get_node_or_null("TeamMarker") as Node3D
	if marker:
		marker.visible = false
	Sfx.at(k, "item_box")
	k.voice.say("attack")
	if k.driver:
		k.driver.express("happy", 1.5)
	if race.hud and (k == race.player or race.same_team(k, race.player)):
		race.hud.call("_show_callout", "GOT IT!", side_colors[team(k)], 150, 1.2, "Hold on to %s!" % prize if k == race.player else "%s has %s" % [name_of(k), prize])
	if _log:
		print("GRAB %6.2f %s  %s" % [race.race_time, (k.get_meta("def") as CharacterDef).id, score_text()])


func hit(k: Kart, by: Kart, harm: bool) -> bool:
	if harm and k == holder:
		var dir := _flat(k.global_position - by.global_position) if by and by != k else Vector3.ZERO
		if dir.length() < 0.1:
			dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		if auth:
			_drop(dir.normalized())
		else:   # (online: the host drops it, and tells everyone)
			Online.send(1, &"loot_hit", [idx(k), dir.normalized()])
		if race.hud and k == race.player:
			race.hud.call("_show_callout", "DROPPED IT!", UIStyle.RED, 130, 1.2, "")
	return true


func _net_start() -> void:
	_net_on(&"grab", func(_from: int, d: Array) -> void:
		var k := kart_at(int(d[0]))
		_seq = maxi(_seq, int(d[1]))
		if k and holder != k and race.state != "finished":
			_grab(k))
	_net_on(&"loot_hit", func(_from: int, d: Array) -> void:
		var k := kart_at(int(d[0]))
		if auth and k and holder == k and race.state != "finished":
			_drop(d[1] as Vector3))
	_net_on(&"loot_drop", func(_from: int, d: Array) -> void:
		var k := kart_at(int(d[0]))
		_seq = maxi(_seq, int(d[3]))
		if k and holder == k:
			_drop_with(d[1] as Vector3, d[2] as Vector3))
	_net_on(&"loot_reset", func(_from: int, d: Array) -> void:
		_seq = maxi(_seq, int(d[1]))
		if holder:
			_drop_at(d[0] as Vector3, false))


## Host: who has it and where it is (guests: _net_extra_rx).
func _net_extra() -> Variant:
	return [idx(holder), loose_pos, _flying, _seq]


## Guests: a nudge back to where the host has it (only if nothing's changed
## since: grabs and drops come by their own messages).
func _net_extra_rx(d: Variant) -> void:
	if not (d is Array):
		return
	var a: Array = d
	if int(a[3]) != _seq:
		return
	var h := kart_at(int(a[0]))
	if h != holder:
		if h:
			_grab(h)
		else:
			_place_loose(a[1] as Vector3)
	elif holder == null and not _flying and not bool(a[2]):
		loose_pos = loose_pos.lerp(a[1] as Vector3, 0.5)


## The holder's hit: it pops out going `dir`.
func _drop(dir: Vector3) -> void:
	var k := holder
	_drop_with(k.global_position + Vector3.UP * 2.0, dir * DROP_SPEED + _flat(k.velocity) * 0.3 + Vector3.UP * DROP_HOP)
	if race.online:
		_seq += 1
		Online.send(0, &"loot_drop", [idx(k), loose_pos, _vel, _seq])


## It pops out of the holder's kart at `p`, flying off at `v`.
func _drop_with(p: Vector3, v: Vector3) -> void:
	var k := holder
	_drops += 1
	var marker := k.get_node_or_null("TeamMarker") as Node3D
	if marker:
		marker.visible = true
	holder = null
	loose_pos = p
	loot.reparent(self, false)
	loot.global_position = loose_pos
	_vel = v
	_flying = true
	_beam.visible = true
	_lock[k] = DROPPER_LOCK
	_all_lock = ALL_LOCK
	Sfx.at(k, "bubble_pop")
	if _log:
		print("DROP %6.2f %s" % [race.race_time, (k.get_meta("def") as CharacterDef).id])


## Back to a spot (fell off with it).
func _drop_at(p: Vector3, _fly: bool) -> void:
	if auth and race.online:
		_seq += 1
		Online.send(0, &"loot_reset", [p, _seq])
	var marker := holder.get_node_or_null("TeamMarker") as Node3D
	if marker:
		marker.visible = true
	_lock[holder] = DROPPER_LOCK
	_place_loose(p)


## A dropped loot: hops out, bounces off walls, slides to a stop.
func _move_loose(delta: float) -> void:
	if _flying:
		var to := loose_pos + _vel * delta
		var fy := _ground(loose_pos)
		# Walls: bounce back off them (a ray along the move, at kart height).
		var space := race.get_world_3d().direct_space_state
		var a := Vector3(loose_pos.x, fy + 1.0, loose_pos.z)
		var b := Vector3(to.x, fy + 1.0, to.z)
		if a.distance_to(b) > 0.001:
			var q := PhysicsRayQueryParameters3D.create(a, b + (b - a).normalized() * 0.8)
			q.collision_mask = 1
			var hit_w := space.intersect_ray(q)
			if not hit_w.is_empty() and not (hit_w.collider is Kart) and (hit_w.normal as Vector3).y < 0.5:
				var n: Vector3 = hit_w.normal
				n.y = 0.0
				n = n.normalized()
				var flat := _flat(_vel)
				flat = flat - 2.0 * flat.dot(n) * n
				_vel = Vector3(flat.x * 0.5, _vel.y, flat.z * 0.5)
				to = loose_pos + Vector3(0, _vel.y * delta, 0)
		_vel.y -= GRAVITY * delta
		var rest := _ground(to) + FLOAT_Y
		if to.y <= rest and _vel.y < 0.0:
			to.y = rest
			_vel.y = 0.0
			var f := _flat(_vel) * maxf(0.0, 1.0 - SLIDE_DAMP * delta)
			_vel = f
			if f.length() < 0.6:
				_flying = false
		loose_pos = to
		loot.global_position = loose_pos
	else:
		loot.global_position = loose_pos + Vector3.UP * sin(_t * 2.4) * 0.2
	_beam.global_position = Vector3(loose_pos.x, _ground(loose_pos) + 20.0, loose_pos.z)


func _on_end() -> void:
	pass


func _end_log() -> String:
	return "  (grabs %d, drops %d)" % [_grabs, _drops]


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The floor under `p`: the arena's own ground height where it has one (the
## skate park's ramps, decks and bowl), else the loot spot's floor.
func _ground(p: Vector3) -> float:
	var t: Node3D = race.track
	if t.has_method("ground_y"):
		var lp := t.to_local(p)
		return t.to_global(Vector3(lp.x, float(t.call("ground_y", lp.x, lp.z)), lp.z)).y
	return _floor_y
