class_name ArloBotDriver
extends Driver
## Arlo and Zip, from Arlo the Robot (built from Arlo 3's approved sprites in
## ../arlo-robot-3/scripts/gfx/arlo3_art.gd and zip3_art.gd). Both are
## Japanese-mascot robots with a CRT for a head: the face is pixel art on the
## screen, in the game's own 9-bit palette, so expressions are new screen
## faces drawn the same way (no new parts). Thin wire antennae with round
## bulbs spring about on every bump; the upper body sways on its hips like a
## toy; mitts on the wheel. Each one's own script builds the body and legs
## and sets the sizes and faces below.
##
## Sizes in metres from the hips (the seat); forward is -Z, +X their right.

## The palette line, Genesis style: index -> [r, g, b] in 0..7 (index 1 = 1st entry).
var pal: Array = []
## Screen faces: name -> rows of "tokens" ("c*n" = n pixels of colour c).
var faces := {}
## Which face each expression shows (missing = `face_neutral`).
var face_for := {}
var face_neutral := "cool"
## Shown for a frame now and then while cruising ("" = never blinks).
var face_blink := ""

## The CRT: casing size, centre height, screen size, casing colours.
var head_size := Vector3(0.44, 0.34, 0.34)
var head_y := 0.62
var screen_size := Vector2(0.36, 0.27)
var casing := Color.RED
var casing_dark := Color.DARK_RED
var casing_light := Color.PINK
## Antennae: [root on the head (head space), tip (head space)] each.
var antennae: Array = []
var bulb := Color.ORANGE
var bulb_r := 0.04
var wire := Color.GRAY
## Arms: shoulders (upper-body space), lengths, thickness, colours.
var shoulders: Array[Vector3] = [Vector3(-0.12, 0.3, -0.02), Vector3(0.12, 0.3, -0.02)]
var arm_len := Vector2(0.22, 0.22)
var arm_r := 0.022
var arm_col := Color.BLUE
var mitt_col := Color.WHITE
var mitt_r := 0.055
## Seat offset (raise small ones, move forward to reach).
var sit := Vector3.ZERO

var upper: Node3D       # torso, head and arms: sways on the hips
var head: Node3D
var _screen_mat: StandardMaterial3D
var _face_tex := {}
var _shown := ""
var _arms: Array[ToonArm] = []
var _thumb: Node3D
var _ants: Array[Node3D] = []
var _ant := Vector2.ZERO
var _ant_v := Vector2.ZERO
var _tilt := Vector2.ZERO
var _tilt_v := Vector2.ZERO
var _bob := 0.0
var _bob_v := 0.0
var _yaw := 0.0
var _blink_in := 3.0
var _blink_left := 0.0
var _last_steer := 0.0


func _ready() -> void:
	position += sit
	upper = Node3D.new()
	upper.name = "Upper"
	add_child(upper)
	_build_body()
	_build_head()
	_build_arms()
	_show_face(face_neutral)


## The torso, legs and anything else (each robot's own).
func _build_body() -> void:
	pass


# --- Pixel colours and faces -----------------------------------------------------

## A palette index as a colour (9-bit, like the console).
func pc(i: int) -> Color:
	var c: Array = pal[i - 1]
	return Color(c[0] / 7.0, c[1] / 7.0, c[2] / 7.0)


func _face_texture(name: String) -> ImageTexture:
	if _face_tex.has(name):
		return _face_tex[name]
	var rows: Array = faces[name]
	var grid: Array = []
	var w := 0
	for r: String in rows:
		var line: Array[int] = []
		for tok: String in r.split(" ", false):
			var n := 1
			var c := tok
			if tok.contains("*"):
				c = tok.get_slice("*", 0)
				n = int(tok.get_slice("*", 1))
			for k in n:
				line.append(c.hex_to_int())
		w = maxi(w, line.size())
		grid.append(line)
	var img := Image.create(w, grid.size(), false, Image.FORMAT_RGBA8)
	for y in grid.size():
		var line: Array = grid[y]
		for x in line.size():
			var i: int = line[x]
			# (3 = the casing showing round the screen's rounded corners.)
			img.set_pixel(x, y, casing if i == 3 else pc(i))
	var tex := ImageTexture.create_from_image(img)
	_face_tex[name] = tex
	return tex


