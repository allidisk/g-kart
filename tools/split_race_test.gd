extends Node
## Runs a whole race (or cup) by itself and saves pictures along the way: a
## few seconds in, once the first player is home, the results, and each new
## screen after it. All the race's own flags work (--split= --autopilot ...).
##   res://tools/split_race_test.tscn -- --split=3 --autopilot --laps=1 --out=<folder> --tag=<name> [--upto=results|podium]

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		_args[s.get_slice("=", 0)] = s.substr(s.find("=") + 1) if "=" in s else ""
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	tree.root.remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/race.tscn")
	var last := ""
	var n := 0
	var fps := PackedFloat32Array()
	while true:
		await tree.create_timer(0.25).timeout
		var sc := tree.current_scene
		if sc == null:
			continue
		if sc is Race and (sc as Race).race_time > 3.0 and (sc as Race).state != "finished":
			fps.append(Engine.get_frames_per_second())
		var now := sc.scene_file_path.get_file().get_basename()
		if sc is Race:
			var r: Race = sc
			if r.state == "finished":
				now = "results"
			elif r.players.any(func(k: Kart) -> bool: return k.finished):
				now = "firsthome"
			elif r.race_time > 12.0:
				now = "racing"
			else:
				continue
		if now == last:
			continue
		last = now
		n += 1
		print("STAGE %s (%s)  %d fps, cap %d" % [now, sc.name, Engine.get_frames_per_second(), Engine.max_fps])
		await tree.create_timer(5.0 if now == "results" else 2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_args.out, _args.tag, n, now])
		if now == _args.get("upto", "results") or now == "menu":
			break
	fps.sort()
	if not fps.is_empty():
		print("RACING FPS: lowest %d, one in ten below %d, middle %d" % [fps[0], fps[fps.size() / 10], fps[fps.size() / 2]])
	tree.quit()
