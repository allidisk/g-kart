class_name CupSelect
extends Control
## The cup select screen (Grand Prix, VS Race, Time Trial): the cups as crests
## down the left, and the highlighted cup's tracks on the right as white-bordered
## panels with the name along the top and the track's video playing inside.
##
## Grand Prix picks a cup. VS Race and Time Trial pick a cup, then the cursor
## moves over to the tracks on the right to pick one (Left / Esc goes back).
## The menu drives it: open(), then handle_input() each frame.

signal chosen(cup: String, track: String)   ## (track "" in Grand Prix)
signal back

const LEFT_X := 64.0
const CREST_TOP := 104.0
const CREST_AREA := 730.0
const CREST_W := 156.0
const CREST_H := 170.0
const GRID_X := 540.0
const GRID_Y := 168.0
const PANEL_W := 440.0
const NAME_H := 44.0
const COLS := 2
const GAP := 26.0

var _mode := ""
var _crests: Array[CupCrest] = []
var _cup_sel := 0
var _on_tracks := false
var _track_sel := 0
var _panels: Array[PanelContainer] = []
var _videos: Array[VideoStreamPlayer] = []
var _cup_name: Label
var _info: Label
var _sub: Label
var _hint: Label
var _head: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_head = UIStyle.small_label("Choose a cup", 44, Color.WHITE)
	_head.position = Vector2(48, 30)
	add_child(_head)
	_cup_name = UIStyle.small_label("", 46, UIStyle.GOLD)
	_cup_name.position = Vector2(GRID_X, 96)
	add_child(_cup_name)
	_info = UIStyle.small_label("", 26, Color.WHITE)
	_info.position = Vector2(GRID_X, 812)
	_info.size = Vector2(PANEL_W * COLS + GAP, 34)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_info)
	_sub = UIStyle.small_label("", 24, UIStyle.GOLD)
	_sub.position = Vector2(GRID_X, 108)
	_sub.size = Vector2(PANEL_W * COLS + GAP, 34)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_sub)
	_hint = UIStyle.small_label("", 24, UIStyle.ICE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(1200, 36)
	_hint.position = Vector2(-600 + (GRID_X + PANEL_W + 6.0 + GAP * 0.5) - 800.0, -50)   # (centred under the tracks)
	add_child(_hint)


## Show it for `mode`, with `cup` highlighted (and, on_tracks, the cursor
## already on its `track`).
func open(mode: String, cup: String, track := "", on_tracks := false) -> void:
	_mode = mode
	visible = true
	_build_crests()
	_cup_sel = 0
	for i in _crests.size():
		if _crests[i].cup == cup:
			_cup_sel = i
	_on_tracks = on_tracks and _picks_track() and not _locked()
	_track_sel = maxi(_tracks().find(track), 0)
	_show_cup()   # (its panels fade in; the crests never fade: they're drawn in layers)
	UIStyle.pop(_crests[_cup_sel], 1.15)


func close() -> void:
	visible = false
	for v in _videos:
		v.stop()


## VS Race / Time Trial: after the cup, a track.
func _picks_track() -> bool:
	return _mode != "grand_prix"


func _cup() -> Dictionary:
	return GrandPrix.CUPS[_cup_sel]


func _locked() -> bool:
	return not Unlocks.cup_open(str(_cup().id))


func _tracks() -> Array:
	return _cup().tracks


func _build_crests() -> void:
	for c in _crests:
		c.queue_free()
	_crests.clear()
	var n := GrandPrix.CUPS.size()
	var h := minf(CREST_H, (CREST_AREA - (n - 1) * 12.0) / n)
	var w := h * CREST_W / CREST_H
	var step := minf(h + 24.0, CREST_AREA / n)
	for i in n:
		var id := str(GrandPrix.CUPS[i].id)
		var crest := CupCrest.new(id, not Unlocks.cup_open(id))
		crest.size = Vector2(w, h)
		crest.pivot_offset = crest.size * 0.5
		crest.position = Vector2(LEFT_X + (CREST_W - w) * 0.5 + 40.0, CREST_TOP + i * step)
		crest.tooltip_text = str(GrandPrix.CUPS[i].name) if Unlocks.cup_open(id) else "? ? ?"
		crest.mouse_entered.connect(func() -> void:
			if visible and (_cup_sel != i or _on_tracks):
				_on_tracks = false
				_cup_to(i))
		crest.gui_input.connect(func(e: InputEvent) -> void:
			if visible and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_cup_to(i)
				_accept_cup())
		add_child(crest)
		_crests.append(crest)


## The right side for the highlighted cup: its tracks' panels.
func _show_cup() -> void:
	for p in _panels:
		p.queue_free()
	_panels.clear()
	_videos.clear()
	var cup := _cup()
	var locked := _locked()
	var ids := _tracks()
	var rows := ceili(ids.size() / float(COLS))
	var video_h := PANEL_W * 9.0 / 16.0
	for i in ids.size():
		var info := TrackList.info(str(ids[i]))
		var panel := PanelContainer.new()
		panel.position = Vector2(GRID_X + (i % COLS) * (PANEL_W + GAP), GRID_Y + (i / COLS) * (video_h + NAME_H + 12.0 + GAP))
		panel.size = Vector2(PANEL_W + 12.0, video_h + NAME_H + 12.0)
		panel.pivot_offset = panel.size * 0.5
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(v)
		var name_l := UIStyle.small_label("? ? ?" if locked else str(info.name), 28, UIStyle.NAVY)
		name_l.name = "Name"
		name_l.remove_theme_constant_override("outline_size")
		name_l.custom_minimum_size = Vector2(PANEL_W, NAME_H)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(name_l)
		var screen := ColorRect.new()
		screen.color = Color(0.05, 0.06, 0.16)
		screen.custom_minimum_size = Vector2(PANEL_W, video_h)
		screen.clip_contents = true
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(screen)
		var path := str(info.get("clip", ""))
		if not locked and ResourceLoader.exists(path):
			var vid := VideoStreamPlayer.new()
			vid.expand = true
			vid.loop = true
			vid.volume_db = -80.0
			vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen.add_child(vid)
			vid.stream = load(path)
			vid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vid.play()
			_videos.append(vid)
		else:
			var q := UIStyle.small_label("?" if locked else str(info.name), 90 if locked else 30, Color(1, 1, 1, 0.25))
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			screen.add_child(q)
		panel.mouse_entered.connect(func() -> void:
			if visible and _picks_track() and not _locked() and (not _on_tracks or _track_sel != i):
				_on_tracks = true
				_track_sel = i
				Sfx.ui("ui_move")
				_refresh())
		panel.gui_input.connect(func(e: InputEvent) -> void:
			if visible and _picks_track() and not _locked() and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_on_tracks = true
				_track_sel = i
				_accept_track())
		_panels.append(panel)
		panel.modulate.a = 0.0
		create_tween().tween_property(panel, "modulate:a", 1.0, 0.18).set_delay(0.04 * i)
	_cup_name.text = "? ? ?" if locked else str(cup.name)   # (a locked cup keeps its name a secret)
	_refresh()


## Highlights and the lines of text, for where the cursor is.
func _refresh() -> void:
	var locked := _locked()
	for i in _crests.size():
		var on := i == _cup_sel
		_crests[i].on = on
		_crests[i].scale = Vector2.ONE * (1.1 if on else 0.92)
		# (Dimmed by darkening, never by fading: the crest is drawn in layers.)
		_crests[i].modulate = Color.WHITE if on else (Color(0.72, 0.74, 0.86) if not _on_tracks else Color(0.55, 0.57, 0.7))
	for i in _panels.size():
		var on := _on_tracks and i == _track_sel
		var sb := StyleBoxFlat.new()
		sb.bg_color = UIStyle.GOLD if on else Color.WHITE
		if locked:
			sb.bg_color = Color("9aa0bd")
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(6)
		sb.content_margin_top = 0
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 10 if on else 4
		_panels[i].add_theme_stylebox_override("panel", sb)
		_panels[i].z_index = 1 if on else 0
		_panels[i].scale = Vector2.ONE * (1.04 if on else 1.0)
		var dim := _on_tracks and not on
		_panels[i].modulate = Color(0.75, 0.75, 0.82) if dim else Color.WHITE
	var cup := _cup()
	_sub.text = ""
	if locked:
		_info.text = Unlocks.cup_hint(str(cup.id))
		_info.add_theme_color_override("font_color", UIStyle.ICE)
		_sub.text = "Locked"
	elif _on_tracks:
		var t := str(_tracks()[_track_sel])
		_info.add_theme_color_override("font_color", Color.WHITE)
		var laps := TrackList.laps(t)
		_info.text = "%s  -  %s" % [TrackList.info(t).name, "1 lap" if laps == 1 else "%d laps" % laps]
		if _mode == "time_trial":
			var rec := Records.best(t, laps)
			_info.text += ("  -  Record: %s by %s" % [UIStyle.time_text(rec.total), Roster.find(str(rec.total_by)).display_name]) if float(rec.total) > 0.0 else "  -  No record yet: set the first one!"
	else:
		_info.add_theme_color_override("font_color", Color.WHITE)
		if _mode == "grand_prix":
			_info.text = "12 racers  -  %d laps a race  -  points every race" % TrackList.laps(str(_tracks()[0]))
		else:
			_info.text = "%d tracks  -  pick one next" % _tracks().size()
		var best := Unlocks.trophy(str(cup.id))
		if best >= 0:
			_sub.text = "Best: %s trophy" % ["Gold", "Silver", "Bronze"][best]
	_head.text = "Choose a track" if _on_tracks else "Choose a cup"
	if _on_tracks:
		_hint.text = "Enter / A: choose      Arrows: move      Esc / B: back to the cups"
	elif _picks_track():
		_hint.text = "Up / Down: cup      Enter / A or Right: its tracks      Esc / B: back"
	else:
		_hint.text = "Up / Down: cup      Enter / A: choose      Esc / B: back"


func _cup_to(i: int) -> void:
	if i == _cup_sel and not _on_tracks:
		return
	var changed := i != _cup_sel
	_cup_sel = i
	_on_tracks = false
	Sfx.ui("ui_move")
	if changed:
		_track_sel = 0
		_show_cup()
		UIStyle.pop(_crests[i], 1.12)
	else:
		_refresh()


func handle_input() -> void:
	if _on_tracks:
		var n := _tracks().size()
		var col := _track_sel % COLS
		if Input.is_action_just_pressed("ui_right") and col < COLS - 1 and _track_sel + 1 < n:
			_track_to(_track_sel + 1)
		elif Input.is_action_just_pressed("ui_left"):
			if col == 0:
				_leave_tracks()
			else:
				_track_to(_track_sel - 1)
		elif Input.is_action_just_pressed("ui_down") and _track_sel + COLS < n:
			_track_to(_track_sel + COLS)
		elif Input.is_action_just_pressed("ui_up") and _track_sel - COLS >= 0:
			_track_to(_track_sel - COLS)
		if Input.is_action_just_pressed("ui_accept"):
			_accept_track()
		elif Input.is_action_just_pressed("ui_cancel"):
			_leave_tracks()
		return
	var m := _crests.size()
	if Input.is_action_just_pressed("ui_down"):
		_cup_to(posmod(_cup_sel + 1, m))
	elif Input.is_action_just_pressed("ui_up"):
		_cup_to(posmod(_cup_sel - 1, m))
	if Input.is_action_just_pressed("ui_accept") or (_picks_track() and Input.is_action_just_pressed("ui_right")):
		_accept_cup()
	elif Input.is_action_just_pressed("ui_cancel"):
		Sfx.ui("ui_back")
		close()
		back.emit()


func _track_to(i: int) -> void:
	if i == _track_sel:
		return
	_track_sel = i
	Sfx.ui("ui_move")
	_refresh()
	UIStyle.pop(_panels[i], 1.05)


func _leave_tracks() -> void:
	_on_tracks = false
	Sfx.ui("ui_back")
	_refresh()
	UIStyle.pop(_crests[_cup_sel], 1.12)


func _accept_cup() -> void:
	if _locked():
		Sfx.ui("ui_error")
		UIStyle.pop(_crests[_cup_sel], 1.06)
		UIStyle.pop(_info, 1.1)
		return
	if not _picks_track():
		Sfx.ui("ui_ok")
		close()
		chosen.emit(str(_cup().id), "")
		return
	# Over to the tracks on the right.
	Sfx.ui("ui_ok")
	_on_tracks = true
	_refresh()
	UIStyle.pop(_panels[_track_sel], 1.08)


func _accept_track() -> void:
	Sfx.ui("ui_ok")
	close()
	chosen.emit(str(_cup().id), str(_tracks()[_track_sel]))
