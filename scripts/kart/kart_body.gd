class_name KartBody
extends Node3D
## The kart's look, assembled from its parts (KartParts: body, wheels,
## exhaust) around a shared bucket seat and steering wheel. Forward is -Z.
## Origin is on the ground between the wheels.
##
## Drivers sit on `seat` (hips) and put their hands on `wheel_grip_l/r`.

@export var paint := Color("ff7a1a")
@export var trim := Color("2b2f3a")
## {"body", "wheels", "exhaust"} part ids (see KartParts). Set before build().
var parts := {}
## Boost flame colours [core, outer], from the exhaust.
var flame_colors: Array = [Color("ffd23a"), Color("e8240f")]
## How far the chassis sits above the classic height (big wheels lift it).
var lift := 0.0
var _wheel_r := WHEEL_R
## Where the back axle is (z): a wheelie pivots round it.
var rear_z := REAR_Z
## A bike (two wheels in line, handlebars), not a kart.
var is_bike := false

const WHEEL_R := 0.27
## Rear wheel radius of the standard wheels (the height everything was built for).
const STANDARD_R := 0.29
## The furthest small wheels drop the chassis.
const LOWEST := -0.09
const TRACK_HALF := 0.58
const FRONT_Z := -0.62
const REAR_Z := 0.58

## Hips of the driver, in KartBody space.
var seat: Marker3D
## Steering wheel (turns with steering).
var steering_wheel: Node3D
var wheel_grip_l: Marker3D
var wheel_grip_r: Marker3D
var exhaust_l: Marker3D
var exhaust_r: Marker3D
var rear_wheel_l: Marker3D
var rear_wheel_r: Marker3D

var _wheels: Array[Node3D] = []
var _front_pivots: Array[Node3D] = []
var _spin := 0.0
var _rear_spin := 0.0
var _rear_wheels: Array[Node3D] = []
## Wheelspin blur: a pale disc over each rear tyre, fading in as they spin up.
var _blur_mat: StandardMaterial3D


var _built := false


func _ready() -> void:
	build()


