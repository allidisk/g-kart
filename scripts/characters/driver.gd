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
##   events       Array[String] this frame: "hop", "land", "boost", "bump", "spin", "tier_up"
##   finished     bool (crossed the line: time for a victory pose; may be missing)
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

var _timed := {}   # expression -> seconds left
var _was_spinning := false


func drive(state: Dictionary, delta: float) -> void:
	t += delta
	_update_expression(state, delta)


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
