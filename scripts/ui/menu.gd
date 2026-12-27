extends Node3D
## Title screen, mode select and character select, over the Rink.
##
## Title: the logo, with each driver's key art (ui/keyart, posed renders made
## by tools/gen_keyart.gd) sliding in two at a time over speed lines.
## Press Enter / A.
## Mode: Grand Prix, VS Race, Time Trial, Battle down the left, a looping
## video preview of the highlighted one on the right (ui/clips, recorded by
## tools/make_clips.sh). Modes not built yet say "coming soon".
## Select: a grid of portraits; the highlighted driver turns on a turntable
## in their kart, doing their idle animations (victory pose once picked), with their
## name and stats. Enter picks, Esc goes back, Q / Y changes difficulty.
##
## Command-line options (after --): --screen=mode|track|select  --cup=<id> (track screen: that cup's tracks)  --mode=<id> (highlight that mode)  --pick=<id> (start on
## that character)  --confirm (pick straight away, for testing).

const COLS := 6
const DIFFICULTIES := ["easy", "normal", "hard"]
const DIFF_NAMES := {"easy": "Easy", "normal": "Normal", "hard": "Hard"}
const STATS := [["Speed", "speed"], ["Acceleration", "acceleration"], ["Handling", "handling"], ["Weight", "weight"], ["Mini-Turbo", "turbo"]]
const SPEED_LINES := preload("res://shaders/speed_lines.gdshader")
## Title key art: seconds each pair stays up, card size (px).
const ART_HOLD := 3.0
const ART_SIZE := 700.0
## Sit on the title this long without touching anything and the attract reel plays.
const ATTRACT_AFTER := 20.0
## Modes with an engine class to pick (Left / Right on their card).
const CC_MODES := ["grand_prix", "vs"]
## What a split-screen party can play.
const PARTY_MODES := ["grand_prix", "vs", "battle"]
const CLASSES := [50, 100, 150]
const ATTRACT_CLIP := "res://ui/clips/attract.ogv"
## The mode menu. clip: ui/clips/<clip>.ogv ("" = none). ready: false = coming soon.
const MODES := [
	{"id": "grand_prix", "name": "Grand Prix", "blurb": "A cup of races, back to back.", "clip": "grand_prix", "ready": true},
	{"id": "vs", "name": "VS Race", "blurb": "One race against eleven rivals, items and all.", "clip": "vs_race", "ready": true},
	{"id": "time_trial", "name": "Time Trial", "blurb": "Just you and the clock. Beat your best time.", "clip": "time_trial", "ready": true},
	{"id": "split", "name": "Split Screen", "blurb": "2 to 8 players, one screen.", "clip": "vs_race", "ready": true},
	{"id": "online", "name": "Online", "blurb": "Race your friends over Steam.", "clip": "vs_race", "ready": true},
	{"id": "battle", "name": "Battle", "blurb": "Kart combat in the arena.", "clip": "battle", "ready": true},
	{"id": "settings", "name": "Settings", "blurb": "Music, sound and voice volume; fullscreen.", "clip": "", "ready": true},
]

var _screen := "title"   # title -> mode -> track -> select -> go  (attract: the idle reel)
var _roster: Array[CharacterDef] = []
var _sel := 0
var _t := 0.0
var _go_t := 0.0
var _cam: Camera3D

var _ui: Control
var _title: Control
var _logo: Label
var _press: Label
var _art_left: TextureRect
var _art_right: TextureRect
var _art_order: Array[String] = []
var _art_i := 0
var _art_t := 0.0
var _title_idle := 0.0
var _attract: Control
var _reel: VideoStreamPlayer
var _swallow_accept := false   # the button that ended the reel mustn't also open select

var _modes: Control
var _mode_cards: Array[PanelContainer] = []
var _mode_sel := 1
var _preview: VideoStreamPlayer
var _soon: Control
var _mode_desc: Label
var _mode_head: Label
var _mode_extra: Label

var _tracks: Control
var _track_head: Label
var _track_cards: Array[PanelContainer] = []
## The track cards scroll inside this (VS Race and Time Trial list every
## track, under its cup's heading); and each card's top in it.
var _track_scroll: Control
var _track_list: Control
var _track_card_y: Array[float] = []
var _track_heads: Array[Control] = []
## VS Race and Time Trial: pick a cup first, then one of its tracks.
var _race_step := "cup"
var _race_cup := ""
const TRACK_LIST_TOP := 112.0
const TRACK_LIST_H := 860.0
var _track_sel := 0
var _track_preview: VideoStreamPlayer
var _track_desc: Label
var _track_extra: Label
var _track_hint: Label
## Grand Prix, VS Race and Time Trial pick on this (crests left, tracks right).
var _cupsel: CupSelect
## Battle: picking the "game" first, then the "arena".
var _battle_step := "game"

var _select: Control
var _select_head: Label
var _diff_card: Control
var _stage_frame: Control
var _lock: Label           # over the turntable: what opens a locked driver
var _unlock_label: Label   # races until the next unlock
## Kart build screen.
var _build_ui: Control
var _build_head: Label
var _slot_cards: Array[PanelContainer] = []
var _slot_sel := 0
## Left / Right held in the builder: seconds till the next part flicks past.
var _cycle_hold := 0.0
const CYCLE_DELAY := 0.4
const CYCLE_REPEAT := 0.13
var _build := {}
var _build_pips: Array = []   # per stat: Array[Panel] (7)
var _build_delta: Array[Label] = []
var _select_hint: Label
var _tiles: Array[PanelContainer] = []
var _stage: SubViewport
var _turntable: Node3D
var _stage_karts: Array[Kart] = []
var _idle_t := 0.0
var _hop := false
var _name_label: Label
var _stat_pips: Array = []   # per stat: Array[Panel]
var _diff_label: Label
var _callout: Label
var _fade: ColorRect


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		args[s.substr(0, i) if i >= 0 else s] = s.substr(i + 1) if i >= 0 else true
	_roster = Roster.all()
	var want := str(args.get("pick", GameSettings.driver))
	for i in _roster.size():
		if _roster[i].id == want and _open(i):
			_sel = i
	for d in _roster:
		if Unlocks.is_open("driver", d.id):   # (no spoilers on the title)
			_art_order.append(d.id)
	_art_order.shuffle()
	if args.has("mode"):   # (debug: open on that mode's screens)
		GameSettings.mode = str(args.mode)
	for i in MODES.size():
		if MODES[i].id == str(args.get("mode", GameSettings.mode)):
			_mode_sel = i
	var want_track := str(args.get("track", GameSettings.track))
	for i in TrackList.TRACKS.size():
		if TrackList.TRACKS[i].id == want_track:
			_track_sel = i
			GameSettings.track = want_track
	if args.has("attract"):   # debug: start the attract reel straight away
		_title_idle = ATTRACT_AFTER
	_make_world()
	_make_ui()
	_start_music()
	if args.has("screen") and str(args.screen) != "party":
		GameSettings.party.clear()
	if str(args.get("screen", "")) == "party":
		_show_party()
	elif GameSettings.is_split():   # (back from a split-screen race: same players, pick what's next)
		_show_mode(true)
	elif str(args.get("screen", "")) == "build":
		_show_select(true)
		_show_build()
	elif str(args.get("screen", "")) == "select" or GameSettings.driver != "":
		_show_select(true)
	elif str(args.get("screen", "")) == "mode":
		_show_mode(true)
	elif str(args.get("screen", "")) == "track":
		if args.has("cup"):   # (--cup=<id>: VS / Time Trial straight to that cup's tracks)
			_race_cup = str(args.cup)
			_race_step = "track"
		_show_track(true)
	else:
		_show_title()
	if args.has("hover"):   # (debug: --hover=<id> highlights a driver, locked or not)
		for i in _roster.size():
			if _roster[i].id == str(args.hover):
				_move_to(i)
	if args.has("confirm"):
		_confirm.call_deferred()
	if not Unlocks.news().is_empty():
		_open_unlocks()


