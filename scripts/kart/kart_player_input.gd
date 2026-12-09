class_name KartPlayerInput
extends Node
## Feeds the parent kart from the player's keyboard / controller.

## How fast the wheel turns toward the stick / key (full lock per second), and
## how fast it comes back to centre. Keys are all-or-nothing, so without this
## a tap snaps the kart round.
const STEER_IN := 5.0
const STEER_OUT := 9.0

var _steer := 0.0
## Online pause menu open: the race carries on, but your hands are off the
## wheel (the menu takes the buttons). Set by PauseMenu.
static var locked := false

@onready var kart: Kart = get_parent()


func _physics_process(delta: float) -> void:
	if locked:
		kart.throttle = 0.0
		_steer = move_toward(_steer, 0.0, STEER_OUT * delta)
		kart.steer = _steer
		kart.steer_want = 0.0
		kart.drift_held = false
		kart.use_item = false
		kart.aim_back = false
		return
	kart.throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	var want := Input.get_axis("steer_left", "steer_right")
	var rate := STEER_OUT if absf(want) < absf(_steer) or want * _steer < 0.0 else STEER_IN
	_steer = move_toward(_steer, want, rate * delta)
	kart.steer = _steer
	kart.steer_want = want
	kart.drift_held = Input.is_action_pressed("drift")
	kart.use_item = Input.is_action_pressed("use_item")
	kart.aim_back = Input.is_action_pressed("look_back") or Input.is_action_pressed("brake") 		or Input.get_action_raw_strength("aim_back") > 0.6
	if Input.is_action_just_pressed("reset_kart"):
		kart.respawn()


## Handing the kart over (the CPU takes it round after the finish): it steers
## by its own wheel again.
func _exit_tree() -> void:
	if is_instance_valid(kart):
		kart.steer_want = NAN
