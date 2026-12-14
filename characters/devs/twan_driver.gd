extends DevDriver
## Twan: the most competitive. Once he is on something he stays on it, and
## right now that is the race: no fidgeting, no looking about, and a trick is
## just a faster way to the next corner. Winning is the one time he lets go.

var _hits := 0
var _glint: MeshInstance3D   # (a flash off his glasses, mid-trick)


func _init() -> void:
	who = "twan"
	energy = 0.15
	trick_time = 0.6
	cheer_time = 2.6


func _ready() -> void:
	super._ready()
	var star := ImmediateMesh.new()
	star.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for k in [i, i + 1]:
			var r := 0.075 if k % 2 == 0 else 0.013
			star.surface_add_vertex(Vector3(cos(TAU * k / 8.0) * r, sin(TAU * k / 8.0) * r, 0.0))
		star.surface_add_vertex(Vector3.ZERO)
	star.surface_end()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glint = MeshInstance3D.new()
	_glint.mesh = star
	_glint.material_override = white
	_glint.position = _on_glasses(Vector2(0.115, 0.04), 0.03)
	_glint.visible = false
	_head.add_child(_glint)


func _on_trick() -> void:
	express("determined", trick_time + 0.4)


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _on_cheer() -> void:
	super._on_cheer()
	_hits = 0


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _act(state: Dictionary, delta: float) -> void:
	if trick >= 0.0 and not state.get("airborne", false):   # (a short hop: wheels down already, so snap the rest of it round)
		trick = minf(trick + delta / trick_time * 2.5, 1.0)
	pitch -= 0.1   # (over the wheel)
	head.y *= 0.6
	# Trick: down low, and the whole kart snaps round, him with it (see _after).
	var tuck := _hold(trick, 0.0, 0.15, 0.8, 1.0)
	if trick >= 0.0:
		pitch -= 0.28 * tuck
		head.x += 0.25 * tuck                    # (eyes still on the road)
	elif state.get("drifting", false):
		pitch -= 0.08
	if cheer < 0.0:
		return
	# Victory: pounds the wheel, points right at you, then fixes his glasses.
	var pound := _hold(cheer, 0.0, 0.05, 0.42, 0.46)
	var point := _hold(cheer, 0.47, 0.53, 0.72, 0.77)
	var fix := _hold(cheer, 0.76, 0.83, 0.94, 1.0)
	held_face = "happy" if pound > 0.0 else "smug"
	var beat := absf(sin(cheer * cheer_time * 9.5))   # (up .. down)
	if pound > 0.5 and int(cheer * cheer_time * 9.5 / PI) > _hits and _hits < 3:
		_hits += 1
		Sfx.at(self, "dev_pound", 0.0, 1.0, true)
		_jolt = 0.6
	for i in 2:
		_hand[i].y += 0.2 * beat * pound
		_hand[i].z += 0.05 * beat * pound
	pitch += 0.1 * (point + fix)
	_reach(1, _by_shoulder(1, Vector3(-0.02, 0.03, -0.4)), point, Vector3(1, -0.4, 0))
	_reach(1, Vector3(0.085, look.torso + 0.2, -0.235), fix, Vector3(1, -0.6, 0))
	head += Vector3(0.1 * point + 0.12 * fix, 0.0, 0.12 * point)


func _roll() -> float:
	return TAU * smoothstep(0.08, 0.88, trick) if trick >= 0.0 else 0.0


func _after(_state: Dictionary, _delta: float) -> void:
	if kart_body == null:
		return
	if trick < 0.0:
		_glint.visible = false
		if kart_body.transform != Transform3D.IDENTITY:
			kart_body.transform = Transform3D.IDENTITY
		return
	# Kart and driver roll as one, with a little lift to clear the road.
	kart_body.transform = Transform3D(Basis(), Vector3(0, 0.3 * sin(PI * trick), 0)) * Driver.spin_about(Vector3(0, 0.75, 0), Basis(Vector3.BACK, -_roll()))
	_glint.visible = trick > 0.3 and trick < 0.75
	_glint.scale = Vector3.ONE * sin(PI * clampf((trick - 0.3) / 0.45, 0.0, 1.0))
