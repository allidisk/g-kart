extends DevDriver
## Nai: tiny, bubbly, friends with everyone. Hearts everywhere.

const PINK := Color("ff6fb5")

var _burst: CPUParticles3D
var _big: MeshInstance3D
var _popped := false


func _init() -> void:
	who = "nai"
	energy = 2.2
	trick_time = 0.85
	cheer_time = 2.4
	cheer_gap = 1.0


func _ready() -> void:
	super._ready()
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.amount = 14
	_burst.lifetime = 0.9
	_burst.direction = Vector3.UP
	_burst.spread = 75.0
	_burst.initial_velocity_min = 1.6
	_burst.initial_velocity_max = 3.4
	_burst.gravity = Vector3(0, -2.5, 0)
	_burst.scale_amount_min = 0.6
	_burst.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.3))
	shrink.add_point(Vector2(0.2, 1))
	shrink.add_point(Vector2(0.65, 1))
	shrink.add_point(Vector2(1, 0))
	_burst.scale_amount_curve = shrink
	var h := DevDriver.heart(0.1, PINK)
	_burst.mesh = h.mesh
	_burst.material_override = h.material_override
	h.free()
	_burst.position.y = 0.7
	add_child(_burst)
	_big = DevDriver.heart(0.2, PINK)
	_big.visible = false
	add_child(_big)


func _on_trick() -> void:
	express("happy", trick_time + 0.3)
	_popped = false


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _on_cheer() -> void:
	super._on_cheer()
	_popped = false


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _act(_state: Dictionary, _delta: float) -> void:
	head.y *= 0.7   # (less of a turn into corners: keeps the ponytail from swapping sides in a drift)
	# Trick: a star jump, right up out of the seat, in a burst of hearts.
	var star := _hold(trick, 0.05, 0.3, 0.7, 0.98)
	if trick >= 0.0:
		lift += 0.42 * sin(PI * clampf(trick, 0.0, 1.0))
		pitch = lerpf(pitch, 0.0, star)
		hang = star
		spread = 0.55 * star
		head.x += 0.12 * star
		for i in 2:
			_reach(i, _by_shoulder(i, Vector3(0.2, 0.2, -0.02)), star, Vector3(0, -1, 0.2))
		if trick > 0.25:
			_pop()
	# Victory: bouncing in her seat, waving to everyone with both hands, then
	# a big heart over her head.
	if cheer >= 0.0:
		var waving := _hold(cheer, 0.0, 0.07, 0.52, 0.6)
		var love := _hold(cheer, 0.54, 0.64, 0.94, 1.0)
		lift += 0.13 * absf(sin(cheer * cheer_time * 8.0)) * waving + 0.05 * love
		head.z += 0.18 * sin(cheer * cheer_time * 8.0) * waving
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_reach(i, _by_shoulder(i, Vector3(0.12 + 0.07 * sin(t * 17.0 + i * PI), 0.24, -0.08)), waving, Vector3(s, -0.6, 0.0))
			# (both arms up and round: the heart sits on her hands)
			_reach(i, Vector3(s * 0.075, look.torso + 0.4, -0.1), love, Vector3(s * 1.0, 0.1, 0.0))
		if love > 0.5:
			_pop()


func _pop() -> void:
	if _popped:
		return
	_popped = true
	_burst.restart()
	_burst.emitting = true
	Sfx.at(self, "dev_hearts", 0.0, 1.0, true)


func _after(_state: Dictionary, _delta: float) -> void:
	var love := _hold(cheer, 0.6, 0.7, 0.93, 1.0)
	_big.visible = love > 0.01
	if _big.visible:
		_big.position = _root.transform * (_torso.transform * Vector3(0, look.torso + 0.56, -0.06))
		_big.scale = Vector3.ONE * love * (1.0 + 0.1 * sin(t * 11.0))
