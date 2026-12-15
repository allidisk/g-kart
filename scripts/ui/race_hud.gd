class_name RaceHUD
extends CanvasLayer
## Everything on screen during a race. Bingit's hand-drawn marker font is kept
## for the call-outs, the logo font for your place and the results header;
## Fredoka does numbers and Nunito names and small text. On screen:
## - lap counter and race clock (top left)
## - your place, big, coloured gold/silver/bronze (top right)
## - live standings with driver portraits, sliding as places change (left)
## - a minimap of the rink with every kart on it (bottom right)
## - a drift-charge meter that fills through the mini-turbo tiers (bottom)
## - countdown, GO!, lap and FINAL LAP call-outs, FINISH!
## - the results board, topped with the G-Kart logo.
## Reads the race every frame; owns no race logic.

const ROW_H := 44.0
const ROW_W := 230.0
const MAP_SIZE := Vector2(330, 190)

var race: Race
## Whose HUD (null = the one player).
var me: Kart
## "" = everything (one player). Split screen: "view" = one player's own HUD,
## without the results; "board" = only the shared results, over all the views.
var role := ""
## Split screen: this view needs its own map (no spare cell for a shared one).
var show_map := true

var _root: Control
var _lap_num: Label
var _lap_total: Label
var _clock: Label
var _lap_box: Control
var _place_num: Label
var _place_suffix: Label
var _place_box: Control
var _rows := {}            # Kart -> row Control
var _row_place := {}       # Kart -> place label
var _standings: Control
var _map: Control
var _drift: Control
var _drift_pips: Array[Panel] = []
var _drift_label: Label
var _callout: Label
var _sub_callout: Label
var _results: Control
var _results_box: VBoxContainer
var _results_count := -1
var _item_box: Control
var _item_icon: TextureRect
var _item_name: Label
## Incoming-item warning: under the item slot, red-rimmed, with the icon of
## what's coming; it pulses and beeps faster as it closes in.
var _warn: Control
var _warn_icon: TextureRect
var _warn_t := 0.0
var _warn_beep := 0.0
var _items_sys: ItemSystem
## The second (reserve) item: a smaller slot tucked under the main one's left corner.
var _item2_box: Control
var _item2_icon: TextureRect
var _item2_cycle_t := 0.0
var _item2_cycle_i := 0
var _last_item2 := ""
var _last_roll2 := false
var _item_cycle_t := 0.0
var _item_cycle_i := 0
var _last_item := ""
var _last_roll := false

var _splits: VBoxContainer   # Time Trial: lap times so far, and the record
var _splits_n := -1

var _last_place := -1
var _last_lap := -1
var _last_count := -1
var _final_shown := false
var _finish_shown := false
var _go_shown := false
var _wait_shown := false   # (online: waiting for everyone to load)
var _callout_t := 0.0


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	if me == null:
		me = race.player
	if role == "board":
		_build_results()
		if race.battle:
			_add_battle_hud()
		return
	_build_lap_box()
	_build_place()
	_build_standings()
	_build_map()
	_build_drift()
	_build_item_slot()
	_build_warning()
	_build_callouts()
	_build_results()
	if race.time_trial:
		_setup_trial()
	if race.battle:
		# Kart Hockey: no laps, places or map; the scoreboard and clock instead.
		for c: Control in [_lap_box, _place_box, _standings, _map.get_parent() as Control]:
			c.visible = false
		_add_battle_hud()
	if role == "view":
		_fit_view()


func _add_battle_hud() -> void:
	var b := BattleHUD.new()
	b.race = race
	b.me = me
	b.role = role
	_root.add_child(b)


## A split-screen view is small: no list of all twelve racers, and the map
## only when there is no shared one.
func _fit_view() -> void:
	_standings.visible = false
	_drift.position.y += 10.0
	var map_box := _map.get_parent() as Control
	map_box.visible = map_box.visible and show_map
	if race.players.size() > 4:   # (tiny views: the clock and item name would be unreadable)
		_clock.visible = false
		_item_name.visible = false
		_map.modulate.a = 0.9


