extends Node3D
## Test: where can you get off the track, and what happens when you do?
## From all along the road, karts drive off either side at boost speed (some
## with a jump, as off a bump or a ramp) at a shallow and a steep angle, then
## try to get back on (as a person would: aim for the road just ahead, back up
## when stuck). Each one ends up:
##   held      the walls kept it on (not listed)
##   back      drove back onto the road where it left (fine)
##   rescued   Race's out of bounds rule put it back (fine)
##   SHORTCUT  back on the road well ahead of where it left (listed: keep it
##             if it takes skill, close it if it's too easy)
##   STUCK     still off the road at the end and never put back (listed: fix)
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/escape_test.tscn -- --tracks=cave,house [--step=12]

const ANGLES := [40.0, 85.0]   # degrees off the road's heading
const OUT_TIME := 2.0          # s driving away from the road
const BACK_TIME := 12.0        # s to get back on
const BATCH := 64
const SAVED := 0.75            # s quicker than the road at top speed: a shortcut

var _track: Track
var _step := 12.0


func _ready() -> void:
	var ids: Array = []
	for t: Dictionary in TrackList.TRACKS:
		ids.append(t.id)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			ids = Array(a.trim_prefix("--tracks=").split(","))
		if a.begins_with("--step="):
			_step = float(a.trim_prefix("--step="))
	for id: String in ids:
		await _test(id)
	get_tree().quit()


func _test(id: String) -> void:
	_track = TrackList.make(id)
	add_child(_track)
	_track.build()
	Kart.kill_y = _track.global_position.y + _track.kill_y
	Kart.air_test = Callable()
	for i in 3:
		await get_tree().physics_frame
	var runs := []
	var end := _track.open_finish if _track.is_open() else _track.length()
	var o := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			o = float(a.trim_prefix("--from="))
			end = o + 9.0
	while o < end - 4.0:
		for side: float in ([-1.0] if OS.get_cmdline_user_args().has("--trace") else [-1.0, 1.0]):
			for ang: float in ([40.0] if OS.get_cmdline_user_args().has("--trace") else ANGLES):
				for jump: bool in ([false] if OS.get_cmdline_user_args().has("--trace") else [false, true]):
					runs.append([o, side, ang, jump])
		o += _step
	var out := {"held": 0, "back": 0, "rescued": 0, "walled": 0, "shortcut": [], "stuck": [], "lost": []}
	for b in range(0, runs.size(), BATCH):
		var karts := []
		for r: Array in runs.slice(b, b + BATCH):
			karts.append(_start(r))
		var t := 0.0
		while t < OUT_TIME + BACK_TIME:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			t += dt
			var busy := false
			for k: Dictionary in karts:
				if k.result == "":
					busy = true
					_step_kart(k, dt, t)
			if not busy:
				break
		for k: Dictionary in karts:
			if k.result == "":
				k.result = "held" if not k.left else "stuck"
			match k.result:
				"shortcut":
					out.shortcut.append(k)
				"stuck":
					out.stuck.append(k)
				"lost":
					out.lost.append(k)
				_:
					out[k.result] += 1
			k.end = k.kart.global_position
			k.off_rd = k.kart.offroad
			k.kart.queue_free()
		await get_tree().physics_frame
	print("ESCAPE %s: %d tries, held %d, back %d, rescued %d, walled %d, SHORTCUT %d, LOST %d, STUCK %d" % [id, runs.size(), out.held, out.back, out.rescued, out.walled, out.shortcut.size(), out.lost.size(), out.stuck.size()])
	for k: Dictionary in out.lost:
		var r: Array = k.run
		print("   LOST %5.0f m %-10s %-5s %2.0f° %s -> put back from %s (%.0f m from road, %+.0f m up)" % [r[0], _zone(r[0]), "left" if r[1] < 0 else "right", r[2], "jump" if r[3] else "    ", k.end.round(), k.flat, k.dy])
	for k: Dictionary in out.stuck:
		var r: Array = k.run
		print("   STUCK %5.0f m %-10s %-5s %2.0f° %s -> ended %s (%.0f m from road, %+.0f m up)%s" % [r[0], _zone(r[0]), "left" if r[1] < 0 else "right", r[2], "jump" if r[3] else "    ", k.end.round(), k.flat, k.dy, " offroad" if k.off_rd else ""])
	for k: Dictionary in out.shortcut:
		var r: Array = k.run
		print("   SHORTCUT %5.0f m %-10s %-5s %2.0f° %s -> back on at %.0f m (+%.0f m for %.0f m driven, %.1f s, %.1f s saved)" % [r[0], _zone(r[0]), "left" if r[1] < 0 else "right", r[2], "jump" if r[3] else "    ", k.off, k.gain, k.dist, k.t, k.saved])
	if not out.shortcut.is_empty() or not out.stuck.is_empty():
		_map(id, out)
	_track.queue_free()
	await get_tree().physics_frame


