extends PaperDriver
## Hop, from Project Hop: a paper cut-out puppet on a 3D skeleton, copied
## straight from his game's rig (characters/hop/rig). Expressions use his own
## hand-drawn faces.


func _init() -> void:
	rig_path = "res://characters/hop/rig/rig.json"
	boost_words = ["wahoo", "yeah", "let's go", "hop hop"]
	cheer_time = 0.8
	cheer_gap = 2.0
	trick_time = 0.9
	expression_faces = {
		"neutral": "neutral", "determined": "frown", "smug": "e", "happy": "e",
		"excited": "a", "angry": "frown", "wince": "i", "shocked": "startled",
		"dizzy": "u", "sad": "frown",
	}


## Victory pose: the paper twirl (spins flat like a card, twice round) with
## a "hop!". The first time after crossing the line, his level-cleared
## jingle from Project Hop plays too.
const CLEARED := preload("res://audio/voices/hop/level_cleared.ogg")


func _on_cheer() -> void:
	super._on_cheer()
	if rig:
		rig.hop(1.0)
		rig.sing(0.45, "hop")
	if cheer_count == 0:
		play_here(CLEARED, -2.0)


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	if rig and cheer >= 0.0:
		rig.spin_deg = _spin + 720.0 * ease_cheer(cheer)
	elif rig and trick >= 0.0:
		rig.spin_deg = _spin + _twirl_deg()
		if not _yelled and trick >= TURN.x:
			_yelled = true
			rig.sing(0.4, "yeah")
			say("yeah")


## Trick: a quick twirl with his fist in the air: round to face everyone
## behind him, "Yeah!", and on round to the front again.
## Timeline (share of trick_time): faced back by, turns on from.
const TURN := Vector2(0.25, 0.7)
var _yelled := false


func _on_trick() -> void:
	super._on_trick()
	_yelled = false
	if rig:
		rig.hop(0.8)


## How far round the twirl has turned him (degrees).
func _twirl_deg() -> float:
	return 180.0 * smoothstep(0.0, TURN.x, trick) + 180.0 * smoothstep(TURN.y, 1.0, trick)


## His right fist punched up in the air (turning round with him).
func _arm_target(i: int) -> Variant:
	if trick < 0.0 or i != 0:
		return null
	var pump := sin(trick * PI * 6.0) * 0.04
	var off := Basis(Vector3.UP, deg_to_rad(_twirl_deg())) * Vector3(0.16, 1.2 + pump, -0.05)
	return global_transform * off
