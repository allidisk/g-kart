extends Node3D
## The test loop: one player kart and two CPU karts on a simple circuit with
## a hairpin, an S-bend, a raised section, a ramp and boost pads.
## F1 swaps your driver. R puts you back on the start line.
##
## Command-line options (after --): --autopilot  --driver=<id>  --cam=<chase|orbit|side|sky>  --track=rink

const POINTS := [
	# x, y, z, walls (1 left, 2 right, 3 both)
	[0, 0, 70, 0],
	[0, 0, 10, 0],
	[0, 0, -60, 0],
	[12, 0, -95, 1],
	[45, 0, -112, 1],
	[78, 0, -98, 1],
	[88, 0, -68, 1],
	[72, 0, -42, 2],
	[86, 0, -14, 1],
	[108, 1.5, 12, 3],
	[116, 4.5, 42, 3],
	[112, 3.0, 70, 3],
	[98, 0, 96, 1],
	[72, 0, 118, 1],
	[42, 0, 124, 1],
	[16, 0, 108, 1],
]

var track: Track
var player: Kart
var camera: Camera3D
var karts: Array[Kart] = []
var _hud: Label
var _driver_index := 0
var _cam_mode := "chase"
var _orbit_t := 0.0


func _ready() -> void:
	var args := _args()
	_cam_mode = args.get("cam", "chase")
	_make_environment()
	var rink := str(args.get("track", "")) == "rink"
	if rink:
		track = RinkTrack.new()
	else:
		track = Track.new()
		track.control_points = POINTS
		track.add_ramp(30.0, 3.0, 5.0, 6.0, 1.3)
		track.add_boost_pad(95.0, -3.5)
		track.add_boost_pad(400.0, 3.0)
		track.add_boost_pad(520.0, 0.0)
	track.name = "Track"
	add_child(track)
	track.build()
	if not rink:
		_scatter_scenery()
	else:
		# Indoors: no haze, and less glow off the white ice.
		var env: Environment = (get_node("WorldEnvironment") as WorldEnvironment).environment
		env.fog_enabled = false
		env.glow_intensity = 0.15
		env.ambient_light_energy = 0.45

	var roster := Roster.all()
	var want := str(args.get("driver", roster[0].id))
	for i in roster.size():
		if roster[i].id == want:
			_driver_index = i
	# Grid: player in front, CPUs staggered behind.
	for i in roster.size():
		var def := roster[(_driver_index + i) % roster.size()]
		var k := Kart.new()
		k.name = "Kart_" + def.id
		k.setup(def)
		add_child(k)
		k.global_transform = track.transform_at(-8.0 - i * 7.0, -3.0 if i % 2 == 0 else 3.0)
		k.heading = k.rotation.y
		k.spawn_transform = k.global_transform
		if i == 0:
			player = k
			if args.has("autopilot"):
				var ap := KartAutopilot.new()
				ap.track = track
				k.add_child(ap)
			else:
				k.add_child(KartPlayerInput.new())
		else:
			var ap := KartAutopilot.new()
			ap.track = track
			ap.lane = -2.5 if i % 2 == 0 else 2.5
			k.add_child(ap)
		karts.append(k)

	if _cam_mode == "chase":
		var cc := ChaseCamera.new()
		cc.target = player
		camera = cc
	else:
		camera = Camera3D.new()
		camera.fov = 45.0
	add_child(camera)
	camera.current = true
	_make_hud()
	if track is RinkTrack:
		(track as RinkTrack).arena.jumbotron.cut_to(player)
		(track as RinkTrack).arena.jumbotron.leader_name = Roster.all()[_driver_index].display_name
	if args.has("log"):
		for k in karts:
			var kk := k
			k.boosted.connect(func(tier: int) -> void:
				print("%s mini-turbo tier %d at %.1fs" % [kk.name, tier, Time.get_ticks_msec() / 1000.0]))


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		if i >= 0:
			out[s.substr(0, i)] = s.substr(i + 1)
		else:
			out[s] = true
	return out


var _log_drift := {}


