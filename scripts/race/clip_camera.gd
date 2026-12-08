class_name ClipCamera
extends Camera3D
## A TV-style camera for recording preview clips (race --clip): cuts between
## a chase shot, a front shot that shows the driver's face, and a low side
## shot, a few seconds each. Give it a `pool` of karts (race --clip=attract)
## and it picks a new racer at every cut, preferring ones in a scrap.

const SHOT_TIME := 3.0

var target: Kart
var pool: Array[Kart] = []
var _cut := -1
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _shot := -1
var _pos := Vector3.ZERO
var _look := Vector3.ZERO


func _process(delta: float) -> void:
	if target == null:
		return
	_t += delta
	var cut := int(_t / SHOT_TIME)
	if cut != _cut:
		_cut = cut
		if not pool.is_empty():
			target = _pick()
			_shot = -1   # snap to the new racer
	var shot := cut % 3
	var fwd := -target.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	var at := target.global_position
	var p: Vector3
	var look: Vector3
	match shot:
		0:  # chase, a little high
			p = at - fwd * 4.6 + Vector3.UP * 1.9
			look = at + fwd * 3.0 + Vector3.UP * 0.9
			fov = 56.0
		1:  # out front looking back: the driver's face
			p = at + fwd * 5.8 + side * 1.9 + Vector3.UP * 1.5
			look = at + Vector3.UP * 0.95
			fov = 50.0
		_:  # low, alongside
			p = at + side * 3.6 + fwd * 1.6 + Vector3.UP * 0.7
			look = at + fwd * 1.2 + Vector3.UP * 0.7
			fov = 55.0
	# Never behind or inside something solid (furniture in the arenas): pull
	# in to just short of it.
	var from := at + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, p)
	q.collision_mask = 1
	q.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and not (hit.collider is Kart):
		p = from + ((hit.position as Vector3) - from) * 0.85
	if shot != _shot:
		_shot = shot
		_pos = p
		_look = look
	_pos = _pos.lerp(p, minf(delta * 16.0, 1.0))
	_look = _look.lerp(look, minf(delta * 18.0, 1.0))
	global_position = _pos
	look_at(_look, Vector3.UP)


## A racer worth watching: someone with another kart close by, if possible.
func _pick() -> Kart:
	var busy: Array[Kart] = []
	for k in pool:
		if k == target:
			continue
		for o in pool:
			if o != k and k.global_position.distance_to(o.global_position) < 10.0:
				busy.append(k)
				break
	var from := busy if not busy.is_empty() else pool
	return from[_rng.randi() % from.size()]
