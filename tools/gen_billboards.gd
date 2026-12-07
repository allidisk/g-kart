extends Node
## Renders Red Carpet Runway's billboards: Channel G's, and the products
## Tingot is paid to smile at. Each is a posed render of Tingot's own 3D
## model (floating cross-legged, smug, clicking his pointer) beside the
## product (built from simple shapes), with the ad's words, laid out flat to
## tracks/carpet/billboards/<id>.png (1024 x 512).
## Needs a renderer, so run it windowed (not --headless):
##   godot --path . res://tools/gen_billboards.tscn

const SIZE := Vector2i(1024, 512)
const OUT_DIR := "res://tracks/carpet/billboards"

## id: words, colours, which side Tingot is on, the product, and how he's
## posed for that ad's photo shoot (TingotDriver.ad_pose: expression, lean,
## nod, hand targets [left, right] from his shoulders (+x his right, -z his
## front), pointer), what he holds, and the camera: yaw (degrees off his
## front), zoom (<1 closer), head (frame his head and shoulders).
const ADS := [
	# The showman: grinning, presenting the TV with his pointer, other hand on his hip.
	{"id": "channel_g", "head": "CHANNEL G", "line": "Weeknights at 7. Stay tuned!", "bg": "1b2a5a", "ray": "26386a",
		"ink": "ffd23f", "line_ink": "ffffff", "tingot_left": false, "yaw": -18.0, "product": "tv",
		"pose": {"expr": "happy", "lean": 0.3, "nod": 0.2, "cock": false, "pointer": true,
			"hands": [Vector3(-0.2, -0.22, 0.06), Vector3(0.44, 0.14, -0.12)]}},
	# Mid-sip delight: can held up by his face, eyes wide, other hand flung out.
	{"id": "puff_pop", "head": "PUFF POP", "line": "The cloud-pink fizz that pops!", "bg": "f7b6d6", "ray": "fbd0e6",
		"ink": "c2185b", "line_ink": "6a1040", "tingot_left": false, "yaw": -30.0, "product": "can", "hold": "can",
		"pose": {"expr": "excited", "lean": 0.12, "nod": 0.0, "cock": false,
			"hands": [Vector3(-0.4, 0.22, -0.12), Vector3(0.3, 0.24, -0.24)]}},
	# The close-up: smugger than ever, one brow cocked, pointer tapping his brow.
	{"id": "brow_wow", "head": "BROW-WOW", "line": "Brow gel for brows that scheme.", "bg": "4a2a7a", "ray": "5d3994",
		"ink": "ffd23f", "line_ink": "f3e6ff", "tingot_left": true, "yaw": 22.0, "product": "gel", "head_shot": true,
		"pose": {"expr": "smug", "lean": 0.4, "nod": 0.7, "cock": true, "pointer": true,
			"hands": [Vector3(-0.1, -0.2, -0.22), Vector3(0.1, 0.44, -0.16)]}},
	# Breakfast champion: both arms up cheering, spoon in hand.
	{"id": "click_os", "head": "CLICK-O'S", "line": "Part of a winning breakfast!", "bg": "ffcf3a", "ray": "ffe07a",
		"ink": "d6352b", "line_ink": "5a2a00", "tingot_left": false, "yaw": -12.0, "product": "cereal", "hold": "spoon",
		"pose": {"expr": "happy", "lean": 0.2, "nod": 0.0, "cock": false,
			"hands": [Vector3(-0.32, 0.36, -0.06), Vector3(0.32, 0.36, -0.06)]}},
]


var root: Window


