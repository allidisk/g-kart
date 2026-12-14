class_name StarPieces
extends Node3D
## Star Pieces (Small Round World): a handful of five rainbow crystals that
## circle your kart. Each press throws one straight ahead (or backwards, like
## any thrown item). One or two only make a kart stumble; the third from the
## same handful to land on it spins it out.
##
## Online, the thrower's machine sends every throw ("star_shot").

const COUNT := 5
const GAP := 0.16        # fastest they can be thrown (s)
const KEEP := 6.0        # unused ones drift off after this long (s)
const SPEED := 50.0
const LIFE := 1.15
const STUMBLE := 0.45
const SPIN := 1.2
## The rainbow, for sparkles.
const COLORS: Array[Color] = [Color(1.0, 0.85, 0.3), Color(0.45, 0.85, 1.0), Color(1.0, 0.5, 0.7), Color(0.6, 1.0, 0.5), Color(0.8, 0.6, 1.0)]

var system: ItemSystem
var kart: Kart
var left := COUNT
## Kart -> how many of this handful have hit it (shared with the shots).
var hits := {}
var _idle := 0.0
var _cool := 0.0
var _turn := 0.0
var _was := true
var _first := true
var _models: Array[Node3D] = []


func _ready() -> void:
	kart.item_active = "star_pieces"
	for i in COUNT:
		var m := ItemModels.star_piece(0.26, randi() % 5000)
		add_child(m)
		m.scale = Vector3.ONE * 0.01
		_models.append(m)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(kart):
		queue_free()
		return
	_idle += delta
	_cool -= delta
	if not kart.remote:
		var pressed := kart.use_item and not _was
		_was = kart.use_item
		# (The press that brought them out throws the first.)
		if (pressed or _first) and left > 0 and _cool <= 0.0 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0:
			_first = false
			system.throw_star(kart)
	if left <= 0 or _idle > KEEP + (1.0 if kart.remote else 0.0) or kart.finished or kart.rescue_time > 0.0:
		kart.item_active = ""
		queue_free()


## One's been thrown (or, online, we've heard it was).
func took_one() -> void:
	left -= 1
	_idle = 0.0
	_cool = GAP
	if left >= 0 and left < _models.size():
		_models[left].visible = false


func _process(delta: float) -> void:
	if not is_instance_valid(kart):
		return
	global_position = kart.global_position
	_turn += delta * 2.6
	var blink := _idle > KEEP - 1.5 and fmod(_idle, 0.2) < 0.08
	for i in _models.size():
		var m := _models[i]
		var a := _turn + TAU * i / COUNT
		m.position = Vector3(cos(a) * 1.35, 0.75 + sin(_turn * 2.0 + i) * 0.12, sin(a) * 1.35)
		m.rotation = Vector3(0.3, _turn * 1.7 + i, 0.2)
		m.scale = m.scale.move_toward(Vector3.ONE * (0.4 if blink else 1.0), delta * 5.0)


# --- Sparkles ----------------------------------------------------------------------

static var _speck_mesh: ArrayMesh
static var _rainbow_ramp: Gradient


## A puff of little stars at `at`: rainbow, or all one `color`.
static func sparkle(parent: Node, at: Vector3, count := 14, speed := 4.0, color := Color(0, 0, 0, 0)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = 0.5
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -5, 0)
	p.mesh = _speck()
	p.scale_amount_min = 0.5
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	if color.a > 0.0:
		p.color = color
	else:
		p.color_initial_ramp = _rainbow()
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _speck() -> ArrayMesh:
	if _speck_mesh == null:
		_speck_mesh = SoftToon.star(0.16, 0.06, 0.05)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		_speck_mesh.surface_set_material(0, m)
	return _speck_mesh


static func _rainbow() -> Gradient:
	if _rainbow_ramp == null:
		_rainbow_ramp = Gradient.new()
		_rainbow_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
		_rainbow_ramp.colors = PackedColorArray(COLORS)
	return _rainbow_ramp


# --- A thrown one ------------------------------------------------------------------

## One thrown Star Piece: straight on, following the road up and down, until
## it meets a kart or a wall or fizzles out.
class Shot extends Node3D:
	var system: ItemSystem
	var owner_kart: Kart
	var velocity := Vector3.ZERO
	var hits := {}
	var _age := 0.0
	var _model: Node3D

	func _ready() -> void:
		_model = ItemModels.star_piece(0.3, randi() % 5000)
		add_child(_model)
		var trail := CPUParticles3D.new()
		trail.amount = 16
		trail.lifetime = 0.28
		trail.local_coords = false
		trail.gravity = Vector3.ZERO
		trail.spread = 180.0
		trail.initial_velocity_max = 0.6
		trail.mesh = StarPieces._speck()
		trail.scale_amount_min = 0.4
		trail.scale_amount_max = 0.9
		trail.color_initial_ramp = StarPieces._rainbow()
		add_child(trail)

	func _physics_process(delta: float) -> void:
		_age += delta
		_model.rotate(Vector3(0.3, 1.0, 0.2).normalized(), delta * 14.0)
		var space := get_world_3d().direct_space_state
		var ex: Array[RID] = []
		for k in system.race.karts:
			ex.append(k.get_rid())
		var step := velocity * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.2)
		q.exclude = ex
		var wall := space.intersect_ray(q)
		if not wall.is_empty() and absf((wall.normal as Vector3).y) < 0.6:
			burst()
			return
		global_position += step
		# Skim the road (up and over hills; out over a drop it keeps going).
		var dq := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 3.0)
		dq.exclude = ex
		var g := space.intersect_ray(dq)
		if not g.is_empty():
			global_position.y = move_toward(global_position.y, (g.position as Vector3).y + 0.65, 18.0 * delta)
		for k in system.race.karts:
			if k == owner_kart or k.spin_time > 0.0 or k.carried:
				continue
			if ItemSystem._flat_dist(k.global_position, global_position) < 1.45:
				if not system.guard(k, global_position - velocity * 0.05):
					_hit(k)
				burst()
				return
		if _age > LIFE:
			burst()

	func _hit(k: Kart) -> void:
		var n := int(hits.get(k, 0)) + 1
		hits[k] = n
		Sfx.at(k, "star_hit", 0.0, 1.0 + 0.12 * n, true)
		if n >= 3:
			hits[k] = 0
			system.hit(k, SPIN, owner_kart)
			return
		if not system.strike(k, owner_kart, false):
			return
		k.speed *= 0.6
		k.skid(STUMBLE)
		if k.driver:
			k.driver.express("shocked", 0.6)
		if system._log:
			print("STARHIT %6.2f %s by %s (%d)" % [system.race.race_time, ItemSystem._id(k), ItemSystem._id(owner_kart), n])

	func burst() -> void:
		StarPieces.sparkle(system, global_position)
		queue_free()
