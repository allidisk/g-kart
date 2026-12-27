extends Node3D
## Grand Prix trophy ceremony: the cup's top three on a podium in their karts
## (winner in the middle), striking their victory poses under confetti, with
## the final points table alongside. Enter goes back to the menu.
## A test run (--autopilot) quits by itself.

const STEPS := [
	# [place, x, height, colour]
	[1, 2.25, 0.75, UIStyle.SILVER],   # (the camera looks from -Z, so +X is screen left)
	[0, 0.0, 1.2, UIStyle.GOLD],
	[2, -2.25, 0.5, UIStyle.BRONZE],
]

var _karts: Array[Kart] = []
var _cam: Camera3D
var _t := 0.0
var _hint: Label
var _leaving := false
var _auto := OS.get_cmdline_user_args().has("--autopilot")
var _you := -1          # your final place in the cup
var _trophy_shown := false
var _trophy: Trophy
var _trophy_t := -9.0
var _result: Label


func _ready() -> void:
	var table := GrandPrix.table()
	_world()
	for s: Array in STEPS:
		var place: int = s[0]
		if place >= table.size():
			continue
		_step(place, s[1], s[2], s[3], str(table[place][0]))
	_confetti()
	_ui(table)
	Sfx.ui("finish")
	if _karts.size() > 1 and _karts[1].voice:
		_karts[1].voice.say.call_deferred("win")   # (the winner: middle step)
	if OS.get_cmdline_user_args().has("--racelog"):
		print("GP CUP %s: %s" % [GrandPrix.cup, ", ".join(table.map(func(e: Array) -> String: return "%s %d" % [e[0], e[1]]))])


func _world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UIStyle.NAVY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, 160, 0)
	key.light_energy = 1.15
	key.shadow_enabled = true
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -25, 0)
	rim.light_color = Color("9fd8ff")
	rim.light_energy = 0.6
	add_child(rim)
	# Stage floor: a big ice-blue disc with a gold rim.
	Toon.add(self, Toon.tube(7.5, 7.5, 0.2, 64), Toon.mat(Color("4a6a9a"), 3.0, 0.2), Transform3D(Basis(), Vector3(0, -0.1, 0)))
	Toon.add(self, Toon.tube(7.7, 7.7, 0.12, 64), Toon.mat(UIStyle.GOLD, 3.0, 0.5), Transform3D(Basis(), Vector3(0, -0.16, 0)))
	_cam = Camera3D.new()
	_cam.fov = 38.0
	add_child(_cam)
	_cam.current = true


