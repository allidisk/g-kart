class_name PaperDriver
extends Driver
## A Project Hop paper doll (PaperRig, PaRappa-style live paper on a
## skeleton) sitting in a kart. The rig keeps its own groove, jelly
## squash, blinks and lip-sync; this script rewrites its rest pose into
## "sat down, hands on the wheel" every frame and turns kart events into
## paper poses: lean into turns, crouch into drifts, pop and "woo!" on boosts,
## flail on spin-outs.
##
## The rig's front art faces +Z in Project Hop; karts drive toward -Z, so
## the doll is turned around and the chase camera sees its back art.

## res:// path to the character's rig.json (set in _init by subclasses).
var rig_path := ""
## Overall size of the doll in the kart.
var doll_scale := 0.62
## Which of the doll's own hand-drawn faces each expression uses (anything
## missing, or naming a face the rig doesn't have, shows "neutral").
var expression_faces := {}
## Words mouthed on a boost / mini-turbo.
var boost_words := ["wahoo", "yeah", "go go"]
## Per-part seated rest pose tweaks: part -> {"rot": Vector3, "bcw": Vector3}.
var seat_pose := {
	"torso": {"rot": Vector3(-6, 0, 0), "bcw": Vector3(0, -8, 26)},
	"leg_l": {"rot": Vector3(-78, 0, -6), "bcw": Vector3(0, -40, 14)},
	"leg_r": {"rot": Vector3(-78, 0, 6), "bcw": Vector3(0, -40, 14)},
}

var rig: PaperRig
var _arm_bases := {}   # arm -> Basis of its built rest (for aiming)
## Extra whole-doll turn (degrees) a victory pose adds to the body language.
var cheer_body := Vector3.ZERO
## How far round (degrees) the doll twirls flat for a ramp trick.
var trick_twirl := 360.0
var _lean := 0.0
var _drift := 0.0
var _boost := 0.0
var _air := 0.0
var _spin := 0.0
var _spin_left := 0.0
var _hurt := 0.0


func _ready() -> void:
	rig = RigBuilder.build(rig_path)
	rig.rotation.y = PI
	rig.scale = Vector3.ONE * doll_scale
	add_child(rig)
	# Hips (the torso's pivot) sit on the seat.
	var torso: PaperPart = rig.parts["torso"]
	rig.position.y = -torso.position.y * doll_scale
	rig.position.z = -0.02
	rig.energy = 0.55
	rig.bob_height = 0.04
	rig.hop_speed = 1.6
	rig.max_turn = 40.0
	rig.groove_scale = {"arm_l": 0.25, "arm_r": 0.25, "leg_l": 0.35, "leg_r": 0.35, "torso": 0.7}
	for pn: String in seat_pose:
		if rig.rest.has(pn):
			rig.rest[pn] = seat_pose[pn].duplicate()
	for arm: String in ["arm_l", "arm_r"]:
		if rig.parts.has(arm):
			_arm_bases[arm] = Basis.from_euler(rig.base_rest[arm].rot * PI / 180.0)


## Faces follow the expression; a little body language rides along.
func _on_expression(expr: String) -> void:
	if rig == null:
		return
	rig.set_mood(str(expression_faces.get(expr, "neutral")))
	match expr:
		"happy":
			rig.hop(0.5)
		"angry":
			rig.kick("head", Vector3(0, randf_range(-1, 1) * 260.0, 0))
		"shocked":
			rig.jelly(7.0)
		"sad":
			rig.kick("head", Vector3(140, 0, 0))


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	if rig == null:
		return
	var steer: float = state.steer
	var k := minf(delta * 8.0, 1.0)
	_lean = lerpf(_lean, steer + (float(state.drift_dir) * 0.6 if state.drifting else 0.0), k)
	_drift = lerpf(_drift, 1.0 if state.drifting else 0.0, k)
	_boost = lerpf(_boost, 1.0 if state.boosting else 0.0, k)
	_air = lerpf(_air, 1.0 if state.airborne else 0.0, minf(delta * 10.0, 1.0))
	_hurt = move_toward(_hurt, 0.0, delta)

	for e: String in state.events:
		match e:
			"hop":
				rig.hop(0.7)
			"land":
				rig.jelly(-9.0)
				rig.kick("head", Vector3(-120, 0, 0))
			"bump":
				rig.jelly(-6.0)
				rig.kick("torso", Vector3(0, 0, randf_range(-1, 1) * 260.0))
				rig.kick("head", Vector3(-180, randf_range(-1, 1) * 200.0, 0))
			"boost":
				rig.hop(1.0)
				rig.sing(0.55, boost_words[randi() % boost_words.size()])
			"tier_up":
				rig.jelly(4.0)
				rig.kick("head", Vector3(0, 0, randf_range(-1, 1) * 150.0))
			"spin":
				_spin_left = 1.0
				rig.hop(1.0)

	# Whole doll: lean (roll) into turns, look into them, sink in drifts.
	# (The rig is turned around, so its +X is the kart's left.)
	rig.body_offset = Vector3(_drift * 10.0 - _boost * 8.0, -_lean * 24.0, _lean * 14.0) + cheer_body
	rig.energy = 0.55 + _boost * 0.6 + _drift * 0.2

	# Spin-out: the paper spins around in its seat.
	if _spin_left > 0.0:
		_spin_left -= delta
		_spin += delta * 900.0 * clampf(_spin_left * 1.5, 0.15, 1.0)
	else:
		_spin = lerpf(_spin, roundf(_spin / 360.0) * 360.0, minf(delta * 10.0, 1.0))
	# Ramp trick: a flat paper twirl, once round (unless a character has its own).
	rig.spin_deg = _spin + (trick_twirl * ease_cheer(trick) if trick >= 0.0 else 0.0)

	_seat(state)