# --- The arena behind it all -------------------------------------------------------

func _make_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UIStyle.NAVY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eef0f2")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -35, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var track := RinkTrack.new()
	add_child(track)
	track.build()
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	_cam.current = true


func _process(delta: float) -> void:
	_t += delta
	# Slow drift round the arena.
	var a := _t * 0.06
	_cam.global_position = Vector3(sin(a) * 52.0, 16.0, cos(a) * 34.0)
	_cam.look_at(Vector3(0, 4.0, 0), Vector3.UP)
	match _screen:
		"title":
			_press.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
			_logo.rotation = sin(_t * 1.3) * 0.015
			_art_t += delta
			if _art_t >= ART_HOLD:
				_art_t = 0.0
				_next_art_pair()
			if Updater.state == "available" and not Updater.asked:
				_open_update()
				return
			if Input.is_action_just_pressed("ui_accept") and not _swallow_accept:
				Sfx.ui("ui_ok")
				_show_mode(false)
				return   # (this Enter mustn't also pick a mode)
			_title_idle += delta
			if _title_idle >= ATTRACT_AFTER and ResourceLoader.exists(ATTRACT_CLIP):
				_start_attract()
		"attract":
			_attract.get_node("Press").modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
		"select", "build", "go":
			_animate_stage(delta)
	_swallow_accept = false
	if _wait_release:
		if Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("pause"):
			return
		_wait_release = false
		return
	match _screen:
		"mode":
			_handle_mode_input()
		"cups":
			_cupsel.handle_input()
		"track":
			_handle_track_input()
		"select":
			_handle_select_input()
		"build":
			_handle_build_input()
		"go":
			_go_t += delta
			if _go_t > 1.2:
				_fade.modulate.a = minf((_go_t - 1.2) / 0.45, 1.0)
				if _music:   # (the music fades out with the screen)
					_music.volume_db = MUSIC_DB + linear_to_db(maxf(1.0 - _fade.modulate.a, 0.001))
			if _go_t > 1.75:
				get_tree().change_scene_to_file("res://scenes/lobby.tscn" if GameSettings.mode == "online" else "res://scenes/race.tscn")
				set_process(false)


# --- Music -------------------------------------------------------------------------

## The menus' song (the user's): 140 BPM, a 1-bar intro (Pattern 2 in their
## project), then bars 2-33 loop (32 bars).
## menu_loop.ogg is the user's menu.ogg with its last 10 ms blended into the
## 10 ms before bar 2, so the end runs on into bar 2 without a click.
const MUSIC := "res://audio/mus/menu_loop.ogg"
const MUSIC_BPM := 140.0
const MUSIC_INTRO_BARS := 1
const MUSIC_DB := -6.0
var _music: AudioStreamPlayer


func _start_music() -> void:
	var stream := load(MUSIC) as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	stream.loop_offset = MUSIC_INTRO_BARS * 4 * 60.0 / MUSIC_BPM
	RaceMusic.music_bus()
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.stream = stream
	_music.bus = RaceMusic.BUS
	_music.volume_db = MUSIC_DB
	add_child(_music)
	_music.play()


# --- Building the screens ----------------------------------------------------------

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	# Dim the arena so the art and panels pop.
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.07, 0.2, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(dim)
	_make_title()
	_make_modes()
	_make_tracks()
	_make_select()
	_make_build()
	_make_attract()
	_callout = UIStyle.label("", 120, UIStyle.GOLD)
	_callout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_callout.visible = false
	_ui.add_child(_callout)
	_fade = ColorRect.new()
	_fade.color = UIStyle.NAVY
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	_ui.add_child(_fade)


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _make_title() -> void:
	_title = _full(Control.new())
	_ui.add_child(_title)
	var lines := _full(ColorRect.new())
	var m := ShaderMaterial.new()
	m.shader = SPEED_LINES
	lines.material = m
	_title.add_child(lines)
	_art_left = _art_card()
	_art_right = _art_card()
	_title.add_child(_art_left)
	_title.add_child(_art_right)
	_logo = UIStyle.logo_label("G-Kart", 220, UIStyle.GOLD)
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_logo.size = Vector2(1000, 280)
	_logo.position = Vector2(-500, 20)
	_logo.pivot_offset = Vector2(500, 140)
	_title.add_child(_logo)
	_press = UIStyle.small_label("Press Enter or A to start", 40, Color.WHITE)
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_press.size = Vector2(800, 60)
	_press.position = Vector2(-400, -110)
	_title.add_child(_press)
	var ver := UIStyle.num_label("v" + Updater.current.trim_prefix("v"), 22, Color(1, 1, 1, 0.55))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.size = Vector2(400, 34)
	ver.position = Vector2(-424, -46)
	_title.add_child(ver)


func _art_card() -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(ART_SIZE, ART_SIZE)
	r.pivot_offset = r.size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Slide the current pair off and the next two drivers in.
func _next_art_pair() -> void:
	var view := get_viewport().get_visible_rect().size
	for side in 2:
		var card := _art_left if side == 0 else _art_right
		var id := _art_order[_art_i % _art_order.size()]
		_art_i += 1
		var dir := -1.0 if side == 0 else 1.0
		var home := Vector2(view.x * (0.27 if side == 0 else 0.73) - ART_SIZE * 0.5, view.y * 0.6 - ART_SIZE * 0.5)
		var off := home + Vector2(dir * view.x * 0.75, 0.0)
		var tw := create_tween()
		if card.texture:
			tw.tween_property(card, "position", off, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			card.texture = load("res://ui/keyart/%s.png" % id)
			card.position = off
			card.rotation = dir * -0.09
			card.scale = Vector2.ONE * 0.85)
		tw.tween_interval(0.06 * side)
		tw.tween_property(card, "position", home, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "rotation", dir * -0.05, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_select() -> void:
	_select = _full(Control.new())
	_ui.add_child(_select)
	_select_head = UIStyle.small_label("Choose your driver", 44, Color.WHITE)
	_select_head.position = Vector2(48, 30)
	_select.add_child(_select_head)
	# Portrait grid (left).
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.position = Vector2(48, 112)
	_select.add_child(grid)
	for i in _roster.size():
		var def := _roster[i]
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(83, 101)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		var pic := TextureRect.new()
		pic.texture = UIStyle.portrait(def.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pic.texture and pic.texture.get_width() <= 64 else CanvasItem.TEXTURE_FILTER_LINEAR
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(pic)
		if not _open(i):   # a dark outline until it's unlocked
			pic.modulate = Color(0.02, 0.02, 0.08, 0.85)
			var q := UIStyle.num_label("?", 56, Color(1, 1, 1, 0.85))
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(q)
		tile.mouse_entered.connect(func() -> void:
			if _screen == "select":
				_move_to(i))
		tile.gui_input.connect(func(e: InputEvent) -> void:
			if _screen == "select" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_move_to(i)
				_confirm())
		grid.add_child(tile)
		_tiles.append(tile)
	# Difficulty card under the grid.
	var dcard := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	dcard.position = Vector2(48, 568)
	dcard.custom_minimum_size = Vector2(570, 84)
	_select.add_child(dcard)
	_diff_card = dcard
	_diff_label = UIStyle.small_label("", 30, Color.WHITE)
	_diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dcard.add_child(_diff_label)
	# Turntable (right): the highlighted driver in their kart, spinning slowly.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD, 24, 7, Color(0.13, 0.15, 0.36, 0.92)))
	frame.position = Vector2(660, 112)
	frame.custom_minimum_size = Vector2(892, 502)
	frame.clip_contents = true
	_ui.add_child(frame)   # (shared by driver select and the kart build screen)
	_stage_frame = frame
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(878, 488)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_stage)
	_lock = UIStyle.small_label("", 40, Color.WHITE)
	_lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(_lock)
	_unlock_label = UIStyle.small_label("", 26, UIStyle.GOLD)
	_unlock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_unlock_label.size = Vector2(500, 40)
	_unlock_label.position = Vector2(-548, 42)
	_select.add_child(_unlock_label)
	_build_stage()
	# Name and stats under the turntable.
	var info := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	info.position = Vector2(660, 632)
	info.custom_minimum_size = Vector2(892, 0)
	_select.add_child(info)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 28)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 14)
	info.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	m.add_child(h)
	_name_label = UIStyle.small_label("", 52, UIStyle.GOLD)
	_name_label.custom_minimum_size = Vector2(300, 0)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_name_label)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	h.add_child(v)
	for s: Array in STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var l := UIStyle.small_label(s[0], 22, Color.WHITE)
		l.custom_minimum_size = Vector2(170, 0)
		row.add_child(l)
		var pips: Array[Panel] = []
		for j in 5:
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(54, 18)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(pip)
			pips.append(pip)
		_stat_pips.append(pips)
	var hint := UIStyle.small_label("Enter / A: choose      Esc / B: back      Q / Y: difficulty", 24, UIStyle.ICE)
	_select_hint = hint
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1000, 36)
	hint.position = Vector2(-500, -56)
	_select.add_child(hint)


