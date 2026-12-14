class_name SplitScreen
extends CanvasLayer
## Local multiplayer, 2 to 8 players: the window cut into one view per player.
## Every view is a SubViewport looking into the race's one world, with its own
## chase camera, HUD and item effects; the main window itself draws no 3D.
##
##   2: one above the other    3-4: 2 x 2    5-6: 3 x 2    7-8: 3 x 3
##
## Cells left over hold a shared map and the running order.

const GAP := 4.0
## The frame rate limit with 5 to 8 players (the menus and smaller games have none).
const BIG_PARTY_FPS := 30
## Each HUD is laid out for at least this much room, then shrunk to its view.
const HUD_ROOM := Vector2(1400, 720)

## The views' cameras (empty outside split screen: see camera_for).
static var cams: Array[Camera3D] = []

var race: Race
var views: Array[SubViewport] = []
var huds: Array[RaceHUD] = []
var _pics: Array[TextureRect] = []
var _frames: Array[Panel] = []
var _tags: Array[Label] = []
var _spare: PanelContainer
var _order: HBoxContainer
var _order_pics := {}
var _clock: Label


## Columns and rows for n players.
static func grid(n: int) -> Vector2i:
	if n <= 1:
		return Vector2i(1, 1)
	if n == 2:
		return Vector2i(1, 2)
	if n <= 4:
		return Vector2i(2, 2)
	if n <= 6:
		return Vector2i(3, 2)
	return Vector2i(3, 3)


## The camera something should turn to face: the nearest view's (in an
## ordinary race, the one camera).
static func camera_for(n: Node3D) -> Camera3D:
	var best: Camera3D = null
	var bd := INF
	for c in cams:
		if is_instance_valid(c) and c.is_inside_tree():
			var d := c.global_position.distance_squared_to(n.global_position)
			if d < bd:
				bd = d
				best = c
	return best if best else n.get_viewport().get_camera_3d()


## The render layer kart k's model is on (9 to 20), so one view can hide it.
static func kart_layer(k: Kart) -> int:
	return int(k.get_meta("view_layer", 1))


## Makes a material vanish within `m` metres of whichever camera is drawing it.
static func fade_near(mat: StandardMaterial3D, m: float) -> void:
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	mat.distance_fade_min_distance = m - 0.5
	mat.distance_fade_max_distance = m + 0.5


func _ready() -> void:
	layer = 1
	var back := ColorRect.new()
	back.color = UIStyle.NAVY
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	get_tree().root.disable_3d = true
	# More than four views: a steady 30 frames a second rather than a wobbly 40.
	if race.players.size() > 4 and race.args_get("fpslog") == "":
		Engine.max_fps = BIG_PARTY_FPS
	cams.clear()
	for i in race.karts.size():
		var k := race.karts[i]
		k.set_meta("view_layer", 9 + mini(i, 11))
		for n in k.visual.find_children("*", "VisualInstance3D", true, false):
			(n as VisualInstance3D).layers = 1 << (kart_layer(k) - 1)
	_lighten()
	for i in race.players.size():
		_make_view(i)
	_make_spare()
	get_tree().root.size_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	Engine.max_fps = 0
	cams.clear()
	get_tree().root.disable_3d = false


## The cheap savings: the sun's shadows are drawn again for every view (four
## times over, for detail near and far), so with more views they get simpler.
func _lighten() -> void:
	var n := race.players.size()
	var test := race.args_get("splitshadow")   # (test: 4, 2, 1 or 0 passes)
	var passes := int(test) if test != "" else (2 if n <= 2 else 1)
	for l: DirectionalLight3D in race.find_children("*", "DirectionalLight3D", true, false):
		match passes:
			0:
				l.shadow_enabled = false
			1:
				l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				l.directional_shadow_max_distance = minf(l.directional_shadow_max_distance, 45.0)
			2:
				l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				l.directional_shadow_max_distance = minf(l.directional_shadow_max_distance, 80.0)

