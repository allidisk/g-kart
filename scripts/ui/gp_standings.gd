extends Control
## Grand Prix standings, between races: everyone's cup points. Rows start in
## the order before this race, then each driver's points for the race count
## up and the rows slide into the new order. Enter goes on to the next race
## (or, after the last one, the trophy ceremony); Esc quits the cup.
## A test run (--autopilot) moves on by itself.

const SPEED_LINES := preload("res://shaders/speed_lines.gdshader")
const ROW_H := 50.0
const ROW_W := 900.0
## Seconds before the points start counting, and how long they take.
const HOLD := 0.9
const COUNT := 1.1

var _rows := {}      # id -> row Control
var _totals := {}    # id -> its total Label
var _t := 0.0
var _new_order: Array = []
var _old_order: Array = []
var _counted := false
var _hint: Label
var _leaving := false
var _auto := OS.get_cmdline_user_args().has("--autopilot")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UIStyle.NAVY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var lines := ColorRect.new()
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = SPEED_LINES
	lines.material = m
	lines.modulate.a = 0.5
	add_child(lines)

	var cup := GrandPrix.cup_info()
	var logo := UIStyle.logo_label("G-Kart", 92, UIStyle.GOLD)
	logo.position = Vector2(48, 14)
	add_child(logo)
	var head := UIStyle.small_label(str(cup.name), 50, Color.WHITE)
	head.set_anchors_preset(Control.PRESET_CENTER_TOP)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.size = Vector2(1000, 60)
	head.position = Vector2(-500, 26)
	add_child(head)
	var sub := UIStyle.num_label("STANDINGS AFTER RACE %d OF %d" % [GrandPrix.race_i + 1, GrandPrix.race_count()], 28, UIStyle.ICE)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1000, 36)
	sub.position = Vector2(-500, 88)
	add_child(sub)

	# The board.
	var board := PanelContainer.new()
	var sb := UIStyle.panel_box(UIStyle.GOLD, 26, 6)
	sb.set_content_margin_all(18)
	board.add_theme_stylebox_override("panel", sb)
	board.set_anchors_preset(Control.PRESET_CENTER_TOP)
	board.size = Vector2(ROW_W + 36, ROW_H * 12 + 36)
	board.position = Vector2(-(ROW_W + 36) * 0.5, 138)
	add_child(board)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(ROW_W, ROW_H * 12)
	board.add_child(holder)

	_old_order = GrandPrix.table(true).map(func(e: Array) -> String: return str(e[0]))
	_new_order = GrandPrix.table().map(func(e: Array) -> String: return str(e[0]))
	for i in _old_order.size():
		var id: String = _old_order[i]
		var row := _row(id, i)
		row.position = Vector2(0, i * ROW_H)
		holder.add_child(row)
		_rows[id] = row
		row.modulate.a = 0.0
		var tw := row.create_tween()
		tw.tween_interval(0.04 * i)
		tw.tween_property(row, "modulate:a", 1.0, 0.25)

	var next := "Enter / A: trophy ceremony" if GrandPrix.is_last() else "Enter / A: next race - %s" % TrackList.info(str(cup.tracks[GrandPrix.race_i + 1])).name
	_hint = UIStyle.small_label(next + "      Esc / B: quit the cup", 26, UIStyle.ICE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(1200, 40)
	_hint.position = Vector2(-600, -58)
	_hint.modulate.a = 0.0
	add_child(_hint)


## One driver's row: place, portrait, name, points this race, cup total.
func _row(id: String, place: int) -> Control:
	var def := Roster.find(id)
	var mine := (id == GrandPrix.player or GameSettings.party_index(id) >= 0)
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(ROW_W, ROW_H - 4)
	row.size = row.custom_minimum_size
	var fill := Color(1, 0.82, 0.25, 0.22) if mine else Color(1, 1, 1, 0.06)
	var sb := UIStyle.panel_box(UIStyle.GOLD if mine else Color(0, 0, 0, 0), 10, 3 if mine else 0, fill)
	sb.shadow_size = 0
	sb.content_margin_left = 12
	sb.content_margin_right = 18
	row.add_theme_stylebox_override("panel", sb)
	row.z_index = 1 if mine else 0
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var parts := UIStyle.place_parts(place)
	var pl := UIStyle.num_label("".join(parts), 28, UIStyle.place_color(place))
	pl.name = "Place"
	pl.custom_minimum_size.x = 90
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(pl)
	var pic := TextureRect.new()
	pic.texture = UIStyle.portrait(id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(40, 40)
	h.add_child(pic)
	var name_l := UIStyle.small_label((GameSettings.party_tag(id) + def.display_name) if def else id, 27, UIStyle.GOLD if mine else Color.WHITE)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_l)
	var race_place := int(GrandPrix.placed.get(id, 99))
	var gain := UIStyle.num_label("%s  +%d" % ["".join(UIStyle.place_parts(race_place)).to_lower(), int(GrandPrix.gained.get(id, 0))], 24, UIStyle.GREEN)
	gain.custom_minimum_size.x = 150
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(gain)
	var total := UIStyle.num_label(str(int(GrandPrix.before.get(id, 0))), 32, Color.WHITE)
	total.custom_minimum_size.x = 90
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(total)
	_totals[id] = total
	return row


func _process(delta: float) -> void:
	_t += delta
	# Count the race's points onto each total, then slide into the new order.
	var k := clampf((_t - HOLD) / COUNT, 0.0, 1.0)
	if k > 0.0 and not _counted:
		for id: String in _totals:
			var a := int(GrandPrix.before.get(id, 0))
			var b := int(GrandPrix.points.get(id, 0))
			(_totals[id] as Label).text = str(roundi(lerpf(a, b, k)))
		if Engine.get_process_frames() % 4 == 0:
			Sfx.ui("roulette", -4.0)
		if k >= 1.0:
			_counted = true
			Sfx.ui("roulette_done")
			for i in _new_order.size():
				var id: String = _new_order[i]
				var pl := (_rows[id] as Control).find_child("Place", true, false) as Label
				pl.text = "".join(UIStyle.place_parts(i))
				pl.add_theme_color_override("font_color", UIStyle.place_color(i))
				var tw := (_rows[id] as Control).create_tween()
				tw.tween_property(_rows[id], "position:y", i * ROW_H, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			var hint_in := _hint.create_tween()
			hint_in.tween_interval(0.5)
			hint_in.tween_property(_hint, "modulate:a", 1.0, 0.3)
	if not _counted or _leaving:
		return
	if Input.is_action_just_pressed("ui_accept") or (_auto and _t > HOLD + COUNT + 2.5):
		_leaving = true
		Sfx.ui("ui_ok")
		if GrandPrix.is_last():
			get_tree().change_scene_to_file("res://scenes/gp_podium.tscn")
		else:
			GrandPrix.advance()
			get_tree().change_scene_to_file("res://scenes/race.tscn")
	elif Input.is_action_just_pressed("ui_cancel"):
		_leaving = true
		Sfx.ui("ui_back")
		GrandPrix.finish()
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