## Kart build: Body / Wheels / Exhaust cards on the left (up/down picks the
## slot, left/right changes the part), stats with the parts' effect under
## them; the turntable on the right rebuilds live.
func _make_build() -> void:
	_build_ui = _full(Control.new())
	_build_ui.visible = false
	_ui.add_child(_build_ui)
	_build_head = UIStyle.small_label("Build your kart", 44, Color.WHITE)
	_build_head.position = Vector2(48, 30)
	_build_ui.add_child(_build_head)
	var slot_names := {"body": "BODY", "wheels": "WHEELS", "exhaust": "EXHAUST"}
	for i in KartParts.SLOTS.size():
		var slot: String = KartParts.SLOTS[i]
		var card := PanelContainer.new()
		card.position = Vector2(48, 104 + i * 152)
		card.custom_minimum_size = Vector2(580, 142)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		_build_ui.add_child(card)
		var mc := MarginContainer.new()
		mc.add_theme_constant_override("margin_left", 22)
		mc.add_theme_constant_override("margin_right", 22)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mc)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mc.add_child(v)
		var tag := UIStyle.small_label(slot_names[slot], 20, UIStyle.ICE)
		tag.name = "Tag"
		v.add_child(tag)
		var name_l := UIStyle.small_label("", 40, Color.WHITE)
		name_l.name = "Name"
		v.add_child(name_l)
		var desc := UIStyle.small_label("", 20, Color(1, 1, 1, 0.85))
		desc.name = "Desc"
		# (Two lines, so a long one doesn't stretch the card over the preview.)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(530, 52)
		desc.add_theme_constant_override("line_spacing", -3)
		v.add_child(desc)
		card.mouse_entered.connect(func() -> void:
			if _screen == "build" and _slot_sel != i:
				_slot_sel = i
				_refresh_build(false))
		card.gui_input.connect(func(e: InputEvent) -> void:
			if _screen == "build" and e is InputEventMouseButton and e.pressed:
				if e.button_index == MOUSE_BUTTON_LEFT:
					_cycle_part(1)
				elif e.button_index == MOUSE_BUTTON_RIGHT:
					_cycle_part(-1))
		_slot_cards.append(card)
	# Stats: the driver plus the build, out of 7. Green pips = the parts added
	# them, faded red = the parts took them away.
	var sc := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	sc.position = Vector2(48, 566)
	sc.custom_minimum_size = Vector2(580, 0)
	_build_ui.add_child(sc)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 14)
	sc.add_child(m)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 6)
	m.add_child(v2)
	for s: Array in STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		v2.add_child(row)
		var l := UIStyle.small_label(s[0], 22, Color.WHITE)
		l.custom_minimum_size = Vector2(160, 0)
		row.add_child(l)
		var pips: Array[Panel] = []
		for j in KartParts.STAT_MAX:
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(40, 18)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(pip)
			pips.append(pip)
		_build_pips.append(pips)
		var dl := UIStyle.num_label("", 22, Color.WHITE)
		dl.custom_minimum_size = Vector2(44, 0)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(dl)
		_build_delta.append(dl)
	var hint := UIStyle.small_label("Up / Down: part      Left / Right: change      Enter / A: race      Esc / B: back      Q / Y: signature kart", 22, UIStyle.ICE)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1400, 36)
	hint.position = Vector2(-700, -56)
	_build_ui.add_child(hint)


func _show_build() -> void:
	_screen = "build"
	_select.visible = false
	_build_ui.visible = true
	_stage_frame.visible = true
	var def := _roster[_sel]
	_build = KartParts.clean(GameSettings.builds.get(def.id, KartParts.signature(def.id)))
	_build_head.text = "%s  -  Build your kart" % def.display_name
	_slot_sel = 0
	_refresh_build(true)
	_build_ui.modulate.a = 0.0
	create_tween().tween_property(_build_ui, "modulate:a", 1.0, 0.25)


func _handle_build_input() -> void:
	if Input.is_action_just_pressed("ui_down"):
		_slot_sel = (_slot_sel + 1) % _slot_cards.size()
		_refresh_build(false)
		UIStyle.pop(_slot_cards[_slot_sel], 1.04)
		Sfx.ui("ui_move")
	elif Input.is_action_just_pressed("ui_up"):
		_slot_sel = posmod(_slot_sel - 1, _slot_cards.size())
		_refresh_build(false)
		UIStyle.pop(_slot_cards[_slot_sel], 1.04)
		Sfx.ui("ui_move")
	if Input.is_action_just_pressed("ui_right"):
		_cycle_part(1)
		Sfx.ui("ui_move")
	elif Input.is_action_just_pressed("ui_left"):
		_cycle_part(-1)
		Sfx.ui("ui_move")
	var held := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if held == 0 or Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_left"):
		_cycle_hold = CYCLE_DELAY
	else:
		_cycle_hold -= get_process_delta_time()
		if _cycle_hold <= 0.0:
			_cycle_hold = CYCLE_REPEAT
			_cycle_part(held)
			Sfx.ui("ui_move")
	if Input.is_action_just_pressed("look_back"):
		_build = KartParts.signature(_roster[_sel].id)
		_refresh_build(true)
		Sfx.ui("ui_ok")
	if Input.is_action_just_pressed("ui_accept"):
		_go()
	elif Input.is_action_just_pressed("ui_cancel"):
		Sfx.ui("ui_back")
		GameSettings.builds[_roster[_sel].id] = _build.duplicate()
		_show_select(false)


