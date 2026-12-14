class_name PartyPanel
extends Control
## Split screen's join screen: up to eight cards. Press A (or Enter) on your
## own controller to join, pick your driver and kart parts on your own card,
## then A when you're ready. Once everyone who joined is ready (two at least),
## A or Start carries on. Each device only moves its own card, and nobody can
## take a driver someone else has.
##
## Leaves the party in GameSettings.party.

signal done
signal cancelled

const COLS := 4
const CARD := Vector2(368, 346)
const ROWS := ["driver", "body", "wheels", "exhaust"]
## Hold a direction: it repeats after DELAY, then every REPEAT seconds.
const DELAY := 0.4
const REPEAT := 0.13
const STAT_SHORT := {"speed": "SPD", "acceleration": "ACC", "handling": "HAN", "weight": "WGT", "turbo": "TRB"}

var _roster: Array[CharacterDef] = []
## [{device, pick (roster index), build, row, ready}]
var _seats: Array[Dictionary] = []
var _cards: Array[Control] = []
var _was := {}      # device -> buttons held last frame
var _hold := {}     # device -> [direction, seconds to the next repeat]
var _foot: Label
var _test := false
var _diff: Label
var _warn: Control
var _warn_sel := 1
var _warn_btns: Array[PanelContainer] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_roster = Roster.all()
	var head := UIStyle.small_label("Split screen  -  Who's playing?", 44, Color.WHITE)
	head.position = Vector2(48, 24)
	add_child(head)
	_diff = UIStyle.small_label("", 26, UIStyle.ICE)
	_diff.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_diff.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_diff.size = Vector2(600, 40)
	_diff.position = Vector2(-648, 36)
	add_child(_diff)
	for i in GameSettings.MAX_PARTY:
		var c := Control.new()
		c.size = CARD
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		_cards.append(c)
	_foot = UIStyle.small_label("", 26, UIStyle.GOLD)
	_foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot.size = Vector2(1500, 36)
	_foot.position = Vector2(-750, -50)
	add_child(_foot)
	resized.connect(_place_cards)
	_place_cards()
	# Back here from the mode screen: everyone's still in, just not ready.
	for e in GameSettings.party:
		_seats.append({"device": int(e.device), "pick": _index(str(e.driver)), "build": (e.build as Dictionary).duplicate(), "row": 0, "ready": false})
	for a in OS.get_cmdline_user_args():   # (test: --seats=<n> seats n players, ready)
		if a.begins_with("--seats="):
			_test = true
			for i in int(a.trim_prefix("--seats=")):
				_join(i if i > 0 else GameInput.KEYBOARD)
				_seats[-1].ready = i % 3 != 1 or "--ready" in OS.get_cmdline_user_args()
	for d in _devices():   # (whatever is held right now doesn't count as a press)
		_was[d] = GameInput.menu_state(d)
	_refresh()


func _place_cards() -> void:
	var gap := Vector2(14, 14)
	var x0 := (size.x - COLS * CARD.x - (COLS - 1) * gap.x) * 0.5
	for i in _cards.size():
		_cards[i].position = Vector2(x0 + (i % COLS) * (CARD.x + gap.x), 98 + floori(i / float(COLS)) * (CARD.y + gap.y))


func _index(id: String) -> int:
	for i in _roster.size():
		if _roster[i].id == id:
			return i
	return 0


func _devices() -> Array[int]:
	var out: Array[int] = [GameInput.KEYBOARD]
	if "--testpads" in OS.get_cmdline_user_args():   # (tools/split_input_test: made-up controllers)
		out.append_array(range(8))
		return out
	out.append_array(Input.get_connected_joypads())
	return out


func _seat_of(device: int) -> int:
	for i in _seats.size():
		if int(_seats[i].device) == device:
			return i
	return -1


func _process(delta: float) -> void:
	var devices := _devices()
	# Someone's controller came unplugged: they leave.
	for i in range(_seats.size() - 1, -1, -1):
		if not int(_seats[i].device) in devices and not _test:
			_seats.remove_at(i)
			_refresh()
	for d in devices:
		var now := GameInput.menu_state(d)
		var was: Dictionary = _was.get(d, {})
		_was[d] = now
		var hit := {}
		for what: String in now:
			hit[what] = now[what] and not was.get(what, false)
		# Directions repeat while held.
		var dir := ""
		for what: String in ["up", "down", "left", "right"]:
			if now[what]:
				dir = what
		var h: Array = _hold.get(d, ["", 0.0])
		if dir == "" or dir != h[0]:
			_hold[d] = [dir, DELAY]
		else:
			h[1] -= delta
			if h[1] <= 0.0:
				h[1] = REPEAT
				hit[dir] = true
		if hit.values().has(true):
			_press(d, hit)
			if not is_inside_tree() or is_queued_for_deletion():
				return


