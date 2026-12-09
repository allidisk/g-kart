class_name UpdatePanel
extends Control
## The "new version" window the title screen opens when the Updater found a
## newer release on GitHub. Left / Right picks Update now / Later, Enter / A
## chooses, Esc / B is Later (or cancels a download). While it works it shows
## a progress bar; the game restarts itself when the new version is in.

signal closed

const W := 820.0

var _head: Label
var _body: Label
var _buttons: HBoxContainer
var _btns: Array[PanelContainer] = []
var _bar: ProgressBar
var _status: Label
var _hint: Label
var _sel := 0
var _opened_frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var box := UIStyle.panel(UIStyle.GOLD, 26)
	box.custom_minimum_size = Vector2(W, 0)
	add_child(box)
	var m := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 32)
	box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	m.add_child(v)
	_head = UIStyle.small_label("A new version is out!", 48, UIStyle.GOLD)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_head)
	_body = UIStyle.small_label("", 28, Color.WHITE)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(W - 64.0, 0)
	v.add_child(_body)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 28)
	v.add_child(_buttons)
	for i in 2:
		_btns.append(_make_button(["Update now", "Later"][i], i))
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 34)
	_bar.show_percentage = false
	var bg := UIStyle.panel_box(Color(1, 1, 1, 0.6), 12, 3, Color(0, 0, 0, 0.35))
	var fill := UIStyle.panel_box(UIStyle.GOLD, 12, 0, UIStyle.GOLD)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	v.add_child(_bar)
	_status = UIStyle.num_label("", 26, UIStyle.ICE)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	_hint = UIStyle.small_label("", 20, UIStyle.ICE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint)
	var centre := func() -> void:
		box.position = ((size - box.size) * 0.5).round()
	box.resized.connect(centre)
	resized.connect(centre)
	Updater.changed.connect(_refresh)
	_refresh()
	_opened_frame = Engine.get_process_frames()


func _make_button(text: String, i: int) -> PanelContainer:
	var b := PanelContainer.new()
	b.custom_minimum_size = Vector2(280, 76)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := UIStyle.small_label(text, 34, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.mouse_entered.connect(func() -> void:
		if _sel != i:
			_sel = i
			_paint()
			Sfx.ui("ui_move"))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_sel = i
			_choose())
	_buttons.add_child(b)
	return b


func _paint() -> void:
	for i in _btns.size():
		var on := i == _sel
		_btns[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.5), 16, 4 if on else 2,
			Color(0.25, 0.22, 0.08, 0.9) if on else UIStyle.PANEL))


func _refresh() -> void:
	var s := Updater.state
	var mb := int(Updater.latest.get("size", 0)) / 1048576.0
	var asking := s in ["available", "failed"]
	_buttons.visible = asking
	_bar.visible = s in ["downloading", "unpacking", "installing", "restarting"]
	_status.visible = _bar.visible
	match s:
		"available":
			_head.text = "A new version is out!"
			_body.text = "G-Kart %s is ready to download.\nYou have %s.  (Download: %d MB)" % [Updater.latest.get("tag", ""), "v" + Updater.current.trim_prefix("v"), roundi(mb)]
			_set_labels("Update now", "Later")
			_hint.text = "Left / Right: choose      Enter / A: OK      Esc / B: later"
		"failed":
			_head.text = "The update didn't work"
			_body.text = Updater.error + "\nYour game is unchanged."
			_set_labels("Try again", "Later")
			_hint.text = "Left / Right: choose      Enter / A: OK      Esc / B: later"
		"downloading":
			_head.text = "Downloading %s" % Updater.latest.get("tag", "")
			_body.text = "You can keep this open; it won't take long on a good connection."
			_hint.text = "Esc / B: cancel"
		"unpacking":
			_head.text = "Unpacking"
			_body.text = "Checking the download and unpacking the new files..."
			_hint.text = ""
		"installing", "restarting":
			_head.text = "Installing"
			_body.text = "G-Kart will restart in a moment."
			_hint.text = ""
	_paint()


func _set_labels(a: String, b: String) -> void:
	(_btns[0].get_child(0) as Label).text = a
	(_btns[1].get_child(0) as Label).text = b


func _process(_delta: float) -> void:
	var s := Updater.state
	if _bar.visible:
		_bar.value = Updater.progress()
		if s == "downloading":
			_status.text = "%d / %d MB" % [Updater.downloaded_bytes() / 1048576, int(Updater.latest.get("size", 0)) / 1048576]
		else:
			_status.text = "%d%%" % roundi(_bar.value * 100.0)
	if Engine.get_process_frames() == _opened_frame:
		return   # (the press that opened us isn't for us)
	if _buttons.visible:
		if Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right"):
			_sel = 1 - _sel
			_paint()
			Sfx.ui("ui_move")
		if Input.is_action_just_pressed("ui_accept"):
			_choose()
		elif Input.is_action_just_pressed("ui_cancel"):
			_sel = 1
			_choose()
	elif s == "downloading" and Input.is_action_just_pressed("ui_cancel"):
		Updater.cancel()
		Sfx.ui("ui_back")
		_close()


func _choose() -> void:
	if _sel == 0:
		Sfx.ui("ui_ok")
		Updater.download()
	else:
		Sfx.ui("ui_back")
		_close()


func _close() -> void:
	if Updater.state == "failed":
		Updater.state = "available"
	closed.emit()
	queue_free()
