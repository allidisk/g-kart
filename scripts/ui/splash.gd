extends Control
## The studio cards every one of the user's games boots with: the Flintdisk
## mark (white, on black), then "Presented by... G-Block Games" (black, on
## white). Each fades in, holds and fades out; any key, click or button skips
## to the next. Then the main menu. (Cards copied from Project Seedling.)

const MENU := "res://scenes/menu.tscn"
const CARDS := [
	{"tex": "res://ui/splash/logo_mark.png", "bg": Color.BLACK, "trim": true},
	{"tex": "res://ui/splash/presented_by.png", "bg": Color.WHITE, "trim": false},
]
const FADE := 0.6
const HOLD := 1.8
## A press this soon after a card appears doesn't skip it (one press, one card).
const MIN_SHOW := 0.3

var _bg: ColorRect
var _pic: TextureRect
var _tween: Tween
var _card := -1
var _shown_at := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_pic = TextureRect.new()
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(_pic)
	_next()


func _next() -> void:
	if _tween:
		_tween.kill()
	_card += 1
	if _card >= CARDS.size():
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred(MENU)
		return
	var c: Dictionary = CARDS[_card]
	_bg.color = c.bg
	var tex: Texture2D = load(c.tex)
	if c.trim:   # (the mark sits off to one side of its picture: centre what's drawn)
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(tex.get_image().get_used_rect().grow(24))
		tex = at
	_pic.texture = tex
	# The mark fills about half the height; the wordmark is drawn full-screen already.
	var m: float = 0.25 if c.trim else 0.0
	_pic.anchor_top = m
	_pic.anchor_bottom = 1.0 - m
	_pic.anchor_left = m
	_pic.anchor_right = 1.0 - m
	_pic.offset_left = 0.0
	_pic.offset_top = 0.0
	_pic.offset_right = 0.0
	_pic.offset_bottom = 0.0
	_pic.modulate.a = 0.0
	_shown_at = Time.get_ticks_msec() / 1000.0
	_tween = create_tween()
	_tween.tween_property(_pic, "modulate:a", 1.0, FADE)
	_tween.tween_interval(HOLD)
	_tween.tween_property(_pic, "modulate:a", 0.0, FADE)
	_tween.tween_callback(_next)


func _input(e: InputEvent) -> void:
	var press: bool = (e is InputEventKey and e.pressed and not e.echo) \
			or (e is InputEventMouseButton and e.pressed) \
			or (e is InputEventJoypadButton and e.pressed)
	if press and Time.get_ticks_msec() / 1000.0 - _shown_at > MIN_SHOW:
		get_viewport().set_input_as_handled()
		_next()
