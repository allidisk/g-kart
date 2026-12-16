extends Control
## The Online lobby (Online + SteamService). Before you're in one: host a race
## (a Steam lobby; or, without Steam, on the local network), or join one on
## the local network by address. Friends on Steam join through an invite or
## "Join Game" in the Steam friends list, which brings them straight here.
##
## In the lobby: everyone in it and their drivers, the track (the host picks
## it with Left / Right), Invite friends (the Steam overlay), Change driver
## (back to driver select, then back here), Start the race (host) and Leave.
## Up / Down picks a row, Enter / A chooses, Esc / B leaves. Mouse works too.

const MENU := "res://scenes/menu.tscn"

var _rows: Array = []        # [id, PanelContainer]
var _sel := 0
var _list: VBoxContainer
var _players: VBoxContainer
var _status: Label
var _head: Label
var _preview: VideoStreamPlayer
var _track_name: Label
var _address: LineEdit
var _name_edit: LineEdit
var _shown_track := ""
var _layout := ""            # which set of rows is up ("menu", "busy", "host", "guest")
var _hint: Label
var _timer: Label
var _reveal: Label          # (the drawn engine class, over the video)
var _player_rows := {}       # peer id -> PanelContainer (for the roulette)
var _roulette_t := -1.0      # time since the draw arrived (-1: not drawn yet)
var _roulette_step := -1
var _revealed := false


func _ready() -> void:
	GameSettings.mode = "online"
	SteamService.start()   # (only now: offline play never touches Steam)
	if GameSettings.driver == "":
		GameSettings.driver = Roster.all()[0].id
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("14163a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_head = UIStyle.small_label("Online", 44, Color.WHITE)
	_head.position = Vector2(48, 30)
	add_child(_head)
	_list = VBoxContainer.new()
	_list.position = Vector2(48, 112)
	_list.custom_minimum_size = Vector2(540, 0)
	_list.add_theme_constant_override("separation", 14)
	add_child(_list)
	_status = UIStyle.small_label("", 22, UIStyle.ICE)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(540, 0)
	_status.position = Vector2(48, 720)
	add_child(_status)
	_make_right()
	_timer = UIStyle.num_label("", 56, UIStyle.GOLD)
	_timer.position = Vector2(1430, 22)
	add_child(_timer)
	_reveal = UIStyle.num_label("", 120, UIStyle.GOLD)
	_reveal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reveal.position = Vector2(620, 112)
	_reveal.size = Vector2(932, 420)
	_reveal.visible = false
	add_child(_reveal)
	_hint = UIStyle.small_label("", 24, UIStyle.ICE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(1200, 36)
	_hint.position = Vector2(-600, -56)
	add_child(_hint)
	Online.players_changed.connect(_refresh)
	Online.vote_changed.connect(_refresh)
	Online.connected.connect(_refresh)
	Online.failed.connect(func(why: String) -> void:
		Sfx.ui("ui_error")
		_set_status(why, UIStyle.RED)
		_refresh())
	_refresh()


func _exit_tree() -> void:
	Online.players_changed.disconnect(_refresh)
	Online.vote_changed.disconnect(_refresh)
	Online.connected.disconnect(_refresh)


# --- Layout ----------------------------------------------------------------------------

## Right side: the track's video, its name, and who's in.
func _make_right() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD, 24, 7, Color(0.13, 0.15, 0.36, 0.92)))
	frame.position = Vector2(620, 112)
	frame.custom_minimum_size = Vector2(932, 420)
	frame.clip_contents = true
	add_child(frame)
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	_preview = VideoStreamPlayer.new()
	_preview.expand = true
	_preview.loop = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_preview)
	var box := UIStyle.panel(Color(1, 1, 1, 0.9), 22)
	box.position = Vector2(620, 552)
	box.custom_minimum_size = Vector2(932, 0)
	add_child(box)
	var m := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	box.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	_track_name = UIStyle.small_label("", 30, UIStyle.GOLD)
	v.add_child(_track_name)
	_players = VBoxContainer.new()
	_players.add_theme_constant_override("separation", 2)
	v.add_child(_players)


