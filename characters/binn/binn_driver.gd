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