## A podium step with its number, and that driver's kart on top.
func _step(place: int, x: float, h: float, col: Color, id: String) -> void:
	Toon.add(self, Toon.box(Vector3(2.1, h, 2.0)), Toon.mat(Color("f4f6fb"), 3.0, 0.3), Transform3D(Basis(), Vector3(x, h * 0.5, 0)))
	Toon.add(self, Toon.box(Vector3(2.16, 0.14, 2.06)), Toon.mat(col, 3.0, 0.5), Transform3D(Basis(), Vector3(x, h - 0.02, 0)))
	var num := Label3D.new()
	num.text = str(place + 1)
	num.font = UIStyle.num_font()
	num.font_size = 140
	num.pixel_size = 0.004
	num.modulate = col
	num.outline_size = 28
	num.outline_modulate = UIStyle.NAVY
	num.position = Vector3(x, h * 0.5, -1.02)
	num.rotation.y = PI
	add_child(num)
	var def := Roster.find(id)
	if def == null:
		return
	var k := Kart.new()
	k.setup(def, _build_of(id))
	k.voice.flat = true
	add_child(k)
	k.set_physics_process(false)
	k.position = Vector3(x, h + 0.05, 0)
	k.rotation.y = 0.0   # (karts face -Z: towards the camera)
	k.finished = true
	_karts.append(k)
	k.scale = Vector3.ONE * 0.01
	var tw := k.create_tween()
	tw.tween_interval(0.5 + (2 - place) * 0.45)
	tw.tween_property(k, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if k.driver:
		k.driver.express("happy", 60.0)


## The kart a player raced in (CPUs: the one they had all cup).
func _build_of(id: String) -> Dictionary:
	var i := GameSettings.party_index(id)
	if i >= 0:
		return GameSettings.party[i].get("build", {})
	return GameSettings.builds.get(id, {}) if id == GrandPrix.player else GrandPrix.builds.get(id, {})


func _confetti() -> void:
	var colors := [UIStyle.GOLD, UIStyle.RED, UIStyle.GREEN, UIStyle.ICE, Color("ff5fd2")]
	for c: Color in colors:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 4.0
		p.preprocess = 2.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(5.5, 0.1, 2.5)
		p.direction = Vector3.DOWN
		p.spread = 20.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.2
		p.gravity = Vector3(0, -1.2, 0)
		p.angular_velocity_min = -300.0
		p.angular_velocity_max = 300.0
		p.particle_flag_rotate_y = true
		var mesh := Toon.box(Vector3(0.09, 0.01, 0.06))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = c
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material = mat
		p.mesh = mesh
		add_child(p)
		p.position = Vector3(0, 5.5, 0)


func _ui(table: Array) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var logo := UIStyle.logo_label("G-Kart", 92, UIStyle.GOLD)
	logo.position = Vector2(48, 14)
	root.add_child(logo)
	var cup := UIStyle.small_label(str(GrandPrix.cup_info().name), 56, Color.WHITE)
	cup.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cup.size = Vector2(1000, 64)
	cup.position = Vector2(-500, 22)
	root.add_child(cup)
	if not table.is_empty():
		var win := Roster.find(str(table[0][0]))
		var champ := UIStyle.num_label("CHAMPION: %s" % (win.display_name if win else str(table[0][0])).to_upper(), 36, UIStyle.GOLD)
		champ.set_anchors_preset(Control.PRESET_CENTER_TOP)
		champ.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		champ.size = Vector2(1000, 44)
		champ.position = Vector2(-500, 90)
		root.add_child(champ)
	# Final points down the right.
	var board := PanelContainer.new()
	var sb := UIStyle.panel_box(UIStyle.GOLD, 22, 5)
	sb.set_content_margin_all(14)
	board.add_theme_stylebox_override("panel", sb)
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	board.position = Vector2(-430, 160)
	root.add_child(board)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	board.add_child(v)
	var you := -1
	for i in table.size():
		var id := str(table[i][0])
		var mine := (id == GrandPrix.player or GameSettings.party_index(id) >= 0)
		if mine and you < 0:   # (split screen: the best placed player)
			you = i
			_you = i
			# Keep the trophy (it may open a cup). A test run on autopilot doesn't.
			var args := OS.get_cmdline_user_args()
			if not args.has("--autopilot") or args.has("--countraces"):
				Unlocks.cup_done(GrandPrix.cup, i)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var pl := UIStyle.num_label("".join(UIStyle.place_parts(i)), 22, UIStyle.place_color(i))
		pl.custom_minimum_size.x = 64
		h.add_child(pl)
		var def := Roster.find(id)
		var n := UIStyle.small_label((GameSettings.party_tag(id) + def.display_name) if def else id, 22, UIStyle.GOLD if mine else Color.WHITE)
		n.custom_minimum_size.x = 220
		h.add_child(n)
		var pts := UIStyle.num_label(str(table[i][1]), 22, UIStyle.GOLD if mine else Color.WHITE)
		pts.custom_minimum_size.x = 50
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pts)
	if you >= 0:
		var line := "YOU WON THE CUP!" if you == 0 else "YOU FINISHED %s" % "".join(UIStyle.place_parts(you))
		if GameSettings.is_split():
			var who := "PLAYER %d" % (GameSettings.party_index(str(table[you][0])) + 1)
			line = who + (" WON THE CUP!" if you == 0 else " FINISHED %s" % "".join(UIStyle.place_parts(you)))
		var y := UIStyle.num_label(line, 40, UIStyle.GOLD if you < 3 else Color.WHITE)
		y.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y.size = Vector2(1000, 50)
		y.position = Vector2(-500, -120)
		root.add_child(y)
		_result = y
	_hint = UIStyle.small_label("Enter / A: back to the menu", 26, UIStyle.ICE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(1000, 40)
	_hint.position = Vector2(-500, -58)
	root.add_child(_hint)


func _process(delta: float) -> void:
	_t += delta
	# A slow sway round the front of the podium (+X is screen left from here).
	var a := sin(_t * 0.25) * 0.35
	_cam.look_at_from_position(Vector3(sin(a) * 11.0 - 2.6, 4.0, -cos(a) * 11.0), Vector3(-2.6, 1.4, 0), Vector3.UP)   # (aimed right of the podium: it sits left, clear of the points board)
	_hint.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
	var no_events: Array[String] = []
	for k in _karts:
		k.body.animate(0.0, 0.0, delta)
		if k.driver:
			k.driver.drive({
				"steer": 0.0, "throttle": 0.0, "speed_ratio": 0.0,
				"drifting": false, "drift_dir": 0, "drift_tier": 0, "boosting": false,
				"airborne": false, "spinning": false, "finished": true, "events": no_events,
			}, delta)
	if _trophy:
		_trophy.rotation.y += delta * 0.9
		_trophy.position.y = sin(_t * 1.6) * 0.05
	if _leaving:
		return
	# Top three? Your trophy comes in once everyone's on the podium (or
	# straight away if you press on).
	var trophy_due := _you >= 0 and _you < 3 and not _trophy_shown
	if trophy_due and (_t > 3.0 or (Input.is_action_just_pressed("ui_accept") and _t > 1.0)):
		_show_trophy(_you)
		_trophy_t = _t
		return
	if trophy_due:
		return
	if (Input.is_action_just_pressed("ui_accept") and _t > 1.5 and _t - _trophy_t > 1.0) or (_auto and _t > 7.0):
		_leaving = true
		Sfx.ui("ui_ok")
		GrandPrix.finish()
		if _auto:
			get_tree().quit()
		else:
			get_tree().change_scene_to_file("res://scenes/menu.tscn")


## Your trophy (if you made the top three): it drops in over the ceremony
## and spins, shining, with its name underneath.
func _show_trophy(place: int) -> void:
	_trophy_shown = true
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(UIStyle.NAVY, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.size = Vector2(620, 620)
	box.position = Vector2(-310, -360)
	box.pivot_offset = Vector2(310, 310)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6e0")
	env.ambient_light_energy = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 150, 0)
	key.light_energy = 1.3
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -30, 0)
	rim.light_color = Color("9fd8ff")
	rim.light_energy = 0.7
	vp.add_child(rim)
	_trophy = Trophy.make(place, str(GrandPrix.cup_info().name), str(GrandPrix.cup_info().get("topper", "star")))
	vp.add_child(_trophy)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.0, -6.6), Vector3(0, 1.5, 0))
	cam.current = true
	# Sparkles round it.
	var sp := CPUParticles3D.new()
	sp.amount = 26
	sp.lifetime = 1.4
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 1.2
	sp.gravity = Vector3.ZERO
	sp.initial_velocity_min = 0.05
	sp.initial_velocity_max = 0.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	sp.scale_amount_curve = curve
	var star := Toon.box(Vector3(0.07, 0.07, 0.01))
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Trophy.SHINE[place]
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	star.material = sm
	sp.mesh = star
	sp.position = Vector3(0, 1.4, 0)
	vp.add_child(sp)
	var title := UIStyle.num_label("%s TROPHY" % Trophy.NAMES[place], 58, UIStyle.place_color(place))
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1000, 70)
	title.position = Vector2(-500, 250)
	layer.add_child(title)
	# Drop in, settle, spin.
	box.scale = Vector2.ONE * 0.2
	box.modulate.a = 0.0
	title.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "color:a", 0.72, 0.4)
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.tween_property(box, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(title, "modulate:a", 1.0, 0.3).set_delay(0.45)
	Sfx.ui("finish")
	_hint.reparent(layer)
	if _result:
		_result.reparent(layer)
