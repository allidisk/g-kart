class_name UnlockPanel
extends Control
## "You unlocked something!": shown over the menus after a race that opened a
## new driver or kart (Unlocks). The kart turns on its plinth with the driver
## celebrating; Enter / A goes on to the next one, then closes.

signal closed

const SPEED_LINES := preload("res://shaders/speed_lines.gdshader")
const CUP_SCALE := 0.55   # (the trophy on the plinth)

var _queue: Array[Dictionary] = []
var _stage: SubViewport
var _spin: Node3D
var _kart: Kart
var _cup: Node3D   # (a new cup: its gold trophy on the plinth)
var _top: Label
var _name: Label
var _sub: Label
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20   # (over the highlighted cards)
	_queue = Unlocks.news()
	Unlocks.mark_shown()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.07, 0.22)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var lines := ColorRect.new()
	var sm := ShaderMaterial.new()
	sm.shader = SPEED_LINES
	lines.material = sm
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(lines)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_stage)
	_build_stage()
	_top = _line(UIStyle.label("", 76, UIStyle.GOLD), 34, 110)
	_name = _line(UIStyle.small_label("", 60, Color.WHITE), -196, 70, true)
	_sub = _line(UIStyle.small_label("", 28, UIStyle.ICE), -116, 40, true)
	var hint := _line(UIStyle.small_label("Enter / A: carry on", 24, Color(1, 1, 1, 0.7)), -60, 36, true)
	hint.name = "Hint"
	_next()


func _line(l: Label, y: float, h: float, bottom := false) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.offset_bottom = y + h
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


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
	var plinth := Node3D.new()
	_stage.add_child(plinth)
	Toon.add(plinth, Toon.tube(2.3, 2.3, 0.16, 48), Toon.mat(Color("8fb4d8"), 3.0, 0.2), Transform3D(Basis(), Vector3(0, -0.08, 0)))
	Toon.add(plinth, Toon.tube(2.42, 2.42, 0.1, 48), Toon.mat(UIStyle.GOLD, 3.0, 0.5), Transform3D(Basis(), Vector3(0, -0.14, 0)))
	_spin = Node3D.new()
	_stage.add_child(_spin)
	var cam := Camera3D.new()
	cam.fov = 34.0
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.9, -6.2), Vector3(0, 0.45, 0), Vector3.UP)
	cam.current = true


func _next() -> void:
	if _queue.is_empty():
		closed.emit()
		queue_free()
		return
	var u: Dictionary = _queue.pop_front()
	if _cup:
		_cup.queue_free()
		_cup = null
	if u.has("cup"):
		_show_cup(str(u.cup))
		return
	var who := str(u.get("driver", GameSettings.driver if GameSettings.driver != "" else Roster.all()[0].id))
	var def := Roster.find(who)
	if _kart:
		_kart.queue_free()
	_kart = Kart.new()
	var build := KartParts.signature(who)
	if u.has("body"):
		build.body = u.body
	_kart.setup(def, build)
	_kart.voice.flat = true
	_spin.add_child(_kart)
	_kart.set_physics_process(false)
	_spin.rotation.y = -0.5
	_kart.scale = Vector3.ONE * 0.3
	create_tween().tween_property(_kart, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_top.text = "NEW DRIVER!" if u.has("driver") else "NEW KART!"
	_name.text = def.display_name if u.has("driver") else str(KartParts.BODIES[u.body].name)
	if not u.has("driver"):
		_sub.text = "Pick it as the body when you build your kart"
	elif u.has("body"):
		_sub.text = "%s joins the grid, and brings the %s" % [def.display_name, KartParts.BODIES[u.body].name]
	else:
		_sub.text = "One of the people who made this game joins the grid!"
	UIStyle.pop(_top, 1.6)
	Sfx.ui("ui_start")
	if u.has("driver"):
		_kart.voice.say("select")
	_t = 0.0


## A cup opened: its gold trophy turns on the plinth.
func _show_cup(id: String) -> void:
	if _kart:
		_kart.queue_free()
		_kart = null
	var info := GrandPrix.cup_info(id)
	_cup = Trophy.make(0, str(info.name), str(info.get("topper", "star")))
	_spin.add_child(_cup)
	_cup.scale = Vector3.ONE * 0.3
	create_tween().tween_property(_cup, "scale", Vector3.ONE * CUP_SCALE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spin.rotation.y = -0.5
	_top.text = "NEW CUP!"
	_name.text = str(info.name)
	_sub.text = "%d new tracks, open in Grand Prix, VS Race and Time Trial" % (info.tracks as Array).size()
	UIStyle.pop(_top, 1.6)
	Sfx.ui("ui_start")
	_t = 0.0

func _process(delta: float) -> void:
	_t += delta
	_spin.rotation.y += delta * 0.7
	if _kart:
		_kart.body.animate(sin(_t * 0.9) * 0.3, 0.0, delta)
		_kart.driver.drive({"steer": sin(_t * 0.9) * 0.3, "throttle": 0.0, "speed_ratio": 0.0, "drifting": false, "drift_dir": 0,
			"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "finished": _t > 0.5, "events": [] as Array[String]}, delta)
	if _t > 0.6 and (Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel")):
		Sfx.ui("ui_ok")
		_next()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _t > 0.6:
		Sfx.ui("ui_ok")
		_next()
