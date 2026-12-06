extends Driver
## The Aero Guard, from Project Echo. Rebuilt from Echo's BodyShape: a
## glossy capsule body and ball head, a navy security cap with a black band
## and peak, a gold cap badge and a gold hexagonal chest badge, in Echo's
## Frutiger Aero glossy materials. Like in Echo he has no arms and no legs:
## the steering wheel turns on its own while he sways.
##
## He moves like a smooth glossy toy: the whole body sways and bobbles on
## springs rather than bending.

const SKIN := Color(0.95, 0.94, 0.9)
const NAVY := Color(0.07, 0.24, 0.6)
const BLACK := Color(0.03, 0.04, 0.06)
const GOLD := Color(1.0, 0.76, 0.2)
const SCALE := 0.72

var _body: Node3D
var _head: Node3D
var _tilt := Vector2.ZERO  # x = forward/back lean, y = side lean
var _tilt_v := Vector2.ZERO
var _head_yaw := 0.0
var _head_bob := 0.0
var _head_bob_v := 0.0

## No face to speak of, so he acts out expressions with his body:
## [lean forward, head pitch (+ = down), head roll, stretch (+ tall / - squashed)].
const BODY := {
	"neutral": [0.0, 0.0, 0.0, 0.0],
	"determined": [0.15, 0.15, 0.0, -0.06],
	"smug": [-0.08, -0.22, 0.25, 0.03],
	"happy": [-0.05, -0.12, 0.0, 0.05],
	"excited": [-0.1, -0.15, 0.0, 0.1],
	"angry": [0.22, 0.22, 0.0, -0.04],
	"wince": [0.05, 0.25, 0.12, -0.12],
	"shocked": [-0.16, -0.25, 0.0, 0.16],
	"dizzy": [0.0, 0.0, 0.0, 0.0],
	"sad": [0.18, 0.45, 0.12, -0.1],
}
var _act := Vector4.ZERO
var _act_v := Vector4.ZERO


static func glossy(color: Color, roughness := 0.15) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.05
	mat.rim_enabled = true
	mat.rim = 0.5
	mat.rim_tint = 0.4
	return mat


func _ready() -> void:
	var skin := glossy(SKIN)
	var navy := glossy(NAVY)
	var black := glossy(BLACK)
	var gold := glossy(GOLD)
	gold.metallic = 0.3
	gold.emission_enabled = true
	gold.emission = GOLD
	gold.emission_energy_multiplier = 0.25

	# Pivot low in the seat so he sways from the hips.
	_body = Node3D.new()
	_body.name = "Body"
	_body.scale = Vector3.ONE * SCALE
	_body.position.y = -0.3
	add_child(_body)
	# Echo's numbers, standing on y = 0.
	Toon.add(_body, Toon.capsule(0.3, 1.4), skin, Transform3D(Basis(), Vector3(0, 0.7, 0)), "Torso")
	# Chest badge on the wearer's left, flush on the round body. Forward is -Z.
	var turn := asin(0.12 / 0.3)
	var facing := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI / 2)
	var out := Vector3(-sin(turn), 0, -cos(turn))
	Toon.add(_body, Toon.tube(0.09, 0.09, 0.06, 6), gold, Transform3D(facing, Vector3(0, 1.02, 0) + out * 0.31))
	Toon.add(_body, Toon.tube(0.055, 0.055, 0.06), navy, Transform3D(facing, Vector3(0, 1.02, 0) + out * 0.318))
	Toon.add(_body, Toon.ball(0.024), gold, Transform3D(Basis(), Vector3(0, 1.02, 0) + out * 0.345))

	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 1.42, 0)
	_body.add_child(_head)
	var h := Vector3(0, -1.42, 0)  # head parts were placed relative to the feet
	Toon.add(_head, Toon.ball(0.2), skin, Transform3D(Basis(), Vector3(0, 1.6, 0) + h))
	Toon.add(_head, Toon.tube(0.2, 0.2, 0.06), black, Transform3D(Basis(), Vector3(0, 1.7, 0) + h))
	Toon.add(_head, Toon.tube(0.27, 0.2, 0.09), navy, Transform3D(Basis(), Vector3(0, 1.775, 0) + h))
	Toon.add(_head, Toon.ball(0.27), navy, Transform3D(Basis().scaled(Vector3(1, 0.22, 1)), Vector3(0, 1.82, 0) + h))
	Toon.add(_head, Toon.tube(0.21, 0.21, 0.025), black,
		Transform3D(Basis(Vector3.RIGHT, -0.2) * Basis().scaled(Vector3(1, 1, 0.85)), Vector3(0, 1.672, -0.19) + h))
	Toon.add(_head, Toon.tube(0.048, 0.048, 0.03), gold, Transform3D(Basis(Vector3.RIGHT, 0.911), Vector3(0, 1.778, -0.243) + h))


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var steer: float = state.steer
	var target := Vector2(0.05, steer * 0.2)
	if state.drifting:
		target = Vector2(0.12, state.drift_dir * 0.3)
	if state.boosting:
		target.x = -0.25
	if state.spinning:
		target = Vector2(sin(t * 13.0) * 0.3, cos(t * 13.0) * 0.3)
	for e: String in state.events:
		match e:
			"land":
				_tilt_v.x += 4.0
				_head_bob_v -= 3.0
			"hop":
				_head_bob_v += 2.5
			"bump":
				_tilt_v.y += randf_range(-5.0, 5.0)
			"boost":
				_tilt_v.x -= 5.0
			"tier_up":
				_head_bob_v += 1.5
	var b: Array = BODY.get(expression, BODY["neutral"])
	var goal := Vector4(b[0], b[1], b[2], b[3])
	_act_v += (140.0 * (goal - _act) - 12.0 * _act_v) * delta
	_act += _act_v * delta
	target.x += _act.x
	_tilt_v += (120.0 * (target - _tilt) - 8.0 * _tilt_v) * delta
	_tilt += _tilt_v * delta
	_head_bob_v += (-260.0 * _head_bob - 9.0 * _head_bob_v) * delta
	_head_bob += _head_bob_v * delta
	_head_yaw = lerpf(_head_yaw, -steer * 0.45 - (state.drift_dir * 0.3 if state.drifting else 0.0), minf(delta * 7.0, 1.0))

	_body.rotation = Vector3(-_tilt.x, 0.0, -_tilt.y)
	var shake := 0.0
	var wob := Vector2.ZERO
	match expression:
		"angry":  # cross head shake
			shake = sin(t * 26.0) * 0.18
		"excited":  # can't sit still
			_head_bob += sin(t * 16.0) * 0.004
		"dizzy":  # head lolls round in circles
			wob = Vector2(sin(t * 7.0), cos(t * 7.0)) * 0.22
	_head.rotation = Vector3(-_head_bob * 0.6 - _act.y + wob.x, _head_yaw + shake, -_act.z + wob.y)
	_head.scale = Vector3(1.0 - _head_bob * 0.3, 1.0 + _head_bob * 0.6, 1.0 - _head_bob * 0.3)
	var s := _act.w
	_body.scale = Vector3(1.0 - s * 0.45, 1.0 + s, 1.0 - s * 0.45) * SCALE


## A little pop as each new mood lands.
func _on_expression(expr: String) -> void:
	match expr:
		"happy", "excited":
			_head_bob_v += 2.2
		"shocked":
			_act_v.w += 3.0
			_head_bob_v += 3.0
		"sad":
			_head_bob_v -= 1.0
