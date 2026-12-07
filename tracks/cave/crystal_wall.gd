class_name CaveCrystalWall
extends Node3D
## The crystal wall across the shortcut (Cave Circuit). Solid (karts bump
## off it) until an item breaks it, as Shardlings do in Project Seedling:
## a spikeball, Paper Plane, Sprout Swarm or Homing Bomb flying into it, or
## a Shockwave or the bomb's blast reaching it. It shatters, the shortcut is
## open, and after a while it grows back (once nobody's standing in it).
## Placed with its local x across the shortcut, z along it.

const REGROW := 25.0
const GROW_TIME := 1.2
const DEPTH := 2.4
const HEIGHT := 7.0

var width := 17.0
var race: Node
var broken := false
var _timer := 0.0
var _grow := 1.0
var _crystals: Node3D
var _body: StaticBody3D
var _light: OmniLight3D
var _shards: CPUParticles3D
## CPU karts stalled against the wall: how long (see _unstick).
var _pressed := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(w: float) -> void:
	width = w
	_crystals = Node3D.new()
	add_child(_crystals)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tones := [Color(0.62, 0.45, 1.0), Color(0.75, 0.6, 1.0), Color(0.5, 0.85, 1.0)]
	var count := 9
	for i in count:
		var x := lerpf(-width * 0.5 + 1.0, width * 0.5 - 1.0, float(i) / (count - 1)) + rng.randf_range(-0.6, 0.6)
		var h := HEIGHT * rng.randf_range(0.75, 1.15)
		var r := rng.randf_range(1.1, 1.7)
		var mat := Toon.mat(tones[i % tones.size()], 3.0, 0.6, 0.55)
		var prism := Toon.add(_crystals, Toon.tube(r * 0.25, r, h, 6), mat,
			Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.25, 0.25)).rotated(Vector3.UP, rng.randf() * TAU), Vector3(x, h * 0.5, rng.randf_range(-0.5, 0.5))))
		prism.name = "Crystal"
	# The crack the Shardling started (a hint: something can break this).
	var crack := StandardMaterial3D.new()
	crack.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack.albedo_color = Color(1, 1, 1)
	for k in 4:
		Toon.add(_crystals, Toon.box(Vector3(0.12, 1.6, 0.12)), crack,
			Transform3D(Basis(Vector3.BACK, 0.5 * (1 if k % 2 == 0 else -1)), Vector3(-0.6 + k * 0.4, 1.4 + k * 0.9, -1.75)))
	_body = StaticBody3D.new()
	_body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, HEIGHT, DEPTH)
	cs.shape = box
	cs.position.y = HEIGHT * 0.5
	_body.add_child(cs)
	add_child(_body)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 0.5, 1.0)
	_light.light_energy = 2.0
	_light.omni_range = 26.0
	_light.position = Vector3(0, 4, -4)
	add_child(_light)
	_shards = CPUParticles3D.new()
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 60
	_shards.lifetime = 1.6
	_shards.explosiveness = 0.95
	_shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_shards.emission_box_extents = Vector3(width * 0.5, HEIGHT * 0.5, 1.0)
	_shards.position.y = HEIGHT * 0.5
	_shards.direction = Vector3.UP
	_shards.spread = 70.0
	_shards.initial_velocity_min = 6.0
	_shards.initial_velocity_max = 14.0
	_shards.gravity = Vector3(0, -22, 0)
	_shards.scale_amount_min = 0.5
	_shards.scale_amount_max = 1.2
	var shard := BoxMesh.new()
	shard.size = Vector3(0.35, 0.6, 0.2)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.75, 0.6, 1.0)
	shard.material = sm
	_shards.mesh = shard
	add_child(_shards)


## Something at track-local `p` (an item; a blast of `radius`): close enough
## to the wall, and it shatters. True if it did.
func touch(p: Vector3, radius: float) -> bool:
	if broken:
		return false
	var q := transform.affine_inverse() * p
	var dx := maxf(absf(q.x) - width * 0.5, 0.0)
	var dz := maxf(absf(q.z) - DEPTH * 0.5, 0.0)
	var dy := maxf(maxf(-q.y, q.y - HEIGHT), 0.0)
	var reach := radius if radius > 0.0 else 2.2
	if Vector3(dx, dy, dz).length() > reach:
		return false
	shatter()
	return true


func shatter() -> void:
	broken = true
	_timer = REGROW
	_crystals.visible = false
	_body.collision_layer = 0
	_light.light_energy = 0.4
	_shards.restart()
	Sfx.at(self, "crystal_break")
	if _log:
		print("CRYSTAL broken")


func _physics_process(delta: float) -> void:
	if broken:
		_timer -= delta
		if _timer <= 0.0 and not _someone_in_it():
			broken = false
			_grow = 0.0
			_crystals.visible = true
			_body.collision_layer = 1
			if _log:
				print("CRYSTAL regrown")
	elif race != null:
		_unstick(delta)
	if _grow < 1.0:
		_grow = minf(_grow + delta / GROW_TIME, 1.0)
		_crystals.scale = Vector3(1, maxf(_grow, 0.02), 1)
		_light.light_energy = lerpf(0.4, 2.0, _grow)


## A CPU nosing about against the wall (it carried on at the fork, or came
## up the shortcut the wrong way) doesn't know to back out and go round:
## after a moment, put it back on the track.
func _unstick(delta: float) -> void:
	var xf: Transform3D = (get_parent() as Node3D).global_transform * transform
	for k: Kart in race.karts:
		var cpu := false
		for c in k.get_children():
			cpu = cpu or c is KartCPU
		var local := xf.affine_inverse() * k.global_position
		var by_it := absf(local.x) < width * 0.5 + 1.0 and absf(local.z) < DEPTH * 0.5 + 4.0
		if cpu and by_it and absf(k.speed) < 6.0 and k.rescue_time <= 0.0:
			_pressed[k] = float(_pressed.get(k, 0.0)) + delta
			if float(_pressed[k]) > 2.5:
				_pressed.erase(k)
				k.respawn()
				if _log:
					print("CRYSTAL unstuck %s" % k.name)
		else:
			_pressed.erase(k)


func _someone_in_it() -> bool:
	if race == null:
		return false
	var xf: Transform3D = (get_parent() as Node3D).global_transform * transform
	for k: Kart in race.karts:
		var local := xf.affine_inverse() * k.global_position
		if absf(local.x) < width * 0.5 + 2.0 and absf(local.z) < DEPTH * 0.5 + 3.0:
			return true
	return false
