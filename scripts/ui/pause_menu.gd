class_name PauseMenu
extends CanvasLayer
## Mid-race pause: Esc / P / Start stops everything (the race, the music)
## and shows Resume, Restart (not in a Grand Prix), Settings and Quit (to the
## menu; in a Grand Prix, quits the cup). Esc / B or Start again resumes.

var race: Race
var _open := false
var _sel := 0
var _items: Array = []   # [id, label]
var _rows: Array[PanelContainer] = []
var _root: Control
var _settings: SettingsPanel
var _opened_frame := 0
var _head: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_items = [["resume", "Resume"]]
	if not race.grand_prix and not race.online:
		_items.append(["restart", "Restart"])
	_items.append(["settings", "Settings"])
	_items.append(["quit", "Leave the online race" if race.online else ("Quit the cup" if race.grand_prix else "Quit to menu")])
	if race.split:
		Input.joy_connection_changed.connect(_on_pad)


func _process(_delta: float) -> void:
	if not _open:
		if Input.is_action_just_pressed("pause") and race.state != "finished":
			_show()
		return
	if _settings or Engine.get_process_frames() == _opened_frame:
		return
	if Input.is_action_just_pressed("ui_down"):
		_move(1)
	elif Input.is_action_just_pressed("ui_up"):
		_move(-1)
	elif Input.is_action_just_pressed("ui_accept"):
		_choose(_sel)
	elif Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		_choose(0)


## Split screen: someone's controller came unplugged: stop until it's back.
func _on_pad(d: int, connected: bool) -> void:
	var i := race.devices.find(d)
	if i < 0 or race.state == "finished" or race.players[i].finished:
		return
	if not connected and not _open:
		_show()
	if _head:
		_head.text = "Paused" if connected else "Player %d: plug your controller back in" % (i + 1)


func _show() -> void:
	_open = true
	_sel = 0
	_opened_frame = Engine.get_process_frames()
	get_tree().paused = not race.online   # (online, the race carries on: nobody else stops)
	KartPlayerInput.locked = race.online   # (...but your kart lets go of the controls)
	Sfx.ui("ui_ok")
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var box := UIStyle.panel(UIStyle.GOLD, 26)
	box.custom_minimum_size = Vector2(520, 0)
	_root.add_child(box)
	var m := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 28)
	box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var head := UIStyle.small_label("Paused", 52, UIStyle.GOLD)
	_head = head
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	_rows.clear()
	for i in _items.size():
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, 66)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := UIStyle.small_label(str(_items[i][1]), 34, Color.WHITE)
		l.name = "Name"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		row.mouse_entered.connect(func() -> void:
			if _settings == null and _sel != i:
				_sel = i
				Sfx.ui("ui_move")
				_refresh())
		row.gui_input.connect(func(e: InputEvent) -> void:
			if _settings == null and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_choose(i))
		v.add_child(row)
		_rows.append(row)
	var centre := func() -> void:
		box.position = ((_root.size - box.size) * 0.5).round()
	box.resized.connect(centre)
	_root.resized.connect(centre)
	_refresh()


func _move(d: int) -> void:
	_sel = posmod(_sel + d, _items.size())
	Sfx.ui("ui_move")
	_refresh()


func _choose(i: int) -> void:
	_sel = i
	match str(_items[i][0]):
		"resume":
			Sfx.ui("ui_back")
			_close()
		"restart":
			Sfx.ui("ui_ok")
			get_tree().paused = false
			get_tree().reload_current_scene()
		"settings":
			Sfx.ui("ui_ok")
			_settings = SettingsPanel.new()
			_settings.closed.connect(func() -> void:
				_settings = null
				_opened_frame = Engine.get_process_frames())   # (the Esc that closed it mustn't also resume)
			_root.add_child(_settings)
		"quit":
			Sfx.ui("ui_back")
			get_tree().paused = false
			if race.online:
				Online.exit_online()
			if race.grand_prix:
				GrandPrix.finish()
			get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _close() -> void:
	_open = false
	get_tree().paused = false
	KartPlayerInput.locked = false
	if _root:
		_root.queue_free()
		_root = null
		_head = null


func _refresh() -> void:
	for i in _rows.size():
		var on := i == _sel
		_rows[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.45), 18, 5 if on else 3,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		(_rows[i].find_child("Name", true, false) as Label).add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_pad):
		Input.joy_connection_changed.disconnect(_on_pad)
	KartPlayerInput.locked = false   # (quit or left with the menu open)
