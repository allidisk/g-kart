class_name TrickFlash
extends Node3D
## The flash when a kart does a ramp trick, so everyone can see it happen: a
## bright ring pops out round the kart and fades, tinted with the kart's
## paint, and a handful of four-point star glints fly off it. Rides along
## with the kart; frees itself when done.

const SHADER := preload("res://shaders/trick_flash.gdshader")
const TIME := 0.45
## Ring quad size (m): starts at, grows to.
const RING_SIZE := Vector2(1.6, 3.4)
const GLINTS := 6

var tint := Color.WHITE
var _t := 0.0
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _glints: Array[MeshInstance3D] = []
var _glint_dirs: Array[Vector3] = []
var _glint_mat: ShaderMaterial


func _ready() -> void:
	# Lightened toward white so even dark paint jobs flash bright.
	var c := tint.lerp(Color.WHITE, 0.35)
	_ring_mat = _mat(0, c)
	_ring = _quad(_ring_mat)
	_glint_mat = _mat(1, c)
	for i in GLINTS:
		var g := _quad(_glint_mat)
		_glints.append(g)
		var a := TAU * (float(i) + randf_range(-0.25, 0.25)) / GLINTS
		_glint_dirs.append(Vector3(cos(a), sin(a) * 0.8 + 0.25, randf_range(-0.3, 0.3)))
	_update()


func _mat(shape: int, c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("tint", c)
	return m


func _quad(m: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	_t += delta
	if _t >= TIME:
		queue_free()
		return
	_update()


func _update() -> void:
	var k := _t / TIME
	var out := 1.0 - pow(1.0 - k, 3.0)   # fast out, easing off
	_ring.scale = Vector3.ONE * lerpf(RING_SIZE.x, RING_SIZE.y, out)
	_ring_mat.set_shader_parameter("fade", 1.0 - k * k)
	_ring_mat.set_shader_parameter("thickness", lerpf(0.16, 0.06, k))
	for i in _glints.size():
		_glints[i].position = _glint_dirs[i] * lerpf(0.5, 1.7, out)
		var s := sin(minf(k * 1.4, 1.0) * PI) * 0.5
		_glints[i].scale = Vector3.ONE * maxf(s, 0.001)
	_glint_mat.set_shader_parameter("fade", 1.0 - k)