## Next / previous part in the highlighted slot.
func _cycle_part(step: int) -> void:
	var slot: String = KartParts.SLOTS[_slot_sel]
	var ids: Array = Unlocks.parts(slot)
	var i := ids.find(_build[slot])
	_build[slot] = ids[posmod(i + step, ids.size())]
	_refresh_build(true)
	UIStyle.pop(_slot_cards[_slot_sel], 1.06)


func _refresh_build(rebuild: bool) -> void:
	var def := _roster[_sel]
	for i in _slot_cards.size():
		var slot: String = KartParts.SLOTS[i]
		var part: Dictionary = KartParts.table(slot)[_build[slot]]
		var on := i == _slot_sel
		_slot_cards[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.55), 22, 7 if on else 4,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		_slot_cards[i].z_index = 1 if on else 0
		var name_l := _slot_cards[i].find_child("Name", true, false) as Label
		name_l.text = ("<  %s  >" % part.name) if on else str(part.name)
		name_l.add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)
		# Which one of how many: "BODY  12 / 47".
		var ids: Array = Unlocks.parts(slot)
		(_slot_cards[i].find_child("Tag", true, false) as Label).text = "%s   %d / %d" % [slot.to_upper(), ids.find(_build[slot]) + 1, ids.size()]
		(_slot_cards[i].find_child("Desc", true, false) as Label).text = KartParts.describe(slot, _build[slot])
	var final := KartParts.stats(def, _build)
	for s in STATS.size():
		var key: String = STATS[s][1]
		var base: int = def.get(key)
		var now: int = final[key]
		for j in KartParts.STAT_MAX:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.border_color = UIStyle.NAVY
			sb.set_border_width_all(2)
			if j < mini(base, now):
				sb.bg_color = def.kart_paint.lightened(0.15)
			elif j < now:
				sb.bg_color = UIStyle.GREEN       # added by the parts
			elif j < base:
				sb.bg_color = Color(UIStyle.RED, 0.35)   # taken away by the parts
			else:
				sb.bg_color = Color(1, 1, 1, 0.12)
			(_build_pips[s][j] as Panel).add_theme_stylebox_override("panel", sb)
		var d := now - base
		_build_delta[s].text = ("+%d" % d) if d > 0 else (str(d) if d < 0 else "")
		_build_delta[s].add_theme_color_override("font_color", UIStyle.GREEN if d > 0 else UIStyle.RED)
	if rebuild:
		var k := _stage_karts[_sel]
		k.set_parts(_build)
		k.scale = Vector3.ONE * 0.9
		create_tween().tween_property(k, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Mode select: a card per mode (left), the highlighted mode's video looping
## in a gold frame (right), what it is underneath.
func _make_modes() -> void:
	_modes = _full(Control.new())
	_modes.visible = false
	_ui.add_child(_modes)
	var head := UIStyle.small_label("Choose a mode", 44, Color.WHITE)
	head.position = Vector2(48, 30)
	_modes.add_child(head)
	_mode_head = head
	for i in MODES.size():
		var m: Dictionary = MODES[i]
		var card := PanelContainer.new()
		card.position = Vector2(48, 98 + i * 110)
		card.custom_minimum_size = Vector2(540, 98)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		_modes.add_child(card)
		var mc := MarginContainer.new()
		mc.add_theme_constant_override("margin_left", 26)
		mc.add_theme_constant_override("margin_right", 20)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mc)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mc.add_child(v)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		var name_l := UIStyle.small_label(m.name, 40, Color.WHITE)
		name_l.name = "Name"
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		if not m.ready:
			var tag := UIStyle.small_label("COMING SOON", 20, UIStyle.ICE)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(tag)
		if m.id in CC_MODES:
			var cc_l := UIStyle.num_label("", 34, UIStyle.ICE)
			cc_l.name = "CC"
			cc_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(cc_l)
		var blurb := UIStyle.small_label(m.blurb, 20, UIStyle.ICE)
		v.add_child(blurb)
		card.mouse_entered.connect(func() -> void:
			if _screen == "mode":
				_mode_to(i))
		card.gui_input.connect(func(e: InputEvent) -> void:
			if _screen == "mode" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_mode_to(i)
				_choose_mode())
		_mode_cards.append(card)
	# Video preview (right).
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD, 24, 7, Color(0.13, 0.15, 0.36, 0.92)))
	frame.position = Vector2(620, 112)
	frame.custom_minimum_size = Vector2(932, 524)
	frame.clip_contents = true
	_modes.add_child(frame)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	frame.add_child(holder)
	_preview = VideoStreamPlayer.new()
	_preview.expand = true
	_preview.loop = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_preview)
	_soon = _full(Control.new())
	holder.add_child(_soon)
	var dim := _full(ColorRect.new())
	dim.color = Color(0.05, 0.06, 0.16, 0.6)
	_soon.add_child(dim)
	var stamp := UIStyle.label("COMING SOON", 110, UIStyle.GOLD)
	stamp.name = "Stamp"
	stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp.pivot_offset = Vector2(459, 255)
	stamp.rotation = -0.06
	_soon.add_child(stamp)
	# What it is (under the video).
	var info := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	info.position = Vector2(620, 656)
	info.custom_minimum_size = Vector2(932, 116)
	_modes.add_child(info)
	var m2 := MarginContainer.new()
	m2.add_theme_constant_override("margin_left", 28)
	m2.add_theme_constant_override("margin_right", 28)
	info.add_child(m2)
	var v2 := VBoxContainer.new()
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	m2.add_child(v2)
	_mode_desc = UIStyle.small_label("", 34, UIStyle.GOLD)
	v2.add_child(_mode_desc)
	_mode_extra = UIStyle.small_label("", 24, Color.WHITE)
	v2.add_child(_mode_extra)
	var hint := UIStyle.small_label("Enter / A: choose      Esc / B: back", 24, UIStyle.ICE)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1000, 36)
	hint.position = Vector2(-500, -56)
	_modes.add_child(hint)


func _show_mode(instant: bool) -> void:
	_screen = "mode"
	_title.visible = false
	_select.visible = false
	_stage_frame.visible = false
	_build_ui.visible = false
	_tracks.visible = false
	if _cupsel:
		_cupsel.close()
	_modes.visible = true
	_mode_head.text = "Split screen, %d players  -  Choose a mode" % GameSettings.party.size() if GameSettings.is_split() else "Choose a mode"
	if GameSettings.is_split() and not MODES[_mode_sel].id in PARTY_MODES:
		_mode_sel = 1
	_refresh_mode()
	if not instant:
		_modes.modulate.a = 0.0
		create_tween().tween_property(_modes, "modulate:a", 1.0, 0.3)


