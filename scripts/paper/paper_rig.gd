class_name PaperRig
extends Node3D
## A paper-doll character: PaperParts under a child node named "Visual",
## animated in full 3D. Every channel (rotation XYZ, bend, curl, wrap) is a
## spring chasing a target = rest + beat groove + current pose, so moves
## overshoot and settle like floppy paper instead of snapping.
##
## Copied from Project Hop (scripts/paper/paper_rig.gd) and trimmed for karts:
## the rhythm-game tools, speech bubbles and action table are gone. A driver
## can rewrite `rest` every frame (e.g. "sitting, hands on the wheel") and the
## groove, poses, jelly squash, hops, blinks and lip-sync all play on top.
##
## Pose spec per part: a number (in-plane degrees) or
##   {"rot": [pitch, yaw, roll], "bend": deg, "curl": deg, "wrap": deg, "scale": [across, along]}
## The special key "puppet" turns/leans the whole doll.

@export var bob_height := 0.07
@export var stiffness := 300.0
@export var damping := 12.0        ## lower = wobblier overshoot
@export var pose_hold := 0.26
@export var pose_gain := 1.35      ## exaggerates every pose
@export var groove_gain := 1.0
@export var hop_speed := 2.6       ## m/s upward kick on a hit
@export var gravity := 22.0
@export var jelly_stiffness := 380.0
@export var jelly_damping := 9.0
@export var beat_squash := 3.2     ## jelly kick on each beat landing
@export var hit_stretch := 5.5     ## jelly kick on each pose hit

var visual: Node3D
var parts: Dictionary = {}
var rest: Dictionary = {}   # part -> {"rot": Vector3, "bcw": Vector3(bend, curl, wrap)}
## The rest pose as built from rig.json (rest is free to be rewritten).
var base_rest: Dictionary = {}
var poses: Dictionary = {}
## How hard the idle groove dances (0 = still, 1 = normal, 1.5 = hyped).
var energy := 0.6
## Per-part groove multiplier (e.g. hands on the wheel groove less).
var groove_scale: Dictionary = {}
## Whole-body turn/lean in degrees, added to the puppet target.
var body_offset := Vector3.ZERO
## Yaw (degrees) the doll centres on, and how far it may turn away from it.
var face_yaw := 0.0
var max_turn := 35.0
## Extra in-place spin in degrees (spin-outs).
var spin_deg := 0.0

## Front-facing art (drawn toward the camera) never mirrors; it spins instead.
var front_facing := false
## Face art: name -> Texture2D ("neutral", "neutral_blink", "a", "a_blink", ...).
var faces: Dictionary = {}
var face_part: PaperPart
var mood := "neutral"

var _state := {}      # part -> {"rot", "vrot", "bcw", "vbcw", "scl", "vscl"} (all Vector3)
var _body := {"rot": Vector3.ZERO, "vrot": Vector3.ZERO}
var _pose: Dictionary = {}
var _pose_left := 0.0
var _beat := 0.0
var _beat_driven := false
var _blink_in := 2.5
var _blink_left := 0.0
var _mouth_plan: Array = []
var _mouth_t := 0.0
var _mood_hold := 0.0
var _base_mood := "neutral"
var _jelly := 0.0     # >0 stretched tall, <0 squashed flat
var _jelly_v := 0.0
var _hop_y := 0.0
var _hop_v := 0.0
var _last_whole_beat := 0


func _ready() -> void:
	if visual == null:
		visual = get_node("Visual")
	_collect(visual)
	_blink_in = randf_range(1.0, 3.5)


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is PaperPart:
			var p := c as PaperPart
			rest[p.name] = {"rot": p.rotation_degrees, "bcw": Vector3(p.bend, p.curl, p.wrap)}
			base_rest[p.name] = rest[p.name].duplicate()
			_state[p.name] = {"rot": p.rotation_degrees, "vrot": Vector3.ZERO,
				"bcw": Vector3(p.bend, p.curl, p.wrap), "vbcw": Vector3.ZERO,
				"scl": Vector3.ZERO, "vscl": Vector3.ZERO}
			parts[p.name] = p
		_collect(c)