## Builds the meshes (once). Safe to call before the node enters the tree.
func build() -> void:
	if _built:
		return
	_built = true
	parts = KartParts.clean(parts)
	var m := KartParts.mats(paint, trim)
	var dark: Material = m.dark
	var hub: Material = m.hub
	var wd: Dictionary = KartParts.WHEELS[parts.wheels]
	var rear_r: float = wd.r
	var wide_r: float = wd.wide
	# Big wheels lift the whole kart; small ones drop it.
	# (No lower than casters do: any more and the bodywork scrapes the road.)
	lift = maxf(rear_r - STANDARD_R, LOWEST)
	var chassis := Node3D.new()
	chassis.name = "Chassis"
	chassis.position.y = lift
	add_child(chassis)
	if KartParts.BODIES[parts.body].has("bike"):
		_build_bike(chassis, m, rear_r, wide_r)
		return

	KartParts.build_body(parts.body, chassis, m)
	# Every body shares the bucket seat and steering wheel, so every driver fits.
	Toon.add(chassis, Toon.soft_box(Vector3(0.56, 0.14, 0.5), 4.0), dark, Transform3D(Basis(), Vector3(0, 0.5, 0.26)), "SeatBase")
	# Kept low so the chase camera can see the driver.
	Toon.add(chassis, Toon.soft_box(Vector3(0.56, 0.36, 0.12), 4.0), dark,
		Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.66, 0.54)), "SeatBack")
	# The exhaust mounts behind the body's tail.
	var mount := Node3D.new()
	mount.name = "ExhaustMount"
	mount.position.z = float(KartParts.BODIES[parts.body].get("tail", 0.0))
	chassis.add_child(mount)
	var flame_at := KartParts.build_exhaust(parts.exhaust, mount, m)
	flame_colors = KartParts.EXHAUSTS[parts.exhaust].flame
	exhaust_l = Marker3D.new()
	exhaust_r = Marker3D.new()
	exhaust_l.position = flame_at[0]
	exhaust_r.position = flame_at[-1]
	mount.add_child(exhaust_l)
	mount.add_child(exhaust_r)

	# Steering column and wheel.
	Toon.add(chassis, Toon.tube(0.03, 0.03, 0.5, 8), dark,
		Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, 0.62, -0.28)), "Column")
	var wheel_mount := Node3D.new()
	wheel_mount.name = "WheelMount"
	wheel_mount.transform = Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(0, 0.8, -0.14))
	chassis.add_child(wheel_mount)
	steering_wheel = Node3D.new()
	steering_wheel.name = "SteeringWheel"
	wheel_mount.add_child(steering_wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.13
	torus.outer_radius = 0.18
	torus.rings = 24
	torus.ring_segments = 8
	Toon.add(steering_wheel, torus, dark, Transform3D.IDENTITY, "Rim")
	Toon.add(steering_wheel, Toon.box(Vector3(0.3, 0.03, 0.04)), dark, Transform3D.IDENTITY, "Spoke")
	Toon.add(steering_wheel, Toon.tube(0.05, 0.05, 0.05, 12), hub, Transform3D.IDENTITY, "Horn")
	wheel_grip_l = Marker3D.new()
	wheel_grip_l.position = Vector3(-0.155, 0, 0)
	steering_wheel.add_child(wheel_grip_l)
	wheel_grip_r = Marker3D.new()
	wheel_grip_r.position = Vector3(0.155, 0, 0)
	steering_wheel.add_child(wheel_grip_r)

	seat = Marker3D.new()
	seat.name = "Seat"
	seat.position = Vector3(0, 0.58, 0.3)
	chassis.add_child(seat)

	# Wheels (the wheels part). Fronts sit on steering pivots and run a bit smaller.
	rear_wheel_l = Marker3D.new()
	rear_wheel_r = Marker3D.new()
	for z: float in [FRONT_Z, REAR_Z]:
		for side: float in [-1.0, 1.0]:
			var pivot := Node3D.new()
			add_child(pivot)
			var w := Node3D.new()
			pivot.add_child(w)
			var wide := wide_r if z > 0 else wide_r * 0.8
			var r := rear_r if z > 0 else rear_r * 0.88
			pivot.position = Vector3(side * (TRACK_HALF + (wide - 0.3) * 0.5), r, z)
			KartParts.build_wheel(parts.wheels, w, r, wide, m)
			_wheels.append(w)
			if z < 0:
				_front_pivots.append(pivot)
			else:
				_rear_wheels.append(w)
				if _blur_mat == null:
					_blur_mat = StandardMaterial3D.new()
					_blur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					_blur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					_blur_mat.albedo_color = Color(0.85, 0.87, 0.92, 0.0)
				var blur := Toon.add(pivot, Toon.tube(r * 1.02, r * 1.02, wide + 0.05, 20), _blur_mat, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), "Blur")
				blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var mk := rear_wheel_l if side < 0 else rear_wheel_r
				mk.position = Vector3(side * TRACK_HALF, 0.05, z + 0.1)
				add_child(mk)
	_wheel_r = rear_r


## steer -1..1 (right +), speed in m/s, wheelspin 0..1 (rear wheels spinning
## on the spot: revving on the grid, or a stalled start).
func animate(steer: float, speed: float, delta: float, wheelspin := 0.0) -> void:
	_spin += speed * delta / _wheel_r
	# (Capped well below a blur so the bolt still reads as spinning at 30 fps.)
	_rear_spin += (speed / _wheel_r + wheelspin * 24.0) * delta
	for w in _wheels:
		w.rotation.x = -(_rear_spin if w in _rear_wheels else _spin)
	if _blur_mat:
		_blur_mat.albedo_color.a = wheelspin * 0.55
	for f in _front_pivots:
		f.rotation.y = lerp_angle(f.rotation.y, -steer * (0.3 if is_bike else 0.45), minf(delta * 14.0, 1.0))
	steering_wheel.rotation.y = lerp_angle(steering_wheel.rotation.y, -steer * 0.3 if is_bike else steer * 1.2, minf(delta * 12.0, 1.0))


