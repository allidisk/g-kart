class_name Jumbotron
extends Node3D
## The centre-hung scoreboard over the rink: four screens showing a live
## camera on whoever is leading the race, with their name and the lap.
## The race sets `target`, `leader_name` and `caption` every frame.

const SCREEN := Vector2(12.0, 6.75)
const RES := Vector2i(640, 360)

var target: Node3D
var leader_name := ""
var caption := ""

var _viewport: SubViewport
var _cam: Camera3D
var _name_label: Label
var _caption_label: Label
var _cam_pos := Vector3.ZERO
var _cam_ready := false


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = RES
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.current = true
	_viewport.add_child(_cam)
	# On-screen graphics, broadcast style.
	var bar := ColorRect.new()
	bar.color = Color(0.05, 0.07, 0.2, 0.85)
	bar.position = Vector2(0, RES.y - 70)
	bar.size = Vector2(RES.x, 70)
	_viewport.add_child(bar)
	var tag := ColorRect.new()
	tag.color = Color("ffd23f")
	tag.position = Vector2(0, RES.y - 70)
	tag.size = Vector2(90, 70)
	_viewport.add_child(tag)
	var first := _label(40, Vector2(10, RES.y - 66), Color("1b1b40"))
	first.text = "1st"
	_name_label = _label(36, Vector2(104, RES.y - 64), Color.WHITE)
	_caption_label = _label(22, Vector2(RES.x - 210, RES.y - 52), Color("ffd23f"))
	var live := _label(22, Vector2(16, 12), Color("ff4a4a"))
	live.text = "● LIVE"

	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_texture = _viewport.get_texture()
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("1c1f2e")
	frame_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("ffd23f")
	trim.emission_enabled = true
	trim.emission = Color("ffb300")
	trim.emission_energy_multiplier = 0.8

	var w := SCREEN.x + 1.0
	var h := SCREEN.y + 1.0
	_box(Vector3(w, h, w), frame_mat, Vector3.ZERO)
	_box(Vector3(w + 0.4, 0.5, w + 0.4), trim, Vector3(0, h * 0.5 + 0.25, 0))
	_box(Vector3(w + 0.4, 0.5, w + 0.4), trim, Vector3(0, -h * 0.5 - 0.25, 0))
	# Smaller ring of screens below, and cables up to the roof.
	_box(Vector3(w * 0.7, 2.0, w * 0.7), frame_mat, Vector3(0, -h * 0.5 - 1.5, 0))
	for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_box(Vector3(0.12, 10.0, 0.12), frame_mat, Vector3(c.x * w * 0.4, h * 0.5 + 5.0, c.y * w * 0.4))
	for k in 4:
		var q := QuadMesh.new()
		q.size = SCREEN
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = screen_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := k * PI * 0.5
		mi.transform = Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0, w * 0.5 + 0.02))
		add_child(mi)


func _label(size: int, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_viewport.add_child(l)
	return l


func _box(size: Vector3, mat: Material, pos: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	_name_label.text = leader_name
	_caption_label.text = caption
	if target == null:
		return
	# TV camera: low and ahead of the leader's nose, swinging round to look back
	# at them, so you see their face.
	var fwd := -target.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	var want := target.global_position + fwd * 5.5 + side * 1.8 + Vector3.UP * 1.6
	if not _cam_ready:
		_cam_pos = want
		_cam_ready = true
	_cam_pos = _cam_pos.lerp(want, minf(delta * 4.0, 1.0))
	_cam.global_position = _cam_pos
	_cam.look_at(target.global_position + Vector3.UP * 0.9, Vector3.UP)


## Cut to a new subject (snaps the camera instead of swooping across the rink).
func cut_to(t: Node3D) -> void:
	if t != target:
		target = t
		_cam_ready = false
