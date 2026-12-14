class_name BattleHUD
extends Control
## Battle's HUD (on top of RaceHUD, which keeps the item slot, drift pips and
## call-outs): the clock and the scores top left, the game's own line
## (your hearts in Knockout, who has the loot in Hot Loot), and the final
## board once the buzzer goes. Teams: a row per team, in team order.
## Free-for-all: the top four live, plus your row if you're not in them.

const FFA_ROWS := 4

var race: Race
## Whose scores are marked as "you", and which part to show (see RaceHUD.role).
var me: Kart
var role := ""
var _clock: Label
var _rows: Array[Control] = []
var _swatches: Array[Panel] = []
var _names: Array[Label] = []
var _scores: Array[Label] = []
var _row_side: Array[int] = []    # which side each row shows now
var _shown := {}                  # side -> score text shown
var _extra: Label
var _hearts: Control
var _results: Control
var _results_shown := false
var _ended := 0.0
var _board: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if me == null:
		me = race.player
	var r := race.rules
	var p := UIStyle.panel(Color(1, 1, 1, 0.9), 20)
	p.position = Vector2(24, 20)
	var psb := p.get_theme_stylebox("panel") as StyleBoxFlat
	psb.content_margin_left = 16
	psb.content_margin_right = 18
	psb.content_margin_top = 6
	psb.content_margin_bottom = 10
	add_child(p)
	_board = p
	p.visible = role != "board"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	_clock = UIStyle.num_label("3:00", 52, UIStyle.GOLD)
	v.add_child(_clock)
	var n := r.sides if r.teams > 0 else mini(r.sides, FFA_ROWS + 1)
	for i in n:
		var row := PanelContainer.new()
		v.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(swatch)
		var name_l := UIStyle.small_label("", 24, Color.WHITE)
		name_l.custom_minimum_size.x = 170
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.clip_text = true
		h.add_child(name_l)
		var s := UIStyle.num_label("0", 32)
		s.custom_minimum_size.x = 56
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(s)
		_rows.append(row)
		_swatches.append(swatch)
		_names.append(name_l)
		_scores.append(s)
		_row_side.append(-1)
	# The game's own line under the scores.
	_extra = UIStyle.small_label("", 24, UIStyle.GOLD)
	_extra.visible = false
	v.add_child(_extra)
	if r is Knockout:
		_hearts = HeartRow.new()
		_hearts.custom_minimum_size = Vector2(170, 46)
		v.add_child(_hearts)
	_build_results()
	_fill_rows()


## Which side each row shows, and its look (your side has a gold rim).
func _fill_rows() -> void:
	var r := race.rules
	var sides: Array[int] = []
	if r.teams > 0:
		for s in r.sides:
			sides.append(s)
	else:
		var order := r.team_order()
		var mine := r.team(me)
		for i in mini(FFA_ROWS, order.size()):
			sides.append(order[i])
		if mine >= 0 and not mine in sides and _rows.size() > sides.size():
			sides.append(mine)
	var mine_side := r.team(me)
	for i in _rows.size():
		var on := i < sides.size()
		_rows[i].visible = on
		if not on:
			continue
		var s := sides[i]
		var score_t := r.fmt(r.score[s])
		if _row_side[i] == s and str(_shown.get(i, "")) == score_t:
			continue
		var changed := _row_side[i] == s and str(_shown.get(i, "")) != score_t
		_row_side[i] = s
		_shown[i] = score_t
		var ours := s == mine_side
		var sb := UIStyle.panel_box(UIStyle.GOLD if ours else Color(0, 0, 0, 0), 10, 3 if ours else 0, Color(1, 1, 1, 0.07))
		sb.shadow_size = 0
		sb.content_margin_left = 8
		sb.content_margin_right = 10
		_rows[i].add_theme_stylebox_override("panel", sb)
		var ss := StyleBoxFlat.new()
		ss.bg_color = r.side_colors[s]
		ss.set_corner_radius_all(6)
		ss.border_color = Color.WHITE
		ss.set_border_width_all(2)
		_swatches[i].add_theme_stylebox_override("panel", ss)
		_names[i].text = r.side_names[s] + (" (you)" if ours and r.teams > 0 else "")
		_names[i].add_theme_color_override("font_color", UIStyle.GOLD if ours else Color.WHITE)
		_scores[i].text = score_t
		if changed:
			UIStyle.pop(_scores[i], 1.8)


