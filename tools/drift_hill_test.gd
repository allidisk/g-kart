extends Node3D
## Test: does drifting start going uphill? A flat run-up into a ramp at each
## angle; at several moments on the ramp, press drift with the stick held,
## and see if a drift starts. Run (silent, headless is fine):
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/drift_hill_test.tscn

const ANGLES := [0.0, 5.0, 10.0, 15.0, 20.0, 25.0]
const TRIES := 8
const RAMP_LEN := 120.0

var _kart: Kart
var _ok := {}


func _ready() -> void:
	process_physics_priority = -10   # (sets the controls before the kart reads them)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	var results := []
	for a: float in ANGLES:
		for curved in [false, true]:
			var won := 0
			var kept := 0
			var floor_at_press := 0
			var notes := []
			var air := 0
			var charge := 0.0
			for t in TRIES:
				var r: Dictionary = await _try(a, t * 0.12, curved)
				won += 1 if r.drift else 0
				kept += 1 if r.kept else 0
				floor_at_press += 1 if r.floor else 0
				air += int(r.air)
				charge += float(r.charge)
				if not r.kept:
					notes.append(r.why)
			results.append("DRIFTHILL %4.1f deg %s: started %d/%d, lasted %d/%d, air %.0f%% of the drift, charge %.2f %s" % [a, "curved" if curved else "flat  ", won, TRIES, kept, TRIES, 100.0 * air / (TRIES * 90.0), charge / TRIES, notes])
	for l: String in results:
		print(l)
	get_tree().quit()


## One try: a fresh ramp and kart; press drift `after` s onto the ramp.
func _try(angle: float, after: float, curved: bool) -> Dictionary:
	var world := Node3D.new()
	add_child(world)
	_slab(world, Vector3(0, -0.5, -20), Vector3(30, 1, 60), Basis())   # the run-up (z 10 .. -50)
	if curved:
		_curved_hill(world, angle)
	else:
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(angle))
		var half := RAMP_LEN * 0.5
		var c := Vector3(0, 0, -50) + tilt * Vector3(0, -0.5, -half)
		_slab(world, c, Vector3(30, 1, RAMP_LEN), tilt)
	_kart = Kart.new()
	_kart.engine_cc = 150
	_kart.setup(Roster.all()[0])
	world.add_child(_kart)
	_kart.global_position = Vector3(0, 0.1, 0)
	_kart.heading = 0.0
	await get_tree().physics_frame
	_kart.speed = _kart.max_speed
	_kart.throttle = 1.0
	# Drive up to the ramp, then `after` s up it.
	var t := 0.0
	while _kart.global_position.z > -50.0 and t < 8.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	for i in int(after * 60.0):
		await get_tree().physics_frame
	var r := {"floor": _kart.is_on_floor(), "drift": false, "kept": false, "why": "never started", "air": 0, "charge": 0.0}
	_kart.steer = 0.8
	_kart.drift_held = true
	for i in 90:   # 1.5 s, stick held
		await get_tree().physics_frame
		if not _kart.is_on_floor():
			r.air += 1
		if _kart.drifting:
			r.drift = true
			r.charge = _kart.drift_charge
		elif r.drift and r.why == "never started":
			r.why = "dropped at %.2f s (speed %.1f, ground %s)" % [i / 60.0, _kart.speed, _kart.is_on_floor()]
	r.kept = _kart.drifting
	if r.drift and r.kept:
		r.why = ""
	_kart.drift_held = false
	_kart.steer = 0.0
	world.queue_free()
	await get_tree().physics_frame
	return r


## A hill like the real tracks: a triangle mesh of 2 m strips easing from
## flat up to `angle` and (past the top) back down, as a ConcavePolygon.
func _curved_hill(parent: Node, angle: float) -> void:
	var pts := PackedVector3Array()
	var y := 0.0
	var prev := Vector3(0, 0, -50)
	var faces := PackedVector3Array()
	var z := -50.0
	while z > -50.0 - RAMP_LEN:
		var f := clampf((-50.0 - z) / 30.0, 0.0, 1.0)   # eases in over 30 m
		var slope := tan(deg_to_rad(angle)) * smoothstep(0.0, 1.0, f)
		var nz := z - 2.0
		var ny := y + slope * 2.0
		for x0: float in [-40.0, 0.0]:
			var x1 := x0 + 40.0
			faces.append_array([Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, ny, nz)])
			faces.append_array([Vector3(x0, y, z), Vector3(x1, ny, nz), Vector3(x0, ny, nz)])
		z = nz
		y = ny
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var poly := ConcavePolygonShape3D.new()
	poly.backface_collision = true
	poly.set_faces(faces)
	shape.shape = poly
	body.add_child(shape)
	parent.add_child(body)


func _slab(parent: Node, at: Vector3, size: Vector3, b: Basis) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.global_transform = Transform3D(b, at)