## This player is done (split screen: the others may still be racing).
func _done() -> bool:
	return race.state == "finished" or (role == "view" and me.finished)


# --- Building ----------------------------------------------------------------------

func _build_lap_box() -> void:
	var p := UIStyle.panel(Color(1, 1, 1, 0.9), 20)
	p.position = Vector2(24, 20)
	var psb := p.get_theme_stylebox("panel") as StyleBoxFlat
	psb.content_margin_left = 16
	psb.content_margin_right = 18
	psb.content_margin_top = 4
	psb.content_margin_bottom = 8
	_root.add_child(p)
	_lap_box = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var lap := UIStyle.small_label("LAP", 26, UIStyle.ICE)
	lap.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(lap)
	_lap_num = UIStyle.num_label("1", 56)
	row.add_child(_lap_num)
	_lap_total = UIStyle.num_label("/3", 32, UIStyle.ICE)
	_lap_total.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_lap_total)
	_clock = UIStyle.num_label("0:00.00", 30, UIStyle.GOLD)
	v.add_child(_clock)


## The held item: a rounded slot top-centre. While the roulette spins it
## flicks through item icons, slowing down, then lands on yours.
func _build_item_slot() -> void:
	var p := UIStyle.panel(Color(1, 1, 1, 0.9), 26)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.custom_minimum_size = Vector2(124, 124)
	p.position = Vector2(-62, 18)
	p.pivot_offset = Vector2(62, 62)
	_root.add_child(p)
	_item_box = p
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_item_icon.custom_minimum_size = Vector2(96, 96)
	p.add_child(_item_icon)
	# The reserve slot (hidden while empty). Inside the main slot, so it
	# fades and hides along with it.
	var p2 := UIStyle.panel(Color(1, 1, 1, 0.9), 18)
	p2.custom_minimum_size = Vector2(76, 76)
	p2.size = Vector2(76, 76)
	p2.position = Vector2(-88, 50)   # (just off the main slot's lower-left)
	p2.pivot_offset = Vector2(38, 38)
	p2.visible = false
	var holder := Control.new()   # (the main slot lays out its children; this one doesn't)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	holder.add_child(p2)
	_item2_box = p2
	_item2_icon = TextureRect.new()
	_item2_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item2_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item2_icon.custom_minimum_size = Vector2(56, 56)
	p2.add_child(_item2_icon)
	_item_name = UIStyle.small_label("", 22)
	_item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_name.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_item_name.position = Vector2(-150, 150)
	_item_name.size = Vector2(300, 30)
	_root.add_child(_item_name)


func _build_warning() -> void:
	var p := UIStyle.panel(UIStyle.RED, 20)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.custom_minimum_size = Vector2(150, 84)
	p.position = Vector2(-75, 192)
	p.pivot_offset = Vector2(75, 42)
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(p)
	_warn = p
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	var bang := UIStyle.num_label("!", 56, UIStyle.RED)
	row.add_child(bang)
	_warn_icon = TextureRect.new()
	_warn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_warn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_warn_icon.custom_minimum_size = Vector2(64, 64)
	row.add_child(_warn_icon)
	var bang2 := UIStyle.num_label("!", 56, UIStyle.RED)
	row.add_child(bang2)


