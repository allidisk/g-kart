extends PaperDriver
## Hop, from Project Hop: a paper cut-out puppet on a 3D skeleton, copied
## straight from his game's rig (characters/hop/rig). Expressions use his own
## hand-drawn faces.


func _init() -> void:
	rig_path = "res://characters/hop/rig/rig.json"
	boost_words = ["wahoo", "yeah", "let's go", "hop hop"]
	expression_faces = {
		"neutral": "neutral", "determined": "frown", "smug": "e", "happy": "e",
		"excited": "a", "angry": "frown", "wince": "i", "shocked": "startled",
		"dizzy": "u", "sad": "frown",
	}