func _row(id: String, title: String, blurb := "") -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 96 if blurb != "" else 72)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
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
	var name_l := UIStyle.small_label(title, 38, Color.WHITE)
	name_l.name = "Name"
	v.add_child(name_l)
	if blurb != "":
		var b := UIStyle.small_label(blurb, 20, UIStyle.ICE)
		b.name = "Blurb"
		v.add_child(b)
	var i := _rows.size()
	card.mouse_entered.connect(func() -> void:
		if _sel != i:
			_sel = i
			Sfx.ui("ui_move")
			_paint())
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_sel = i
			_choose())
	_list.add_child(card)
	_rows.append([id, card])
	return card


## Rebuild the rows for where we are (only when that changes), then repaint.
## --lobby-return (a test): back in the lobby after a race, print how the rows
## look, then quit.
var _reported := false
func _test_report() -> void:
	if _reported or Online.races_run == 0 or not ("--lobby-return" in OS.get_cmdline_user_args()):
		return
	if _layout == "busy" or _rows.is_empty():
		return
	_reported = true
	await get_tree().process_frame
	var alphas := []
	for r: Array in _rows:
		alphas.append(snappedf((r[1] as Control).modulate.a, 0.01))
	print("LOBBY layout=%s sel=%d alphas=%s" % [_layout, _sel, alphas])
	get_tree().create_timer(1.0).timeout.connect(get_tree().quit)


func _refresh() -> void:
	var want := "menu"
	if Online.is_busy():
		want = "busy"
	elif Online.voting:
		want = "vote"
	elif Online.is_online():
		want = "host" if Online.is_host() else "guest"
	if want != _layout:
		_layout = want
		for r: Array in _rows:
			(r[1] as Control).queue_free()
		_rows.clear()
		_address = null
		_name_edit = null
		_sel = 0
		match want:
			"menu":
				_head.text = "Online"
				if SteamService.available:
					_row("host", "Host a race", "Make a lobby, then invite your Steam friends")
				else:
					_row("host", "Host a race", "Steam isn't running: hosts on your local network")
				var join := _row("join", "Join on this network", "")
				_address = _line_edit("127.0.0.1", "Host's address")
				_address.text_submitted.connect(func(_t: String) -> void:
					_address.release_focus()
					_choose_id("join"))
				(join.get_child(0).get_child(0) as VBoxContainer).add_child(_address)
				join.custom_minimum_size.y = 118
				if not SteamService.available:
					# (Steam gives everyone their Steam name; on the local network, type one.)
					var name_row := _row("name", "Your name", "")
					var ne := _line_edit(Online.my_name, "Your name")
					_name_edit = ne
					ne.max_length = 20
					ne.text_submitted.connect(func(_t: String) -> void:
						ne.release_focus())   # (saved as focus leaves, below)
					ne.focus_exited.connect(func() -> void:
						Online.set_my_name(ne.text)
						ne.text = Online.my_name)
					(name_row.get_child(0).get_child(0) as VBoxContainer).add_child(ne)
					name_row.custom_minimum_size.y = 118
				_row("back", "Back")
				_set_status("To join a friend on Steam: accept their invite, or right-click them in your Steam friends list and pick Join Game." if SteamService.available else "", UIStyle.ICE)
			"busy":
				_head.text = "Online"
				_row("cancel", "Cancel")
				_set_status("Connecting...", UIStyle.ICE)
			"host":
				_head.text = "Your lobby" + ("  (Steam)" if Online.transport == "Steam" else "  (local network)")
				_row("start", "Race", "Everyone votes for a track, then: race!")
				_row("battle", "Battle", "Everyone votes for an arena, then: battle!")
				_row("game", "")
				_row("teams", "")
				_battle_text()
				if Online.transport == "Steam":
					_row("invite", "Invite friends", "Opens the Steam overlay (Shift+Tab)")
				_row("driver", "Change driver")
				_row("leave", "Leave")
				_set_status("", UIStyle.ICE)   # (the rows reach down here)
			"vote":
				var battle := Online.vote_mode == "battle"
				_head.text = "Vote for an arena" if battle else "Vote for a track"
				var can := Online.vote_ids()   # (races: only cups everyone has opened)
				for t: Dictionary in (TrackList.ARENAS if battle else TrackList.TRACKS):
					if can.has(str(t.id)):
						_row("t:" + str(t.id), str(t.name))
				_row("t:" + Online.RANDOM, "Random")
				_set_status(("%s, %s.  " % [_game_name(), BattleRules.teams_text(Online.lobby_teams)] if battle else "")
					+ "Every vote goes into a pool, and one is drawn.", UIStyle.ICE)
				_roulette_t = -1.0
				_roulette_step = -1
				_revealed = false
				_reveal.visible = false
			"guest":
				_head.text = "Lobby"
				_row("driver", "Change driver")
				_row("leave", "Leave")
				_set_status("Waiting for the host to start the race...", UIStyle.ICE)
	_show_track()
	_show_players()
	_paint()