func _make_view(i: int) -> void:
	var n := race.players.size()
	var vp := SubViewport.new()
	vp.name = "View%d" % (i + 1)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.audio_listener_enable_3d = true
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	# More views, lighter ones.
	vp.msaa_3d = get_tree().root.msaa_3d if n <= 4 else Viewport.MSAA_DISABLED
	vp.mesh_lod_threshold = 1.0 if n <= 2 else (2.0 if n <= 4 else 4.0)
	if race.args_get("splitscale") != "":   # (test: 3D drawn at that fraction of the size)
		vp.scaling_3d_scale = float(race.args_get("splitscale"))
	vp.positional_shadow_atlas_size = 2048 if n <= 2 else 1024
	add_child(vp)
	views.append(vp)
	var cam := ChaseCamera.new()
	cam.target = race.players[i]
	cam.device = race.devices[i]
	cam.per_view = true
	if n == 2:   # (very wide views: a narrower angle, or the kart looks tiny)
		cam.base_fov = 52.0
	vp.add_child(cam)
	cam.current = true
	cams.append(cam)
	var fx := ItemFx.new()
	fx.items = race.items
	fx.kart = race.players[i]
	vp.add_child(fx)
	var hud := RaceHUD.new()
	hud.race = race
	hud.me = race.players[i]
	hud.role = "view"
	hud.show_map = grid(n).x * grid(n).y == n   # (no spare cell: each view has its own)
	vp.add_child(hud)
	huds.append(hud)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	_pics.append(pic)
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = GameSettings.PARTY_COLORS[i]
	sb.set_border_width_all(4)
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_frames.append(frame)
	var tag := UIStyle.num_label("P%d" % (i + 1), 26, GameSettings.PARTY_COLORS[i])
	add_child(tag)
	_tags.append(tag)


## The leftover cells: a map with every player on it and the running order
## (Battle: the clock and the scores).
func _make_spare() -> void:
	var n := race.players.size()
	var g := grid(n)
	if g.x * g.y == n:
		return
	_spare = PanelContainer.new()
	var sb := UIStyle.panel_box(UIStyle.GOLD, 0, 0, UIStyle.NAVY)
	sb.set_content_margin_all(14)
	_spare.add_theme_stylebox_override("panel", sb)
	add_child(_spare)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	_spare.add_child(v)
	_clock = UIStyle.num_label("", 44 if n <= 4 else 34, UIStyle.GOLD)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_clock)
	if not race.battle:
		var map := Minimap.new()
		map.race = race
		map.shared = true
		map.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(map)
	_order = HBoxContainer.new()
	_order.alignment = BoxContainer.ALIGNMENT_CENTER
	_order.add_theme_constant_override("separation", 2)
	v.add_child(_order)
	for k in race.karts:
		var def: CharacterDef = k.get_meta("def")
		var cell := PanelContainer.new()
		var i := race.players.find(k)
		var csb := UIStyle.panel_box(GameSettings.PARTY_COLORS[i] if i >= 0 else Color(1, 1, 1, 0.15), 8, 3 if i >= 0 else 1, Color(1, 1, 1, 0.06))
		csb.shadow_size = 0
		csb.set_content_margin_all(2)
		cell.add_theme_stylebox_override("panel", csb)
		var pic := TextureRect.new()
		pic.texture = UIStyle.portrait(def.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(34, 34)
		cell.add_child(pic)
		_order.add_child(cell)
		_order_pics[k] = cell


func _layout() -> void:
	var root := get_tree().root
	var area := root.get_visible_rect().size
	var px := Vector2(root.size) / area   # (window pixels per menu unit: views are drawn sharp)
	var n := views.size()
	var g := grid(n)
	var cell := (area - Vector2(g.x - 1, g.y - 1) * GAP) / Vector2(g)
	for i in n:
		var at := Vector2(i % g.x, floori(i / float(g.x))) * (cell + Vector2(GAP, GAP))
		_pics[i].position = at
		_pics[i].size = cell
		_frames[i].position = at
		_frames[i].size = cell
		_tags[i].position = at + Vector2(12, cell.y - 44)
		var vp := views[i]
		vp.size = Vector2i((cell * px).round()).max(Vector2i(16, 16))
		# The HUD's own coordinates: at least HUD_ROOM, in the view's shape.
		var s := minf(minf(cell.x / HUD_ROOM.x, cell.y / HUD_ROOM.y), 1.0)
		vp.size_2d_override = Vector2i((cell / s).round())
		vp.size_2d_override_stretch = true
	if _spare:
		var first := n % g.x
		_spare.position = Vector2(first * (cell.x + GAP), (g.y - 1) * (cell.y + GAP))
		_spare.size = Vector2(area.x - _spare.position.x, cell.y)


func _process(_delta: float) -> void:
	if _spare == null:
		return
	var order := race.standings()
	for i in order.size():
		_order.move_child(_order_pics[order[i]], i)
	if race.battle:
		var r := race.rules
		if r:
			var s := ceili(r.time_left)
			_clock.text = ("OVERTIME" if r.overtime else "%d:%02d" % [floori(s / 60.0), s % 60]) + "\n" + r.score_text()
	else:
		_clock.text = UIStyle.time_text(race.race_time)
