class_name KartPlayerInput
extends Node
## Feeds the parent kart from the player's keyboard / controller.

## How fast the wheel turns toward the stick / key (full lock per second), and
## how fast it comes back to centre. Keys are all-or-nothing, so without this
## a tap snaps the kart round.
const STEER_IN := 5.0
const STEER_OUT := 9.0

## Whose hands: GameInput.ANY (one player), KEYBOARD, or a controller number.
var device := GameInput.ANY
var _was_reset := false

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
		kart.wheelie_held = false
		kart.use_item = false
		kart.aim_back = false
		return
	kart.throttle = GameInput.strength("accelerate", device) - GameInput.strength("brake", device)
	var want := GameInput.strength("steer_right", device) - GameInput.strength("steer_left", device)
	var rate := STEER_OUT if absf(want) < absf(_steer) or want * _steer < 0.0 else STEER_IN
	_steer = move_toward(_steer, want, rate * delta)
	kart.steer = _steer
	kart.steer_want = want
	kart.drift_held = GameInput.pressed("drift", device)
	# (The stick pushed right up, not just leaning up while steering.)
	kart.wheelie_held = GameInput.strength("wheelie", device) > 0.85
	kart.use_item = GameInput.pressed("use_item", device)
	kart.aim_back = GameInput.pressed("look_back", device) or GameInput.pressed("brake", device) \
		or GameInput.strength("aim_back", device) > 0.5
	var reset := GameInput.pressed("reset_kart", device)
	if reset and not _was_reset:
		kart.respawn()
	_was_reset = reset


## Handing the kart over (the CPU takes it round after the finish): it steers
## by its own wheel again.
func _exit_tree() -> void:
	if is_instance_valid(kart):
		kart.steer_want = NAN
