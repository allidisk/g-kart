extends BingitSkater
## Drakos, from Bingit Hockey (art by Flintdisk). A tall grey block with a
## wavy red stripe running over his head and down his right side past the
## eye, and a stitched scar on the back of his head.

const STRIPE := Color("e0281e")


func _init() -> void:
	color = Color("9a9ca3")
	height = 1.15
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.015, 0.13, 0.16, 0.0],
		[0.05, 0.2, 0.24, 0.0],
		[0.12, 0.22, 0.27, 0.0],
		[0.45, 0.21, 0.26, 0.0],
		[0.75, 0.2, 0.25, 0.0],
		[0.88, 0.19, 0.235, 0.0],
		[0.95, 0.16, 0.2, 0.0],
		[0.99, 0.1, 0.12, 0.0],
		[1.0, 0.02, 0.03, 0.0],
	]
	eye_y = 0.72
	eye_z = -0.29
	eye_spacing = 0.095
	eye_size = Vector3(0.12, 0.14, 0.085)
	pupil_size = 0.058
	body_painter = _paint
	trick_time = 1.0


## Red stripe: a wavy band down his right side (just behind the eye), which
## carries on up over the crown of his head.
func _paint(angle: float, y: float) -> Color:
	if y < 0.32:
		return color
	var centre := 335.0 + sin(y * 9.0) * 8.0
	var width := 14.0 + (y - 0.32) * 8.0
	var d := absf(wrapf(angle - centre, -180.0, 180.0))
	if d < width or y > 0.985:
		return STRIPE
	return color


func _extras(_body: Node3D) -> void:
	# A stitched scar: one line with little cross stitches, back of the head.
	var stitch := Toon.mat(Color("3d3d46"), 0.0, 0.0, 0.0, 0.0)
	var top := surface(150.0, 0.93, 0.005)
	var bottom := surface(150.0, 0.7, 0.006)
	var d := top - bottom
	var up := d.normalized()
	var normal := Vector3(bottom.x, 0.0, bottom.z).normalized()
	var x := up.cross(normal).normalized()
	add_part(Toon.box(Vector3(0.015, d.length(), 0.012)), Transform3D(Basis(x, up, normal), (top + bottom) * 0.5), stitch)
	for i in 4:
		var p := bottom.lerp(top, (i + 0.5) / 4.0)
		var n := Vector3(p.x, 0.0, p.z).normalized()
		add_part(Toon.box(Vector3(0.07, 0.014, 0.012)), Transform3D(Basis(x, up, normal), p + n * 0.003), stitch)


# --- Cheer: out comes his runed stick ------------------------------------------------

## The stick from his Bingit drawing: a brown shaft and a grey blade marked
## with his red runes (characters/drakos/runes.png, traced off the drawing).
## Like every Bingit skater he has no arms: the stick floats beside him, the
## way it does in his game. It pops out, rises overhead blade-up with the runes
## glowing, gives a twirl, and pops away again.
const STICK_LEN := 1.2
const RUNES := preload("res://characters/drakos/runes.png")
var _stick: Node3D
var _rune_mats: Array[StandardMaterial3D] = []
var _swung := false


func _ready() -> void:
	super._ready()
	cheer_time = 1.25
	_stick = Node3D.new()
	_stick.name = "RunedStick"
	_stick.visible = false
	add_child(_stick)
	var wood := Toon.mat(Color("8a5a2b"), 3.0, 0.0, 0.0, 0.0)
	var grey := Toon.mat(Color("8b8d95"), 3.0, 0.0, 0.0, 0.0)
	# (Stick space: the grip at the origin, shaft up +Y, the blade off the top to +X.)
	Toon.add(_stick, Toon.capsule(0.028, STICK_LEN), wood, Transform3D(Basis(), Vector3(0, STICK_LEN * 0.3, 0)))
	var top := STICK_LEN * 0.8
	var blade := Vector3(0.14, top, 0.0)
	Toon.add(_stick, Toon.box(Vector3(0.32, 0.11, 0.035)), grey, Transform3D(Basis(), blade))
	var aspect := float(RUNES.get_width()) / RUNES.get_height()
	for side: float in [-1.0, 1.0]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = RUNES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(1.0, 0.1, 0.05)
		m.emission_energy_multiplier = 0.0
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_rune_mats.append(m)
		var q := QuadMesh.new()
		q.size = Vector2(0.075 * aspect, 0.075)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (Front face on +Z for side +1; the -Z one is mirrored round so it reads the right way.)
		mi.transform = Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), blade + Vector3(0.0, 0.0, side * 0.019))
		_stick.add_child(mi)