func _zone(off: float) -> String:
	return str(_track.call("zone_at", off)) if _track.has_method("zone_at") else ""


func _start(r: Array) -> Dictionary:
	var k := Kart.new()
	k.setup(Roster.all()[0])
	add_child(k)
	k.collision_layer = 0   # (they can't get in each other's way)
	k.collision_mask = 1
	var half := _track.road_width * 0.5
	var xf := _track.transform_at(r[0])
	k.global_transform = xf
	# (On the near side of any wall: a bend's edge can run behind one.)
	var mid := _track.to_global(_track.point_at(r[0])) + Vector3.UP * 0.6
	var at := _track.to_global(_track.point_at(r[0], r[1] * (half - 2.5))) + Vector3.UP * 0.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid, at))
	if not hit.is_empty():
		at = mid.lerp(hit.position, maxf(1.0 - 2.5 / maxf(mid.distance_to(hit.position), 0.01), 0.0))
	k.global_position = at - Vector3.UP * 0.2
	k.heading = k.rotation.y - deg_to_rad(r[2]) * r[1]
	k.rotation.y = k.heading
	if OS.get_cmdline_user_args().has("--noboost"):   # (no item: just top speed)
		k.speed = k.max_speed
	else:
		k.speed = k.max_speed * Kart.BOOST_SPEED
		k.give_boost(OUT_TIME)
	if r[3]:
		k.set("_vertical", Kart.HOP_SPEED)   # (a player's hop, as they go off)
	return {"kart": k, "run": r, "off": r[0], "start": r[0], "left": false, "result": "", "t": 0.0,
		"back": 0.0, "still": 0.0, "tries": 0, "oob": 0.0, "dist": 0.0, "was": k.global_position, "gain": 0.0, "flat": 0.0, "dy": 0.0, "lost": 0.0, "best": 0.0, "walled": 0.0, "walled_from": 0.0, "level": 0.0, "path": [], "saved": 0.0}