func _press(d: int, hit: Dictionary) -> void:
	if _warn:
		_press_warning(hit)
		return
	var i := _seat_of(d)
	if i < 0:
		if hit.accept or hit.start:
			if _join(d):
				Sfx.ui("ui_ok")
			else:
				Sfx.ui("ui_error")
		elif hit.cancel and _seats.is_empty():
			Sfx.ui("ui_back")
			GameSettings.party.clear()
			cancelled.emit()
			return
		_refresh()
		return
	var s := _seats[i]
	if hit.extra or hit.extra2:
		var all := ["easy", "normal", "hard"]
		GameSettings.difficulty = all[(all.find(GameSettings.difficulty) + 1) % all.size()]
		Sfx.ui("ui_move")
	if s.ready:
		if hit.cancel:
			s.ready = false
			Sfx.ui("ui_back")
		elif (hit.accept or hit.start) and _all_ready():
			_go()
			return
	elif hit.accept or hit.start:
		s.ready = true
		Sfx.ui("ui_ok")
		UIStyle.pop(_cards[i], 1.05)
	elif hit.cancel:
		_seats.remove_at(i)
		Sfx.ui("ui_back")
	elif hit.up or hit.down:
		s.row = posmod(int(s.row) + (1 if hit.down else -1), ROWS.size())
		Sfx.ui("ui_move")
	elif hit.left or hit.right:
		_change(s, 1 if hit.right else -1)
		Sfx.ui("ui_move")
	_refresh()


func _join(d: int) -> bool:
	if _seats.size() >= GameSettings.MAX_PARTY:
		return false
	var s := {"device": d, "pick": -1, "build": {}, "row": 0, "ready": false}
	_seats.append(s)
	s.pick = _next_free(_index(GameSettings.driver) - 1 if _seats.size() == 1 else -1, 1)
	_default_build(s)
	return true


func _taken(i: int) -> bool:
	return _seats.any(func(s: Dictionary) -> bool: return int(s.pick) == i)


func _next_free(from: int, step: int) -> int:
	var i := posmod(from + step, _roster.size())
	while _taken(i):
		i = posmod(i + step, _roster.size())
	return i


func _default_build(s: Dictionary) -> void:
	var id := _roster[s.pick].id
	s.build = KartParts.clean(GameSettings.builds.get(id, KartParts.signature(id)))


func _change(s: Dictionary, step: int) -> void:
	var what: String = ROWS[s.row]
	if what == "driver":
		s.pick = _next_free(int(s.pick), step)
		_default_build(s)
		return
	var ids: Array = KartParts.table(what).keys()
	s.build[what] = ids[posmod(ids.find(s.build[what]) + step, ids.size())]


func _all_ready() -> bool:
	return _seats.size() >= 2 and _seats.all(func(s: Dictionary) -> bool: return s.ready)


## Everyone's ready: carry on (with a word of warning first, if it's a big
## party on a PC below the recommended specs).
func _go() -> void:
	if _seats.size() > 4:
		var short := Hardware.below_recommended()
		if not short.is_empty():
			_show_warning(short)
			return
	_finish()


func _finish() -> void:
	GameSettings.party.clear()
	for s in _seats:
		GameSettings.party.append({"driver": _roster[s.pick].id, "build": (s.build as Dictionary).duplicate(), "device": int(s.device)})
	Sfx.ui("ui_start")
	done.emit()


# --- The performance warning ------------------------------------------------------------

func _show_warning(short: Array[String]) -> void:
	Sfx.ui("ui_error")
	_warn_sel = 0
	_warn = Control.new()
	_warn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_warn)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warn.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warn.add_child(mid)
	var box := UIStyle.panel(UIStyle.GOLD, 26)
	mid.add_child(box)
	var m := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 32)
	box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	m.add_child(v)
	v.add_child(_centred("This might run slowly", 48, UIStyle.GOLD))
	var why := _centred("%d players means drawing the race %d times over. This PC is below the recommended specs for more than 4 players, so the game may stutter." % [_seats.size(), _seats.size()], 26, Color.WHITE)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 860
	v.add_child(why)
	for line in short:
		v.add_child(_centred(line, 24, UIStyle.ICE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	v.add_child(row)
	_warn_btns.clear()
	for i in 2:
		var b := PanelContainer.new()
		b.custom_minimum_size = Vector2(340, 76)
		var l := _centred(["Continue Anyway", "Go Back"][i], 34, Color.WHITE)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
		b.mouse_entered.connect(func() -> void:
			_warn_sel = i
			_paint_warning())
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_warn_sel = i
				_close_warning())
		row.add_child(b)
		_warn_btns.append(b)
	_paint_warning()


func _paint_warning() -> void:
	for i in _warn_btns.size():
		var on := i == _warn_sel
		_warn_btns[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.5), 16, 4 if on else 2,
			Color(0.25, 0.22, 0.08, 0.9) if on else UIStyle.PANEL))