func _handle_mode_input() -> void:
	if Input.is_action_just_pressed("ui_down"):
		_mode_to(posmod(_mode_sel + 1, MODES.size()))
	elif Input.is_action_just_pressed("ui_up"):
		_mode_to(posmod(_mode_sel - 1, MODES.size()))
	elif (Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right")) and MODES[_mode_sel].id in CC_MODES:
		var step := 1 if Input.is_action_just_pressed("ui_right") else -1
		GameSettings.cc = CLASSES[clampi(CLASSES.find(GameSettings.cc) + step, 0, CLASSES.size() - 1)]
		Sfx.ui("ui_move")
		_refresh_mode()
		UIStyle.pop(_mode_cards[_mode_sel].find_child("CC", true, false) as Control, 1.2)
	if Input.is_action_just_pressed("ui_accept"):
		_choose_mode()
	elif Input.is_action_just_pressed("ui_cancel"):
		Sfx.ui("ui_back")
		if GameSettings.is_split():
			_show_party()
		else:
			_show_title()


func _mode_to(i: int) -> void:
	if i == _mode_sel:
		return
	Sfx.ui("ui_move")
	_mode_sel = i
	_refresh_mode()
	UIStyle.pop(_mode_cards[i], 1.06)


func _choose_mode() -> void:
	var m: Dictionary = MODES[_mode_sel]
	if GameSettings.is_split() and not m.id in PARTY_MODES:
		Sfx.ui("ui_error")
		return
	if not m.ready:
		# Not built yet: a little shake, and the stamp thumps.
		var card := _mode_cards[_mode_sel]
		var x := card.position.x
		var tw := create_tween()
		for d: float in [14.0, -12.0, 8.0, -5.0, 0.0]:
			tw.tween_property(card, "position:x", x + d, 0.045)
		UIStyle.pop(_soon.get_node("Stamp") as Control, 1.25)
		Sfx.ui("ui_error")
		return
	if m.id == "settings":
		Sfx.ui("ui_ok")
		_screen = "settings"
		var panel: SettingsPanel = SettingsPanel.new()
		panel.closed.connect(func() -> void:
			_screen = "mode")
		_ui.add_child(panel)
		return
	Sfx.ui("ui_ok")
	if m.id == "split":
		_show_party()
		return
	GameSettings.mode = m.id
	if m.id == "online":
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")   # (host or join there; drivers are picked from the lobby)
		return
	_battle_step = "game"
	_race_step = "cup"
	_race_cup = ""
	_show_track(false)


func _refresh_mode() -> void:
	var m: Dictionary = MODES[_mode_sel]
	for i in _mode_cards.size():
		var on := i == _mode_sel
		var ready: bool = MODES[i].ready and (not GameSettings.is_split() or MODES[i].id in PARTY_MODES)
		_mode_cards[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.55), 22, 7 if on else 4,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		var name_l := _mode_cards[i].find_child("Name", true, false) as Label
		name_l.add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)
		_mode_cards[i].modulate.a = 1.0 if ready else (0.35 if GameSettings.is_split() else (1.0 if on else 0.7))
		_mode_cards[i].z_index = 1 if on else 0
		var cc_l := _mode_cards[i].find_child("CC", true, false) as Label
		if cc_l:
			cc_l.text = ("<  %dcc  >" if on else "%dcc") % GameSettings.cc
			cc_l.add_theme_color_override("font_color", UIStyle.GOLD if on else UIStyle.ICE)
	_mode_desc.text = m.name
	match m.id:
		"grand_prix":
			var c := GrandPrix.cup_info()
			var n := (c.tracks as Array).size()
			_mode_extra.text = "12 racers  -  %d %s  -  points for every place, most points wins the cup" % [n, "race" if n == 1 else "races"]
		"vs":
			_mode_extra.text = "12 racers  -  %d laps  -  Left / Right: engine class" % TrackList.laps(GameSettings.track)
		"time_trial":
			_mode_extra.text = "%d laps  -  a record for every track" % TrackList.laps(GameSettings.track)
		"split":
			_mode_extra.text = "Grand Prix, VS Race or Battle  -  a controller each (one can use the keyboard)"
		"settings":
			_mode_extra.text = "Saved for next time, too"
		"battle":
			_mode_extra.text = "Teams or free-for-all  -  %d minutes  -  most points wins" % roundi(BattleRules.MATCH_TIME / 60.0)
		"online":
			_mode_extra.text = "Up to 8 players, CPUs fill the grid  -  host a lobby, then invite friends"
		_:
			_mode_extra.text = "This mode is still being built."
	_soon.visible = not m.ready
	var path := "res://ui/clips/%s.ogv" % m.clip
	if m.clip != "" and ResourceLoader.exists(path):
		_preview.stream = load(path)
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # (assigning a stream resets its size)
		_preview.visible = true
		_preview.play()
		_preview.modulate.a = 0.0
		create_tween().tween_property(_preview, "modulate:a", 1.0, 0.2)
	else:
		_preview.stop()
		_preview.visible = false


## What the track screen lists: the tracks, or in Grand Prix the cups (each
## shown with its first track's video). [{id, name, desc, clip}]
func _track_items() -> Array:
	if GameSettings.mode == "battle":
		return TrackList.GAMES if _battle_step == "game" else TrackList.ARENAS
	if GameSettings.mode != "grand_prix" and _race_step == "track":
		var cup := GrandPrix.cup_info(_race_cup)
		return (cup.tracks as Array).map(func(t: String) -> Dictionary: return TrackList.info(t))
	var out: Array = []
	for c: Dictionary in GrandPrix.CUPS:
		var names: Array = (c.tracks as Array).map(func(t: String) -> String: return str(TrackList.info(t).name))
		if not Unlocks.cup_open(str(c.id)):   # (no peeking: no tracks, no video)
			out.append({"id": c.id, "name": c.name, "clip": "", "locked": true, "desc": Unlocks.cup_hint(str(c.id))})
			continue
		out.append({"id": c.id, "name": c.name, "clip": TrackList.info(str(c.tracks[0])).clip,
			"desc": "%d %s: %s." % [names.size(), "race" if names.size() == 1 else "races", ", then ".join(names)]})
	return out


## Track select: a card per track (left), its video (right), what it is and,
## in Time Trial, its record underneath. In Grand Prix it lists the cups.
func _make_tracks() -> void:
	_tracks = _full(Control.new())
	_tracks.visible = false
	if _cupsel:
		_cupsel.close()
	_ui.add_child(_tracks)
	_track_head = UIStyle.small_label("Choose a track", 44, Color.WHITE)
	_track_head.position = Vector2(48, 30)
	_tracks.add_child(_track_head)
	_track_scroll = Control.new()
	_track_scroll.position = Vector2(30, TRACK_LIST_TOP)
	_track_scroll.size = Vector2(590, TRACK_LIST_H)
	_track_scroll.clip_contents = true
	_track_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracks.add_child(_track_scroll)
	_track_list = Control.new()
	_track_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_scroll.add_child(_track_list)
	_build_track_cards()
	_make_track_preview()
	_cupsel = CupSelect.new()
	_ui.add_child(_cupsel)
	_cupsel.back.connect(func() -> void: _show_mode(false))
	_cupsel.chosen.connect(_on_cup_chosen)


## (Re)builds the cards for whatever _track_items() lists now.
func _build_track_cards() -> void:
	for c in _track_cards:
		c.queue_free()
	_track_cards.clear()
	for h in _track_heads:
		h.queue_free()
	_track_heads.clear()
	_track_card_y.clear()
	_track_list.position.y = 0.0
	var items := _track_items()
	var y := 0.0
	var last_cup := ""
	_track_head.text = "Choose a cup" if GameSettings.mode == "grand_prix" or (_racing_mode() and _race_step == "cup") else ((("Choose a game" if _battle_step == "game" else "Choose an arena") if GameSettings.mode == "battle" else "Choose a track"))
	for i in items.size():
		var tr: Dictionary = items[i]
		var cup := str(tr.get("cup", ""))
		if cup != "" and cup != last_cup:
			# The cup's heading over its tracks.
			last_cup = cup
			var head := UIStyle.small_label(cup, 30, UIStyle.GOLD)
			head.position = Vector2(26, y + (0.0 if y == 0.0 else 14.0))
			_track_list.add_child(head)
			_track_heads.append(head)
			y += 56.0 if y == 0.0 else 70.0
		var card := PanelContainer.new()
		card.position = Vector2(18, y + 8.0)
		card.custom_minimum_size = Vector2(540, 112)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		_track_list.add_child(card)
		_track_card_y.append(y + 8.0)
		y += 128.0
		var mc := MarginContainer.new()
		mc.add_theme_constant_override("margin_left", 26)
		mc.add_theme_constant_override("margin_right", 20)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(mc)
		var name_l := UIStyle.small_label(tr.name, 44, Color.WHITE)
		name_l.name = "Name"
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mc.add_child(name_l)
		if tr.get("locked", false):
			card.modulate = Color(1, 1, 1, 0.55)
			var lock := UIStyle.small_label("LOCKED", 22, UIStyle.ICE)
			lock.name = "Lock"
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mc.add_child(lock)
		card.mouse_entered.connect(func() -> void:
			if _screen == "track":
				_track_to(i))
		card.gui_input.connect(func(e: InputEvent) -> void:
			if _screen == "track" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_track_to(i)
				_choose_track())
		_track_cards.append(card)


