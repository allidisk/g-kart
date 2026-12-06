extends Node
## Drives the hand-drawn "line boil" for characters that use the sketch look
## (Share Dude, from Share Simulator), and when they get re-posed. Share
## Simulator runs at 30 FPS and holds each "drawing" for 2 frames, so it
## animates at 15 drawings a second. This keeps that rate in real time,
## whatever g-kart's frame rate is (counting frames would make him smooth on
## a fast monitor). Adapted from Share Simulator's SketchClock.

## Share Simulator's frame rate and frames per drawing.
const GAME_FPS := 30.0
const FRAMES_PER_DRAWING := 2
const DRAWING_TIME := FRAMES_PER_DRAWING / GAME_FPS
const LIGHT_DIRECTION := Vector3(-0.5, 0.8, -0.6)

## Increases by 1 for every new drawing.
var drawing: int = 0
var _time := 0.0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("sketch_light_dir", LIGHT_DIRECTION.normalized())


func _process(delta: float) -> void:
	_time += delta
	if _time >= DRAWING_TIME:
		_time = fmod(_time, DRAWING_TIME)
		drawing = (drawing + 1) % 1000
		RenderingServer.global_shader_parameter_set("sketch_frame", float(drawing))
