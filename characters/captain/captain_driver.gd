extends Driver
## The Captain, from Project Seedling: a flat paper cut-out card, animated the
## way Seedling does it, pose to pose. The card always turns to face the
## camera; which drawing it shows depends on where the camera is (behind,
## three-quarter, side, front; mirrored for the other side, with Seedling's
## paper-flip squeeze when it mirrors). Poses snap instead of tweening:
## a two-frame engine jiggle while driving (wearing his current expression),
## a cheer on boosts, dizzy X eyes
## when spun out, and snapped leans into turns.
##
## The drawings are characters/captain/art/<view>_<pose>.svg (made by
## captain_kart_art.gd; redraw or replace them freely).

const VIEW_NAMES := ["back", "back3q", "side", "front3q", "front"]
## Height of the 256 px canvas in metres.
const CANVAS_M := 1.5
## Canvas pixel row that sits on the seat (just under his body).
const SEAT_ROW := 204.0
const FLIP_TIME := 0.14
const FRAME_TIME := 0.125  # engine jiggle on "eights"

var _tex := {}
var _yaw: Node3D
var _roll: Node3D
var _card: Sprite3D
var _view := 0
var _mirror := false
var _shown_mirror := false
var _flip_t := 0.0
var _pose := "drive1"
var _frame_t := 0.0
var _cheer := 0.0
var _hurt := 0.0
var _hop := 0.0
var _squash := 0.0
var _lean := 0.0


func _ready() -> void:
	for v: String in VIEW_NAMES:
		for p: String in CaptainKartArt.POSES:
			_tex["%s_%s" % [v, p]] = load("res://characters/captain/art/%s_%s.svg" % [v, p])
			for e: String in EXPRESSIONS:
				var path := "res://characters/captain/art/%s_%s_%s.svg" % [v, p, e]
				if ResourceLoader.exists(path):
					_tex["%s_%s_%s" % [v, p, e]] = load(path)
	_yaw = Node3D.new()
	add_child(_yaw)
	_roll = Node3D.new()
	_yaw.add_child(_roll)
	_card = Sprite3D.new()
	_card.texture = _tex["back_drive1"]
	_card.pixel_size = CANVAS_M / float(_card.texture.get_height())
	_card.position.y = (SEAT_ROW - 128.0) / 256.0 * CANVAS_M
	_card.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_card.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_card.double_sided = true
	_card.shaded = false
	_roll.add_child(_card)


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	if _card == null:
		return
	for e: String in state.events:
		match e:
			"hop":
				_hop = 0.14
			"land":
				_squash = 0.12
			"bump":
				_squash = 0.1   # (his angry face does the rest)
			"boost":
				_cheer = 0.7
				_hop = 0.14
			"tier_up":
				_squash = 0.08
	_cheer = maxf(_cheer - delta, 0.0)
	_hurt = maxf(_hurt - delta, 0.0)
	_hop = maxf(_hop - delta, 0.0)
	_squash = maxf(_squash - delta, 0.0)

	# Pose to pose.
	_frame_t += delta * (0.6 + clampf(float(state.speed_ratio), 0.0, 1.3))
	if state.spinning or _hurt > 0.0:
		_pose = "hurt"
	elif _cheer > 0.0:
		_pose = "cheer"
	else:
		_pose = "drive1" if int(_frame_t / FRAME_TIME) % 2 == 0 else "drive2"

	# Snapped lean (degrees, + = toward the kart's right).
	var steer: float = state.steer
	var want := 0.0
	if state.drifting:
		want = 16.0 * float(state.drift_dir)
	elif absf(steer) > 0.35:
		want = 9.0 * signf(steer)
	_lean = want

	_face_camera(delta)


func _face_camera(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var v := to_local(cam.global_position)
	var ang := rad_to_deg(atan2(v.x, v.z))   # 0 = camera behind the kart, 90 = on its right
	_view = clampi(roundi(absf(ang) / 45.0), 0, 4)
	_mirror = ang < -1.0 and _view != 0 and _view != 4

	# Card turns (yaw only) to face the camera.
	var d := cam.global_position - global_position
	_yaw.global_basis = Basis(Vector3.UP, atan2(d.x, d.z))

	# Paper flip when the drawing mirrors: squeeze edge-on, swap, open.
	if _mirror != _shown_mirror and _flip_t <= 0.0:
		_flip_t = FLIP_TIME
	var sx := 1.0
	if _flip_t > 0.0:
		_flip_t = maxf(_flip_t - delta, 0.0)
		var k := _flip_t / FLIP_TIME      # 1 -> 0
		sx = maxf(absf(cos(k * PI)), 0.04)
		if k < 0.5:
			_shown_mirror = _mirror
	_card.flip_h = _shown_mirror
	# Driving poses wear the current expression where his face shows.
	var key := "%s_%s" % [VIEW_NAMES[_view], _pose]
	_card.texture = _tex.get(key + "_" + expression, _tex[key])

	# Lean: seen from behind, leaning right tips the card clockwise; from in
	# front it's the other way round; side-on it barely shows.
	var screen := -_lean * cos(deg_to_rad(ang))
	_roll.rotation = Vector3(0, 0, deg_to_rad(screen))
	_roll.position.y = 0.09 if _hop > 0.0 else 0.0
	var sq := Vector2(1.08, 0.86) if _squash > 0.0 else Vector2.ONE
	_roll.scale = Vector3(sx * sq.x, sq.y, 1.0)