func _process(delta: float) -> void:
	var r := race.rules
	if r == null:
		return
	if r.overtime:
		_clock.text = "OT"
		_clock.add_theme_color_override("font_color", UIStyle.RED)
	else:
		var s := ceili(r.time_left)
		_clock.text = "%d:%02d" % [floori(s / 60.0), s % 60]
		_clock.add_theme_color_override("font_color", UIStyle.RED if r.time_left <= 10.0 else UIStyle.GOLD)
	_fill_rows()
	if r is HotLoot:
		var h := (r as HotLoot).holder
		_extra.visible = true
		if h == null:
			_extra.text = "%s is loose!" % (r as HotLoot).prize.capitalize()
			_extra.add_theme_color_override("font_color", UIStyle.GOLD)
		elif h == me:
			_extra.text = "You have %s!" % (r as HotLoot).prize
			_extra.add_theme_color_override("font_color", UIStyle.GREEN)
		else:
			_extra.text = "%s has %s" % [r.name_of(h), (r as HotLoot).prize]
			_extra.add_theme_color_override("font_color", r.side_colors[r.team(h)].lightened(0.45))
	elif r is Knockout:
		var ko := r as Knockout
		(_hearts as HeartRow).full = int(ko.hearts.get(me, 0)) if not ko._out.has(me) else 0
		_hearts.queue_redraw()
	if race.state == "finished":
		_ended += delta
		if _ended > 2.4 and not _results_shown and role != "view":
			_results_shown = true
			_fill_results()
			_results.visible = true
			create_tween().tween_property(_board, "modulate:a", 0.0, 0.3)
			_results.modulate.a = 0.0
			create_tween().tween_property(_results, "modulate:a", 1.0, 0.35)


func _build_results() -> void:
	_results = Control.new()
	_results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.visible = false
	add_child(_results)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.add_child(dim)


## The final board: the winner, then every side by score with its drivers
## and their own points.
func _fill_results() -> void:
	var r := race.rules
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.add_child(center)
	var p := UIStyle.panel(UIStyle.GOLD, 26)
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(6)
	sb.set_content_margin_all(18 if r.teams > 0 else 12)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if r.teams > 0 else 2)
	p.add_child(v)
	var head := UIStyle.logo_label(r.win_text(), 64 if r.teams > 0 else 54, UIStyle.GOLD if r.winner < 0 else _readable(r.side_colors[r.winner]))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var sub := UIStyle.small_label("%s  -  %s  -  %s" % [r.title(), BattleRules.teams_text(r.teams, race.karts.size()), r.unit()], 22, UIStyle.ICE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var order := r.team_order()
	var small := r.teams <= 0
	var our_sides: Array = race.players.map(func(k: Kart) -> int: return r.team(k))
	for i in order.size():
		var t: int = order[i]
		var row := PanelContainer.new()
		var rsb := UIStyle.panel_box((_player_color(race.players[our_sides.find(t)]) if small else UIStyle.GOLD) if t in our_sides else Color(0, 0, 0, 0), 10, 3 if t in our_sides else 0, Color(1, 1, 1, 0.07))
		rsb.shadow_size = 0
		rsb.content_margin_left = 10
		rsb.content_margin_right = 14
		rsb.content_margin_top = 0 if small else 2
		rsb.content_margin_bottom = 0 if small else 2
		row.add_theme_stylebox_override("panel", rsb)
		v.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		row.add_child(hb)
		var place := UIStyle.num_label("".join(UIStyle.place_parts(i)), 24 if small else 30, UIStyle.place_color(i))
		place.custom_minimum_size.x = 70
		place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(place)
		if r.teams > 0:
			var name_l := UIStyle.small_label(r.side_names[t], 30, _readable(r.side_colors[t]))
			name_l.custom_minimum_size.x = 130
			name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hb.add_child(name_l)
		var score := UIStyle.num_label(r.fmt(r.score[t]), 26 if small else 34)
		score.custom_minimum_size.x = 60
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(score)
		for k in r.members(t):
			var def: CharacterDef = k.get_meta("def")
			var pic := TextureRect.new()
			pic.texture = UIStyle.portrait(def.id)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(32, 32) if small else Vector2(40, 40)
			hb.add_child(pic)
			var pts := float(r.points.get(k, 0.0))
			var kl := UIStyle.small_label("%s%s" % [r.name_of(k), ("  %s" % r.fmt(pts)) if pts > 0.0 and r.teams > 0 else ""], 20 if small else 22,
				_player_color(k) if race.is_local(k) else (_readable(r.side_colors[t]) if small else Color.WHITE))
			kl.custom_minimum_size.x = 150
			kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hb.add_child(kl)
	var hint := UIStyle.small_label("Enter / A: play again      Esc / B: menu", 24, UIStyle.ICE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)


## Split screen: each player's own colour; otherwise gold for "you".
func _player_color(k: Kart) -> Color:
	return GameSettings.PARTY_COLORS[race.players.find(k)] if race.split else UIStyle.GOLD


## A side's colour as text on the dark board (black and dark blue would vanish).
static func _readable(c: Color) -> Color:
	return c.lightened(clampf(0.8 - c.get_luminance() * 1.2, 0.0, 0.6))


## Your hearts in Knockout (red = left, grey = lost).
class HeartRow extends Control:
	var full := Knockout.HEARTS

	func _draw() -> void:
		var pts := Knockout.heart_points(32)
		for h in Knockout.HEARTS:
			var poly := PackedVector2Array()
			for q in pts:
				poly.append(Vector2(24 + h * 50, 24) + Vector2(q.x, -q.y) * 40.0)
			var col := Color("ff3b5c") if h < full else Color(0.3, 0.3, 0.36, 0.7)
			draw_colored_polygon(poly, col)
			poly.append(poly[0])
			draw_polyline(poly, Color.WHITE, 3.0, true)
