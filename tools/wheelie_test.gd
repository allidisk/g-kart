extends "res://tools/drift_hill_test.gd"
## Test: wheelies turning uphill. Drives up each test hill steering (and
## drifting), and compares how far the kart's body points nose-up with the
## real slope in the direction it's facing. Prints the worst extra nose-up.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/wheelie_test.tscn


func _ready() -> void:
	process_physics_priority = -10
	for a: float in [0.0, 10.0, 20.0]:
		for curved in [false, true]:
			for mode in ["straight", "turn", "drift"]:
				var r: Dictionary = await _run(a, curved, mode)
				print("WHEELIE %4.1f deg %s %-8s: worst extra nose-up %5.1f deg, average %4.1f deg, air %d%%" % [a, "curved" if curved else "flat  ", mode, r.worst, r.avg, r.air])
	get_tree().quit()


func _run(angle: float, curved: bool, mode: String) -> Dictionary:
	var world := Node3D.new()
	add_child(world)
	_slab(world, Vector3(0, -0.5, -20), Vector3(60, 1, 60), Basis())
	if curved:
		_curved_hill(world, angle)
	else:
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(angle))
		_slab(world, Vector3(0, 0, -50) + tilt * Vector3(0, -0.5, -RAMP_LEN * 0.5), Vector3(60, 1, RAMP_LEN), tilt)
	_kart = Kart.new()
	_kart.engine_cc = 150
	_kart.setup(Roster.all()[0])
	world.add_child(_kart)
	_kart.global_position = Vector3(0, 0.1, 0)
	await get_tree().physics_frame
	_kart.speed = _kart.max_speed
	_kart.throttle = 1.0
	var worst := 0.0
	var sum := 0.0
	var n := 0
	var air := 0
	var t := 0
	while t < 700:
		await get_tree().physics_frame
		t += 1
		var on_hill := _kart.global_position.z < -55.0
		if on_hill and mode != "straight":
			_kart.steer = 0.7 if (t / 80) % 2 == 0 else -0.7
		if mode == "drift" and on_hill and t % 100 == 0:
			_kart.drift_held = false
		elif mode == "drift" and on_hill:
			_kart.drift_held = true
		if not on_hill or _kart.global_position.z < -50.0 - RAMP_LEN + 10.0:
			continue
		if not _kart.is_on_floor():
			air += 1
		# The ground's real slope where the kart faces (from the hill itself).
		var vf: Vector3 = -_kart.visual.global_basis.z.normalized()
		var vfh := Vector3(vf.x, 0, vf.z).length()
		var fwd := Vector3(vf.x, 0, vf.z).normalized()   # (where the body points)
		var gp := _kart.global_position
		var h0 := _ground_y(gp - fwd * 0.5)
		var h1 := _ground_y(gp + fwd * 0.5)
		var slope := rad_to_deg(atan2(h1 - h0, 1.0))
		var nose := rad_to_deg(atan2(vf.y, vfh))
		var extra := nose - slope
		worst = maxf(worst, extra)
		sum += extra
		n += 1
	if "--debug" in OS.get_cmdline_user_args():
		print("  samples %d, kart at %s speed %.1f" % [n, _kart.global_position, _kart.speed])
	_kart.drift_held = false
	world.queue_free()
	await get_tree().physics_frame
	return {"worst": worst, "avg": sum / maxi(n, 1), "air": 100 * air / maxi(n, 1)}


func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0)
	q.exclude = [_kart.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else p.y