func _update_warning(delta: float) -> void:
	if _items_sys == null:
		_items_sys = get_tree().get_first_node_in_group("item_system") as ItemSystem
	var threat := []
	if _items_sys and not _done() and not me.finished:
		threat = _items_sys.incoming(me)
	if threat.is_empty():
		_warn.visible = false
		_warn_beep = 0.0
		return
	var d: float = threat[1]
	if not _warn.visible or str(_warn.get_meta("id", "")) != str(threat[0]):
		_set_icon(_warn_icon, str(threat[0]))
		_warn.set_meta("id", threat[0])
		_warn.visible = true
		UIStyle.pop(_warn, 1.3)
	# Pulse, and beep faster the closer it gets.
	var close := clampf(1.0 - d / 60.0, 0.0, 1.0)
	_warn_t += delta * lerpf(5.0, 16.0, close)
	_warn.modulate.a = 0.75 + 0.25 * sin(_warn_t)
	_warn_beep -= delta
	if _warn_beep <= 0.0:
		_warn_beep = lerpf(0.5, 0.14, close)
		Sfx.ui("roulette_done", -6.0, 1.5)


func _update_item(delta: float) -> void:
	_update_warning(delta)
	var k := me
	var rolling := k.item_roll > 0.0
	if rolling:
		_item_cycle_t -= delta
		if _item_cycle_t <= 0.0:
			# Quick at first, slowing as it lands.
			_item_cycle_t = lerpf(0.18, 0.05, k.item_roll / ItemSystem.ROULETTE)
			var ids := ItemInfo.ready_ids()
			_item_cycle_i = (_item_cycle_i + 1) % ids.size()
			_set_item_icon(str(ids[_item_cycle_i]))
		_item_name.text = ""
	elif k.item != _last_item or _last_roll:
		_set_item_icon(k.item)
		_item_name.text = ItemInfo.display_name(k.item) if k.item != "" else ""
		if k.item != "" and _last_roll:
			UIStyle.pop(_item_box, 1.3)
	_last_item = k.item
	_last_roll = rolling
	# The reserve slot.
	var rolling2 := k.item2_roll > 0.0
	_item2_box.visible = k.item2 != ""
	if rolling2:
		_item2_cycle_t -= delta
		if _item2_cycle_t <= 0.0:
			_item2_cycle_t = lerpf(0.18, 0.05, k.item2_roll / ItemSystem.ROULETTE)
			var ids2 := ItemInfo.ready_ids()
			_item2_cycle_i = (_item2_cycle_i + 3) % ids2.size()
			_set_icon(_item2_icon, str(ids2[_item2_cycle_i]))
	elif k.item2 != _last_item2 or _last_roll2:
		_set_icon(_item2_icon, k.item2)
		if k.item2 != "" and _last_roll2:
			UIStyle.pop(_item2_box, 1.25)
	_last_item2 = k.item2
	_last_roll2 = rolling2


func _set_item_icon(id: String) -> void:
	_set_icon(_item_icon, id)


func _set_icon(r: TextureRect, id: String) -> void:
	var tex := ItemInfo.icon(id) if id != "" else null
	r.texture = tex
	# Pixel-art icons (Bingit, Share Sim, Tingot) stay crisp; drawn ones stay smooth.
	var pixel := tex != null and tex.get_width() <= 64
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR


func _build_place() -> void:
	_place_box = Control.new()
	_place_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place_box.position = Vector2(-360, 6)
	_place_box.size = Vector2(336, 150)   # room for two digits ("10th")
	_place_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_place_box)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 2)
	_place_box.add_child(h)
	_place_num = UIStyle.logo_label("1", 140, UIStyle.GOLD)
	h.add_child(_place_num)
	_place_suffix = UIStyle.logo_label("st", 60, UIStyle.GOLD)
	_place_suffix.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_place_suffix.custom_minimum_size.y = 90
	_place_suffix.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	h.add_child(_place_suffix)


