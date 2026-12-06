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
	cheer_time = 1.7
	trick_time = 0.7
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

	if trick >= STAR.x and trick < STAR.y:
		_pose = "star"
	elif cheer >= 0.0:
		_pose = "cheer"
	_face_camera(delta)
	_cheer_hops(delta)
	_star_jump()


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


# --- Cheer: a happy little jump-about, and a whistle for the sprouts ---------------

## He cheers and bounces about pose to pose, and whistles a few sprouts out
## (Seedling's own paper sprout art, characters/captain/sprouts/) to hop
## about the kart and celebrate with him. Which species comes out is random
## every time (an easter egg: 40 kinds). They pop away when it's over.
const SPROUT_DIR := "res://characters/captain/sprouts/"
## Height of a sprout card's 128 px canvas (m), and the canvas row of its feet.
const SPROUT_M := 0.8
const SPROUT_FEET := 122.0
## Where they land and bounce (driver space): the back deck and both sides.
const PERCHES := [Vector3(-0.62, -0.05, 0.45), Vector3(0.62, -0.05, 0.45), Vector3(0.0, 0.05, 0.8)]
static var _species: PackedStringArray = []
var _sprouts: Array[Sprite3D] = []
var _sprout_tex: Array[Texture2D] = []   # [idle, thrown]
var _sprout_out := 0


func _on_cheer() -> void:
	express("happy", cheer_time)
	Sfx.at(self, "cheer_whistle")
	_sprout_out = 0
	if _species.is_empty():
		for f: String in ResourceLoader.list_directory(SPROUT_DIR):
			if f.ends_with("_idle.svg"):
				_species.append(f.trim_suffix("_idle.svg"))
	if _species.is_empty():
		return
	var s: String = _species[randi() % _species.size()]
	_sprout_tex = [load(SPROUT_DIR + s + "_idle.svg"), load(SPROUT_DIR + s + "_thrown.svg")]
	for sp in _sprouts:
		sp.queue_free()
	_sprouts.clear()
	for i in PERCHES.size():
		var sp := Sprite3D.new()
		sp.texture = _sprout_tex[1]
		sp.pixel_size = SPROUT_M / 128.0
		sp.offset = Vector2(0, 64.0 - SPROUT_FEET)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.double_sided = true
		sp.flip_h = (PERCHES[i] as Vector3).x < 0.0
		sp.visible = false
		add_child(sp)
		_sprouts.append(sp)


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _cheer_hops(_delta: float) -> void:
	if cheer < 0.0:
		_roll.position.x = 0.0
		for sp in _sprouts:
			sp.queue_free()
		_sprouts.clear()
		return
	var secs := cheer * cheer_time
	# Him: snapped bounces on the eights, hopping side to side.
	var beat := int(secs / FRAME_TIME)
	_roll.position.y += 0.2 if beat % 2 == 0 else 0.0
	_roll.position.x = (0.07 if beat % 4 < 2 else -0.07)
	# The sprouts: whistled out one after another, an arc each onto a perch,
	# then bouncing (each off the others' beat), then popping away.
	for i in _sprouts.size():
		var sp := _sprouts[i]
		var start := 0.12 + i * 0.1
		var fly := 0.28
		var perch: Vector3 = PERCHES[i]
		var from := Vector3(0, 0.6, 0)
		if secs < start:
			sp.visible = false
			continue
		sp.visible = true
		if i >= _sprout_out:
			_sprout_out = i + 1
			Sfx.at(self, "cheer_sprout")
		var k := (secs - start) / fly
		var end := cheer_time - 0.22 + i * 0.05
		if k < 1.0:
			sp.texture = _sprout_tex[1]
			sp.position = from.lerp(perch, k) + Vector3(0, sin(k * PI) * 0.45, 0)
			sp.scale = Vector3.ONE * (0.5 + 0.5 * k)
		elif secs < end:
			sp.texture = _sprout_tex[0]
			var b := int(secs / FRAME_TIME) + i
			sp.position = perch + Vector3(0, 0.14 if b % 2 == 0 else 0.0, 0)
			sp.scale = Vector3.ONE
		else:
			# Pop! (snaps smaller twice, then gone)
			var q := (secs - end) / 0.16
			sp.scale = Vector3.ONE * (0.6 if q < 0.5 else 0.25)
			sp.visible = q < 1.0


# --- Trick: a star jump --------------------------------------------------------------

## Snapped pose to pose like everything he does: a quick crouch, then up in a
## big star jump (arms and legs flung wide, grinning), then down with a squish.
## Timeline (share of trick_time): star from, star until.
const STAR := Vector2(0.14, 0.84)


func _on_trick() -> void:
	express("happy", trick_time)
	_squash = 0.1


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _star_jump() -> void:
	if trick < 0.0:
		return
	if trick >= STAR.x and trick < STAR.y:
		_roll.position.y += 0.3 if trick < STAR.y - 0.15 else 0.16
	elif trick >= STAR.y:
		_roll.scale = Vector3(_roll.scale.x * 1.08, 0.86, 1.0)
