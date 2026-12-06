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
	cheer_time = 1.2
	trick_time = 0.8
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
	_gold = gold
	_badge_at = Vector3(0, 1.02, 0) + out * 0.36
	_badge_parts.append(Toon.add(_body, Toon.tube(0.09, 0.09, 0.06, 6), gold, Transform3D(facing, Vector3(0, 1.02, 0) + out * 0.31)))
	_badge_parts.append(Toon.add(_body, Toon.tube(0.055, 0.055, 0.06), navy, Transform3D(facing, Vector3(0, 1.02, 0) + out * 0.318)))
	_badge_parts.append(Toon.add(_body, Toon.ball(0.024), gold, Transform3D(Basis(), Vector3(0, 1.02, 0) + out * 0.345)))
	for b in _badge_parts:
		_badge_rest.append(b.transform)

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

	# (Rigid at attention for his trick: no sway at all.)
	var stiff := _attention()
	_body.rotation = Vector3(-_tilt.x, 0.0, -_tilt.y) * (1.0 - stiff)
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
	_head.rotation *= 1.0 - stiff
	_head.scale = Vector3(1.0 - _head_bob * 0.3, 1.0 + _head_bob * 0.6, 1.0 - _head_bob * 0.3)
	var s := _act.w
	_body.scale = Vector3(1.0 - s * 0.45, 1.0 + s, 1.0 - s * 0.45) * SCALE
	_badge_flash()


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


# --- Cheer: the spinning top, with a flash of the badge ----------------------------

## He spins like a glossy toy top, wobbling, but stops halfway round facing
## back at the pack to flash his badge: it pops out, flares bright with a
## twinkling glint and his duty chime, then he finishes the spin.
var _gold: StandardMaterial3D
var _badge_at := Vector3.ZERO
var _badge_parts: Array[MeshInstance3D] = []
var _badge_rest: Array[Transform3D] = []
var _glint: Node3D
var _flashed := false


func _on_cheer() -> void:
	super._on_cheer()
	_flashed = false


func _cheer_motion(p: float) -> Transform3D:
	var yaw := 0.0
	if p < 0.3:
		yaw = PI * smoothstep(0.0, 1.0, p / 0.3)
	elif p < 0.68:
		yaw = PI
	else:
		yaw = PI + PI * smoothstep(0.0, 1.0, (p - 0.68) / 0.32)
	var spinning := 1.0 - _hold(p)
	var wobble := Basis(Vector3.FORWARD, sin(p * TAU * 3.0) * 0.09 * spinning)
	return spin_about(Vector3(0, 0.4, 0), Basis(Vector3.UP, yaw) * wobble)


## 1 while he's stopped to show the badge.
func _hold(p: float) -> float:
	return smoothstep(0.26, 0.32, p) * (1.0 - smoothstep(0.64, 0.7, p))


func _badge_flash() -> void:
	if _gold == null:
		return
	var h := _hold(cheer) if cheer >= 0.0 else 0.0
	# The badge springs out of his chest up to chin height (clear of the
	# kart's roll bar), bigger, flaring, then tucks back in.
	var k := h + sin(h * PI) * 0.18
	var pop := 1.0 + k * (1.0 + 0.12 * sin(t * 18.0))
	var face := (_badge_at - Vector3(0, _badge_at.y, 0)).normalized()
	var lift := (face * 0.28 + Vector3.UP * 0.42) * k
	var c := Transform3D(Basis(), _badge_at)
	for i in _badge_parts.size():
		_badge_parts[i].transform = Transform3D(Basis(), lift) * c * Transform3D(Basis().scaled(Vector3.ONE * pop), Vector3.ZERO) * c.affine_inverse() * _badge_rest[i]
	_gold.emission_energy_multiplier = 0.25 + h * 2.5
	if h > 0.5 and not _flashed:
		_flashed = true
		Sfx.at(self, "cheer_badge")
	_update_glint(h, _badge_at + lift)


## A four-point twinkle in front of the badge.
func _update_glint(h: float, at: Vector3) -> void:
	if h <= 0.01:
		if _glint:
			_glint.visible = false
		return
	if _glint == null:
		_glint = Node3D.new()
		_body.add_child(_glint)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.97, 0.8)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.9, 0.5)
		m.emission_energy_multiplier = 3.0
		for a: float in [0.0, PI * 0.5]:
			var mi := MeshInstance3D.new()
			var q := BoxMesh.new()
			q.size = Vector3(0.36, 0.035, 0.01)
			mi.mesh = q
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation.z = a
			_glint.add_child(mi)
	_glint.visible = true
	var face := (_badge_at - Vector3(0, _badge_at.y, 0)).normalized()
	_glint.position = at + face * 0.2
	_glint.basis = Basis.looking_at(face, Vector3.UP).rotated(face, t * 3.0).scaled(Vector3.ONE * h * (0.8 + 0.3 * sin(t * 24.0)))


# --- Trick: the plank roll ------------------------------------------------------------

## He snaps rigid at attention, stiff as a post, and does a barrel roll like
## a toppling plank, perfectly straight the whole way round.
func _attention() -> float:
	if trick < 0.0:
		return 0.0
	return smoothstep(0.0, 0.1, trick) * (1.0 - smoothstep(0.9, 1.0, trick))


func _on_trick() -> void:
	express("determined", trick_time)


func _trick_motion(p: float) -> Transform3D:
	var k := smoothstep(0.1, 0.9, p)
	var lift := Transform3D(Basis(), Vector3(0, sin(p * PI) * 0.25, 0))
	return lift * spin_about(Vector3(0, 0.45, 0), Basis(Vector3.FORWARD, TAU * k))
