class_name ToonArm
extends Node3D
## A cartoon arm: upper arm + forearm (sleeve tubes) and a hand on the end,
## bent at the elbow so the hand lands on a target (two-bone reach). Add it
## anywhere; call reach() every frame with global positions.

var upper_len := 0.24
var fore_len := 0.24
var radius := 0.045
var _upper: Node3D
var _fore: Node3D
## The hand (add a glove/fist mesh as a child). Its -Z points along the forearm.
var hand: Node3D


func build(sleeve: Material, cuff: Material = null) -> void:
	_upper = Node3D.new()
	add_child(_upper)
	Toon.add(_upper, Toon.capsule(radius, upper_len + radius * 2.0), sleeve, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -upper_len * 0.5)))
	_fore = Node3D.new()
	add_child(_fore)
	Toon.add(_fore, Toon.capsule(radius * 0.95, fore_len + radius * 2.0), sleeve, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -fore_len * 0.5)))
	if cuff:
		Toon.add(_fore, Toon.tube(radius * 1.15, radius * 1.15, radius * 1.1, 14), cuff, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -fore_len + radius * 0.3)))
	hand = Node3D.new()
	add_child(hand)


## Shoulder at `shoulder`, hand toward `target` (global), elbow bending toward `pole`.
func reach(shoulder: Vector3, target: Vector3, pole: Vector3) -> void:
	var to := target - shoulder
	var dist := clampf(to.length(), 0.05, (upper_len + fore_len) * 0.999)
	var dir := to.normalized()
	# Law of cosines for the angle at the shoulder.
	var a := upper_len
	var b := fore_len
	var cos_s := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var perp := (pole - dir * pole.dot(dir))
	perp = perp.normalized() if perp.length() > 0.001 else Vector3.UP
	var elbow := shoulder + (dir * cos_s + perp * sqrt(1.0 - cos_s * cos_s)) * a
	var wrist := shoulder + dir * dist
	_aim(_upper, shoulder, elbow)
	_aim(_fore, elbow, wrist)
	_aim(hand, wrist, wrist + (wrist - elbow))


func _aim(n: Node3D, from: Vector3, to: Vector3) -> void:
	var fwd := (to - from)
	if fwd.length() < 0.0001:
		return
	var z := -fwd.normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	n.global_transform = Transform3D(Basis(x, y, z), from)