func _seat(state: Dictionary) -> void:
	# Torso: crouches forward in drifts and boosts, leans into turns.
	var torso: Dictionary = seat_pose["torso"]
	rig.rest["torso"] = {
		"rot": torso.rot + Vector3(_drift * 10.0 + _boost * 6.0, 0, _lean * 8.0),
		"bcw": torso.bcw + Vector3(-_lean * 16.0, _drift * 14.0, 0),
	}
	# Legs kick up in the air.
	for leg: String in ["leg_l", "leg_r"]:
		if not rig.rest.has(leg):
			continue
		var side := 1.0 if leg == "leg_l" else -1.0
		var base: Dictionary = seat_pose[leg]
		var kick := _air * (18.0 + sin(t * 18.0 + side) * 10.0)
		rig.rest[leg] = {"rot": base.rot + Vector3(-kick, 0, side * _air * 6.0), "bcw": base.bcw + Vector3(0, kick * 0.8, 0)}
	# Head: looks into the turn.
	if rig.rest.has("head"):
		var hb: Dictionary = rig.base_rest["head"]
		rig.rest["head"] = {"rot": hb.rot + Vector3(-_boost * 8.0, -_lean * 20.0, _lean * 6.0), "bcw": hb.bcw}
	# Arms: reach for the grips (or flail when spun out).
	var grips := [] if kart_body == null else [kart_body.wheel_grip_l.global_position, kart_body.wheel_grip_r.global_position]
	for i in 2:
		var arm := "arm_l" if i == 0 else "arm_r"
		if not rig.parts.has(arm):
			continue
		var p: PaperPart = rig.parts[arm]
		var torso_node := p.get_parent() as Node3D
		var dir: Vector3
		# "arm_l" is the arm on the left of the art, i.e. the doll's right hand.
		# Turned around to face -Z, that's the kart's right (+X) grip.
		var target: Vector3 = grips[1 - i] if not grips.is_empty() else global_transform * Vector3(0.18 if i == 0 else -0.18, 0.2, -0.45)
		var own: Variant = _arm_target(i)   # (a victory pose can take the hands off the wheel)
		if own != null:
			target = own
		var local := torso_node.global_transform.affine_inverse() * target
		var reach := local - p.position
		dir = reach.normalized()
		# Paper arms stretch to reach the wheel (like Hop's poses do).
		var stretch := clampf(reach.length() * 0.95 / maxf(p.length, 0.01), 0.8, 1.6) - 1.0
		var flail := 1.0 if _spin_left > 0.0 else 0.0
		if flail > 0.0:
			var up := Vector3(-1.0 if arm == "arm_l" else 1.0, 1.6, sin(t * 20.0 + i * 2.0) * 0.6).normalized()
			dir = up
			stretch = 0.15
		var b0: Basis = _arm_bases[arm]
		var tip := (b0 * Vector3(p.axis.x, p.axis.y, 0.0)).normalized()
		var b := Basis(Quaternion(tip, dir)) * b0
		var bend := 18.0 if arm == "arm_l" else -18.0
		rig.rest[arm] = {"rot": b.get_euler() * 180.0 / PI, "bcw": Vector3(bend, 10.0, 10.0),
			"scl": Vector3(-stretch * 0.3, stretch, 0.0)}


## Where a hand should go instead of the wheel (world space), or null for the
## wheel. "arm_l" (i = 0) is the doll's right hand, on the kart's right.
func _arm_target(_i: int) -> Variant:
	return null


## Paper dolls do their own victory poses (see Hop, Binn, Captain) and
## tricks (a flat twirl, in drive); no whole-driver spin.
func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


## A sound from this driver for everyone near (3D, on the Voices bus).
func play_here(stream: AudioStream, db := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = Settings.VOICE_BUS
	p.volume_db = db
	p.unit_size = 6.0
	p.max_distance = 60.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