func _physics_process(_delta: float) -> void:
	if not OS.get_cmdline_user_args().has("--log"):
		return
	if Engine.get_physics_frames() % 240 == 0:
		print("t=%.0f player at %s speed %.1f surface %s" % [Engine.get_physics_frames() / 120.0, player.global_position.round(), player.speed, player.surface])
	for k in karts:
		var was: bool = _log_drift.get(k.name, false)
		if k.drifting != was:
			print("%s drift %s (speed %.1f, charge %.2f)" % [k.name, "start" if k.drifting else "end", k.speed, k.drift_charge])
			_log_drift[k.name] = k.drifting


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("swap_driver"):
		var roster := Roster.all()
		_driver_index = (_driver_index + 1) % roster.size()
		player.setup(roster[_driver_index])
	if _cam_mode == "sky":  # whole track from above
		camera.global_position = Vector3(25, 20, 68)
		camera.look_at(Vector3(0, 10, 0), Vector3.UP)
	elif _cam_mode != "chase":
		_orbit_t += delta
		var p := player.global_position
		var dir := -player.global_basis.z
		var side := player.global_basis.x
		if _cam_mode == "orbit":
			var a := _orbit_t * 0.6
			var off := dir * cos(a) * 4.0 + side * sin(a) * 4.0 + Vector3.UP * 1.6
			camera.global_position = p + off
		else:  # side: alongside, slightly ahead, looking back at the driver
			camera.global_position = p + side * 3.2 + dir * 1.6 + Vector3.UP * 1.3
		camera.look_at(p + Vector3.UP * 0.8, Vector3.UP)
	var tier_names := ["", "  MINI-TURBO", "  SUPER-TURBO", "  ULTRA-TURBO"]
	_hud.text = "%s  (%s)\n%d km/h%s%s\n\nW/S or triggers: drive   A/D or stick: steer\nSpace/Shift or bumpers: hop + drift   R: reset   F1: swap driver   Q: look back" % [
		Roster.all()[_driver_index].display_name, Roster.all()[_driver_index].from_game,
		int(absf(player.speed) * 3.6),
		tier_names[player.drift_tier] if player.drifting else "",
		"  BOOST!" if player.boost_time > 0.0 else ""]


func _make_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4aa3ff")
	sm.sky_horizon_color = Color("bfe6ff")
	sm.ground_horizon_color = Color("bfe6ff")
	sm.ground_bottom_color = Color("6cc04a")
	sm.sun_angle_max = 30.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eef0f2")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color("cfeaff")
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _scatter_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var trunk := Toon.mat(Color("8a5a35"), 3.0)
	var leaves: Array[ShaderMaterial] = [Toon.mat(Color("3fae4a"), 3.0), Toon.mat(Color("5cc84f"), 3.0), Toon.mat(Color("2f9a5a"), 3.0)]
	var placed := 0
	var tries := 0
	while placed < 140 and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(-120, 240), 0, rng.randf_range(-200, 220))
		var c := track.to_global(track.curve.get_closest_point(track.to_local(p)))
		if Vector2(p.x - c.x, p.z - c.z).length() < track.road_width * 0.5 + 6.0:
			continue
		placed += 1
		var tree := Node3D.new()
		tree.position = p
		tree.rotation.y = rng.randf() * TAU
		var s := rng.randf_range(0.8, 1.6)
		tree.scale = Vector3.ONE * s
		add_child(tree)
		Toon.add(tree, Toon.tube(0.25, 0.35, 2.0, 8), trunk, Transform3D(Basis(), Vector3(0, 1.0, 0)))
		var lm := leaves[rng.randi() % leaves.size()]
		if rng.randf() < 0.5:
			Toon.add(tree, Toon.ball(1.5, 8, 12), lm, Transform3D(Basis(), Vector3(0, 3.0, 0)))
			Toon.add(tree, Toon.ball(1.0, 8, 12), lm, Transform3D(Basis(), Vector3(0.6, 3.9, 0.3)))
		else:
			Toon.add(tree, Toon.tube(0.0, 1.6, 3.2, 10), lm, Transform3D(Basis(), Vector3(0, 3.2, 0)))
			Toon.add(tree, Toon.tube(0.0, 1.2, 2.4, 10), lm, Transform3D(Basis(), Vector3(0, 4.6, 0)))
	# Puffy clouds.
	var cloud := Toon.mat(Color("ffffff"), 0.0)
	for i in 18:
		var c := Node3D.new()
		c.position = Vector3(rng.randf_range(-250, 350), rng.randf_range(40, 70), rng.randf_range(-300, 300))
		add_child(c)
		for j in 4:
			Toon.add(c, Toon.ball(rng.randf_range(4, 8), 8, 12), cloud,
				Transform3D(Basis(), Vector3(j * 6.0 - 9.0, rng.randf_range(-1, 2), rng.randf_range(-2, 2))))


func _make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(24, 18)
	_hud.add_theme_font_size_override("font_size", 22)
	_hud.add_theme_color_override("font_color", Color.WHITE)
	_hud.add_theme_color_override("font_outline_color", Color("1b1b40"))
	_hud.add_theme_constant_override("outline_size", 8)
	layer.add_child(_hud)
