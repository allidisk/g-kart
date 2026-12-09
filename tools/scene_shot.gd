extends Node
## Opens --scene=<res path>, waits --wait=<s>, saves the screen to --png=<path>
## and quits. (For checking menus that have no --shot of their own.)

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		args[s.substr(0, i) if i >= 0 else s] = s.substr(i + 1) if i >= 0 else true
	var scene: PackedScene = load(str(args.get("scene", "res://scenes/menu.tscn")))
	add_child(scene.instantiate())
	await get_tree().create_timer(float(args.get("wait", "3"))).timeout
	get_viewport().get_texture().get_image().save_png(str(args.get("png", "user://shot.png")))
	get_tree().quit()