func _make_track_preview() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD, 24, 7, Color(0.13, 0.15, 0.36, 0.92)))
	frame.position = Vector2(620, 112)
	frame.custom_minimum_size = Vector2(932, 524)
	frame.clip_contents = true
	_tracks.add_child(frame)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	frame.add_child(holder)
	_track_preview = VideoStreamPlayer.new()
	_track_preview.expand = true
	_track_preview.loop = true
	_track_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_track_preview)
	var info := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	info.position = Vector2(620, 656)
	info.custom_minimum_size = Vector2(932, 116)
	_tracks.add_child(info)
	var m2 := MarginContainer.new()
	m2.add_theme_constant_override("margin_left", 28)
	m2.add_theme_constant_override("margin_right", 28)
	info.add_child(m2)
	var v2 := VBoxContainer.new()
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	m2.add_child(v2)
	_track_desc = UIStyle.small_label("", 24, Color.WHITE)
	_track_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_track_desc.custom_minimum_size.x = 870
	v2.add_child(_track_desc)
	_track_extra = UIStyle.small_label("", 24, UIStyle.GOLD)
	v2.add_child(_track_extra)
	var hint := UIStyle.small_label("Enter / A: choose      Esc / B: back", 24, UIStyle.ICE)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1000, 36)
	hint.position = Vector2(-500, -56)
	_tracks.add_child(hint)
	_track_hint = hint


func _show_track(instant: bool) -> void:
	if GameSettings.mode == "grand_prix" or _racing_mode():
		_show_cups()
		return
	_screen = "track"
	_title.visible = false
	_modes.visible = false
	_preview.stop()
	_select.visible = false
	_stage_frame.visible = false
	_build_ui.visible = false
	_tracks.visible = true
	# Tracks or cups, with the last one picked highlighted.
	_build_track_cards()
	var items := _track_items()
	var want := GrandPrix.cup if GameSettings.mode == "grand_prix" else GameSettings.track
	if _racing_mode() and _race_step == "cup":
		want = _race_cup if _race_cup != "" else _cup_of(GameSettings.track)
	if GameSettings.mode == "battle" and _battle_step == "game":
		want = GameSettings.battle_game
	_track_sel = 0
	for i in items.size():
		if str(items[i].id) == want:
			_track_sel = i
	_refresh_track()
	if not instant:
		_tracks.modulate.a = 0.0
		create_tween().tween_property(_tracks, "modulate:a", 1.0, 0.3)


