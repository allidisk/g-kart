class_name ChaseCamera
extends Camera3D
## Follows a kart from behind and a little above. Swings out a bit in drifts,
## pulls back and widens the view when boosting. Hold look-back to look behind.

@export var distance := 3.9
@export var height := 1.75
@export var look_height := 1.0
@export var base_fov := 70.0

var target: Kart
## Debug (--cam=rear): always look back, to see what gets dropped behind.
var force_rear := false
## Whose look-back button (split screen: that player's own device).
var device := GameInput.ANY
## Split screen: the kart on the lens is hidden from this view only, by its
## render layer (see SplitScreen), not for everyone.
var per_view := false
var _yaw := 0.0
var _pos := Vector3.ZERO
var _ready_once := false
var _lift := 0.0
var _hidden: Array[Kart] = []


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var want_yaw := target.heading
	if target.drifting:
		want_yaw += target.drift_dir * 0.18
	if not _ready_once:
		_yaw = want_yaw
		_ready_once = true
	_yaw = lerp_angle(_yaw, want_yaw, minf(delta * 4.5, 1.0))
	var back := 1.0
	if force_rear or GameInput.pressed("look_back", device):
		back = -1.0
	var dir := Vector3(sin(_yaw), 0.0, cos(_yaw)) * back
	var boost := 1.0 if target.boost_time > 0.0 else 0.0
	var speed_k := clampf(target.speed / target.max_speed, 0.0, 1.3)
	var dist := distance + speed_k * 0.4 + boost * 0.5
	var want_pos := target.global_position + dir * dist + Vector3.UP * height
	# Another kart right behind (where the camera sits)? Rise and pull in over
	# it rather than ending up inside it.
	var crowd := 0.0
	var others := _other_karts()
	for k in others:
		var d := Vector2(k.global_position.x - want_pos.x, k.global_position.z - want_pos.z).length()
		crowd = maxf(crowd, clampf((2.8 - d) / 2.0, 0.0, 1.0))
	_lift = move_toward(_lift, crowd, delta * (6.0 if crowd > _lift else 2.0))
	want_pos += Vector3.UP * _lift * 1.6 - dir * _lift * 1.0
	# Rigid along the ground (only the swing is smoothed), soft vertically.
	if _pos == Vector3.ZERO:
		_pos = want_pos
	_pos = Vector3(want_pos.x, lerpf(_pos.y, want_pos.y, minf(delta * 5.0, 1.0)), want_pos.z)
	global_position = _wall_safe(_pos)
	# Last resort: hide a kart that is practically on the lens.
	for k in others:
		var close := k.global_position.distance_to(_pos) < 1.5 or (k.global_position + Vector3.UP).distance_to(_pos) < 1.3
		if per_view:
			set_cull_mask_value(SplitScreen.kart_layer(k), not close)
		elif close and k.visual.visible:
			k.visual.visible = false
			_hidden.append(k)
		elif not close and k in _hidden:
			k.visual.visible = true
			_hidden.erase(k)
	look_at(target.global_position + Vector3.UP * look_height - dir * 2.0, Vector3.UP)
	fov = lerpf(fov, base_fov + speed_k * 8.0 + boost * 10.0, minf(delta * 4.0, 1.0))


## In tight hallways the camera can swing round behind a wall: if there's a
## wall between the driver and the camera, bring the camera in to this side of it.
func _wall_safe(p: Vector3) -> Vector3:
	var from := target.global_position + Vector3.UP * (look_height + 0.3)
	var q := PhysicsRayQueryParameters3D.create(from, p)
	q.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return p
	var c: Object = hit.collider
	if c == null or c is Kart or str(c.get_meta("surface", "")) != "wall":
		return p
	var at: Vector3 = hit.position
	return at + (from - at).normalized() * 0.45 + Vector3.UP * 0.25


func _other_karts() -> Array[Kart]:
	var out: Array[Kart] = []
	for n in get_tree().get_nodes_in_group("karts"):
		if n != target and n is Kart:
			out.append(n)
	return out
