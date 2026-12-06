class_name KartPlayerInput
extends Node
## Feeds the parent kart from the player's keyboard / controller.

## How fast the wheel turns toward the stick / key (full lock per second), and
## how fast it comes back to centre. Keys are all-or-nothing, so without this
## a tap snaps the kart round.
const STEER_IN := 5.0
const STEER_OUT := 9.0

var _steer := 0.0

@onready var kart: Kart = get_parent()


func _physics_process(delta: float) -> void:
	kart.throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	var want := Input.get_axis("steer_left", "steer_right")
	var rate := STEER_OUT if absf(want) < absf(_steer) or want * _steer < 0.0 else STEER_IN
	_steer = move_toward(_steer, want, rate * delta)
	kart.steer = _steer
	kart.drift_held = Input.is_action_pressed("drift")
	kart.use_item = Input.is_action_pressed("use_item")
	if Input.is_action_just_pressed("reset_kart"):
		kart.respawn()