static func spec(v: Variant) -> Dictionary:
	if v is float or v is int:
		return {"rot": Vector3(0, 0, float(v)), "bcw": Vector3.ZERO, "scl": Vector3.ZERO}
	var d: Dictionary = v if v is Dictionary else {}
	var r: Array = d.get("rot", [0, 0, 0])
	var sc: Array = d.get("scale", [1, 1])
	return {"rot": Vector3(r[0], r[1], r[2]),
		"bcw": Vector3(float(d.get("bend", 0)), float(d.get("curl", 0)), float(d.get("wrap", 0))),
		"scl": Vector3(float(sc[0]) - 1.0, float(sc[1]) - 1.0, 0.0)}


## Set the rest pose of a part from a spec (used by builders).
static func apply_rest(p: PaperPart, v: Variant) -> void:
	var s := spec(v)
	p.rotation_degrees = s.rot
	p.bend = s.bcw.x
	p.curl = s.bcw.y
	p.wrap = s.bcw.z


## Feed the music's beat every frame; without it the rig grooves at 100 BPM.
func set_beat(b: float) -> void:
	_beat = b
	_beat_driven = true


func pose(pose_name: String) -> void:
	if poses.has(pose_name):
		pose_dict(poses[pose_name])


## Hit a pose: every part gets a kick toward it (and overshoots), the doll
## pops up and stretches, and the pose holds for `pose_hold` seconds.
func pose_dict(p: Dictionary, hold := -1.0, pop := 1.0) -> void:
	_pose = p
	_pose_left = pose_hold if hold < 0.0 else hold
	for pn: String in _pose:
		if _state.has(pn):
			var s := spec(_pose[pn])
			_state[pn].vrot += s.rot * 10.0 * pose_gain
			_state[pn].vbcw += s.bcw * 10.0 * pose_gain
			_state[pn].vscl += s.scl * 14.0
	if pop > 0.0:
		hop(pop)


## Pop up and stretch; the landing squashes on its own.
func hop(amount := 1.0) -> void:
	_hop_v = maxf(_hop_v, hop_speed * (0.6 + 0.4 * energy) * amount)
	_jelly_v += hit_stretch * amount
	if _state.has("head"):
		_state["head"].vscl += Vector3(-0.8, 1.6, 0.0) * amount  # head stretches up with a lag


## Kick the whole-body jelly: + stretches tall, - squashes flat.
func jelly(kick: float) -> void:
	_jelly_v += kick


## Shove a part's springs (degrees/second) for a wobble that settles.
func kick(part: String, rot: Vector3, bcw := Vector3.ZERO) -> void:
	if _state.has(part):
		_state[part].vrot += rot
		_state[part].vbcw += bcw


# --- Groove ---------------------------------------------------------------------------