func _handle_track_input() -> void:
	var n := _track_items().size()
	if Input.is_action_just_pressed("ui_down"):
		_track_to(posmod(_track_sel + 1, n))
	elif Input.is_action_just_pressed("ui_up"):
		_track_to(posmod(_track_sel - 1, n))
	if GameSettings.mode == "battle" and _battle_step == "arena" and (Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right")):
		# Battle: Left / Right picks the teams.
		var opts := BattleRules.team_options(_arena_rules())
		var i := opts.find(BattleRules.fix_teams(_arena_rules(), GameSettings.battle_teams))
		GameSettings.battle_teams = opts[posmod(i + (1 if Input.is_action_just_pressed("ui_right") else -1), opts.size())]
		Sfx.ui("ui_move")
		_refresh_track()
		UIStyle.pop(_track_extra, 1.08)
	if Input.is_action_just_pressed("ui_accept"):
		_choose_track()
	elif Input.is_action_just_pressed("ui_cancel"):
		Sfx.ui("ui_back")
		_track_preview.stop()
		if GameSettings.mode == "battle" and _battle_step == "arena":
			_battle_step = "game"
			_show_track(false)
			return
		if _racing_mode() and _race_step == "track":
			_race_step = "cup"
			_show_track(false)
			return
		_show_mode(false)


func _track_to(i: int) -> void:
	if i == _track_sel:
		return
	Sfx.ui("ui_move")
	_track_sel = i
	_refresh_track()
	UIStyle.pop(_track_cards[i], 1.06)


func _choose_track() -> void:
	if _track_items()[_track_sel].get("locked", false):
		Sfx.ui("ui_error")
		UIStyle.pop(_track_cards[_track_sel], 1.04)
		UIStyle.pop(_track_desc, 1.08)
		return
	Sfx.ui("ui_ok")
	var id := str(_track_items()[_track_sel].id)
	if GameSettings.mode == "battle" and _battle_step == "game":
		GameSettings.battle_game = id   # (then the arena)
		_battle_step = "arena"
		_track_preview.stop()
		_show_track(false)
		return
	if _racing_mode() and _race_step == "cup":
		_race_cup = id   # (then one of its tracks)
		_race_step = "track"
		_track_preview.stop()
		_show_track(false)
		return
	if GameSettings.mode == "grand_prix":
		GrandPrix.cup = id   # (the cup starts when you hit LET'S GO)
	else:
		GameSettings.track = id
	_track_preview.stop()
	if GameSettings.is_split():   # (everyone has picked already: straight to the race)
		_go_party()
		return
	_show_select(false)



## The cup select screen (Grand Prix, VS Race, Time Trial).
func _show_cups() -> void:
	_screen = "cups"
	for c: Control in [_title, _modes, _select, _stage_frame, _build_ui, _tracks]:
		c.visible = false
	_preview.stop()
	_track_preview.stop()
	if GameSettings.mode == "grand_prix":
		_cupsel.open("grand_prix", GrandPrix.cup)
	else:
		var cup := _race_cup if _race_cup != "" else _cup_of(GameSettings.track)
		_cupsel.open(GameSettings.mode, cup, GameSettings.track, _race_step == "track")


func _on_cup_chosen(cup: String, track: String) -> void:
	if GameSettings.mode == "grand_prix":
		GrandPrix.cup = cup   # (the cup starts when you hit LET'S GO)
	else:
		_race_cup = cup
		_race_step = "track"
		GameSettings.track = track
	if GameSettings.is_split():   # (everyone has picked already: straight to the race)
		_go_party()
		return
	_show_select(false)

## Split screen: the join screen (players pick their own driver and kart there).
func _show_party() -> void:
	_screen = "party"
	for c: Control in [_title, _modes, _tracks, _select, _stage_frame, _build_ui]:
		c.visible = false
	_cupsel.close()
	_preview.stop()
	var panel := PartyPanel.new()
	panel.done.connect(func() -> void:
		panel.queue_free()
		_mode_sel = 1
		_wait_release = true
		_show_mode(false))
	panel.cancelled.connect(func() -> void:
		panel.queue_free()
		_wait_release = true
		_show_mode(false))
	_ui.add_child(panel)


## (The press that closed the join screen mustn't also pick a mode.)
var _wait_release := false


func _go_party() -> void:
	_screen = "go"
	_tracks.visible = false
	if _cupsel:
		_cupsel.close()
	Sfx.ui("ui_start")
	if GameSettings.mode == "grand_prix":
		GrandPrix.start(GrandPrix.cup)
	_callout.text = "LET'S GO!"
	_callout.visible = true
	UIStyle.pop(_callout, 1.8)


## VS Race or Time Trial (the modes that pick a cup, then a track)?
func _racing_mode() -> bool:
	return GameSettings.mode == "vs" or GameSettings.mode == "time_trial"


## The cup a track is in ("handy" if none).
func _cup_of(track: String) -> String:
	for c: Dictionary in GrandPrix.CUPS:
		if track in (c.tracks as Array):
			return str(c.id)
	return str(GrandPrix.CUPS[0].id)


## Keep the picked card in view: the list slides up
## or down as you move through it.
func _scroll_tracks() -> void:
	if _track_card_y.is_empty():
		return
	var content := _track_card_y[-1] + 136.0
	var top := _track_card_y[_track_sel]
	var cur := -_track_list.position.y
	var want := cur
	if top - 70.0 < cur:
		want = top - 70.0
	elif top + 136.0 > cur + TRACK_LIST_H:
		want = top + 136.0 - TRACK_LIST_H
	want = clampf(want, 0.0, maxf(content - TRACK_LIST_H, 0.0))
	if absf(want - cur) > 0.5:
		create_tween().tween_property(_track_list, "position:y", -want, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _refresh_track() -> void:
	var tr: Dictionary = _track_items()[_track_sel]
	if _track_hint:
		_track_hint.text = "Enter / A: choose      Left / Right: teams      Esc / B: back" if GameSettings.mode == "battle" and _battle_step == "arena" else "Enter / A: choose      Esc / B: back"
	for i in _track_cards.size():
		var on := i == _track_sel
		_track_cards[i].add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD if on else Color(1, 1, 1, 0.55), 22, 7 if on else 4,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		(_track_cards[i].find_child("Name", true, false) as Label).add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)
		_track_cards[i].z_index = 1 if on else 0
	_scroll_tracks()
	_track_desc.text = tr.desc
	if tr.get("locked", false):
		_track_extra.text = "Locked  -  %d new tracks inside" % GrandPrix.cup_info(str(tr.id)).tracks.size()
	elif _racing_mode() and _race_step == "cup":
		var ids: Array = GrandPrix.cup_info(str(tr.id)).tracks
		var names: PackedStringArray = []
		for t: String in ids:
			names.append(str(TrackList.info(t).name))
		_track_desc.text = ", ".join(names) + "."
		_track_extra.text = "%d %s  -  pick one next" % [ids.size(), "track" if ids.size() == 1 else "tracks"]
	elif GameSettings.mode == "time_trial":
		var rec := Records.best(str(tr.id), TrackList.laps(str(tr.id)))
		if float(rec.total) > 0.0:
			_track_extra.text = "Record: %s  by %s" % [UIStyle.time_text(rec.total), Roster.find(str(rec.total_by)).display_name]
		else:
			_track_extra.text = "No record yet - set the first one!"
	elif GameSettings.mode == "battle":
		GameSettings.battle_teams = BattleRules.fix_teams(_arena_rules(), GameSettings.battle_teams)
		if _battle_step == "game":
			_track_extra.text = "%d minutes  -  %s" % [roundi(BattleRules.MATCH_TIME / 60.0), "2 or 4 teams" if str(tr.id) == "hockey" else "2 or 4 teams, or free-for-all"]
		else:
			_track_extra.text = "%s  -  <  %s  >  -  %d minutes" % [str(TrackList.game_info(GameSettings.battle_game).name), BattleRules.teams_text(GameSettings.battle_teams), roundi(BattleRules.MATCH_TIME / 60.0)]
	else:
		_track_extra.text = "12 racers  -  %d laps a race  -  points every race" % TrackList.laps(str(GrandPrix.cup_info(str(tr.id)).tracks[0])) if GameSettings.mode == "grand_prix" else ("1 lap" if TrackList.laps(str(tr.id)) == 1 else "%d laps" % TrackList.laps(str(tr.id)))
	var path: String = tr.clip
	if ResourceLoader.exists(path):
		_track_preview.stream = load(path)
		_track_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # (assigning a stream resets its size)
		_track_preview.visible = true
		_track_preview.play()
		_track_preview.modulate.a = 0.0
		create_tween().tween_property(_track_preview, "modulate:a", 1.0, 0.2)
	else:
		_track_preview.stop()
		_track_preview.visible = false


## The attract reel: race footage full screen, logo in the corner.
func _make_attract() -> void:
	_attract = _full(Control.new())
	_attract.visible = false
	_ui.add_child(_attract)
	var black := _full(ColorRect.new())
	black.color = Color.BLACK
	_attract.add_child(black)
	_reel = VideoStreamPlayer.new()
	_reel.expand = true
	_reel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attract.add_child(_reel)
	_reel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reel.finished.connect(_end_attract)
	var logo := UIStyle.logo_label("G-Kart", 96, UIStyle.GOLD)
	logo.position = Vector2(40, 18)
	_attract.add_child(logo)
	var press := UIStyle.small_label("Press Enter or A", 34, Color.WHITE)
	press.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	press.size = Vector2(600, 50)
	press.position = Vector2(-300, -84)
	press.name = "Press"
	press.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12))
	press.add_theme_constant_override("outline_size", 12)
	_attract.add_child(press)


func _start_attract() -> void:
	_screen = "attract"
	_title_idle = 0.0
	_reel.stream = load(ATTRACT_CLIP)
	_reel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # (assigning a stream resets its size)
	_attract.visible = true
	_attract.modulate.a = 0.0
	create_tween().tween_property(_attract, "modulate:a", 1.0, 0.5)
	_reel.play()


func _end_attract() -> void:
	if _screen != "attract":
		return
	_reel.stop()
	_attract.visible = false
	_show_title()


func _input(event: InputEvent) -> void:
	var pressed := (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) and event.is_pressed()
	if not pressed:
		return
	_title_idle = 0.0
	if _screen == "attract":
		# Any button just brings the title back (it doesn't also start the game).
		get_viewport().set_input_as_handled()
		_swallow_accept = true
		_end_attract()


# --- Screens -----------------------------------------------------------------------

## The Updater found a newer release: ask once, over the title screen.
func _open_update() -> void:
	Updater.asked = true
	_screen = "update"
	var panel := UpdatePanel.new()
	panel.closed.connect(func() -> void:
		_screen = "title"
		_title_idle = 0.0
		_swallow_accept = true)
	_ui.add_child(panel)


## Something new was unlocked: show it over whatever screen this is.
func _open_unlocks() -> void:
	var back := _screen
	_screen = "unlock"
	var panel := UnlockPanel.new()
	panel.closed.connect(func() -> void:
		_screen = back
		_title_idle = 0.0
		_swallow_accept = true
		_wait_release = true)
	_ui.add_child(panel)


## Can roster entry `i` be picked (see Unlocks)?
func _open(i: int) -> bool:
	return Unlocks.is_open("driver", _roster[i].id)


func _show_title() -> void:
	_screen = "title"
	_title.visible = true
	_select.visible = false
	_stage_frame.visible = false
	_build_ui.visible = false
	_modes.visible = false
	_tracks.visible = false
	if _cupsel:
		_cupsel.close()
	_preview.stop()
	_art_t = 0.0
	_next_art_pair()


