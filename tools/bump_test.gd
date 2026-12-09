extends Node3D
## Test: how much speed bumps cost. A kart at full speed hits a wall at
## different angles (holding its line), and karts hit karts (rear-end and
## side by side). Prints the speed kept 0.1 s, 0.5 s and 1 s after the hit.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/bump_test.tscn


func _ready() -> void:
	process_physics_priority = -10
	for ang: float in [10.0, 20.0, 45.0, 90.0]:
		print("BUMP wall %2d deg: %s" % [ang, await _wall(ang)])
	print("BUMP rear-end (25 into 15 m/s): %s" % [await _karts(false)])
	print("BUMP side by side (steer into each other): %s" % [await _karts(true)])
	get_tree().quit()


func _floor(world: Node) -> void:
	_box(world, Vector3(0, -0.5, 0), Vector3(400, 1, 400))


func _box(world: Node, at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	b.add_child(s)
	world.add_child(b)
	b.position = at


func _kart(world: Node, at: Vector3, yaw: float) -> Kart:
	var k := Kart.new()
	k.engine_cc = 150
	k.setup(Roster.all()[0])
	world.add_child(k)
	k.global_position = at
	k.heading = yaw
	k.rotation.y = yaw
	return k


## Into a wall (along x, at z = -20) at `ang` degrees, holding the line.
func _wall(ang: float) -> String:
	var world := Node3D.new()
	add_child(world)
	_floor(world)
	_box(world, Vector3(0, 1.5, -21), Vector3(400, 3, 2))
	var yaw := deg_to_rad(-(90.0 - ang))   # 90 = straight at it
	var k := _kart(world, Vector3(0, 0.1, 0), 0.0)
	await get_tree().physics_frame
	k.heading = yaw
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	k.global_position = Vector3(0, 0.1, -20.0 + 0.6) - dir * 12.0
	k.speed = k.max_speed
	k.throttle = 1.0
	var out: String = await _watch([k], k.max_speed, func() -> bool: return k.bumps_wall > 0)
	world.queue_free()
	return out


func _karts(side: bool) -> String:
	var world := Node3D.new()
	add_child(world)
	_floor(world)
	var a := _kart(world, Vector3(-1.4 if side else 0.0, 0.1, 0), 0.0)
	var b := _kart(world, Vector3(1.4 if side else 0.0, 0.1, 0 if side else -10.0), 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	a.global_position = Vector3(-1.4 if side else 0.0, 0.1, 0)
	b.global_position = Vector3(1.4 if side else 0.0, 0.1, 0 if side else -10.0)
	if "--debug" in OS.get_cmdline_user_args():
		print("  start a %s b %s" % [a.global_position, b.global_position])
	a.speed = 25.0
	b.speed = 25.0 if side else 15.0
	a.throttle = 1.0
	b.throttle = 1.0 if side else 0.6
	if side:
		a.steer = 0.6   # (right, into b)
	if "--debug" in OS.get_cmdline_user_args():
		for i in 90:
			await get_tree().physics_frame
			if i % 10 == 0:
				print("  a %s v%.1f  b %s v%.1f  hits %d %d" % [a.global_position, a.speed, b.global_position, b.speed, a.bumps_kart, b.bumps_kart])
	var out: String = await _watch([a], 25.0, func() -> bool: return a.bumps_kart > 0 or b.bumps_kart > 0)
	world.queue_free()
	return out


func _watch(ks: Array, start: float, hit: Callable) -> String:
	var k: Kart = ks[0]
	var t := 0
	while not hit.call() and t < 240:
		await get_tree().physics_frame
		t += 1
	if t >= 240:
		return "no hit"
	var marks := {6: 0.0, 30: 0.0, 60: 0.0}
	var bumps0 := k.bumps_wall + k.bumps_kart
	for i in 61:
		if marks.has(i):
			marks[i] = k.speed
		await get_tree().physics_frame
	return "kept %d%% after 0.1 s, %d%% after 0.5 s, %d%% after 1 s (bump hits counted: %d)" % [
		100.0 * marks[6] / start, 100.0 * marks[30] / start, 100.0 * marks[60] / start, k.bumps_wall + k.bumps_kart - bumps0 + 1]
