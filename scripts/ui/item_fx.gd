class_name ItemFx
extends CanvasLayer
## Full-screen item effects for the player, drawn under the HUD:
## Sonar Pulse's sonar vision, Slow-Mo Replay's replay look, and the beat
## pips while a Beat Boost ticks.

const SONAR := preload("res://shaders/sonar_vision.gdshader")
const SLOWMO := preload("res://shaders/slowmo_replay.gdshader")

var items: ItemSystem
## Whose effects (null = the one player).
var kart: Kart
var _sonar: ColorRect
var _slowmo: ColorRect
var _beats: BeatPips
var _sonar_a := 0.0
var _slowmo_a := 0.0
var _sonar_swapped := false


func _ready() -> void:
	layer = 4
	_slowmo = _screen_rect(SLOWMO)
	_sonar = _screen_rect(SONAR)
	_beats = BeatPips.new()
	_beats.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_beats.position = Vector2(-90, 182)
	_beats.size = Vector2(180, 44)
	add_child(_beats)


func _screen_rect(shader: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	r.material = m
	r.visible = false
	add_child(r)
	return r


func _process(delta: float) -> void:
	var k := kart if kart else items.race.player
	if k == null:
		return
	_sonar_a = move_toward(_sonar_a, 1.0 if k.blind_time > 0.25 else 0.0, delta * 3.0)
	_slowmo_a = move_toward(_slowmo_a, 1.0 if k.slowmo_time > 0.15 else 0.0, delta * 4.0)
	_sonar.visible = _sonar_a > 0.0
	# Easter egg: scenery that looks different to sonar (the Heist museum's
	# artifacts become plain boxes) swaps while the effect is mostly in.
	var sonar_on := _sonar_a > 0.5
	# (Split screen shares one world: it would change for everyone, so no swap.)
	if sonar_on != _sonar_swapped and not items.race.split:
		_sonar_swapped = sonar_on
		get_tree().call_group("sonar_swap", "set_sonar", sonar_on)
	_slowmo.visible = _slowmo_a > 0.0
	(_sonar.material as ShaderMaterial).set_shader_parameter("amount", _sonar_a)
	(_slowmo.material as ShaderMaterial).set_shader_parameter("amount", _slowmo_a)
	_beats.beat = items.beat_of(k)
	_beats.queue_redraw()


## Three paper circles (Hop's black line on white). A shrinking ring shows
## when the next beat lands; hits fill in, misses go grey.
class BeatPips extends Control:
	var beat: ItemSystem.BeatBoost

	func _draw() -> void:
		if beat == null or not is_instance_valid(beat):
			return
		var ink := Color("161616")
		for i in 3:
			var c := Vector2(30 + i * 60, 22)
			var res: int = beat.results[i]
			var fill := Color("fbf8ef")
			if res == 1:
				fill = Color("ffd23a")
			elif res == -1:
				fill = Color(0.6, 0.6, 0.62, 0.8)
			draw_circle(c, 16.0, Color.WHITE)          # paper border
			draw_circle(c, 13.0, ink)
			draw_circle(c, 10.5, fill)
			if res == 0:
				var until := i * ItemSystem.BEAT_GAP - beat.t
				if until > -ItemSystem.BEAT_WINDOW and until < ItemSystem.BEAT_GAP:
					var rr := 12.0 + maxf(until, 0.0) / ItemSystem.BEAT_GAP * 26.0
					draw_arc(c, rr, 0.0, TAU, 40, Color.WHITE, 6.0, true)
					draw_arc(c, rr, 0.0, TAU, 40, ink, 3.0, true)
