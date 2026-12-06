class_name SettingsPanel
extends Control
## The settings window (see the Settings autoload): music / sound effects /
## voices volume and fullscreen. Up / Down picks a row, Left / Right changes
## it (Enter flips a toggle), Esc / B closes. Mouse: click a row's arrows or
## the toggle. Works while the game is paused.

signal closed

const W := 760.0
const ROW_H := 74.0

var _sel := 0
var _rows: Array[PanelContainer] = []
var _values: Array[Label] = []
var _bars: Array[HBoxContainer] = []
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
		m.add_theme_constant_override("margin_" + side, 30)
	box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var head := UIStyle.small_label("Settings", 48, UIStyle.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	for i in Settings.ROWS.size():
		v.add_child(_make_row(i))
	var hint := UIStyle.small_label("Up / Down: choose      Left / Right: change      Esc / B: done", 20, UIStyle.ICE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	# Keep it centred (it sizes itself to its rows).
	var centre := func() -> void:
		box.position = ((size - box.size) * 0.5).round()
	box.resized.connect(centre)
	resized.connect(centre)
	_refresh()
	_opened_frame = Engine.get_process_frames()


func _make_row(i: int) -> PanelContainer:
	var r: Array = Settings.ROWS[i]
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 18)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var name_l := UIStyle.small_label(str(r[1]), 32, Color.WHITE)
	name_l.name = "Name"
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_l)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 5)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if r[2] == "volume":
		for p in Settings.MAX_VOLUME:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(16, 26)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_child(pip)
	h.add_child(bar)
	var val := UIStyle.num_label("", 34, UIStyle.GOLD) if r[2] == "volume" else UIStyle.small_label("", 30, UIStyle.GOLD)
	val.custom_minimum_size = Vector2(70, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(val)
	row.mouse_entered.connect(func() -> void:
		if _sel != i:
			_sel = i
			Sfx.ui("ui_move")
			_refresh())
	row.gui_input.connect(_row_click.bind(i, row))
	_rows.append(row)
	_values.append(val)
	_bars.append(bar)
	return row


## Left half of a row turns it down, right half up (toggles just flip); the
## wheel and right-click work too.
func _row_click(e: InputEvent, i: int, row: Control) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_change(i, 1 if mb.position.x > row.size.x * 0.55 else -1)
	elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_change(i, -1)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		_change(i, 1)


func _process(_delta: float) -> void:
	if Engine.get_process_frames() == _opened_frame:
		return   # (the press that opened it)
	if Input.is_action_just_pressed("ui_down"):
		_sel = posmod(_sel + 1, _rows.size())
		Sfx.ui("ui_move")
		_refresh()
	elif Input.is_action_just_pressed("ui_up"):
		_sel = posmod(_sel - 1, _rows.size())
		Sfx.ui("ui_move")
		_refresh()
	elif Input.is_action_just_pressed("ui_right"):
		_change(_sel, 1)
	elif Input.is_action_just_pressed("ui_left"):
		_change(_sel, -1)
	elif Input.is_action_just_pressed("ui_accept") and Settings.ROWS[_sel][2] == "toggle":
		_change(_sel, 1)
	elif Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		Sfx.ui("ui_back")
		closed.emit()
		queue_free()


func _change(i: int, d: int) -> void:
	var r: Array = Settings.ROWS[i]
	var key := str(r[0])
	_sel = i
	if r[2] == "volume":
		var now := int(Settings.get_value(key))
		var to := clampi(now + d, 0, Settings.MAX_VOLUME)
		if to == now:
			Sfx.ui("ui_error")
			return
		Settings.set_value(key, to)
	else:
		Settings.set_value(key, not bool(Settings.get_value(key)))
	# (Played after the change, so the sound-effects row previews its new level.)
	Sfx.ui("ui_move")
	_refresh()
	UIStyle.pop(_values[i], 1.25)


func _refresh() -> void:
	for i in _rows.size():
		var on := i == _sel
		var r: Array = Settings.ROWS[i]
		_rows[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.45), 18, 5 if on else 3,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		(_rows[i].find_child("Name", true, false) as Label).add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)
		var v: Variant = Settings.get_value(str(r[0]))
		if r[2] == "volume":
			_values[i].text = str(v)
			for p in _bars[i].get_child_count():
				(_bars[i].get_child(p) as ColorRect).color = UIStyle.GOLD if p < int(v) else Color(1, 1, 1, 0.18)
		else:
			_values[i].text = "On" if bool(v) else "Off"
