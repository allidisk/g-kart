extends Node
## Plays through split screen with made-up controllers: three players join
## (pad 0, pad 3 and the keyboard), pick, and race; checks that each device
## moves only its own card and its own kart.
##   res://tools/split_input_test.tscn -- --testpads --noupdate [--fakespecs=low --big]

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _pad(d: int, b: JoyButton, hold := 0.08) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = d
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(hold if down else 0.12)


func _key(k: Key, hold := 0.08) -> void:
	for down: bool in [true, false]:
		_key_set(k, down)
		await _wait(hold if down else 0.12)


func _key_set(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _axis(d: int, a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = d
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func _run() -> void:
	var tree := get_tree()   # (stay alive across scene changes)
	tree.root.remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	GameSettings.mode = "vs"
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await _wait(2.5)
	var menu: Node = get_tree().current_scene
	await _pad(0, JOY_BUTTON_A)      # title -> modes (on VS Race)
	await _wait(0.3)
	await _pad(0, JOY_BUTTON_DPAD_DOWN)
	await _pad(0, JOY_BUTTON_DPAD_DOWN)
	await _pad(0, JOY_BUTTON_A)
	await _wait(0.3)
	_check("split screen card opens the join screen (%s)" % menu._screen, menu._screen == "party")
	var panel: PartyPanel = menu.find_children("*", "PartyPanel", true, false)[0]
	_check("the press that opened it didn't join anyone", panel._seats.is_empty())
	await _pad(0, JOY_BUTTON_A)
	await _pad(3, JOY_BUTTON_A)
	await _key(KEY_ENTER)
	if "--big" in OS.get_cmdline_user_args():
		for d in [1, 2]:
			await _pad(d, JOY_BUTTON_A)
	var n := panel._seats.size()
	_check("%d joined" % n, n == (5 if "--big" in OS.get_cmdline_user_args() else 3))
	var before := panel._seats.map(func(s: Dictionary) -> int: return s.pick)
	await _pad(3, JOY_BUTTON_DPAD_RIGHT)
	var after := panel._seats.map(func(s: Dictionary) -> int: return s.pick)
	_check("pad 3 changed only player 2's driver %s -> %s" % [before, after], before[1] != after[1] and before[0] == after[0] and before[2] == after[2])
	var picks := {}
	for p: int in after:
		picks[p] = true
	_check("no driver twice", picks.size() == n)
	await _pad(0, JOY_BUTTON_A)
	await _pad(3, JOY_BUTTON_A)
	_check("not everyone's ready yet", not panel._all_ready())
	await _key(KEY_ENTER)
	if n > 3:
		for d in [1, 2]:
			await _pad(d, JOY_BUTTON_A)
	_check("everyone's ready", panel._all_ready())
	await _pad(0, JOY_BUTTON_A)
	await _wait(0.3)
	if panel and is_instance_valid(panel) and panel._warn:
		print("warning is up")
		await _shot("warn.png")
		await _pad(3, JOY_BUTTON_B)   # go back
		_check("Go Back returns to the cards", panel._warn == null and menu._screen == "party")
		await _pad(0, JOY_BUTTON_A)
		await _pad(0, JOY_BUTTON_A)   # Continue Anyway
		await _wait(0.3)
	_check("on to the modes (%s), %d in the party" % [menu._screen, GameSettings.party.size()], menu._screen == "mode" and GameSettings.party.size() == n)
	await _shot("partymode.png")
	await _pad(0, JOY_BUTTON_A)   # VS
	await _wait(0.3)
	await _pad(0, JOY_BUTTON_A)   # cup
	await _wait(0.3)
	await _pad(0, JOY_BUTTON_A)   # track -> race
	await _wait(6.0)
	var race := get_tree().current_scene as Race
	_check("racing in split screen", race != null and race.split and race.players.size() == n)
	if race == null:
		get_tree().quit()
		return
	while race.state == "countdown":
		await _wait(0.1)
	# Pad 3's trigger: only player 2 goes.
	var at := race.players.map(func(k: Kart) -> Vector3: return k.global_position)
	_axis(3, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(1.0)
	_check("pad 3 drives player 2 (%.1f m)" % race.players[1].global_position.distance_to(at[1]), race.players[1].throttle > 0.9)
	_check("players 1 and 3 sit still", race.players[0].throttle == 0.0 and race.players[2].throttle == 0.0)
	_key_set(KEY_W, true)
	_key_set(KEY_D, true)
	await _wait(0.5)
	_check("the keyboard drives player 3", race.players[2].throttle > 0.9 and race.players[2].steer > 0.5)
	_check("...and not player 1 or 2's steering", race.players[0].throttle == 0.0 and race.players[1].steer == 0.0)
	race.players[1].item = "bag_of_chips"
	race.players[0].item = "bag_of_chips"
	await _pad(3, JOY_BUTTON_LEFT_SHOULDER)
	_check("pad 3 used only its own item", race.players[1].item == "" and race.players[0].item != "")
	await _shot("splitinput.png")
	# Unplug player 1's controller, then pause and quit to the menu.
	Input.joy_connection_changed.emit(0, false)
	await _wait(0.3)
	_check("unplugging a controller pauses", get_tree().paused)
	await _shot("unplug.png")
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await _wait(2.0)
	_check("back at the modes with the party (%s)" % get_tree().current_scene._screen, get_tree().current_scene._screen == "mode" and GameSettings.is_split())
	_check("3D and frame rate back to normal", not get_tree().root.disable_3d and Engine.max_fps == 0)
	print("DONE, %d failed" % _fails)
	get_tree().quit()


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("--out=").path_join(file))