func _show_face(name: String) -> void:
	if not faces.has(name):
		name = face_neutral
	if name == _shown:
		return
	_shown = name
	_screen_mat.albedo_texture = _face_texture(name)
	_screen_mat.emission_texture = _screen_mat.albedo_texture


# --- The CRT head ----------------------------------------------------------------

func _build_head() -> void:
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, head_y, 0)
	upper.add_child(head)
	var red := Toon.mat(casing, 3.5, 0.15, 0.0, 0.2)
	var dark := Toon.mat(casing_dark, 3.0, 0.0, 0.0, 0.0)
	Toon.add(head, Toon.soft_box(head_size, 5.0), red, Transform3D.IDENTITY, "Casing")
	# The picture tube bulging out the back.
	var tube_r := minf(head_size.x, head_size.y) * 0.36
	Toon.add(head, Toon.tube(tube_r * 0.7, tube_r, head_size.z * 0.42, 20), dark,
		Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0, head_size.z * 0.62)), "Tube")
	# A light rim round the front (the sprite's highlight edge).
	var rim := Toon.mat(casing_light, 2.0, 0.0, 0.0, 0.0)
	Toon.add(head, Toon.soft_box(Vector3(head_size.x * 0.96, head_size.y * 0.94, 0.02), 6.0), rim,
		Transform3D(Basis(), Vector3(0, 0.002, -head_size.z * 0.5 + 0.006)), "Rim")
	# The screen.
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_screen_mat.emission_enabled = true
	_screen_mat.emission_energy_multiplier = 0.25
	var q := QuadMesh.new()
	q.size = screen_size
	var s := MeshInstance3D.new()
	s.name = "Screen"
	s.mesh = q
	s.material_override = _screen_mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -head_size.z * 0.5 - 0.006))
	head.add_child(s)
	# Antennae.
	var w_mat := Toon.mat(wire, 2.0, 0.0, 0.0, 0.0)
	var b_mat := Toon.mat(bulb, 2.5, 0.3, 0.15, 0.3)
	for a: Array in antennae:
		var root: Vector3 = a[0]
		var tip: Vector3 = a[1]
		var piv := Node3D.new()
		piv.name = "Antenna"
		piv.position = root
		head.add_child(piv)
		var mid := (tip - root) * 0.5 + Vector3(0, 0.015, 0)
		var path := Toon.smooth_path(PackedVector3Array([Vector3.ZERO, mid, tip - root]), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(0.009)
		Toon.add(piv, Toon.sweep(path, radii, 6), w_mat)
		Toon.add(piv, Toon.ball(bulb_r, 8, 14), b_mat, Transform3D(Basis(), tip - root))
		_ants.append(piv)


# --- Arms --------------------------------------------------------------------------

func _build_arms() -> void:
	var m := Toon.mat(arm_col, 2.5, 0.0, 0.0, 0.0)
	var mitt := Toon.mat(mitt_col, 3.0, 0.1, 0.0, 0.2)
	for i in 2:
		var arm := ToonArm.new()
		arm.upper_len = arm_len.x
		arm.fore_len = arm_len.y
		arm.radius = arm_r
		add_child(arm)
		arm.build(m)
		Toon.add(arm.hand, Toon.ball(mitt_r, 10, 18), mitt, Transform3D(Basis().scaled(Vector3(1.0, 0.9, 1.1)), Vector3(0, 0, -mitt_r * 0.6)))
		_arms.append(arm)
	# A thumb on the right mitt for a thumbs-up (hidden till then).
	_thumb = Node3D.new()
	_arms[1].hand.add_child(_thumb)
	Toon.add(_thumb, Toon.capsule(mitt_r * 0.36, mitt_r * 1.3), mitt, Transform3D(Basis(), Vector3(0, mitt_r * 0.95, -mitt_r * 0.6)))
	_thumb.visible = false


## Where each hand goes this frame (driver space). Override for poses.
func hand_targets(grips: Array[Vector3]) -> Array[Vector3]:
	return grips


func _place_arms() -> void:
	var grips := grip_points()
	var goal := hand_targets(grips)
	for i in 2:
		var sh := upper.global_transform * shoulders[i]
		var side := -1.0 if i == 0 else 1.0
		var pole := global_transform.basis * Vector3(side * 0.8, -0.6, 0.4)
		_arms[i].reach(sh, global_transform * goal[i], sh + pole)


# --- Every frame ---------------------------------------------------------------------

func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var dt := minf(delta, 0.05)
	var steer: float = state.steer
	var target := Vector2(0.04, steer * 0.16)
	if state.drifting:
		target = Vector2(0.1, state.drift_dir * 0.26)
	if state.boosting:
		target.x = -0.2
	if state.spinning:
		target = Vector2(sin(t * 13.0), cos(t * 13.0)) * 0.25
	for e: String in state.events:
		match e:
			"land":
				_tilt_v.x += 3.0
				_bob_v -= 2.5
				_ant_v.x += 14.0
			"hop":
				_bob_v += 2.0
				_ant_v.x -= 8.0
			"bump":
				_tilt_v.y += randf_range(-4.0, 4.0)
				_ant_v += Vector2(randf_range(-10, 10), randf_range(-12, 12))
			"boost":
				_tilt_v.x -= 4.0
				_ant_v.x += 10.0
	_ant_v.y += (steer - _last_steer) * 40.0
	_last_steer = steer
	_tilt_v += (120.0 * (target - _tilt) - 9.0 * _tilt_v) * dt
	_tilt += _tilt_v * dt
	_bob_v += (-240.0 * _bob - 9.0 * _bob_v) * dt
	_bob += _bob_v * dt
	_ant_v += (-160.0 * _ant - 5.0 * _ant_v) * dt
	_ant += _ant_v * dt
	_ant = _ant.limit_length(0.8)
	_yaw = lerpf(_yaw, -steer * 0.35 - (state.drift_dir * 0.25 if state.drifting else 0.0), minf(dt * 7.0, 1.0))

	upper.rotation = Vector3(-_tilt.x, 0.0, -_tilt.y)
	var shake := 0.0
	var wob := Vector2.ZERO
	match expression:
		"angry":
			shake = sin(t * 24.0) * 0.12
		"dizzy":
			wob = Vector2(sin(t * 7.0), cos(t * 7.0)) * 0.18
	head.position.y = head_y + _bob * 0.12
	head.rotation = Vector3(-_bob * 0.5 + wob.x, _yaw + shake, wob.y)
	for a in _ants:
		a.rotation = Vector3(_ant.x * 0.6 + 0.08 * sin(t * 3.0), 0.0, -_ant.y * 0.6)
	_pose(state, dt)
	_place_arms()
	# The face, with a blink now and then.
	var f: String = face_for.get(expression, face_neutral)
	if face_blink != "" and f == face_neutral:
		_blink_in -= dt
		if _blink_in <= 0.0:
			_blink_in = randf_range(2.5, 5.0)
			_blink_left = 0.11
		if _blink_left > 0.0:
			_blink_left -= dt
			f = face_blink
	_show_face(_cheer_face(f))


## Extra posing each frame (victory poses, tricks). Override.
func _pose(_state: Dictionary, _dt: float) -> void:
	pass


## The face during a victory pose (override); otherwise `f`.
func _cheer_face(f: String) -> String:
	return f


## 0..1..0 with eased ramps: up over a..b, held to c, down by d (p = 0..1).
static func hold(p: float, a: float, b: float, c: float, d: float) -> float:
	if p < 0.0:
		return 0.0
	return smoothstep(a, b, p) * (1.0 - smoothstep(c, d, p))


## A thin limb along `pts` (driver space), as a static mesh.
func limb(parent: Node3D, pts: Array, r: float, m: Material) -> void:
	var path := Toon.smooth_path(PackedVector3Array(pts), 5)
	var radii: Array = []
	for i in path.size():
		radii.append(r)
	Toon.add(parent, Toon.sweep(path, radii, 8), m)