func _paint() -> void:
	_test_report()
	var mine := str(Online.votes.get(Online.local_id(), ""))
	# (the vote cards fade once a track is drawn; only on the vote screen)
	var drawn := _layout == "vote" and not Online.vote_result.is_empty()
	for i in _rows.size():
		var card: PanelContainer = _rows[i][1]
		var id: String = _rows[i][0]
		var on := i == _sel and not drawn
		var voted := _layout == "vote" and id == "t:" + mine
		var rim := UIStyle.GOLD if on else (UIStyle.GREEN if voted else Color(1, 1, 1, 0.55))
		card.add_theme_stylebox_override("panel", UIStyle.panel_box(rim, 22, 7 if on or voted else 4,
			Color(0.22, 0.24, 0.55, 0.95) if on else UIStyle.PANEL))
		var name_l := card.find_child("Name", true, false) as Label
		name_l.add_theme_color_override("font_color", UIStyle.GOLD if on else Color.WHITE)
		card.modulate.a = 0.55 if drawn else 1.0
	var keys := "Up / Down: choose      Enter / A: select      Esc / B: " + ("back" if _layout == "menu" else "leave")
	if _layout == "host" and not _rows.is_empty() and str(_rows[_sel][0]) in ["game", "teams"]:
		keys = "Up / Down: choose      Left / Right: change      Esc / B: leave"
	if _layout == "vote":
		keys = "Esc / B: leave" if drawn else "Up / Down: choose      Enter / A: vote (you can change it)      Esc / B: leave"
	_hint.text = keys
	_show_track()


## The video: the highlighted track while voting, the drawn one once it's
## revealed, else the lobby's.
func _show_track() -> void:
	var id := GameSettings.track
	var random := false
	if _layout == "vote":
		if _revealed:
			id = str(Online.vote_result.track)
		elif not _rows.is_empty():
			var row_id := str(_rows[_sel][0]).trim_prefix("t:")
			if row_id == Online.RANDOM:
				random = true
			else:
				id = row_id
	var battle := _layout == "vote" and Online.vote_mode == "battle"
	if battle and not TrackList.is_arena(id):
		id = str(TrackList.ARENAS[0].id)
	var info := TrackList.info(id)
	# (A battle: the arena and the game; a race: the track's laps.)
	var extra := _game_name() if battle else "%d laps" % int(info.get("laps", 3))
	if _layout == "vote" and not _revealed:
		_track_name.text = ("Random: any arena" if battle else "Random: any track") if random else "%s  -  %s" % [info.name, extra]
	elif _layout == "vote":
		_track_name.text = "%s  -  %s" % [info.name, extra] + ("" if battle else "  -  %dcc" % int(Online.vote_result.cc))
	else:
		_track_name.text = "Online  -  CPUs fill the grid"
	_preview.visible = not random
	if _shown_track == str(info.id):
		return
	_shown_track = str(info.id)
	var path := str(info.get("clip", ""))
	if path != "" and ResourceLoader.exists(path):
		_preview.stream = load(path)
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_preview.play()