func _press_warning(hit: Dictionary) -> void:
	if hit.left or hit.right:
		_warn_sel = 1 - _warn_sel
		_paint_warning()
		Sfx.ui("ui_move")
	elif hit.accept or hit.start:
		_close_warning()
	elif hit.cancel:
		_warn_sel = 1
		_close_warning()


func _close_warning() -> void:
	_warn.queue_free()
	_warn = null
	if _warn_sel == 0:
		_finish()
	else:
		Sfx.ui("ui_back")


func _centred(text: String, font_size: int, color: Color) -> Label:
	var l := UIStyle.small_label(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# --- Cards ------------------------------------------------------------------------------

func _refresh() -> void:
	_diff.text = "X / Y / Q:  CPUs  %s" % GameSettings.difficulty.capitalize()
	for i in _cards.size():
		for c in _cards[i].get_children():
			c.queue_free()
		_fill_card(i)
	if _all_ready():
		_foot.text = "Everyone's ready!   A / Enter: choose a mode      B / Esc: not ready"
	elif _seats.is_empty():
		_foot.text = "Press A on a controller, or Enter on the keyboard, to join      B / Esc: back"
	elif _seats.size() == 1:
		_foot.text = "One more player needed: press A on another controller, or Enter on the keyboard"
	else:
		_foot.text = "Up / Down: row      Left / Right: change      A / Enter: ready      B / Esc: leave"


func _fill_card(i: int) -> void:
	var seated := i < _seats.size()
	var col: Color = GameSettings.PARTY_COLORS[i]
	var p := PanelContainer.new()
	var sb := UIStyle.panel_box(col if seated else Color(1, 1, 1, 0.25), 22, 6 if seated else 3, UIStyle.PANEL if seated else Color(0.09, 0.1, 0.27, 0.5))
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.size = CARD
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards[i].pivot_offset = CARD * 0.5
	_cards[i].add_child(p)
	if not seated:
		var t := _centred("Press A\nto join" if i != _seats.size() or not _seat_of(GameInput.KEYBOARD) < 0 else "Press A or Enter\nto join", 30, Color(1, 1, 1, 0.55))
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(t)
		return
	var s := _seats[i]
	var def := _roster[s.pick]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	var pic := TextureRect.new()
	pic.texture = UIStyle.portrait(def.id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(88, 88)
	top.add_child(pic)
	var who := VBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", -4)
	top.add_child(who)
	who.add_child(UIStyle.num_label("P%d" % (i + 1), 40, col))
	who.add_child(UIStyle.small_label(GameInput.device_name(int(s.device)), 18, UIStyle.ICE))
	if s.ready:
		var ok := UIStyle.small_label("READY!", 30, UIStyle.GREEN)
		ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ok.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top.add_child(ok)
	for r in ROWS.size():
		var what: String = ROWS[r]
		var on: bool = int(s.row) == r and not s.ready
		var text: String = def.display_name if what == "driver" else str(KartParts.table(what)[s.build[what]].name)
		var row := PanelContainer.new()
		var rsb := UIStyle.panel_box(col if on else Color(0, 0, 0, 0), 10, 3 if on else 0, Color(1, 1, 1, 0.12) if on else Color(1, 1, 1, 0.04))
		rsb.shadow_size = 0
		rsb.set_content_margin_all(1)
		rsb.content_margin_left = 10
		rsb.content_margin_right = 10
		row.add_theme_stylebox_override("panel", rsb)
		v.add_child(row)
		var h := HBoxContainer.new()
		row.add_child(h)
		var tag := UIStyle.small_label(what.capitalize(), 17, UIStyle.ICE)
		tag.custom_minimum_size.x = 72
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(tag)
		var val := _centred(("<  %s  >" % text) if on else text, 23, Color.WHITE)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val.clip_text = true
		h.add_child(val)
	# The stats this driver and kart add up to (out of STAT_MAX).
	var stats := KartParts.stats(def, s.build)
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", 10)
	v.add_child(sh)
	for key: String in STAT_SHORT:
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 1)
		sh.add_child(sv)
		sv.add_child(_centred(STAT_SHORT[key], 14, UIStyle.ICE))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(54, 12)
		bar.show_percentage = false
		bar.max_value = KartParts.STAT_MAX
		bar.value = int(stats[key])
		bar.add_theme_stylebox_override("background", UIStyle.panel_box(Color(0, 0, 0, 0), 5, 0, Color(1, 1, 1, 0.14)))
		bar.add_theme_stylebox_override("fill", UIStyle.panel_box(Color(0, 0, 0, 0), 5, 0, col))
		for part: String in ["background", "fill"]:
			(bar.get_theme_stylebox(part) as StyleBoxFlat).shadow_size = 0
		sv.add_child(bar)
