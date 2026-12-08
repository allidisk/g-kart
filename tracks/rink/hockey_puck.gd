class_name HockeyPuck
extends RigidBody3D
## A kart-sized puck for Kart Hockey: slides on the ice and bounces off the
## boards, nets, walls and bumpers (Godot physics), but karts don't collide
## with it as a body: KartHockey shoves it when a kart drives into it, so it
## takes the kart's speed (a proper shot) instead of stopping the kart dead.

const RADIUS := 1.0
const HEIGHT := 0.5
const MAX_SPEED := 48.0
## Height of the puck's centre (its underside just clear of the ice).
const RIDE_Y := 0.32

## Whose kart touched it last (the goal goes to their team).
var last_touch: Kart
var _move_to := Vector3.INF
var _set_vel := Vector3.INF
var _nudge := Vector3.ZERO
## The arena's ground height at a world (x, z), for arenas that aren't flat (the
## skate park): the puck rides over its ramps and through its bowl, slides
## back down slopes, and bounces off anything too steep to climb. Unset: flat.
var ground := Callable()


func _init() -> void:
	mass = 2.0
	gravity_scale = 0.0
	linear_damp = 0.45
	angular_damp = 2.0
	continuous_cd = true
	can_sleep = false
	axis_lock_linear_y = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	collision_layer = 8
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.6
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = HEIGHT
	cs.shape = cyl
	add_child(cs)
	Toon.add(self, Toon.tube(RADIUS, RADIUS, HEIGHT, 32), Toon.mat(Color("17171c"), 3.0, 0.5))
	# A light band round the edge, so it reads against the dark boards too.
	Toon.add(self, Toon.tube(RADIUS + 0.02, RADIUS + 0.02, HEIGHT * 0.3, 32), Toon.mat(Color("ffd23a"), 0.0, 0.3, 0.4))


## Puts it somewhere else at once, moving at `v` (teleporters, faceoffs).
func teleport(p: Vector3, v: Vector3) -> void:
	_move_to = Vector3(p.x, RIDE_Y + (float(ground.call(p.x, p.z)) if ground.is_valid() else 0.0), p.z)
	_set_vel = Vector3(v.x, 0.0, v.z)


## Sets its velocity this step (a kart shoving it).
func shove(v: Vector3, push_out := Vector3.ZERO) -> void:
	_set_vel = Vector3(v.x, 0.0, v.z).limit_length(MAX_SPEED)
	_nudge += Vector3(push_out.x, 0.0, push_out.z)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var xf := state.transform
	if _move_to != Vector3.INF:
		xf.origin = _move_to
		_move_to = Vector3.INF
	xf.origin += _nudge
	_nudge = Vector3.ZERO
	if ground.is_valid():
		_follow_ground(state, xf)
	else:
		xf.origin.y = RIDE_Y
		state.transform = xf
	if _set_vel != Vector3.INF:
		state.linear_velocity = _set_vel
		_set_vel = Vector3.INF
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)


const CLIMB := 0.9       # a step up this big (over the puck's radius) is a wall
const SLIDE_G := 7.0     # how hard it slides back down slopes


func _follow_ground(state: PhysicsDirectBodyState3D, xf: Transform3D) -> void:
	var o := xf.origin
	var g: float = ground.call(o.x, o.z)
	var v := state.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	# Downhill pull, from the slope under it.
	var gx: float = (float(ground.call(o.x + 0.5, o.z)) - float(ground.call(o.x - 0.5, o.z)))
	var gz: float = (float(ground.call(o.x, o.z + 0.5)) - float(ground.call(o.x, o.z - 0.5)))
	if absf(gx) < CLIMB and absf(gz) < CLIMB:
		flat -= Vector3(gx, 0.0, gz) * SLIDE_G * state.step
	# Too steep ahead (a deck's edge, a kicker's back): bounce off it.
	if flat.length() > 0.1:
		var ahead := o + flat.normalized() * RADIUS
		if float(ground.call(ahead.x, ahead.z)) - g > CLIMB:
			var nx: float = float(ground.call(ahead.x - 0.5, ahead.z)) - float(ground.call(ahead.x + 0.5, ahead.z))
			var nz: float = float(ground.call(ahead.x, ahead.z - 0.5)) - float(ground.call(ahead.x, ahead.z + 0.5))
			var n := Vector3(nx, 0.0, nz).normalized()
			if n.length() < 0.5 or n.dot(flat) > 0.0:
				n = -flat.normalized()
			flat = (flat - 2.0 * flat.dot(n) * n) * 0.6
	# Ride the surface (dropping off an edge: fall, don't teleport down).
	var want := g + RIDE_Y
	o.y = want if want > o.y else maxf(want, o.y - 14.0 * state.step)
	xf.origin = o
	state.transform = xf
	state.linear_velocity = flat
