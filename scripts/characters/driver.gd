class_name Driver
extends Node3D
## Base for every character sitting in a kart. The kart places the driver on
## its seat and calls drive() every frame with what the kart is doing; each
## character animates itself in its own game's style.
##
## state keys:
##   steer        -1..1, + = right (smoothed)
##   throttle     -1..1
##   speed_ratio  0..~1.3 (1 = top speed, more while boosting)
##   drifting     bool
##   drift_dir    -1 / 0 / 1
##   drift_tier   0..3 (mini-turbo charge level)
##   boosting     bool
##   airborne     bool
##   spinning     bool (spun out by a hit)
##   tricking     bool (doing a trick off a ramp)
##   events       Array[String] this frame: "hop", "land", "boost", "bump", "spin", "tier_up", "trick"
##   finished     bool (crossed the line in the top three: time for a victory
##                pose; may be missing)
##
## Expressions: every driver has a current `expression`, picked here from
## what's happening (and from express() calls, e.g. items later). Each
## character shows it its own way: faces, eyelids, face art, or (for the
## faceless) body language.
##   neutral     cruising
##   determined  drifting
##   smug        drifting with a full (tier 3) mini-turbo charged
##   happy       just got a boost
##   excited     in the air
##   angry       bumped, or just recovered from a spin-out
##   wince       hard landing (a split second)
##   shocked     the instant they're hit
##   dizzy       spinning out
##   sad         (only via express(), e.g. losing a place later)

const EXPRESSIONS := ["neutral", "determined", "smug", "happy", "excited", "angry", "wince", "shocked", "dizzy", "sad"]
## Highest priority first: a timed or state expression earlier in this list wins.
const _PRIORITY := ["shocked", "dizzy", "angry", "wince", "happy", "sad", "excited", "smug", "determined"]

## The kart this driver sits in. Set before _ready by Kart.set_driver().
var kart_body: KartBody
## Seconds since the race started (for idle motion).
var t := 0.0
## The face being pulled right now (see above).
var expression := "neutral"
## Seconds since the expression last changed.
var expression_time := 0.0
## Preview/testing: when set, always show this expression.
var forced_expression := ""

## Ramp trick progress: 0..1 while showing off off a ramp (the "trick"
## event), -1 otherwise. Each character has their own (see _on_trick,
## _trick_motion and their drive()); the default is a quick spin.
var trick := -1.0
## How long a trick takes (s). Characters set their own.
var trick_time := 0.6
## Victory pose progress: 0..1 while celebrating, -1 otherwise. It starts
## the moment they cross the line ("finished") and, while they stay
## finished (victory lap, podium, picked on character select), plays again
## every `cheer_gap` seconds. Each character has their own (see _on_cheer,
## _cheer_motion and their drive()).
var cheer := -1.0
## How long one victory pose takes (s). Characters set their own.
var cheer_time := 1.0
## Pause before it plays again (s); below 0, it plays once and that's it.
var cheer_gap := 1.5
## How many times the victory pose has played since crossing the line.
var cheer_count := 0
var _cheer_wait := 0.0
var _was_finished := false
## Where the driver sits in the seat (its transform before any trick moves it).
var _seat_xf := Transform3D()
var _seat_known := false
var _timed := {}   # expression -> seconds left
var _was_spinning := false


func drive(state: Dictionary, delta: float) -> void:
	t += delta
	if not _seat_known:
		_seat_known = true
		_seat_xf = transform
	# Ramp trick.
	if "trick" in state.get("events", []):
		trick = 0.0
		_on_trick()
	if trick >= 0.0:
		trick += delta / trick_time
		if trick >= 1.0:
			trick = -1.0
	# Victory pose.
	var finished: bool = state.get("finished", false)
	if finished and not _was_finished:
		cheer_count = 0
		_start_cheer()
	elif not finished:
		cheer = -1.0
	_was_finished = finished
	if cheer >= 0.0:
		cheer += delta / cheer_time
		if cheer >= 1.0:
			cheer = -1.0
			cheer_count += 1
			_cheer_wait = cheer_gap
	elif finished and cheer_gap >= 0.0:
		_cheer_wait -= delta
		if _cheer_wait <= 0.0:
			_start_cheer()
	var xf := Transform3D.IDENTITY
	if cheer >= 0.0:
		xf = _cheer_motion(cheer)
	if trick >= 0.0:
		xf = xf * _trick_motion(trick)
	transform = _seat_xf * xf
	_update_expression(state, delta)