func _ready() -> void:
	root = get_tree().root
	await get_tree().process_frame   # (the root is busy adding us)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var vp := _viewport3d()
	var cam: Camera3D = vp.get_meta("cam")
	var key: DirectionalLight3D = vp.get_meta("key")
	var rim: DirectionalLight3D = vp.get_meta("rim")
	var def: CharacterDef = null
	for d in Roster.all():
		if d.id == "tingot":
			def = d
	for ad: Dictionary in ADS:
		# Tingot, floating smugly, pointer clicking. (His kart stays out of shot.)
		var k := Kart.new()
		k.setup(def)
		vp.add_child(k)
		k.set_physics_process(false)
		for i in 3:
			await get_tree().process_frame
		for c in k.find_children("*", "VisualInstance3D", true, false):
			if not k.driver.is_ancestor_of(c):
				(c as VisualInstance3D).visible = false
		# Strike this ad's pose (he floats, posed by hand for the photo).
		k.driver.set("ad_pose", ad.pose)
		var state := {"steer": 0.0, "throttle": 0.0, "speed_ratio": 0.0, "drifting": false, "drift_dir": 1, "drift_tier": 0,
			"boosting": false, "airborne": false, "spinning": false, "events": [] as Array[String], "finished": true}
		var dt := 1.0 / 30.0
		for i in 90:
			k.driver.drive(state, dt)
			await get_tree().process_frame
		if ad.has("hold"):
			_hold(k.driver, str(ad.hold))
			for i in 2:
				k.driver.drive(state, dt)
				await get_tree().process_frame
		_aim(cam, key, rim, k.driver, float(ad.yaw), Vector3.FORWARD, bool(ad.get("head_shot", false)))
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var tingot := vp.get_texture().get_image()
		k.queue_free()
		await get_tree().process_frame
		# The product.
		var prod := _product(str(ad.product))
		vp.add_child(prod)
		_aim(cam, key, rim, prod, -float(ad.yaw) * 0.6)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var product := vp.get_texture().get_image()
		prod.queue_free()
		await get_tree().process_frame
		var img := await _compose(ad, tingot, product)
		img.save_png(OUT_DIR + "/" + str(ad.id) + ".png")
		print("billboard ", ad.id)
	get_tree().quit()


func _viewport3d() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 768)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e6")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.15
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("ffd9f0")
	rim.light_energy = 0.8
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.current = true
	vp.set_meta("cam", cam)
	vp.set_meta("key", key)
	vp.set_meta("rim", rim)
	return vp


## Frame `n` from `yaw` degrees off its front, a touch from below (ads look up).
## `front`: the way it faces (karts face -Z, the products +Z).
## `head_shot`: frame just his head and shoulders (the top of the bounds).
func _aim(cam: Camera3D, key: DirectionalLight3D, rim: DirectionalLight3D, n: Node3D, yaw: float, front := Vector3.BACK, head_shot := false) -> void:
	var box := _bounds(n)
	if head_shot:
		var cut := box.size.y * 0.5
		box.position.y += cut
		box.size.y -= cut
	var fwd := front
	fwd = fwd.normalized()
	var dir := fwd.rotated(Vector3.UP, deg_to_rad(yaw))
	var right := dir.cross(Vector3.UP).normalized()
	dir = dir.rotated(right, deg_to_rad(6.0))
	var centre := box.get_center()
	var radius := box.size.length() * 0.5
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * (0.78 if head_shot else 0.86)
	cam.global_position = centre + dir.normalized() * dist
	cam.look_at(centre, Vector3.UP)
	key.look_at_from_position(cam.global_position + Vector3.UP * 6.0 + right * 4.0, centre, Vector3.UP)
	rim.look_at_from_position(centre - dir * 6.0 + Vector3.UP * 3.0, centre, Vector3.UP)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		if c is CPUParticles3D or c is GPUParticles3D or c is Label3D:
			continue
		var vi := c as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		if b.size.length() < 0.001:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


## Put a prop in his right hand (upright, gripped round its middle).
func _hold(driver: Node3D, kind: String) -> void:
	var arms: Array = driver.get("_arms")
	var hand: Node3D = (arms[1] as ToonArm).hand
	var prop := Node3D.new()
	prop.top_level = true
	hand.add_child(prop)
	var s := driver.global_basis.get_scale().x
	match kind:
		"can":
			var can := _product("can")
			prop.add_child(can)
			can.position = Vector3(0, -0.55, 0)
			prop.global_transform = Transform3D(driver.global_basis.orthonormalized().scaled(Vector3.ONE * 0.27 * s), hand.global_position)
		"spoon":
			var steel := _m("c9ccd6", 0.9)
			Toon.add(prop, Toon.tube(0.035, 0.045, 1.0, 10), steel, Transform3D(Basis(), Vector3(0, 0.3, 0)))
			Toon.add(prop, Toon.ball(0.16, 10, 14), steel, Transform3D(Basis().scaled(Vector3(0.9, 1.3, 0.45)), Vector3(0, 0.9, 0)))
			prop.global_transform = Transform3D(driver.global_basis.orthonormalized().scaled(Vector3.ONE * 0.22 * s), hand.global_position)


