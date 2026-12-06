extends PaperDriver
## Binn, from Project Hop: the trash-can paper puppet, copied straight from
## his game's rig (characters/binn/rig). Expressions use his own hand-drawn
## faces (he has no frown or startled face, so those lean on his mouths).


func _init() -> void:
	rig_path = "res://characters/binn/rig/rig.json"
	boost_words = ["whoa", "oh yeah", "woo"]
	expression_faces = {
		"neutral": "neutral", "determined": "neutral", "smug": "e", "happy": "e",
		"excited": "a", "angry": "i", "wince": "i", "shocked": "o",
		"dizzy": "u", "sad": "neutral",
	}


# --- Cheer: a spot of sweeping ------------------------------------------------------

## Out comes his broom (the paper one from Project Hop) and he sweeps the
## side of his kart, stroke after stroke, as if this were a perfectly normal
## thing to do in a moving vehicle: straight face, no fuss. Strokes snap from
## side to side on a beat, like his game's "sweep, sweep" move.
const BROOM := preload("res://characters/binn/broom.png")
## Broom height in the kart (m) and the pixel row his hands hold (from the top).
const BROOM_H := 1.0
const GRIP_ROW := 130.0
const STROKE := 0.27
var _broom: Sprite3D
var _sw := 0.0
var _stroke := -1
var _straight_face := false


func _ready() -> void:
	super._ready()
	cheer_time = 1.7
	trick_time = 1.0
	trick_twirl = 0.0   # (no twirl: he's busy)
	_bag = Sprite3D.new()
	_bag.name = "TrashBag"
	_bag.texture = BAG
	_bag.pixel_size = BAG_H / float(BAG.get_height())
	_bag.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_bag.double_sided = true
	_bag.shaded = false
	_bag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bag.visible = false
	add_child(_bag)
	_broom = Sprite3D.new()
	_broom.name = "Broom"
	_broom.texture = BROOM
	_broom.pixel_size = BROOM_H / float(BROOM.get_height())
	_broom.offset = Vector2(0, -(BROOM.get_height() * 0.5 - GRIP_ROW))   # (the grip at the node)
	_broom.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_broom.double_sided = true
	_broom.shaded = false
	_broom.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_broom.visible = false
	add_child(_broom)


func _on_cheer() -> void:
	_stroke = -1
	_sw = 0.0
	forced_expression = "neutral"   # (nothing unusual going on here)
	_straight_face = true


## Hands on the broom handle, the second a little further up it.
func _arm_target(i: int) -> Variant:
	if trick >= 0.0:
		return _trick_hand(i)
	if cheer < 0.0:
		return null
	var g := _grip()
	var up := (g - _foot()).normalized()
	return global_transform * (g + up * (0.13 if i == 1 else 0.0))


func _grip() -> Vector3:
	return Vector3(0.36, 0.55, 0.05 + _sw * 0.1)


func _foot() -> Vector3:
	return Vector3(0.75, 0.02, 0.12 + _sw * 0.4)


func drive(state: Dictionary, delta: float) -> void:
	if cheer >= 0.0:
		var beat := int(cheer * cheer_time / STROKE)
		if beat != _stroke:
			_stroke = beat
			Sfx.at(self, "cheer_sweep")
		_sw = move_toward(_sw, 1.0 if beat % 2 == 0 else -1.0, delta * 10.0)
		cheer_body = Vector3(0.0, _sw * 14.0, -_sw * 6.0)
	else:
		cheer_body = Vector3.ZERO
		if _straight_face:
			_straight_face = false
			forced_expression = ""
	super.drive(state, delta)
	_update_bag()
	if _broom == null:
		return
	_broom.visible = cheer >= 0.0
	if cheer < 0.0:
		return
	# Pops into his hands, and away again at the end.
	var s := 1.0
	if cheer < 0.1:
		var k := cheer / 0.1
		s = k * (1.0 + 0.35 * sin(k * PI))
	elif cheer > 0.9:
		s = 1.0 - smoothstep(0.9, 1.0, cheer)
	var g := _grip()
	var u := (g - _foot()).normalized()
	var z := (Vector3.BACK - u * u.dot(Vector3.BACK)).normalized()   # (paper faces back, toward the camera)
	var x := u.cross(z).normalized()
	_broom.transform = Transform3D(Basis(x, u, z).scaled(Vector3.ONE * maxf(s, 0.001)), g)


# --- Trick: a bit of runaway rubbish ------------------------------------------------

## A trash bag (Project Hop's) flies up out of his open lid and over the side;
## he snatches it as it falls and stuffs it back in, straight-faced, as if nothing
## happened. Timeline (share of trick_time): caught, back at the lid, gone.
const BAG := preload("res://characters/binn/trash_bag.png")
const BAG_H := 0.42
## His open lid (driver space).
const LID := Vector3(0.0, 1.0, 0.0)
const CATCH := Vector3(0.4, 0.72, 0.84)
var _bag: Sprite3D
var _stuffed := false
var _trick_face := false


func _on_trick() -> void:
	# Straight-faced throughout: nothing unusual going on here.
	_trick_face = true
	forced_expression = "neutral"
	_stuffed = false
	Sfx.at(self, "cheer_pop")


## Where the bag is (driver space) at trick progress `p`.
func _bag_pos(p: float) -> Vector3:
	if p < CATCH.x:
		var k := p / CATCH.x
		return LID + Vector3(0.3 * k, 0.4 * sin(k * PI) - 0.1 * k, 0.0)   # (up, over, and down beside his head)
	var caught := LID + Vector3(0.3, -0.1, 0.0)
	if p < CATCH.y:
		return caught.lerp(LID + Vector3(0, 0.12, 0), smoothstep(CATCH.x, CATCH.y, p))
	return LID + Vector3(0, 0.12 - 0.22 * smoothstep(CATCH.y, CATCH.z, p), 0)


## His right hand reaches up for it, holds it, pushes it back in.
func _trick_hand(i: int) -> Variant:
	if i != 0 or trick < 0.18 or trick > CATCH.z + 0.06:
		return null
	return global_transform * (_bag_pos(maxf(trick, CATCH.x - 0.08)) + Vector3(0.0, -0.06, -0.04))


func _update_bag() -> void:
	if _bag == null:
		return
	# (Trick over: his face is his own again.)
	if trick < 0.0 and _trick_face and cheer < 0.0:
		_trick_face = false
		forced_expression = ""
	_bag.visible = trick >= 0.0 and trick < CATCH.z
	if not _bag.visible:
		return
	var s := 1.0
	if trick < 0.08:
		s = trick / 0.08
	elif trick > CATCH.y:
		s = 1.0 - smoothstep(CATCH.y, CATCH.z, trick) * 0.7
	var spin := TAU * 1.3 * minf(trick / CATCH.x, 1.0)
	_bag.transform = Transform3D(Basis(Vector3.BACK, spin).scaled(Vector3.ONE * maxf(s, 0.001)), _bag_pos(trick))
	if trick >= CATCH.y and not _stuffed:
		_stuffed = true
		if rig:
			rig.jelly(-1.5)