## Who's in: their driver, or (voting) what they voted for. The draw's
## roulette lights these up in turn.
func _show_players() -> void:
	for c in _players.get_children():
		c.queue_free()
	_player_rows.clear()
	if not Online.is_online() or Online.players.is_empty():
		var l := UIStyle.small_label("Not in a lobby yet", 24, UIStyle.ICE)
		_players.add_child(l)
		return
	var ids: Array = Online.players.keys()
	ids.sort()
	for pid: int in ids:
		var p: Dictionary = Online.players[pid]
		var def := Roster.find(str(p.driver))
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)
		var you := pid == Online.local_id()
		var n := UIStyle.small_label(str(p.name) + ("  (host)" if pid == 1 else ""), 26, UIStyle.GOLD if you else Color.WHITE)
		n.custom_minimum_size.x = 420
		row.add_child(n)
		var right := def.display_name if def else "?"
		var col: Color = def.kart_paint.lightened(0.35) if def else Color.WHITE
		if _layout == "vote":
			var v := str(Online.votes.get(pid, ""))
			right = "..." if v == "" else ("Random" if v == Online.RANDOM else str(TrackList.info(v).name))
			col = UIStyle.ICE if v == "" else Color.WHITE
		row.add_child(UIStyle.small_label(right, 26, col))
		_players.add_child(panel)
		_player_rows[pid] = panel
	if _layout != "vote":
		var cpus := Roster.GRID - Online.players.size()
		if cpus > 0:
			_players.add_child(UIStyle.small_label("+ %d CPU racers" % cpus, 22, UIStyle.ICE))


func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)


# --- The draw -------------------------------------------------------------------------

## The roulette: a light runs round everyone's votes, slowing down, and stops
## on the one drawn; then the track, and the engine class, are revealed.
func _animate_draw(delta: float) -> void:
	if Online.vote_result.is_empty():
		_roulette_t = -1.0
		return
	if _roulette_t < 0.0:
		_roulette_t = 0.0
		_paint()
	_roulette_t += delta
	var ids: Array = Online.players.keys()
	ids.sort()
	var n := ids.size()
	if n == 0:
		return
	var w := maxi(ids.find(int(Online.vote_result.pick)), 0)
	var total := n * 4 + w   # (ends on the winner)
	var k := mini(int(total * sqrt(minf(_roulette_t / Online.ROULETTE_TIME, 1.0))), total)
	if k != _roulette_step:
		_roulette_step = k
		Sfx.ui("roulette_done" if k == total else "roulette")
		for i in n:
			var pr: PanelContainer = _player_rows.get(ids[i])
			if pr:
				var lit := i == k % n
				pr.add_theme_stylebox_override("panel", UIStyle.panel_box(UIStyle.GOLD, 12, 3, Color(0.22, 0.24, 0.55, 0.95)) if lit else StyleBoxEmpty.new())
	if k == total and not _revealed:
		_revealed = true
		var info := TrackList.info(str(Online.vote_result.track))
		var v := str(Online.vote_result.votes.get(Online.vote_result.pick, ""))
		_head.text = ("Random: " if v == Online.RANDOM else "") + str(info.name)
		UIStyle.pop(_head, 1.3)
		_set_status("Get ready...", UIStyle.GOLD)
		_show_track()
		_reveal.text = _game_name() if Online.vote_mode == "battle" else "%dcc" % int(Online.vote_result.cc)
		_reveal.visible = true
		UIStyle.pop(_reveal, 1.8)