func _build_standings() -> void:
	_standings = Control.new()
	_standings.position = Vector2(24, 150)
	_standings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_standings)
	for k in race.karts:
		var def: CharacterDef = k.get_meta("def")
		var mine := k == me
		var row := PanelContainer.new()
		var sb := UIStyle.panel_box(UIStyle.GOLD if mine else Color(def.kart_paint, 0.95), 14, 4 if mine else 3)
		sb.content_margin_left = 6
		sb.content_margin_right = 12
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		sb.shadow_size = 3
		row.add_theme_stylebox_override("panel", sb)
		row.custom_minimum_size = Vector2(ROW_W + (24.0 if mine else 0.0), ROW_H - 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		row.add_child(h)
		var num := UIStyle.num_label("1", 22, UIStyle.GOLD if mine else Color.WHITE)
		num.custom_minimum_size.x = 32
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(num)
		var pic := TextureRect.new()
		pic.texture = UIStyle.portrait(def.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(ROW_H - 4, ROW_H - 4)
		h.add_child(pic)
		var shown := race.player_name(k)   # (online: people show as their username)
		if shown.length() > 14:
			shown = shown.substr(0, 13) + "."
		var name_l := UIStyle.small_label(shown if shown != "" else def.display_name, 21, UIStyle.GOLD if mine else Color.WHITE)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(name_l)
		_standings.add_child(row)
		_rows[k] = row
		_row_place[k] = num
	_layout_standings(true)


func _build_map() -> void:
	var p := UIStyle.panel(Color(1, 1, 1, 0.9), 20)
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.position = Vector2(-MAP_SIZE.x - 40, -MAP_SIZE.y - 40)
	_root.add_child(p)
	var m := Minimap.new()
	m.race = race
	m.me = me
	m.custom_minimum_size = MAP_SIZE
	p.add_child(m)
	_map = m


func _build_drift() -> void:
	_drift = Control.new()
	_drift.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_drift.position = Vector2(-150, -118)
	_drift.size = Vector2(300, 90)
	_drift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drift.modulate.a = 0.0
	_root.add_child(_drift)
	_drift_label = UIStyle.num_label("DRIFT", 28, UIStyle.ICE)
	_drift_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift_label.size = Vector2(300, 40)
	_drift.add_child(_drift_label)
	for i in 3:
		var pip := Panel.new()
		pip.add_theme_stylebox_override("panel", UIStyle.panel_box(Color.WHITE, 10, 4, Color(0.09, 0.1, 0.27, 0.7)))
		pip.position = Vector2(12 + i * 96, 44)
		pip.size = Vector2(84, 30)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := ColorRect.new()
		fill.name = "Fill"
		fill.position = Vector2(5, 5)
		fill.size = Vector2(0, 20)
		fill.color = Kart.TIER_COLORS[i + 1]
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_child(fill)
		_drift.add_child(pip)
		_drift_pips.append(pip)


func _build_callouts() -> void:
	_callout = UIStyle.label("", 190, UIStyle.GOLD)
	_callout.set_anchors_preset(Control.PRESET_CENTER)
	_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_callout.size = Vector2(1200, 240)
	_callout.position = Vector2(-600, -260)
	_root.add_child(_callout)
	_sub_callout = UIStyle.num_label("", 48, Color.WHITE)
	_sub_callout.set_anchors_preset(Control.PRESET_CENTER)
	_sub_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_callout.size = Vector2(1200, 80)
	_sub_callout.position = Vector2(-600, -40)
	_root.add_child(_sub_callout)


func _build_results() -> void:
	_results = Control.new()
	_results.set_anchors_preset(Control.PRESET_FULL_RECT)
	_results.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.visible = false
	_root.add_child(_results)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.add_child(center)
	var p := UIStyle.panel(UIStyle.GOLD, 26)
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(6)
	sb.set_content_margin_all(22)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	center.add_child(p)
	_results_box = VBoxContainer.new()
	_results_box.add_theme_constant_override("separation", 4)
	p.add_child(_results_box)


# --- Every frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	if race == null or me == null:
		return
	if role == "board":
		if not race.battle:
			_update_results(race.standings(), race.state == "finished")
		return
	if race.battle:
		_update_drift(delta)
		_update_item(delta)
		_update_battle_callouts(delta)
		if race.state == "finished":
			for c: Control in [_drift, _item_box, _item_name]:
				c.modulate.a = move_toward(c.modulate.a, 0.0, delta * 3.0)
		return
	var order := race.standings()
	var place := order.find(me)
	var d: Dictionary = race.info[me]
	var lap: int = clampi(int(d.lap), 1, race.laps)
	var finished := _done()

	# Lap and clock.
	if lap != _last_lap:
		_lap_num.text = str(lap)
		_lap_total.text = "/%d" % race.laps
		if _last_lap > 0 and not finished:
			UIStyle.pop(_lap_num, 1.8)
			if lap < race.laps:
				_show_callout("LAP %d" % lap, Color.WHITE, 110, 1.2, _last_lap_text())
		_last_lap = lap
	_clock.text = UIStyle.time_text(race.race_time if not finished else float(d.finish))

	# Place.
	if place != _last_place:
		var parts := UIStyle.place_parts(place)
		_place_num.text = parts[0]
		_place_suffix.text = parts[1].to_lower()
		var col := UIStyle.place_color(place)
		_place_num.add_theme_color_override("font_color", col)
		_place_suffix.add_theme_color_override("font_color", col)
		if _last_place >= 0:
			UIStyle.pop(_place_box, 1.35 if place < _last_place else 0.8)
		_last_place = place

	# Standings slide into order.
	if _standings.visible:
		for i in order.size():
			var k: Kart = order[i]
			(_row_place[k] as Label).text = str(i + 1)
		_layout_standings(false, order)

	if race.time_trial and race.lap_times.size() != _splits_n:
		_fill_splits()
	_update_drift(delta)
	_update_item(delta)
	_update_callouts(delta, finished)
	if role == "":
		_update_results(order, finished)
	elif finished:
		for c: Control in [_drift, _item_box, _item_name]:
			c.modulate.a = move_toward(c.modulate.a, 0.0, delta * 3.0)


func _layout_standings(snap: bool, order: Array = []) -> void:
	if order.is_empty():
		order = race.karts
	for i in order.size():
		var row: Control = _rows[order[i]]
		var target := Vector2(0, i * ROW_H)
		if snap:
			row.position = target
		else:
			row.position = row.position.lerp(target, minf(get_process_delta_time() * 10.0, 1.0))
		row.z_index = 1 if order[i] == me else 0


func _update_drift(delta: float) -> void:
	var k := me
	var want := 1.0 if k.drifting and not _done() else 0.0
	_drift.modulate.a = move_toward(_drift.modulate.a, want, delta * (6.0 if want > 0.0 else 3.0))
	if not k.drifting:
		return
	# (A bike's drift stops at tier 2: its third pip isn't there.)
	_drift_pips[2].visible = k.bike == ""
	for i in 3:
		var lo: float = Kart.TIER_CHARGE[i]
		var hi: float = Kart.TIER_CHARGE[i + 1]
		var f := clampf((k.drift_charge - lo) / (hi - lo), 0.0, 1.0)
		var fill := _drift_pips[i].get_node("Fill") as ColorRect
		fill.size.x = 74.0 * f
	var tier := k.drift_tier
	_drift_label.text = ["DRIFT", "MINI-TURBO!", "SUPER TURBO!", "ULTRA TURBO!"][tier]
	_drift_label.add_theme_color_override("font_color", UIStyle.ICE if tier == 0 else Kart.TIER_COLORS[tier])


func _show_callout(text: String, color: Color, size: int, seconds: float, sub := "") -> void:
	if role == "board":   # (a call-out for everyone: each view shows it)
		for h in race.screens.huds:
			h._show_callout(text, color, size, seconds, sub)
		return
	_callout.text = text
	_callout.add_theme_color_override("font_color", color)
	_callout.add_theme_font_size_override("font_size", size)
	_callout.modulate.a = 1.0
	UIStyle.pop(_callout, 2.0)
	_sub_callout.text = sub
	_sub_callout.modulate.a = 1.0 if sub != "" else 0.0
	_callout_t = seconds


func _update_callouts(delta: float, finished: bool) -> void:
	if race.waiting:
		if not _wait_shown:
			_wait_shown = true
			_show_callout("GET READY", UIStyle.ICE, 130, 999.0, "Waiting for everyone...")
		return
	if race.state == "countdown":
		var left := race.countdown_left()
		var n := ceili(left)
		if n != _last_count and n > 0 and n <= 3:
			_last_count = n
			_show_callout(str(n), [UIStyle.GREEN, UIStyle.GOLD, UIStyle.RED][n - 1], 220, 0.9)
	elif not _go_shown:
		_go_shown = true
		_show_callout("GO!", UIStyle.GREEN, 240, 1.0, {"great": "GREAT START!", "good": "GOOD START", "early": "TOO EARLY!"}.get(race.start_results.get(me, ""), ""))
	if not finished and not _final_shown and int(race.info[me].lap) == race.laps and race.laps > 1:
		_final_shown = true
		_show_callout("FINAL LAP!", UIStyle.GOLD, 140, 2.0)
	if finished and not _finish_shown:
		_finish_shown = true
		var place := race.standings().find(me)
		_show_callout("FINISH!", UIStyle.GOLD, 180, 2.2, UIStyle.time_text(float(race.info[me].finish)) if race.time_trial else "%s PLACE" % "".join(UIStyle.place_parts(place)))
	_callout_t -= delta
	if _callout_t <= 0.0:
		_callout.modulate.a = move_toward(_callout.modulate.a, 0.0, delta * 4.0)
		_sub_callout.modulate.a = _callout.modulate.a


## Battle: the 3-2-1-GO countdown (goals and the end call out from KartHockey).
func _update_battle_callouts(delta: float) -> void:
	if race.waiting:
		return
	if race.state == "countdown":
		var n := ceili(race.countdown_left())
		if n != _last_count and n > 0 and n <= 3:
			_last_count = n
			_show_callout(str(n), [UIStyle.GREEN, UIStyle.GOLD, UIStyle.RED][n - 1], 220, 0.9)
	elif not _go_shown:
		_go_shown = true
		_show_callout("GO!", UIStyle.GREEN, 240, 1.0, {"great": "GREAT START!", "good": "GOOD START", "early": "TOO EARLY!"}.get(race.start_results.get(me, ""), ""))
	_callout_t -= delta
	if _callout_t <= 0.0:
		_callout.modulate.a = move_toward(_callout.modulate.a, 0.0, delta * 4.0)
		_sub_callout.modulate.a = _callout.modulate.a


func _update_results(order: Array[Kart], finished: bool) -> void:
	if not finished:
		return
	var since: float = race.race_time - race.done_at
	var show := since >= 2.2
	if show and not _results.visible:
		_results.visible = true
		_results.modulate.a = 0.0
		create_tween().tween_property(_results, "modulate:a", 1.0, 0.35)
		for c: Control in ([_standings, _drift, _place_box, _lap_box, _map.get_parent() as Control, _item_box, _item_name] if role == "" else []):
			create_tween().tween_property(c, "modulate:a", 0.0, 0.3)
		if _splits:
			create_tween().tween_property(_splits.get_parent(), "modulate:a", 0.0, 0.3)
	if show and _results_count != race.finish_count():
		var first := _results_count < 0
		_results_count = race.finish_count()
		if race.time_trial:
			_fill_trial_results()
		else:
			_fill_results(order, first)


## Results board: logo, then a row per driver (place, portrait, name,
## time). Rebuilt as CPUs finish so their times fill in; rows slide in the
## first time.
func _fill_results(order: Array[Kart], animate: bool) -> void:
	for c in _results_box.get_children():
		c.queue_free()
	var logo := UIStyle.logo_label("G-Kart", 96)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(logo)
	var title := UIStyle.num_label("RESULTS", 34, UIStyle.ICE)
	if race.grand_prix:
		title.text = "%s  -  RACE %d OF %d" % [str(GrandPrix.cup_info().name).to_upper(), GrandPrix.race_i + 1, GrandPrix.race_count()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(title)
	if not race.unlocked.is_empty():
		var won := UIStyle.small_label("Unlocked:  %s!" % Unlocks.text_of(race.unlocked), 28, UIStyle.GOLD)
		won.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_results_box.add_child(won)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	_results_box.add_child(spacer)
	for i in order.size():
		var k := order[i]
		var row := _result_row(i, k)
		_results_box.add_child(row)
		if animate:
			row.modulate.a = 0.0
			var tw := row.create_tween()
			tw.tween_interval(0.05 * i)
			tw.tween_property(row, "modulate:a", 1.0, 0.25)
	var hint := UIStyle.small_label("Enter / A: race again    Esc / B: %s" % ("menu" if race.split else "change driver"), 24, UIStyle.ICE)
	if race.grand_prix:
		hint.text = "Enter / A: cup standings    Esc / B: quit the cup"
	elif race.online:
		hint.text = ("Enter / A: back to the lobby" if Online.is_host() else "Waiting for the host...") + "    Esc / B: leave"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(hint)
	var pulse := hint.create_tween().set_loops()
	pulse.tween_property(hint, "modulate:a", 0.45, 0.7)
	pulse.tween_property(hint, "modulate:a", 1.0, 0.7)


func _result_row(i: int, k: Kart) -> Control:
	var def: CharacterDef = k.get_meta("def")
	var mine := race.is_local(k)
	var rim: Color = GameSettings.PARTY_COLORS[race.players.find(k)] if mine and race.split else UIStyle.GOLD
	var row := PanelContainer.new()
	var fill := Color(rim, 0.22) if mine else (Color(1, 1, 1, 0.06) if i % 2 == 0 else Color(0, 0, 0, 0))
	var sb := UIStyle.panel_box(rim if mine else Color(0, 0, 0, 0), 10, 3 if mine else 0, fill)
	sb.shadow_size = 0
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var parts := UIStyle.place_parts(i)
	var place := UIStyle.num_label("".join(parts), 28, UIStyle.place_color(i))
	place.custom_minimum_size.x = 100
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(place)
	var pic := TextureRect.new()
	pic.texture = UIStyle.portrait(def.id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(40, 40)
	h.add_child(pic)
	var who := race.player_name(k)
	var name_l := UIStyle.small_label(who if who != "" else def.display_name, 27, rim if mine else Color.WHITE)
	name_l.custom_minimum_size.x = 270
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_l)
	var f: float = race.info[k].finish
	var t := UIStyle.num_label(UIStyle.time_text(f), 28, Color.WHITE if f >= 0.0 else Color(1, 1, 1, 0.4))
	t.custom_minimum_size.x = 140
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	if race.grand_prix:
		var pts := UIStyle.num_label("+%d" % (GrandPrix.POINTS[i] if i < GrandPrix.POINTS.size() else 0), 28, UIStyle.GREEN)
		pts.custom_minimum_size.x = 70
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(pts)
	return row


# --- Time Trial ----------------------------------------------------------------------

## Just you on track: no place, standings or item slot. A splits panel
## (lap times so far, and the record to beat) sits under the lap counter.
func _setup_trial() -> void:
	for c: Control in [_place_box, _standings, _item_box, _item_name]:
		c.visible = false
	var p := UIStyle.panel(Color(1, 1, 1, 0.9), 18)
	p.position = Vector2(24, 150)
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	_root.add_child(p)
	_splits = VBoxContainer.new()
	_splits.add_theme_constant_override("separation", 0)
	p.add_child(_splits)
	_fill_splits()


func _fill_splits() -> void:
	_splits_n = race.lap_times.size()
	for c in _splits.get_children():
		c.queue_free()
	var best := race.best_lap()
	for i in race.lap_times.size():
		var t := race.lap_times[i]
		_splits.add_child(_split_row("Lap %d" % (i + 1), t, UIStyle.GOLD if t == best and race.lap_times.size() > 1 else Color.WHITE))
	var rec: float = race.record.get("total", -1.0)
	if rec > 0.0:
		_splits.add_child(_split_row("Record", rec, UIStyle.ICE))
	(_splits.get_parent() as Control).visible = _splits.get_child_count() > 0
	if _splits_n > 0:
		UIStyle.pop(_splits.get_child(_splits_n - 1) as Control, 1.3)


func _split_row(what: String, t: float, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := UIStyle.small_label(what, 22, UIStyle.ICE)
	l.custom_minimum_size.x = 82
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	h.add_child(UIStyle.num_label(UIStyle.time_text(t), 26, color))
	return h


## The lap just finished, for under the "LAP n" call-out.
func _last_lap_text() -> String:
	if not race.time_trial or race.lap_times.is_empty():
		return ""
	return UIStyle.time_text(race.lap_times[-1])


## Time Trial results: your laps (best one marked), the total, and whether
## it's a new record.
func _fill_trial_results() -> void:
	for c in _results_box.get_children():
		c.queue_free()
	var def: CharacterDef = me.get_meta("def")
	var logo := UIStyle.logo_label("G-Kart", 96)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(logo)
	var title := UIStyle.num_label("TIME TRIAL", 34, UIStyle.ICE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(title)
	var who := HBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 12)
	var pic := TextureRect.new()
	pic.texture = UIStyle.portrait(def.id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(56, 56)
	who.add_child(pic)
	var name_l := UIStyle.small_label(def.display_name, 34, UIStyle.GOLD)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	who.add_child(name_l)
	_results_box.add_child(who)
	var best := race.best_lap()
	for i in race.lap_times.size():
		var t := race.lap_times[i]
		var is_best := t == best and race.lap_times.size() > 1
		_results_box.add_child(_trial_row("Lap %d" % (i + 1), UIStyle.time_text(t), 28, UIStyle.GOLD if is_best else Color.WHITE, "best lap" if is_best else ""))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.25)
	line.custom_minimum_size = Vector2(0, 3)
	_results_box.add_child(line)
	var total := float(race.info[me].finish)
	_results_box.add_child(_trial_row("Total", UIStyle.time_text(total), 44, UIStyle.GOLD, ""))
	if race.new_records.has("total"):
		var nr := UIStyle.label("NEW RECORD!", 64, UIStyle.GOLD)
		nr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_results_box.add_child(nr)
		UIStyle.pop(nr, 1.8)
	else:
		var rec: float = race.record.get("total", -1.0)
		var by := Roster.find(str(race.record.get("total_by", "")))
		var rl := UIStyle.small_label("Record  %s%s" % [UIStyle.time_text(rec), ("  (%s)" % by.display_name) if by else ""], 26, UIStyle.ICE)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_results_box.add_child(rl)
		if race.new_records.has("lap"):
			var bl := UIStyle.small_label("New best lap!", 28, UIStyle.GOLD)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_results_box.add_child(bl)
	var hint := UIStyle.small_label("Enter / A: try again    Esc / B: menu", 24, UIStyle.ICE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(hint)
	var pulse := hint.create_tween().set_loops()
	pulse.tween_property(hint, "modulate:a", 0.45, 0.7)
	pulse.tween_property(hint, "modulate:a", 1.0, 0.7)


func _trial_row(what: String, time: String, size: int, color: Color, tag: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := UIStyle.small_label(what, roundi(size * 0.85), Color.WHITE)
	l.custom_minimum_size.x = 140
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	var t := UIStyle.num_label(time, size, color)
	t.custom_minimum_size.x = 220
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	var g := UIStyle.small_label(tag, 22, UIStyle.GOLD)
	g.custom_minimum_size.x = 110
	g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(g)
	return h