func _show_select(instant: bool) -> void:
	_screen = "select"
	_title.visible = false
	_select.visible = true
	_stage_frame.visible = true
	_build_ui.visible = false
	_modes.visible = false
	_tracks.visible = false
	if _cupsel:
		_cupsel.close()
	_track_preview.stop()
	_preview.stop()
	var m: Dictionary = MODES[_mode_sel]
	_select_head.text = "%s  -  %s  -  Choose your driver" % [m.name, TrackList.info(GameSettings.track).name]
	if GameSettings.mode == "online":
		_select_head.text = "Online  -  Choose your driver"
	_diff_card.visible = m.id != "time_trial"   # (no rivals in Time Trial)
	_select_hint.text = "Enter / A: choose      Esc / B: back" + ("      Q / Y: difficulty" if _diff_card.visible else "")
	_refresh(true)
	if not instant:
		_select.modulate.a = 0.0
		create_tween().tween_property(_select, "modulate:a", 1.0, 0.3)


func _handle_select_input() -> void:
	var step := 0
	if Input.is_action_just_pressed("ui_right"):
		step = 1
	elif Input.is_action_just_pressed("ui_left"):
		step = -1
	elif Input.is_action_just_pressed("ui_down"):
		step = COLS
	elif Input.is_action_just_pressed("ui_up"):
		step = -COLS
	if step != 0:
		_move_to(posmod(_sel + step, _roster.size()))
	if Input.is_action_just_pressed("look_back") and _diff_card.visible:
		var i := DIFFICULTIES.find(GameSettings.difficulty)
		GameSettings.difficulty = DIFFICULTIES[(i + 1) % DIFFICULTIES.size()]
		_refresh(false)
		UIStyle.pop(_diff_label, 1.15)
		Sfx.ui("ui_move")
	if Input.is_action_just_pressed("ui_accept"):
		_confirm()
	elif Input.is_action_just_pressed("ui_cancel"):
		Sfx.ui("ui_back")
		if GameSettings.mode == "online":
			get_tree().change_scene_to_file("res://scenes/lobby.tscn")
			return
		_show_track(false)


func _move_to(i: int) -> void:
	if i == _sel:
		return
	Sfx.ui("ui_move")
	_sel = i
	_refresh(true)
	UIStyle.pop(_tiles[i], 1.12)


func _refresh(new_driver: bool) -> void:
	var def := _roster[_sel]
	for i in _tiles.size():
		var on := i == _sel
		var sb := UIStyle.panel_box(UIStyle.GOLD if on else _roster[i].kart_paint, 20, 8 if on else 5,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL)
		_tiles[i].add_theme_stylebox_override("panel", sb)
		_tiles[i].z_index = 1 if on else 0
	var open := _open(_sel)
	var wait := Unlocks.races_until("driver", def.id)
	_name_label.text = def.display_name if open else "???"
	_lock.text = "" if open else "Locked\nFinish %d more race%s to unlock" % [wait, "" if wait == 1 else "s"]
	var soon := Unlocks.until_next()
	_unlock_label.text = "" if soon == 0 else "Next unlock: %d more race%s" % [soon, "" if soon == 1 else "s"]
	for s in STATS.size():
		var val: int = def.get(STATS[s][1])
		for j in 5:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.bg_color = def.kart_paint.lightened(0.15) if j < val and open else Color(1, 1, 1, 0.12)
			sb.border_color = UIStyle.NAVY
			sb.set_border_width_all(2)
			(_stat_pips[s][j] as Panel).add_theme_stylebox_override("panel", sb)
	_diff_label.text = "Difficulty:  %s" % DIFF_NAMES[GameSettings.difficulty]
	if new_driver:
		_play_preview(def.id)


## The turntable's little world: lights, a round plinth, every kart (only the
## highlighted one shown) and a camera.
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 150, 0)
	key.light_energy = 1.1
	key.shadow_enabled = true
	_stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -20, 0)
	rim.light_color = Color("9fd8ff")
	rim.light_energy = 0.6
	_stage.add_child(rim)
	# Plinth: an ice-white disc with a gold rim.
	var plinth := Node3D.new()
	_stage.add_child(plinth)
	Toon.add(plinth, Toon.tube(2.3, 2.3, 0.16, 48), Toon.mat(Color("8fb4d8"), 3.0, 0.2), Transform3D(Basis(), Vector3(0, -0.08, 0)))
	Toon.add(plinth, Toon.tube(2.42, 2.42, 0.1, 48), Toon.mat(UIStyle.GOLD, 3.0, 0.5), Transform3D(Basis(), Vector3(0, -0.14, 0)))
	_turntable = Node3D.new()
	_stage.add_child(_turntable)
	for def in _roster:
		var k := Kart.new()
		k.setup(def, GameSettings.builds.get(def.id, {}))   # (their saved build, or signature)
		k.voice.flat = true   # (the turntable has its own little world: no 3D sound there)
		_turntable.add_child(k)
		k.set_physics_process(false)
		k.visible = false
		_stage_karts.append(k)
	var cam := Camera3D.new()
	cam.fov = 30.0
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.9, -5.3), Vector3(0, 0.85, 0), Vector3.UP)
	cam.current = true


## Show the driver on the turntable, popping up as they arrive.
func _play_preview(_id: String) -> void:
	for i in _stage_karts.size():
		_stage_karts[i].visible = i == _sel and _open(i)
	var k := _stage_karts[_sel]
	k.scale = Vector3.ONE * 0.6
	create_tween().tween_property(k, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_idle_t = 0.0
	_hop = true
	if _screen == "select" and _open(_sel):
		k.voice.say("hello")


## Turntable spin and the shown driver's idle animation (looking about, a
## little steering, the odd hop on the springs).
func _animate_stage(delta: float) -> void:
	_turntable.rotation.y += delta * 0.6
	_idle_t += delta
	var k := _stage_karts[_sel]
	var events: Array[String] = []
	if _hop:
		events.append("hop")
		_hop = false
	elif fmod(_idle_t, 4.0) < delta:
		events.append("land")
	var state := {
		"steer": sin(_idle_t * 0.9) * 0.35, "throttle": 0.0, "speed_ratio": 0.0,
		"drifting": false, "drift_dir": 0, "drift_tier": 0, "boosting": false,
		"airborne": false, "spinning": false, "finished": _screen == "go", "events": events,
	}
	k.body.animate(state.steer, 0.0, delta)
	if k.driver:
		k.driver.drive(state, delta)


## Driver picked: on to building their kart.
func _confirm() -> void:
	if _screen != "select":
		return
	if not _open(_sel):
		Sfx.ui("ui_error")
		UIStyle.pop(_lock, 1.12)
		return
	Sfx.ui("ui_ok")
	GameSettings.driver = _roster[_sel].id
	UIStyle.pop(_tiles[_sel], 1.3)
	_stage_karts[_sel].voice.say("select")
	_show_build()


## Kart built: LET'S GO!
func _go() -> void:
	if _screen != "build":
		return
	_screen = "go"
	Sfx.ui("ui_start")
	if GameSettings.mode == "grand_prix":
		GrandPrix.start(GrandPrix.cup)
	GameSettings.builds[_roster[_sel].id] = _build.duplicate()
	if GameSettings.mode == "online":
		Online.update_me()   # (the lobby sees your new driver and kart)
	_callout.text = "LET'S GO!"
	_callout.visible = true
	UIStyle.pop(_callout, 1.8)
	_stage_karts[_sel].voice.say("win")


## Battle: the game picked ("hockey", "loot", "knockout").
func _arena_rules() -> String:
	return GameSettings.battle_game