## A ramp trick just started (sounds, a face...). Override per character.
func _on_trick() -> void:
	express("excited", trick_time + 0.3)


func _start_cheer() -> void:
	cheer = 0.0
	_on_cheer()


## A victory pose just started (sounds, a face...). Override per character.
func _on_cheer() -> void:
	express("happy", cheer_time + 0.3)


## How the whole driver moves in its seat during the victory pose, `p` =
## 0..1. The default is a spin on the spot; characters override this.
func _cheer_motion(p: float) -> Transform3D:
	return spin_about(Vector3(0, 0.5, 0), Basis(Vector3.UP, TAU * ease_cheer(p)))


## How the whole driver moves during a ramp trick, `p` = 0..1: a quick spin.
func _trick_motion(p: float) -> Transform3D:
	return spin_about(Vector3(0, 0.5, 0), Basis(Vector3.UP, TAU * ease_cheer(p)))


## Ease in and out, so a move starts and lands crisply.
static func ease_cheer(p: float) -> float:
	return smoothstep(0.0, 1.0, clampf(p, 0.0, 1.0))


## A rotation (or any basis) applied about `pivot` (driver space).
static func spin_about(pivot: Vector3, b: Basis) -> Transform3D:
	return Transform3D(Basis(), pivot) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis(), -pivot)


## Pull an expression for `secs` seconds (on top of whatever's going on).
func express(expr: String, secs := 1.0) -> void:
	_timed[expr] = maxf(float(_timed.get(expr, 0.0)), secs)


func _update_expression(state: Dictionary, delta: float) -> void:
	for k: String in _timed.keys():
		_timed[k] = float(_timed[k]) - delta
		if _timed[k] <= 0.0:
			_timed.erase(k)
	for e: String in state.get("events", []):
		match e:
			"spin":
				express("shocked", 0.35)
			"bump":
				express("angry", 0.9)
			"boost":
				express("happy", 1.1)
			"land":
				express("wince", 0.18)
	var spinning: bool = state.get("spinning", false)
	if _was_spinning and not spinning:
		express("angry", 1.2)
	_was_spinning = spinning

	var live := {}
	if spinning:
		live["dizzy"] = true
	if state.get("airborne", false):
		live["excited"] = true
	if state.get("drifting", false):
		live["smug" if int(state.get("drift_tier", 0)) >= 3 else "determined"] = true

	var pick := "neutral"
	for p: String in _PRIORITY:
		if _timed.has(p) or live.has(p):
			pick = p
			break
	if not forced_expression.is_empty():
		pick = forced_expression
	expression_time += delta
	if pick != expression:
		expression = pick
		expression_time = 0.0
		_on_expression(pick)


## Called when the expression changes. Characters show it here (or read
## `expression` every frame).
func _on_expression(_expr: String) -> void:
	pass


## Where the hands should go, in this driver's local space.
func grip_points() -> Array[Vector3]:
	if kart_body == null:
		return [Vector3(-0.15, 0.25, -0.4), Vector3(0.15, 0.25, -0.4)]
	var inv := global_transform.affine_inverse()
	return [inv * kart_body.wheel_grip_l.global_position, inv * kart_body.wheel_grip_r.global_position]


## The kart this driver is sitting in (null in a bare preview).
func kart() -> Kart:
	var n := get_parent()
	while n and not n is Kart:
		n = n.get_parent()
	return n as Kart


## Your item got someone. Override for a reaction.
func gloat() -> void:
	pass


## Say something in the driver's own voice (see CharacterVoice).
func say(event: String) -> void:
	var k := kart()
	if k and k.voice:
		k.voice.say(event)