func _on_cheer() -> void:
	express("angry", cheer_time)   # (his glare)
	_swung = false
	Sfx.at(self, "cheer_pop")


## He doesn't flip: a heavy swell up as the stick comes out.
func _cheer_motion(p: float) -> Transform3D:
	var swell := sin(clampf(p, 0.0, 1.0) * PI)
	return Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + swell * 0.08)), Vector3(0, swell * 0.05, 0))


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	_glow_eyes()
	if _stick == null:
		return
	_stick.visible = cheer >= 0.0
	if cheer < 0.0:
		return
	var p := cheer
	# Pop in (overshoot) and shrink away at the end.
	var s := 1.0
	if p < 0.12:
		var k := p / 0.12
		s = k * (1.0 + 0.4 * sin(k * PI))
	elif p > 0.85:
		s = 1.0 - smoothstep(0.85, 1.0, p)
	# Out at his side held across him (as in his drawing), then up overhead
	# blade-up, then a twirl about the shaft.
	var rise := smoothstep(0.12, 0.4, p)
	var held := Transform3D(Basis(Vector3.FORWARD, deg_to_rad(-55.0)), Vector3(0.42, 0.45, -0.1))
	var up := Transform3D(Basis(Vector3.FORWARD, deg_to_rad(-12.0)), Vector3(0.3, 1.05, 0.1))
	var xf := held.interpolate_with(up, rise)
	var twirl := smoothstep(0.45, 0.8, p) * TAU
	xf.basis = xf.basis * Basis(Vector3.UP, twirl)
	_stick.transform = Transform3D(xf.basis.scaled(Vector3.ONE * maxf(s, 0.001)), xf.origin)
	# Runes glow while it's held high.
	var glow := smoothstep(0.3, 0.45, p) * (1.0 - smoothstep(0.8, 0.95, p))
	for m in _rune_mats:
		m.emission_energy_multiplier = glow * (2.0 + sin(t * 20.0) * 0.5)
	if not _swung and p > 0.45:
		_swung = true
		_body_kick()
		Sfx.at(self, "cheer_stick")


## A little whump as the twirl starts.
func _body_kick() -> void:
	_squash_v -= 4.0
	_wide_v += 3.0


## Trick: the menacing glare. He turns round to face the camera, hunches in
## toward it, and narrows his eyes, which glow red, for a long beat.
## Timeline (share of trick_time): turned round by, starts turning back.
const GLARE := Vector2(0.22, 0.78)
var _red_eyes: StandardMaterial3D


func _on_trick() -> void:
	express("angry", trick_time)


func _glare() -> float:
	if trick < 0.0:
		return 0.0
	return smoothstep(0.0, GLARE.x, trick) * (1.0 - smoothstep(GLARE.y, 1.0, trick))


func _trick_pose(_p: float) -> Dictionary:
	var g := _glare()
	return {"squash": -0.1 * g, "bend": Vector2(0.0, -0.28 * g), "eye": lerpf(1.0, 0.5, g)}


func _trick_motion(p: float) -> Transform3D:
	var yaw := PI * smoothstep(0.0, GLARE.x, p) + PI * smoothstep(GLARE.y, 1.0, p)
	return spin_about(Vector3.ZERO, Basis(Vector3.UP, yaw))


## Red glow over his pupils while he glares.
func _glow_eyes() -> void:
	var g := _glare()
	if _red_eyes == null:
		_red_eyes = StandardMaterial3D.new()
		_red_eyes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_red_eyes.albedo_color = Color(1.0, 0.1, 0.05)
		_red_eyes.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_red_eyes.albedo_color.a = smoothstep(0.3, 0.8, g)
	for pm in _pupil_meshes:
		pm.material_overlay = _red_eyes if g > 0.01 else null