# --- Products --------------------------------------------------------------------------

func _m(c: String, gloss := 0.3) -> Material:
	return Toon.mat(Color(c), 3.0, gloss)


func _word(parent: Node3D, text: String, size: int, col: String, at: Vector3, px := 0.004) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.num_font()
	l.font_size = size
	l.pixel_size = px
	l.modulate = Color(col)
	l.outline_modulate = Color("1b1b40")
	l.outline_size = 18
	l.position = at
	parent.add_child(l)


func _product(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"can":
			# A pink soda can with a cloud band and a ring-pull.
			Toon.add(root, Toon.tube(0.33, 0.33, 1.1, 32), _m("f48fb1", 0.6), Transform3D(Basis(), Vector3(0, 0.55, 0)))
			Toon.add(root, Toon.tube(0.336, 0.336, 0.36, 32), _m("ffffff", 0.2), Transform3D(Basis(), Vector3(0, 0.62, 0)))
			Toon.add(root, Toon.tube(0.28, 0.33, 0.08, 32), _m("c9ccd6", 0.8), Transform3D(Basis(), Vector3(0, 1.14, 0)))
			Toon.add(root, Toon.tube(0.33, 0.28, 0.06, 32), _m("c9ccd6", 0.8), Transform3D(Basis(), Vector3(0, -0.02, 0)))
			Toon.add(root, Toon.tube(0.07, 0.07, 0.02, 12), _m("9aa0ad", 0.8), Transform3D(Basis(), Vector3(0.08, 1.19, 0.05)))
			# (Little cloud puffs along the band's top edge, clear of the name.)
			for i in 7:
				var a := -1.2 + i * 0.4
				Toon.add(root, Toon.ball(0.07, 8, 12), _m("ffffff"), Transform3D(Basis(), Vector3(sin(a) * 0.32, 0.86, cos(a) * 0.32)))
			_word(root, "PUFF\nPOP", 56, "c2185b", Vector3(0, 0.56, 0.36), 0.0032)
			for i in 6:
				Toon.add(root, Toon.ball(0.04 + 0.02 * (i % 3), 8, 12), _m("ffe3f1"), Transform3D(Basis(), Vector3(0.45 + 0.06 * sin(i * 2.0), 0.3 + i * 0.17, 0.1)))
		"gel":
			# A squat purple jar with a gold lid, and a little brush.
			Toon.add(root, Toon.tube(0.42, 0.45, 0.5, 32), _m("8e5bd6", 0.6), Transform3D(Basis(), Vector3(0, 0.25, 0)))
			Toon.add(root, Toon.tube(0.46, 0.46, 0.22, 32), _m("f2b632", 0.8), Transform3D(Basis(), Vector3(0, 0.61, 0)))
			_word(root, "BROW\nWOW", 64, "ffd23f", Vector3(0, 0.26, 0.46), 0.003)
			var brush := Node3D.new()
			brush.transform = Transform3D(Basis(Vector3.BACK, -0.9), Vector3(0.65, 0.5, 0.1))
			root.add_child(brush)
			Toon.add(brush, Toon.tube(0.035, 0.035, 0.8, 12), _m("1b1b40"), Transform3D(Basis(), Vector3(0, 0.4, 0)))
			Toon.add(brush, Toon.soft_box(Vector3(0.12, 0.16, 0.06)), _m("4a2a10"), Transform3D(Basis(), Vector3(0, 0.86, 0)))
		"cereal":
			# A cereal box and a full bowl.
			Toon.add(root, Toon.soft_box(Vector3(0.8, 1.15, 0.28), 8.0), _m("d6352b"), Transform3D(Basis(Vector3.UP, 0.25), Vector3(-0.25, 0.58, 0)))
			_word(root, "CLICK-\nO'S", 54, "ffd23f", Vector3(-0.21, 0.72, 0.2), 0.0034)
			Toon.add(root, Toon.tube(0.42, 0.26, 0.3, 32), _m("ffffff", 0.5), Transform3D(Basis(), Vector3(0.45, 0.15, 0.35)))
			Toon.add(root, Toon.tube(0.4, 0.4, 0.02, 32), _m("fff7e8"), Transform3D(Basis(), Vector3(0.45, 0.29, 0.35)))
			for i in 9:
				var a := i * 2.4
				var ring := TorusMesh.new()
				ring.inner_radius = 0.025
				ring.outer_radius = 0.07
				Toon.add(root, ring, _m("ffb43a"), Transform3D(Basis(Vector3.RIGHT, 0.4 + i * 0.3), Vector3(0.45 + cos(a) * 0.22 * (i % 3) * 0.5, 0.33, 0.35 + sin(a) * 0.2 * (i % 3) * 0.5)))
		_:
			# Channel G: an old TV set with the G on screen.
			Toon.add(root, Toon.soft_box(Vector3(1.3, 1.0, 0.8), 6.0), _m("26386a"), Transform3D(Basis(), Vector3(0, 0.75, 0)))
			Toon.add(root, Toon.soft_box(Vector3(0.95, 0.72, 0.1), 6.0), Toon.mat(Color("3a6ea8"), 2.0, 0.6, 0.4), Transform3D(Basis(), Vector3(-0.1, 0.77, 0.38)))
			_word(root, "G", 220, "ffd23f", Vector3(-0.1, 0.77, 0.45), 0.004)
			for s: float in [-1.0, 1.0]:
				Toon.add(root, Toon.tube(0.02, 0.02, 0.6, 8), _m("8a93a3"), Transform3D(Basis(Vector3.BACK, 0.5 * s), Vector3(0.15 * s, 1.45, 0)))
				Toon.add(root, Toon.tube(0.06, 0.06, 0.3, 12), _m("1b1b40"), Transform3D(Basis(), Vector3(0.45 * s, 0.12, 0.0)))
			Toon.add(root, Toon.ball(0.07), _m("f2b632"), Transform3D(Basis(), Vector3(0.5, 0.95, 0.4)))
			Toon.add(root, Toon.ball(0.07), _m("f2b632"), Transform3D(Basis(), Vector3(0.5, 0.7, 0.4)))
	return root


# --- Layout ----------------------------------------------------------------------------

func _compose(ad: Dictionary, tingot: Image, product: Image) -> Image:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(str(ad.bg))
	bg.size = Vector2(SIZE)
	vp.add_child(bg)
	# Sunburst rays from behind Tingot.
	var left: bool = ad.tingot_left
	var focus := Vector2(260 if left else 764, 300)
	for i in 18:
		if i % 2 == 1:
			continue
		var a0 := i * TAU / 18.0
		var a1 := (i + 1) * TAU / 18.0
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([focus, focus + Vector2.from_angle(a0) * 1400.0, focus + Vector2.from_angle(a1) * 1400.0])
		ray.color = Color(str(ad.ray))
		vp.add_child(ray)
	# Frame.
	var frame := ReferenceRect.new()
	frame.size = Vector2(SIZE)
	frame.border_color = Color.WHITE
	frame.border_width = 14.0
	frame.editor_only = false
	var t_rect := TextureRect.new()
	t_rect.texture = ImageTexture.create_from_image(tingot)
	t_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t_rect.size = Vector2(560, 560)
	t_rect.position = Vector2(-30 if left else 494, -20)
	vp.add_child(t_rect)
	var p_rect := TextureRect.new()
	p_rect.texture = ImageTexture.create_from_image(product)
	p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_rect.size = Vector2(300, 300)
	p_rect.position = Vector2(700 if left else 24, 200)
	vp.add_child(p_rect)
	# The words, on the side away from Tingot.
	var col_x := 500.0 if left else 40.0
	var head := UIStyle.num_label(str(ad.head), 96 if str(ad.head).length() <= 7 else 82, Color(str(ad.ink)))
	head.position = Vector2(col_x, 28)
	head.size = Vector2(500, 120)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_color_override("font_outline_color", Color("1b1b40"))
	head.add_theme_constant_override("outline_size", 22)
	vp.add_child(head)
	var line := UIStyle.small_label(str(ad.line), 30, Color(str(ad.line_ink)))
	line.position = Vector2(col_x, 142)
	line.size = Vector2(500, 50)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_color_override("font_outline_color", Color("1b1b40"))
	line.add_theme_constant_override("outline_size", 8 if str(ad.bg) == "1b2a5a" or str(ad.bg) == "4a2a7a" else 0)
	vp.add_child(line)
	vp.add_child(frame)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