func _step_kart(r: Dictionary, dt: float, t: float) -> void:
	var k: Kart = r.kart
	r.t = t
	# (Fell out of the world and the kart put itself back: a rescue.)
	if k.global_position.distance_to(r.was) > 25.0:
		r.result = "rescued"
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	r.dist += Vector2(k.global_position.x - r.was.x, k.global_position.z - r.was.z).length()
	if Engine.get_physics_frames() % 6 == 0:
		(r.path as Array).append(k.global_position)
	r.was = k.global_position
	var half := _track.road_width * 0.5
	var here := _track.to_local(k.global_position)
	r.off = _track.closest_offset(here, r.off)
	var road := _track.point_at(r.off)
	var flat := Vector2(here.x - road.x, here.z - road.z).length()
	r.flat = flat
	r.dy = here.y - road.y
	if OS.get_cmdline_user_args().has("--trace") and Engine.get_physics_frames() % 15 == 0:
		print("TR %.2f %s v=%.1f air=%s wall=%s off=%.0f lost=%.1f surf=%s thr=%.0f" % [t, k.global_position.round(), k.get_real_velocity().length(), k.airborne, k.is_on_wall(), r.off, r.lost, k.surface, k.throttle])
	var on := flat < half - 1.0 and not k.offroad and not k.airborne and absf(here.y - road.y) < 1.2
	if not on and (flat > half + 0.5 or absf(here.y - road.y) > 2.5 or k.offroad):
		r.left = true
	if t < OUT_TIME:
		k.throttle = 1.0
		k.steer = 0.0
		if not r.left and t > 1.2 and k.get_real_velocity().length() < 3.0:
			r.result = "held"
			k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	if not r.left:
		r.result = "held"
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	if on:
		var length := _track.length()
		var gain: float = r.off - r.start
		if not _track.is_open():
			gain = fposmod(gain + length * 0.5, length) - length * 0.5
		r.gain = gain
		# (Quicker than staying on the road at top speed by more than SAVED s.)
		r.saved = gain / k.max_speed - t
		r.result = "shortcut" if r.saved > SAVED else "back"
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	# Race's out of bounds rule.
	var i := int(fposmod(r.off, _track.length()) / _track.length() * _track.points.size()) % _track.points.size()
	var bad := _track.fall_limit > 0.0 and not k.airborne and not _track.is_gap(i) and here.y < road.y - _track.fall_limit
	bad = bad or (_track.stray_limit > 0.0 and flat > _track.stray_limit)
	bad = bad or (_track.edge_limit > 0.0 and k.offroad and not k.airborne and not _track.is_gap(i) and here.y < road.y - _track.edge_limit)
	bad = bad or (not k.airborne and _track.cut_off(here, r.off))
	r.oob = r.oob + dt if bad else 0.0
	if r.oob > 0.5 or k.global_position.y < Kart.kill_y + 1.0:
		r.result = "rescued"
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	# Race's lost rule: off the road, getting no further round.
	var prog: float = r.off - r.start
	if not _track.is_open():
		prog = fposmod(prog + _track.length() * 0.5, _track.length()) - _track.length() * 0.5
	if not (k.offroad or flat > half + 1.0 or absf(here.y - road.y) > 4.0):
		r.lost = 0.0
	else:
		if r.lost <= 0.0:
			r.best = prog
		r.lost += dt
		if r.lost > Race.LOST_TIME:
			if prog - r.best < Race.LOST_PACE * r.lost:
				r.result = "lost"
				k.process_mode = Node.PROCESS_MODE_DISABLED
				return
			r.lost = 0.0
	# Race's level rule: on solid ground well above or below your bit of road.
	if not k.airborne and not k.offroad and absf(here.y - road.y) > 4.0 and not _track.is_gap(i) and not _track.level_ok(here):
		r.level += dt
		if r.level > Race.LEVEL_TIME:
			r.result = "rescued"
			k.process_mode = Node.PROCESS_MODE_DISABLED
			return
	else:
		r.level = 0.0
	# Race's walled-off rule: a wall between you and the road, and slow going.
	var lane := (here - _track.points[i]).dot(_track.rights[i])
	var walled := false
	if not k.airborne and absf(lane) >= half + 0.5:
		var edge := _track.to_global(_track.point_at(r.off, clampf(lane, -half + 0.5, half - 0.5))) + Vector3.UP * 0.7
		var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP * 0.7, edge)
		q.exclude = [k.get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		walled = not h.is_empty() and (str((h.collider as Object).get_meta("surface", "")) == "wall" or absf((h.normal as Vector3).y) < 0.6)
	if walled:
		if r.walled <= 0.0:
			r.walled_from = prog
		r.walled += dt
		if r.walled > Race.WALLED_TIME:
			if prog - r.walled_from < Race.WALLED_PACE * r.walled:
				r.result = "walled"
				k.process_mode = Node.PROCESS_MODE_DISABLED
				return
			r.walled = 0.0
	elif not k.airborne:
		r.walled = 0.0
	# Drive back: for the road a little ahead, backing up when stuck.
	var aim := _track.to_global(_track.point_at(r.off + (0.0 if r.tries % 4 == 2 else 9.0 + 5.0 * (r.tries % 3))))
	var to := aim - k.global_position
	to.y = 0.0
	var fwd := -k.global_basis.z
	var ang := atan2(fwd.cross(to.normalized()).y, fwd.dot(to.normalized()))
	if r.back > 0.0:
		r.back -= dt
		k.throttle = -1.0
		k.steer = signf(ang)
		return
	k.throttle = 1.0
	k.steer = clampf(-ang * 2.0, -1.0, 1.0)
	var v := k.get_real_velocity()
	r.still = r.still + dt if Vector2(v.x, v.z).length() < 1.5 else 0.0
	if r.still > 0.5:
		r.still = 0.0
		r.back = 0.9
		r.tries += 1


## Overhead map: the road (grey), its walls (red), each shortcut's path
## (yellow, start dot green) and where the stuck ones ended (magenta).
func _map(id: String, out: Dictionary) -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			dir = a.trim_prefix("--maps=")
	if dir.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in _track.points:
		var g := _track.to_global(p)
		lo = lo.min(Vector2(g.x, g.z))
		hi = hi.max(Vector2(g.x, g.z))
	lo -= Vector2.ONE * 40.0
	hi += Vector2.ONE * 40.0
	var size := 1400
	var sc := size / maxf(hi.x - lo.x, hi.y - lo.y)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.12))
	var px := func(g: Vector3) -> Vector2i:
		return Vector2i(int((g.x - lo.x) * sc), int((g.z - lo.y) * sc))
	var n := _track.points.size()
	var half := _track.road_width * 0.5
	for i in n:
		if _track.is_gap(i):
			continue
		for s in range(-int(half), int(half) + 1, 2):
			_dot(img, px.call(_track.to_global(_track.points[i] + _track.rights[i] * s)), 1, Color(0.45, 0.45, 0.5))
	for i in n:
		for side in [1, 2]:
			if _track.walls.size() > i and (_track.walls[i] & side):
				var s := -1.0 if side == 1 else 1.0
				_dot(img, px.call(_track.to_global(_track.edge(i, s, half + 0.3))), 1, Color(0.9, 0.2, 0.2))
	for i in range(0, n, maxi(n / 30, 1)):
		var o := float(i) * _track.length() / n
		var p: Vector2i = px.call(_track.to_global(_track.points[i]))
		img.blit_rect(_label(str(int(o))), Rect2i(0, 0, 40, 9), p + Vector2i(4, -4))
	for k: Dictionary in out.shortcut:
		var path: Array = k.path
		for j in path.size() - 1:
			_line(img, px.call(path[j]), px.call(path[j + 1]), Color(1, 0.85, 0.1))
		if path.size() > 0:
			_dot(img, px.call(path[0]), 3, Color(0.2, 1, 0.3))
	for k: Dictionary in out.stuck:
		_dot(img, px.call(k.end), 4, Color(1, 0.2, 1))
	img.save_png(dir.path_join("escape_%s%s.png" % [id, "_noboost" if OS.get_cmdline_user_args().has("--noboost") else ""]))


func _dot(img: Image, p: Vector2i, r: int, c: Color) -> void:
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			var q := p + Vector2i(x, y)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				img.set_pixelv(q, c)


func _line(img: Image, a: Vector2i, b: Vector2i, c: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) + 1
	for s in steps + 1:
		_dot(img, Vector2i(Vector2(a).lerp(Vector2(b), float(s) / steps)), 1, c)


## Tiny digits (3x5 pixels each, white on clear) for the offset marks.
func _label(text: String) -> Image:
	const DIGITS := ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
	var img := Image.create(40, 9, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.12))
	for ci in text.length():
		var d: String = DIGITS[int(text[ci])]
		for b in 15:
			if d[b] == "1":
				img.set_pixel(1 + ci * 4 + b % 3, 2 + b / 3, Color.WHITE)
	return img