## Idle dance layered on the rest pose, by part role: [rot, bend/curl/wrap, scale].
## `inward` is +1 for left limbs and -1 for right limbs so in-plane bends mirror.
func _groove(pname: String, ph: float, hit: float) -> Array:
	var sway := sin(ph)
	var bounce := sin(ph * 2.0)  # once per beat
	var inward := 1.0 if pname.ends_with("_l") else (-1.0 if pname.ends_with("_r") else 0.0)
	var role := pname.trim_suffix("_l").trim_suffix("_r")
	match role:
		"torso", "body":
			var sq := -hit * 0.16 + (1.0 - hit) * 0.04  # squash on the beat, stretch between
			return [Vector3(-hit * 10.0, sway * 20.0, sway * 7.0),
				Vector3(sway * 18.0, -hit * 26.0 + bounce * 6.0, sway * 6.0),
				Vector3(-sq * 0.8, sq, 0.0)]
		"head":
			var st := hit * 0.10  # head stretches as the body squashes (lagging bobble)
			return [Vector3(hit * 16.0 - 4.0, -sway * 16.0, -sway * 11.0),
				Vector3(0.0, 0.0, sway * 8.0),
				Vector3(-st * 0.7, st, 0.0)]
		"arm":
			return [Vector3(sway * 30.0 * inward - hit * 10.0, sway * inward * 12.0, sway * 10.0 + inward * hit * 8.0),
				Vector3(inward * (16.0 + hit * 30.0), 16.0 + sway * inward * 24.0, 0.0),
				Vector3(0.0, sway * inward * 0.08 + hit * 0.06, 0.0)]
		"leg":
			var knee := maxf(0.0, sway * inward) * 30.0 + hit * 12.0
			return [Vector3(-knee * 0.3, 0.0, sway * 5.0 - inward * hit * 4.0),
				Vector3(-inward * knee * 0.8, knee, 0.0),
				Vector3(hit * 0.06, -hit * 0.12, 0.0)]
	return [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _spring(st: Dictionary, key: String, vkey: String, target: Vector3, dt: float, k := -1.0, c := -1.0) -> Vector3:
	var kk := stiffness if k < 0.0 else k
	var cc := damping if c < 0.0 else c
	var x: Vector3 = st[key]
	var v: Vector3 = st[vkey]
	v += (kk * (target - x) - cc * v) * dt
	x += v * dt
	st[key] = x
	st[vkey] = v
	return x


func _process(delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)
	if not _beat_driven:
		_beat = Time.get_ticks_msec() / 1000.0 * 100.0 / 60.0
	var ph := _beat * PI
	var frac := _beat - floorf(_beat)
	var hit := pow(1.0 - frac, 3.0)
	var posing := _pose_left > 0.0
	_pose_left -= delta
	var e := energy * groove_gain

	# Beat landing: squash the whole doll (harder when hyped).
	var whole := floori(_beat)
	if whole != _last_whole_beat:
		_last_whole_beat = whole
		_jelly_v -= beat_squash * e

	for pn: String in parts:
		var g := _groove(pn, ph, hit)
		var ge: float = e * float(groove_scale.get(pn, 1.0))
		var r: Dictionary = rest[pn]
		var target_rot: Vector3 = r.rot + (g[0] as Vector3) * ge
		var target_bcw: Vector3 = r.bcw + (g[1] as Vector3) * ge
		var target_scl: Vector3 = (g[2] as Vector3) * ge + (r.get("scl", Vector3.ZERO) as Vector3)
		if posing and _pose.has(pn):
			var s := spec(_pose[pn])
			target_rot += s.rot * pose_gain
			target_bcw += s.bcw * pose_gain
			target_scl += s.scl
		var st: Dictionary = _state[pn]
		var rot := _spring(st, "rot", "vrot", target_rot, dt)
		var bcw := _spring(st, "bcw", "vbcw", target_bcw, dt)
		var scl := _spring(st, "scl", "vscl", target_scl, dt, 420.0, 11.0)
		var p: PaperPart = parts[pn]
		p.rotation_degrees = rot
		p.bend = bcw.x
		p.curl = bcw.y
		p.wrap = bcw.z
		# scale = [across, along] the sheet's own length axis
		var across := maxf(0.3, 1.0 + scl.x)
		var along := maxf(0.3, 1.0 + scl.y)
		p.scale = Vector3(along, across, 1.0) if absf(p.axis.x) > absf(p.axis.y) else Vector3(across, along, 1.0)

	var body_target := Vector3(hit * 5.0 * e, sin(ph * 0.5) * 10.0 * e, sin(ph) * 5.0 * e) + body_offset
	if posing and _pose.has("puppet"):
		body_target += spec(_pose["puppet"]).rot * pose_gain
	body_target.y = clampf(body_target.y, face_yaw - max_turn, face_yaw + max_turn)
	var body_rot := _spring(_body, "rot", "vrot", body_target, dt)
	visual.rotation_degrees = body_rot + Vector3(0.0, spin_deg, 0.0)

	# Hop (ballistic) and whole-body jelly squash/stretch.
	_hop_v -= gravity * dt
	_hop_y += _hop_v * dt
	if _hop_y <= 0.0:
		if _hop_v < -1.0:
			_jelly_v += _hop_v * 1.5  # landing impact squashes
		_hop_y = 0.0
		_hop_v = 0.0
	_jelly_v += (-jelly_stiffness * _jelly - jelly_damping * _jelly_v) * dt
	_jelly = clampf(_jelly + _jelly_v * dt, -0.32, 0.55)
	var sy := 1.0 + _jelly
	var sx := 1.0 / sqrt(maxf(sy, 0.2))  # keep the volume
	visual.position.y = absf(sin(ph)) * bob_height * e + _hop_y
	visual.scale = Vector3(sx, sy, sx)

	_update_face(delta)


# --- Face ---------------------------------------------------------------------------

## Move the mouth for `duration` seconds. With text, mouth shapes follow its
## vowels; without, it improvises. Ends back on the current mood.
func sing(duration: float, text := "") -> void:
	if faces.is_empty():
		return
	var shapes: Array[String] = []
	for c in text.to_lower():
		if c in "aeiou":
			shapes.append(c)
		elif c == "y":
			shapes.append("i")
	if shapes.is_empty():
		for i in maxi(1, int(duration / 0.13)):
			shapes.append("aeiou"[randi() % 5])
	var step := maxf(duration / shapes.size(), 0.06)
	_mouth_plan.clear()
	for i in shapes.size():
		_mouth_plan.append([i * step, shapes[i]])
		if step > 0.15:
			_mouth_plan.append([i * step + step * 0.75, ""])
	_mouth_plan.append([duration, ""])
	_mouth_t = 0.0


## Faces that hold still instead of lip-syncing (their own mouth stays on).
const LOCKED_FACES: Array[String] = ["startled"]


## "neutral" or "frown" (or any face name). With hold > 0, reverts afterwards.
func set_mood(m: String, hold := 0.0) -> void:
	if not faces.has(m) and not faces.has(m.trim_suffix("_blink")):
		m = "neutral"
	if hold > 0.0:
		_mood_hold = hold
	else:
		_base_mood = m
		_mood_hold = 0.0
	mood = m


func _update_face(delta: float) -> void:
	if faces.is_empty() or face_part == null:
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_left = 0.11
		_blink_in = randf_range(2.0, 5.0) if randf() > 0.2 else 0.25
	_blink_left = maxf(0.0, _blink_left - delta)
	if _mood_hold > 0.0:
		_mood_hold -= delta
		if _mood_hold <= 0.0:
			mood = _base_mood
	var shape := ""
	if not _mouth_plan.is_empty():
		_mouth_t += delta
		for step: Array in _mouth_plan:
			if _mouth_t >= step[0]:
				shape = step[1]
		if _mouth_t >= _mouth_plan.back()[0]:
			_mouth_plan.clear()
			shape = ""
	if mood in LOCKED_FACES:
		shape = ""  # its eyes are the point; the vowel mouths would swap them out
	# A "<face>_blink" mood is drowsy: eyes stay shut (mouth still lip-syncs)
	# and the normal blink becomes a brief flutter open.
	var drowsy := mood.ends_with("_blink")
	var face := mood.trim_suffix("_blink") if drowsy else mood
	var shut := (_blink_left <= 0.0) if drowsy else (_blink_left > 0.0)
	var key := shape if not shape.is_empty() else face
	var tex: Texture2D = faces.get(key + "_blink") if shut else null
	if tex == null:
		tex = faces.get(key, faces.get(face, faces.get("neutral")))
	face_part.set_front_texture(tex)
