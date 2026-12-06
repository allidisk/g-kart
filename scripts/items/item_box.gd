class_name ItemBox
extends Node3D
## An item box: a wrapped gift box with a ribbon and bow, spinning and bobbing
## over the ice. Drive through it to take an item (ItemSystem checks that).
## It pops when taken and grows back a few seconds later.

const SIZE := 1.25
const RESPAWN := 3.0
## Wrapping paper / ribbon pairs, picked per box.
const PAPERS := [
	[Color("ff5fa2"), Color("ffd23f")],
	[Color("3fb6ff"), Color("ffffff")],
	[Color("6fe36f"), Color("ff5fa2")],
	[Color("ffd23f"), Color("3a5bff")],
	[Color("b47bff"), Color("6fe3e0")],
]

var palette := 0
var taken := false

var _model: Node3D
var _t := 0.0
var _respawn_t := 0.0


func _ready() -> void:
	_t = randf() * 10.0
	_model = Node3D.new()
	add_child(_model)
	var p: Array = PAPERS[palette % PAPERS.size()]
	var paper := Toon.mat(p[0], 3.0, 0.35, 0.15)
	var ribbon := Toon.mat(p[1], 2.0, 0.5, 0.1)
	var s := SIZE
	Toon.add(_model, Toon.soft_box(Vector3(s, s * 0.9, s), 6.0), paper)
	# Ribbon bands round the box both ways, and over the top.
	Toon.add(_model, Toon.box(Vector3(s * 1.02, s * 0.92, s * 0.2)), ribbon)
	Toon.add(_model, Toon.box(Vector3(s * 0.2, s * 0.92, s * 1.02)), ribbon)
	# Bow: two loops and a knot.
	for side: float in [-1.0, 1.0]:
		var loop := Toon.add(_model, Toon.capsule(s * 0.13, s * 0.5), ribbon)
		loop.transform = Transform3D(Basis(Vector3.FORWARD, side * 1.0), Vector3(side * s * 0.17, s * 0.55, 0))
	Toon.add(_model, Toon.ball(s * 0.12), ribbon, Transform3D(Basis(), Vector3(0, s * 0.5, 0)))
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	if taken:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			taken = false
			_model.visible = true
			_model.scale = Vector3.ONE * 0.05
			create_tween().tween_property(_model, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	_model.position.y = 1.0 + sin(_t * 2.6) * 0.18
	_model.rotation = Vector3(sin(_t * 1.3) * 0.18, _t * 1.4, cos(_t * 1.1) * 0.12)


## Pop! Gone until it grows back.
func take() -> void:
	taken = true
	_respawn_t = RESPAWN
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3.ONE * 1.5, 0.08)
	tw.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.12)
	tw.tween_callback(func() -> void: _model.visible = false)
