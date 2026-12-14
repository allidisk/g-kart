extends Node3D
## Test: walls. (1) A drift into a flat wall at several angles and speeds: kept
## or lost? (2) Holding forward with no steering at all, from places all round
## each track: how fast do the walls carry you along (% of top speed, all the
## way through 12 s)?
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/wall_test.tscn [-- --tracks=a,b]

func _ready() -> void:
	await _drifts()
	await _rubs()
	var ids: Array = ["rink", "station", "seedling", "heist", "carpet", "mountain", "cave", "downhill", "gkc"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			ids = Array(a.trim_prefix("--tracks=").split(","))
	for id: String in ids:
		await _hold(id)
	get_tree().quit()


func _slab(size: Vector3, at: Vector3, surface: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	add_child(b)
	return b


func _kart(xf: Transform3D) -> Kart:
	var k := Kart.new()
	k.engine_cc = 150
	k.setup(Roster.all()[0])
	add_child(k)
	k.collision_layer = 0
	k.collision_mask = 1
	k.global_transform = xf
	k.heading = k.rotation.y
	return k


func _drifts() -> void:
	var bits := [_slab(Vector3(800, 1, 800), Vector3(0, -0.5, 0), "road"), _slab(Vector3(1, 4, 800), Vector3(0.5, 1, 0), "wall")]
	for deg: float in [5, 10, 15, 20, 30, 45, 90]:
		var k := _kart(Transform3D(Basis(Vector3.UP, -deg_to_rad(deg)), Vector3(-0.8 - 3.0 * sin(deg_to_rad(deg)), 0.1, 0)))
		for i in 10:
			await get_tree().physics_frame
		k.speed = k.max_speed
		k.throttle = 1.0
		k.drift_held = true
		k.drifting = true
		k.drift_dir = -1   # (turning away from the wall, as you would be)
		k.drift_charge = 1.0
		k.drift_tier = 1
		var t := 0.0
		var touched := false
		var kept := true
		var low := k.speed
		while t < 1.5:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			touched = touched or k.wall_rub > 0.0
			kept = kept and k.drifting
			low = minf(low, k.speed)
		print("WALLDRIFT %2d degrees: touched %s, drift %s, slowest %.0f of %.0f" % [deg, touched, "kept" if kept else "LOST", low, k.max_speed])
		k.queue_free()
	for b in bits:
		b.queue_free()
	await get_tree().physics_frame


## Rubbing along a wall on the right for 2 s: drifting toward it, drifting away
## (held against it), and not drifting at all.
func _rubs() -> void:
	var bits := [_slab(Vector3(800, 1, 800), Vector3(0, -0.5, 0), "road"), _slab(Vector3(1, 4, 800), Vector3(0.5, 1, 0), "wall")]
	for dir: int in [1, -1, 0]:
		var k := _kart(Transform3D(Basis(Vector3.UP, -deg_to_rad(8)), Vector3(-0.5, 0.1, 100)))
		for i in 10:
			await get_tree().physics_frame
		k.speed = k.max_speed
		k.throttle = 1.0
		var t := 0.0
		var most := 0.0
		var kept := true
		while t < 2.0:
			k.heading = -deg_to_rad(8)   # (held at the same slant, so it keeps rubbing)
			if dir != 0 and t == 0.0:
				k.drift_held = true
				k.drifting = true
				k.drift_dir = dir
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			most = maxf(most, k.wall_rub)
			kept = kept and k.drifting
		print("WALLRUB %-14s drift %s, rubbed %.1f s, speed %.0f of %.0f" % [["no drift", "toward it", "away from it"][dir], "kept" if kept else "-", most, k.speed, k.max_speed])
		k.queue_free()
	for b in bits:
		b.queue_free()
	await get_tree().physics_frame


func _hold(id: String) -> void:
	var track := TrackList.make(id)
	add_child(track)
	track.build()
	Kart.kill_y = track.global_position.y + track.kill_y
	for i in 3:
		await get_tree().physics_frame
	var karts := []
	var end := track.open_finish if track.is_open() else track.length()
	for n in 24:
		var off := end * n / 24.0
		var k := _kart(track.transform_at(off))
		k.throttle = 1.0
		karts.append([k, off, off])
	var t := 0.0
	while t < 12.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for r: Array in karts:
			r[2] = track.closest_offset(track.to_local((r[0] as Kart).global_position), r[2])
	var sum := 0.0
	var best := 0.0
	var rubbing := 0
	for r: Array in karts:
		rubbing += 1 if (r[0] as Kart).wall_rub > 0.5 else 0
		var gone := wrapf(float(r[2]) - float(r[1]), -track.length() * 0.5, track.length() * 0.5)
		var share := 100.0 * gone / (12.0 * (r[0] as Kart).max_speed)
		sum += share
		best = maxf(best, share)
		(r[0] as Kart).queue_free()
	print("HOLDFORWARD %-9s average %.0f%%, best %.0f%%, %d of %d on a wall at the end" % [id, sum / karts.size(), best, rubbing, karts.size()])
	track.queue_free()
	await get_tree().physics_frame