## A bike (BikeParts): its frame and bodywork, two wheels in line (the front
## one on a fork that turns with the bars), the bars with the grips, the
## saddle, and the exhaust behind.
func _build_bike(chassis: Node3D, m: Dictionary, r: float, wide_r: float) -> void:
	is_bike = true
	rear_z = BikeParts.REAR_Z
	var def: Dictionary = KartParts.BODIES[parts.body]
	var fz := BikeParts.front_z(parts.body)
	KartParts.build_body(parts.body, chassis, m)
	# Exhaust behind, as on the karts (its tail moves it back or forward).
	var mount := Node3D.new()
	mount.name = "ExhaustMount"
	# (Lower and further in than on a kart: down beside the back wheel.)
	mount.position = Vector3(0, -0.2, float(def.get("tail", 0.0)) - 0.14)
	chassis.add_child(mount)
	var flame_at := KartParts.build_exhaust(parts.exhaust, mount, m)
	flame_colors = KartParts.EXHAUSTS[parts.exhaust].flame
	exhaust_l = Marker3D.new()
	exhaust_r = Marker3D.new()
	exhaust_l.position = flame_at[0]
	exhaust_r.position = flame_at[-1]
	mount.add_child(exhaust_l)
	mount.add_child(exhaust_r)
	# Bars: they turn (a little) with the steering. Grips where a kart's wheel is.
	steering_wheel = Node3D.new()
	steering_wheel.name = "Bars"
	steering_wheel.position = BikeParts.BAR
	chassis.add_child(steering_wheel)
	var gx := BikeParts.GRIP_X
	BikeParts.rod(steering_wheel, [Vector3(-gx, 0.02, 0.06), Vector3(-gx * 0.4, 0.0, 0.0), Vector3(gx * 0.4, 0.0, 0.0), Vector3(gx, 0.02, 0.06)], 0.022, m.metal, "Handlebar")
	for s: float in [-1.0, 1.0]:
		Toon.add(steering_wheel, Toon.tube(0.032, 0.032, 0.12, 10), m.dark, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * (gx - 0.04), 0.02, 0.06)), "Grip")
	var head := BikeParts.HEAD - BikeParts.BAR
	BikeParts.rod(steering_wheel, [Vector3.ZERO, head], 0.03, m.metal, "Stem")
	wheel_grip_l = Marker3D.new()
	wheel_grip_l.position = Vector3(-gx + 0.04, 0.02, 0.06)
	steering_wheel.add_child(wheel_grip_l)
	wheel_grip_r = Marker3D.new()
	wheel_grip_r.position = Vector3(gx - 0.04, 0.02, 0.06)
	steering_wheel.add_child(wheel_grip_r)
	seat = Marker3D.new()
	seat.name = "Seat"
	seat.position = BikeParts.SEAT
	chassis.add_child(seat)
	# Wheels, in line, a little narrower than a kart's.
	var wide := wide_r * 0.75
	rear_wheel_l = Marker3D.new()
	rear_wheel_r = Marker3D.new()
	for z: float in [fz, BikeParts.REAR_Z]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, r, z)
		add_child(pivot)
		var w := Node3D.new()
		pivot.add_child(w)
		KartParts.build_wheel(parts.wheels, w, r, wide, m)
		_wheels.append(w)
		if z < 0.0:
			_front_pivots.append(pivot)
			if def.get("fork", true):
				# The fork, up from the axle to the head (turns with the wheel).
				var top := Vector3(0, BikeParts.HEAD.y + lift - r, BikeParts.HEAD.z - z)
				for s: float in [-1.0, 1.0]:
					BikeParts.rod(pivot, [Vector3(s * (wide * 0.5 + 0.03), 0, 0), Vector3(s * 0.05, top.y, top.z)], 0.024, m.chrome, "Fork")
		else:
			_rear_wheels.append(w)
			_blur_mat = StandardMaterial3D.new()
			_blur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_blur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_blur_mat.albedo_color = Color(0.85, 0.87, 0.92, 0.0)
			var blur := Toon.add(pivot, Toon.tube(r * 1.02, r * 1.02, wide + 0.05, 20), _blur_mat, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), "Blur")
			blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for mk: Marker3D in [rear_wheel_l, rear_wheel_r]:
				mk.position = Vector3(-0.1 if mk == rear_wheel_l else 0.1, 0.05, z + 0.1)
				add_child(mk)
	_wheel_r = r
