extends "res://tools/bump_test.gd"
## Test: air drafting. A leader drives straight; a follower starts 10 m behind,
## either in its wake or off to one side. Prints when the follower's
## slingshot fires and the gap after 4 s.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/draft_test.tscn


func _ready() -> void:
	process_physics_priority = -10
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
	if shot != "":
		await _picture(shot)
		get_tree().quit()
		return
	for side: float in [0.0, 1.5, 4.0]:
		print("DRAFT follower %.1f m off the leader's line: %s" % [side, await _follow(side)])
	get_tree().quit()


func _follow(side: float) -> String:
	var world := Node3D.new()
	add_child(world)
	_floor(world)
	var lead := _kart(world, Vector3(0, 0.1, -10), 0.0)
	var fol := _kart(world, Vector3(side, 0.1, 0), 0.0)
	for i in 20:   # (settle, standing still, where they belong)
		lead.global_position = Vector3(0, 0.1, -10)
		fol.global_position = Vector3(side, 0.1, 0)
		lead.speed = 0.0
		fol.speed = 0.0
		lead.velocity = Vector3.ZERO
		fol.velocity = Vector3.ZERO
		await get_tree().physics_frame
	if "--debug" in OS.get_cmdline_user_args():
		print("  settled: lead %s fol %s" % [lead.global_position, fol.global_position])
	for k: Kart in [lead, fol]:
		k.speed = k.max_speed
		k.throttle = 1.0
	var fired := -1.0
	var boosts0 := fol.boost_time
	var t := 0.0
	var peak := 0.0
	while t < 4.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		peak = maxf(peak, fol.draft)
		if "--debug" in OS.get_cmdline_user_args() and Engine.get_physics_frames() % 24 == 0:
			print("  t %.2f lead %s v%.1f  fol %s v%.1f draft %.2f floor %s" % [t, lead.global_position, lead.speed, fol.global_position, fol.speed, fol.draft, fol.is_on_floor()])
		if fired < 0.0 and fol.boost_time > boosts0 + 0.1:
			fired = t
	var gap := lead.global_position.z - fol.global_position.z   # (negative: follower is ahead)
	world.queue_free()
	for i in 10:
		await get_tree().physics_frame
	return "slingshot %s, charge peak %.2f s, gap after 4 s %.1f m (started 10 m)" % ["at %.2f s" % fired if fired >= 0.0 else "never", peak, -gap]


## A picture of the follower mid-draft (needs a window): --shot=<png>.
func _picture(path: String) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("6a7fc0")
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var world := Node3D.new()
	add_child(world)
	_box(world, Vector3(0, -0.5, -150), Vector3(30, 1, 400))
	var lead := _kart(world, Vector3(0, 0.1, -10), 0.0)
	var fol := _kart(world, Vector3(0, 0.1, 0), 0.0)
	for i in 20:
		lead.global_position = Vector3(0, 0.1, -10)
		fol.global_position = Vector3(0, 0.1, 0)
		await get_tree().physics_frame
	for k: Kart in [lead, fol]:
		k.speed = k.max_speed
		k.throttle = 1.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60.0
	while fol.draft < 1.2:
		cam.global_position = fol.global_position + Vector3(2.2, 1.6, 4.2)
		cam.look_at(fol.global_position + Vector3(0, 0.6, -3.0))
		await get_tree().process_frame
	for i in 3:
		cam.global_position = fol.global_position + Vector3(2.2, 1.6, 4.2)
		cam.look_at(fol.global_position + Vector3(0, 0.6, -3.0))
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT saved at draft %.2f s" % fol.draft)
