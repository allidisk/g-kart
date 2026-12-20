extends Node
## Dev tool: stills of a track, for checking a build. Run the scene with
##   -- --track=<id> --out=<path prefix> [top] [topr] [o:<metres>] ...
## "top": straight down over the whole track, roofs and far backdrop hidden;
## "z:<m>": straight down on the 90 m around that offset.
## "topr": the same with everything; "o:<m>": a chase-cam view at that offset.
## Quits by itself when done, or after WATCHDOG seconds whatever happens.

const WATCHDOG := 120.0


func _ready() -> void:
	get_tree().create_timer(WATCHDOG).timeout.connect(func() -> void: get_tree().quit(1))
	var args := OS.get_cmdline_user_args()
	var id := "galaxy"
	var out := "user://shot"
	var shots: Array[String] = []
	for a in args:
		if a.begins_with("--track="):
			id = a.trim_prefix("--track=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			shots.append(a)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	vp.add_child(DirectionalLight3D.new())
	var t := TrackList.make(id)
	vp.add_child(t)
	t.build()
	await get_tree().process_frame
	var meshes := t.find_children("*", "GeometryInstance3D", true, false)
	var shown := {}   # (each mesh's own visibility: tracks hide some on purpose)
	for n: GeometryInstance3D in meshes:
		shown[n] = n.visible
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 2500
	vp.add_child(cam)
	# Centre of the track, for the top views.
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p in t.points:
		lo = lo.min(p)
		hi = hi.max(p)
	var mid := (lo + hi) * 0.5
	for s in shots:
		if s.begins_with("z:"):
			vp.size = Vector2i(1000, 800)
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 90.0
			var c := t.to_global(t.point_at(float(s.trim_prefix("z:"))))
			cam.look_at_from_position(c + Vector3.UP * 60.0, c, Vector3.FORWARD)
		elif s == "top" or s == "topr":
			vp.size = Vector2i(1500, 960)
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = maxf(hi.z - lo.z, (hi.x - lo.x) * 960.0 / 1500.0) * 1.15
			for n: GeometryInstance3D in meshes:
				n.visible = bool(shown[n]) and (s == "topr" or not (str(n.name) in ["Roof", "Ceiling", "MallGlass", "DomeGlass", "Planet", "PlanetRing", "Aurora", "Glass"]))
			cam.look_at_from_position(Vector3(mid.x, 500, mid.z), Vector3(mid.x, 0, mid.z), Vector3.FORWARD)
		else:
			vp.size = Vector2i(1280, 720)
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			for n: GeometryInstance3D in meshes:
				n.visible = bool(shown[n])
			var off := float(s.trim_prefix("o:"))
			var p := t.to_global(t.point_at(off - 9.0))
			var q := t.to_global(t.point_at(off + 14.0))
			cam.look_at_from_position(p + Vector3.UP * 3.6, q + Vector3.UP * 1.2, Vector3.UP)
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s_%s.png" % [out, s.replace(":", "")])
	get_tree().quit()
