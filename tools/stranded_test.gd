extends Node3D
## Test: can you drive back onto the road from anywhere you can end up beside
## it? Drops karts on the floor all along both sides of a track, has each one
## try to drive back on (as a person would: aim for the road just ahead, back
## up when stuck), and lists the spots they can't get back from. A rescue
## (Race's out of bounds rule, copied here) counts as getting back.
##   godot --headless --audio-driver Dummy --path . res://tools/stranded_test.tscn -- --tracks=cave,house [--worst=40]

const ALONG := 6.0        # m between places tried
const OUT := [1.5, 4.0, 8.0, 13.0, 20.0, 30.0]   # m out from the road's edge
const TIME := 9.0         # s each kart gets
const BATCH := 40

var _track: Track


func _ready() -> void:
	var ids: Array = ["cave", "house"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			ids = Array(a.trim_prefix("--tracks=").split(","))
	for id: String in ids:
		await _test(id)
	get_tree().quit()


func _test(id: String) -> void:
	_track = TrackList.make(id)
	add_child(_track)
	_track.build()
	Kart.kill_y = _track.global_position.y + _track.kill_y
	for i in 3:
		await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var spots := []
	var half := _track.road_width * 0.5
	var o := 0.0
	while o < (_track.open_finish if _track.is_open() else _track.length()):
		for side: float in [-1.0, 1.0]:
			for d: float in OUT:
				var edge := _track.point_at(o, side * half)
				var p := _track.point_at(o, side * (half + d))
				# (Only where you could get to from the road: nothing solid between.)
				var w := PhysicsRayQueryParameters3D.create(edge + Vector3.UP * 2.2, p + Vector3.UP * 2.2)
				if not space.intersect_ray(w).is_empty():
					break
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 40.0)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
					continue
				if (hit.collider as Object).get_meta("surface", "road") == "road":
					continue
				spots.append([o, side, d, (hit.position as Vector3) + Vector3.UP * 0.3])
		o += ALONG
	var bad := []
	var slow := 0
	for b in range(0, spots.size(), BATCH):
		var karts := []
		for s: Array in spots.slice(b, b + BATCH):
			var k := Kart.new()
			k.setup(Roster.all()[0])
			add_child(k)
			k.collision_layer = 0   # (they can't get in each other's way)
			k.collision_mask = 1
			k.global_transform = _track.transform_at(s[0])
			k.global_position = s[3]
			k.heading = k.rotation.y
			karts.append({"k": k, "s": s, "off": s[0], "back": 0.0, "still": 0.0, "done": false, "oob": 0.0, "t": 0.0, "tries": 0})
		var t := 0.0
		while t < TIME:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			t += dt
			for r: Dictionary in karts:
				if not r.done:
					_drive(r, dt, half)
		for r: Dictionary in karts:
			if not r.done:
				bad.append(r.s + [r.k.global_position])
			elif r.t > 5.0:
				slow += 1
			r.k.queue_free()
		await get_tree().physics_frame
	print("STRANDED %s: %d spots, %d can't get back, %d slow" % [id, spots.size(), bad.size(), slow])
	for s: Array in bad:
		var road := _track.point_at(s[0])
		print("   %4.0f m %-10s %s %4.1f m out, %5.1f below; ended %s" % [s[0], str(_track.call("zone_at", s[0])) if _track.has_method("zone_at") else "", "left " if s[1] < 0 else "right", s[2], road.y - (s[3] as Vector3).y + 0.3, (s[4] as Vector3).round()])
	_track.queue_free()
	await get_tree().physics_frame


func _drive(r: Dictionary, dt: float, half: float) -> void:
	var k: Kart = r.k
	r.t += dt
	var here := _track.to_local(k.global_position)
	r.off = _track.closest_offset(here, r.off)
	var road := _track.point_at(r.off)
	var flat := Vector2(here.x - road.x, here.z - road.z).length()
	if flat < half - 1.0 and not k.offroad and not k.airborne and absf(here.y - road.y) < 1.2 and r.t > 0.3:
		r.done = true
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
	# Race's rule.
	var i := int(fposmod(r.off, _track.length()) / _track.length() * _track.points.size()) % _track.points.size()
	var out := _track.fall_limit > 0.0 and not k.airborne and not _track.is_gap(i) and here.y < road.y - _track.fall_limit
	out = out or (_track.stray_limit > 0.0 and flat > _track.stray_limit)
	out = out or (_track.edge_limit > 0.0 and k.offroad and not k.airborne and not _track.is_gap(i) and here.y < road.y - _track.edge_limit)
	out = out or (not k.airborne and _track.cut_off(here, r.off))
	r.oob = r.oob + dt if out else 0.0
	if r.oob > 0.5 or here.y < _track.kill_y + 1.0:
		r.done = true
		k.process_mode = Node.PROCESS_MODE_DISABLED
		return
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
	r.still = r.still + dt if absf(k.velocity.length()) < 1.5 or Vector2(k.get_real_velocity().x, k.get_real_velocity().z).length() < 1.5 else 0.0
	if r.still > 0.5:
		r.still = 0.0
		r.back = 0.9
		r.tries += 1
