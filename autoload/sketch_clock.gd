extends Node
## Drives the hand-drawn "line boil" for characters that use the sketch look
## (Share Dude, from Share Simulator). Every FRAMES_PER_DRAWING frames the
## sketch shaders get a new random variation of their lines and hatching.
## Adapted from Share Simulator's SketchClock.

const FRAMES_PER_DRAWING := 2
const LIGHT_DIRECTION := Vector3(-0.5, 0.8, -0.6)

## Increases by 1 for every new drawing.
var drawing: int = 0
var _frames: int = 0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("sketch_light_dir", LIGHT_DIRECTION.normalized())


func _process(_delta: float) -> void:
	_frames += 1
	if _frames >= FRAMES_PER_DRAWING:
		_frames = 0
		drawing = (drawing + 1) % 1000
		RenderingServer.global_shader_parameter_set("sketch_frame", float(drawing))
