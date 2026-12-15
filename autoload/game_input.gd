extends Node
## Sets up the input actions in code so every control works on keyboard and
## controller from the first run.
##
## Keyboard: W/Up accelerate, S/Down brake/reverse, A/D or Left/Right steer,
##           Space or Shift hop/drift, F or Alt wheelie (bikes), E or Ctrl use item, Q look back, F1 swap driver, R reset kart,
##           Esc or P pause.
## Controller: A / RT accelerate, B / LT brake, left stick or D-pad steer,
##             RB hop/drift, stick up or D-pad up wheelie (bikes), LB use item, X or Y look back, Back reset kart, Start pause.
##             Menus: A confirm, B back, D-pad or left stick to move.

const DEADZONE := 0.2
## Controller bindings use device -1 ("any controller"): a new InputEvent is
## device 0, which only matches the first pad, and with Steam running, Steam
## Input adds its own virtual pad, so yours may not be pad 0.

const KEYS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"drift": [KEY_SPACE, KEY_SHIFT],
	"wheelie": [KEY_F, KEY_ALT],
	"use_item": [KEY_E, KEY_CTRL],
	"look_back": [KEY_Q],
	"aim_back": [],   # (the stick pulled down: see AXES)
	"swap_driver": [KEY_F1],
	"reset_kart": [KEY_R],
	"pause": [KEY_ESCAPE, KEY_P],
}

const BUTTONS := {
	"accelerate": [JOY_BUTTON_A],
	"brake": [JOY_BUTTON_B],
	"steer_left": [JOY_BUTTON_DPAD_LEFT],
	"steer_right": [JOY_BUTTON_DPAD_RIGHT],
	"drift": [JOY_BUTTON_RIGHT_SHOULDER],
	"wheelie": [JOY_BUTTON_DPAD_UP],
	"use_item": [JOY_BUTTON_LEFT_SHOULDER],
	"look_back": [JOY_BUTTON_X, JOY_BUTTON_Y],
	"reset_kart": [JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
}

## Menus move with the ui_* actions only (A on a controller is also "accelerate",
## so menus mustn't treat accelerate as "up"). WASD join the arrow keys there.
const MENU_KEYS := {"ui_up": KEY_W, "ui_down": KEY_S, "ui_left": KEY_A, "ui_right": KEY_D}
## Godot's own ui_accept / ui_cancel have no controller buttons: A confirms, B goes back.
const MENU_BUTTONS := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}

## action -> [axis, direction]
const AXES := {
	"steer_left": [JOY_AXIS_LEFT_X, -1.0],
	"steer_right": [JOY_AXIS_LEFT_X, 1.0],
	"accelerate": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"aim_back": [JOY_AXIS_LEFT_Y, 1.0],
	"wheelie": [JOY_AXIS_LEFT_Y, -1.0],   # (pushed right up: see KartPlayerInput)
}


func _enter_tree() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		for key: Key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in BUTTONS:
		for button: JoyButton in BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = button
			ev.device = -1   # (any controller: see the note at the top)
			InputMap.action_add_event(action, ev)
	for action: String in AXES:
		var ev := InputEventJoypadMotion.new()
		ev.axis = AXES[action][0]
		ev.axis_value = AXES[action][1]
		ev.device = -1
		InputMap.action_add_event(action, ev)
	for action: String in MENU_KEYS:
		var ev := InputEventKey.new()
		ev.physical_keycode = MENU_KEYS[action]
		InputMap.action_add_event(action, ev)
	for action: String in MENU_BUTTONS:
		var jb := InputEventJoypadButton.new()
		jb.button_index = MENU_BUTTONS[action]
		jb.device = -1
		InputMap.action_add_event(action, jb)


## In the log, for "my controller does nothing" reports: which pads the game
## can see (Steam's virtual pad shows up as "Steam Virtual Gamepad").
func _ready() -> void:
	for d in Input.get_connected_joypads():
		print("[input] controller %d: %s" % [d, Input.get_joy_name(d)])
	Input.joy_connection_changed.connect(_on_joy_connection)


func _exit_tree() -> void:
	# (Pads "unplug" as the engine shuts down: don't be called after we're gone.)
	if Input.joy_connection_changed.is_connected(_on_joy_connection):
		Input.joy_connection_changed.disconnect(_on_joy_connection)


func _on_joy_connection(d: int, connected: bool) -> void:
	print("[input] controller %d %s: %s" % [d, "connected" if connected else "unplugged", Input.get_joy_name(d)])


# --- One player's device (split screen) ---------------------------------------------

## Which device a player uses: ANY (one player: everything at once), KEYBOARD,
## or a controller's number (0 and up).
const ANY := -1
const KEYBOARD := -2
## The menus' buttons, for reading one device at a time (join screen).
const PAD_MENU := {
	"up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
	"left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], "right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	"accept": [JOY_BUTTON_A], "start": [JOY_BUTTON_START], "cancel": [JOY_BUTTON_B], "extra": [JOY_BUTTON_Y], "extra2": [JOY_BUTTON_X],
}
const KEY_MENU := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"accept": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], "start": [], "cancel": [KEY_ESCAPE, KEY_BACKSPACE], "extra": [KEY_Q], "extra2": [],
}


## How far `action` is pressed (0..1) on one device.
func strength(action: String, device := ANY) -> float:
	if device == ANY:
		return Input.get_action_strength(action)
	if device == KEYBOARD:
		for key: Key in KEYS.get(action, []):
			if Input.is_physical_key_pressed(key):
				return 1.0
		return 0.0
	for b: JoyButton in BUTTONS.get(action, []):
		if Input.is_joy_button_pressed(device, b):
			return 1.0
	if AXES.has(action):
		var v := Input.get_joy_axis(device, AXES[action][0]) * float(AXES[action][1])
		return clampf((v - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
	return 0.0


func pressed(action: String, device := ANY) -> bool:
	return strength(action, device) > 0.0


## The menu buttons held down on one device now: {"left": true, ...}.
func menu_state(device: int) -> Dictionary:
	var out := {}
	for what: String in PAD_MENU:
		var on := false
		if device == KEYBOARD:
			for key: Key in KEY_MENU[what]:
				on = on or Input.is_physical_key_pressed(key)
		else:
			var m: Array = PAD_MENU[what]
			on = Input.is_joy_button_pressed(device, m[0])
			if m.size() > 1:
				on = on or Input.get_joy_axis(device, m[1]) * float(m[2]) > 0.55
		out[what] = on
	return out


## What to call a device on screen.
func device_name(device: int) -> String:
	return "Keyboard" if device == KEYBOARD else "Controller %d" % (device + 1)
