extends Node
## Stills of drivers sat in their karts, for checking a new character:
##   godot --path . res://tools/driver_shots.tscn -- --only=arlo,zip --out=<dir>
##     [--expr=happy,angry] (one close front still per expression)
##     [--cheer=0.5] [--trick=0.5] (pose at that point) [--frames=40] (frames run first)
##     [--dz=-0.6] (move the view along the kart)
## Writes <out>/<id>_<view>.png for the views front, side, chase (and
## <id>_e_<expr>.png per expression).

const SIZE := Vector2i(640, 640)


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		args[s.substr(0, i) if i >= 0 else s] = s.substr(i + 1) if i >= 0 else ""
	var ids: PackedStringArray = str(args.get("only", "arlo")).split(",")
	var out := str(args.get("out", "user://shots"))
	var exprs: PackedStringArray = str(args.get("expr", "")).split(",", false)
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2f3350")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.current = true
	for id in ids:
		var def := Roster.find(id)
		var k := Kart.new()
		k.setup(def, {})
		vp.add_child(k)
		k.set_physics_process(false)
		for i in 3:
			await get_tree().process_frame
		var views := {"front": Vector3(0.55, 0.25, -1.0), "side": Vector3(1.0, 0.12, -0.05), "chase": Vector3(0.0, 0.35, 1.0)}
		var shots: Array = []
		for v: String in views:
			shots.append([v, views[v], ""])
		for e in exprs:
			shots.append(["e_" + e, Vector3(0.3, 0.15, -1.0), e])
		for sh: Array in shots:
			k.driver.forced_expression = sh[2]
			var state := {"steer": 0.0, "throttle": 1.0, "speed_ratio": 0.6, "drifting": false, "drift_dir": 0,
				"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": [],
				"finished": args.has("cheer")}
			for i in int(args.get("frames", "40")):
				k.body.animate(0.0, 6.0, 1.0 / 30.0)
				k.driver.drive(state, 1.0 / 30.0)
			if args.has("cheer"):
				k.driver.cheer = float(args.cheer)
				k.driver.drive(state, 0.0001)
			if args.has("trick"):
				state.events = ["trick"]
				k.driver.drive(state, 0.0001)
				k.driver.trick = float(args.trick)
				state.events = []
				k.driver.drive(state, 0.0001)
			var close: bool = str(sh[0]).begins_with("e_")
			var centre := Vector3(0, 1.25 if close else 0.85, 0.1 + float(args.get("dz", "0")))
			cam.position = centre + (sh[1] as Vector3).normalized() * (1.6 if close else 3.6)
			cam.look_at(centre, Vector3.UP)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, sh[0]])
		k.queue_free()
		await get_tree().process_frame
	get_tree().quit()