# --- Input -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_timer.visible = _layout == "vote" and Online.vote_result.is_empty()
	if _timer.visible:
		_timer.text = str(ceili(Online.vote_left))
	if _layout == "vote":
		_animate_draw(delta)
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return   # (typing an address)
	if _rows.is_empty():
		return
	if Input.is_action_just_pressed("ui_cancel"):
		_choose_id("back" if _layout == "menu" else ("cancel" if _layout == "busy" else "leave"))
		return
	if _layout == "vote" and not Online.vote_result.is_empty():
		return   # (drawn: just watch)
	if Input.is_action_just_pressed("ui_down"):
		_sel = posmod(_sel + 1, _rows.size())
		Sfx.ui("ui_move")
		_paint()
	elif Input.is_action_just_pressed("ui_up"):
		_sel = posmod(_sel - 1, _rows.size())
		Sfx.ui("ui_move")
		_paint()
	elif Input.is_action_just_pressed("ui_accept"):
		_choose()
	elif _layout == "host" and (Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right")):
		_change_battle(1 if Input.is_action_just_pressed("ui_right") else -1)


func _choose() -> void:
	_choose_id(str(_rows[_sel][0]))


func _choose_id(id: String) -> void:
	if id.begins_with("t:"):
		if Online.vote_result.is_empty():
			Sfx.ui("ui_ok")
			Online.cast_vote(id.trim_prefix("t:"))
			UIStyle.pop(_rows[_sel][1] as Control, 1.08)
		return
	match id:
		"host":
			Sfx.ui("ui_ok")
			_set_status("", UIStyle.ICE)
			Online.host()
		"join":
			Sfx.ui("ui_ok")
			_set_status("", UIStyle.ICE)
			Online.join_lan(_address.text.strip_edges() if _address else "127.0.0.1")
		"name":
			if _name_edit:
				_name_edit.grab_focus()
				_name_edit.select_all()
			return
		"invite":
			Sfx.ui("ui_ok")
			SteamService.invite_friends()
		"driver":
			Sfx.ui("ui_ok")
			get_tree().change_scene_to_file(MENU)   # (driver select; confirming a kart comes back here)
			return
		"start":
			Sfx.ui("ui_start")
			Online.start_vote("race")
			return
		"battle":
			Sfx.ui("ui_start")
			Online.start_vote("battle")
			return
		"game", "teams":
			_change_battle(1)
			return
		"cancel", "leave":
			Sfx.ui("ui_back")
			Online.leave()
			GameSettings.mode = "online"
		"back":
			Sfx.ui("ui_back")
			Online.exit_online()
			GameSettings.mode = "vs"
			get_tree().change_scene_to_file(MENU)
			return
	_refresh()


## Host: Left / Right on the Game or Teams row (Enter steps it on too).
func _change_battle(step: int) -> void:
	var id := str(_rows[_sel][0])
	if id == "game":
		var ids: Array[String] = []
		for g: Dictionary in TrackList.GAMES:
			ids.append(str(g.id))
		Online.lobby_game = ids[posmod(ids.find(Online.lobby_game) + step, ids.size())]
		Online.lobby_teams = BattleRules.fix_teams(Online.lobby_game, Online.lobby_teams)
	elif id == "teams":
		var opts := BattleRules.team_options(Online.lobby_game)
		Online.lobby_teams = opts[posmod(opts.find(Online.lobby_teams) + step, opts.size())]
	else:
		return
	Sfx.ui("ui_move")
	_battle_text()
	UIStyle.pop(_rows[_sel][1] as Control, 1.05)


## The Game and Teams rows' titles.
func _battle_text() -> void:
	Online.lobby_teams = BattleRules.fix_teams(Online.lobby_game, Online.lobby_teams)
	for r: Array in _rows:
		var name_l := (r[1] as Control).find_child("Name", true, false) as Label
		if r[0] == "game":
			name_l.text = "Game:  < %s >" % _game_name()
		elif r[0] == "teams":
			name_l.text = "Teams:  < %s >" % BattleRules.teams_text(Online.lobby_teams)


func _game_name() -> String:
	return str(TrackList.game_info(Online.lobby_game).name)


func _line_edit(text: String, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.add_theme_font_override("font", UIStyle.small_font())
	e.add_theme_font_size_override("font_size", 22)
	e.custom_minimum_size = Vector2(300, 0)
	return e
