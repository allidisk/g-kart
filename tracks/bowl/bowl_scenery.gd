extends Node3D
## Share Bowl's glass piece: the bulb with its water, the neck with its ice
## nubs and red rim, the foot, the white bowl and the arm between them. All
## glass is see-through and has nothing solid in it (the road's own shelf and
## rails are what you drive on), so items fly through it too.

const RED := Color("e0382a")
const QUARTZ := Color(0.96, 0.95, 0.94)
const SEGS := 72

var track: BowlTrack
var _bubbles: Array[Node3D] = []
var _time := 0.0


func build(t: BowlTrack) -> void:
	track = t
	_bulb()
	_water()
	_rim()
	_nubs()
	_bowl()
	_arm()


func _process(delta: float) -> void:
	_time += delta


# --- Helpers ---------------------------------------------------------------------------

func glass_mat(alpha := 0.11, edge := 0.65) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://tracks/bowl/bowl_glass.gdshader")
	m.set_shader_parameter("base_alpha", alpha)
	m.set_shader_parameter("edge_alpha", edge)
	return m


## A shape turned round the upright axis through `c`: profile = [radius, y]
## pairs, bottom to top. `skip(angle, y)` leaves faces out (holes).
static func lathe(profile: PackedVector2Array, c := Vector3.ZERO, segs := SEGS, skip := Callable(), both := false) -> ArrayMesh:
	var mesh := _lathe_side(profile, c, segs, skip, [0, 1, 2, 0, 2, 3], null)
	if both:   # (seen from either side: a copy facing the other way)
		mesh = _lathe_side(profile, c, segs, skip, [0, 2, 1, 0, 3, 2], mesh)
	return mesh


static func _lathe_side(profile: PackedVector2Array, c: Vector3, segs: int, skip: Callable, order: Array, into: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		for k in profile.size() - 1:
			var p := profile[k]
			var q := profile[k + 1]
			if skip.is_valid() and bool(skip.call((a0 + a1) * 0.5, (p.y + q.y) * 0.5)):
				continue
			var v := [
				[Vector3(cos(a0) * p.x, p.y, sin(a0) * p.x), Vector2(float(s) / segs, p.y / 100.0)],
				[Vector3(cos(a1) * p.x, p.y, sin(a1) * p.x), Vector2(float(s + 1) / segs, p.y / 100.0)],
				[Vector3(cos(a1) * q.x, q.y, sin(a1) * q.x), Vector2(float(s + 1) / segs, q.y / 100.0)],
				[Vector3(cos(a0) * q.x, q.y, sin(a0) * q.x), Vector2(float(s) / segs, q.y / 100.0)],
			]
			for i: int in order:
				st.set_uv(v[i][1])
				st.add_vertex(c + (v[i][0] as Vector3))
	st.generate_normals()
	return st.commit(into) if into else st.commit()


func _no_shadow(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("fly_through", true)
	return mi


# --- The bulb and neck -----------------------------------------------------------------

func _bulb() -> void:
	var prof := PackedVector2Array()
	var y := BowlTrack.FOOT_Y + 0.6
	while y < BowlTrack.NECK_TOP - 7.9:
		prof.append(Vector2(BowlTrack.glass_r(y), y))
		y += 2.0 if BowlTrack.glass_r(y) > BowlTrack.NECK_GLASS + 0.1 else 8.0
	prof.append(Vector2(BowlTrack.NECK_GLASS, BowlTrack.NECK_TOP - 8.0))
	prof[0].x = 0.0   # (closed underneath)
	# A hole where the arm comes in through the wall.
	var arm_in := _arm_hole_bulb()
	var hole := func(a: float, h: float) -> bool:
		return absf(angle_difference(a, arm_in.x)) < 0.17 and absf(h - arm_in.y) < 11.0
	_no_shadow(Toon.add(self, lathe(prof, Vector3.ZERO, SEGS, hole), glass_mat(), Transform3D.IDENTITY, "Glass"))
	# The foot: a thick round glass plate.
	var foot := PackedVector2Array([Vector2(0, BowlTrack.FOOT_Y - 4.0), Vector2(78, BowlTrack.FOOT_Y - 4.0), Vector2(80, BowlTrack.FOOT_Y - 2.0), Vector2(76, BowlTrack.FOOT_Y + 0.4), Vector2(0, BowlTrack.FOOT_Y + 0.4)])
	_no_shadow(Toon.add(self, lathe(foot), glass_mat(0.3, 0.5), Transform3D.IDENTITY, "Foot"))


## Where the arm's middle line crosses the bulb's wall: [angle round (rad), height].
func _arm_hole_bulb() -> Vector2:
	var span := track.span_of("arm")
	for i in range(span.y, span.x, -1):
		var p := track.points[i]
		if Vector2(p.x, p.z).length() > BowlTrack.glass_r(p.y + 3.0):
			return Vector2(atan2(p.z, p.x), p.y + 3.0)
	return Vector2(0.0, -100.0)


func _water() -> void:
	var r := BowlTrack.glass_r(BowlTrack.WATER_Y) - 0.4
	var disc := PackedVector2Array([Vector2(0, BowlTrack.WATER_Y), Vector2(r, BowlTrack.WATER_Y)])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/bowl/bowl_water.gdshader")
	var top := lathe(disc)
	# (UVs across the surface, for the ripples.)
	var st := SurfaceTool.new()
	st.create_from(top, 0)
	var arrays := st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs := PackedVector2Array()
	for v in verts:
		uvs.append(Vector2(v.x, v.z) / 140.0 + Vector2(0.5, 0.5))
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_no_shadow(Toon.add(self, surface, mat, Transform3D.IDENTITY, "Water"))
	# The water below it, faintly.
	var body := PackedVector2Array()
	var y := BowlTrack.FOOT_Y + 1.0
	while y < BowlTrack.WATER_Y:
		body.append(Vector2(BowlTrack.glass_r(y) - 0.5, y))
		y += 3.0
	body.append(Vector2(r, BowlTrack.WATER_Y))
	var deep := glass_mat(0.22, 0.2)
	deep.set_shader_parameter("tint", Color(0.25, 0.72, 0.75))
	deep.set_shader_parameter("streaks", 0.0)
	_no_shadow(Toon.add(self, lathe(body, Vector3.ZERO, 48), deep, Transform3D.IDENTITY, "WaterBody"))
	# Bubbles rising through it all the time.
	for k in 3:
		var p := CPUParticles3D.new()
		p.amount = 14
		p.lifetime = 4.0
		p.preprocess = 4.0
		p.mesh = Toon.ball(1.0, 8, 12)
		p.material_override = glass_mat(0.25, 0.7)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 14.0
		p.direction = Vector3.UP
		p.spread = 8.0
		p.gravity = Vector3(0, 3.0, 0)
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 6.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 2.2
		p.position = BowlTrack.round_at(120.0 * k + 40.0, 28.0, 8.0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.set_meta("fly_through", true)
		add_child(p)


## The neck's mouth: flared, and red.
func _rim() -> void:
	var top := BowlTrack.NECK_TOP
	var prof := PackedVector2Array([Vector2(BowlTrack.NECK_GLASS, top - 8.0), Vector2(BowlTrack.NECK_GLASS + 3.0, top - 3.0),
		Vector2(BowlTrack.NECK_GLASS + 8.0, top), Vector2(BowlTrack.NECK_GLASS + 8.5, top + 1.2), Vector2(BowlTrack.NECK_GLASS + 6.5, top + 1.2),
		Vector2(BowlTrack.NECK_GLASS + 1.5, top - 3.0), Vector2(BowlTrack.NECK_GLASS - 1.0, top - 8.0)])
	var mi := Toon.add(self, lathe(prof, Vector3.ZERO, SEGS, Callable(), true), Toon.mat(RED, 3.0, 0.4), Transform3D.IDENTITY, "Rim")
	mi.set_meta("fly_through", true)


## Three glass nubs poking in from the neck's wall, each with an ice cube
## sat on it.
func _nubs() -> void:
	var ice := glass_mat(0.45, 0.5)
	ice.set_shader_parameter("tint", Color(0.85, 0.97, 1.0))
	for k in 3:
		var a := 1134.0 + 120.0 * k
		var t := (a - 630.0) / (360.0 * BowlTrack.TURNS)
		var y := lerpf(BowlTrack.NECK_Y0, BowlTrack.NECK_Y1, t) + 12.5
		var out := BowlTrack.round_at(a, BowlTrack.NECK_GLASS, y)
		var inn := BowlTrack.round_at(a, 22.0, y)
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, (inn - out).normalized())), (out + inn) * 0.5)
		_no_shadow(Toon.add(self, Toon.tube(0.4, 3.2, out.distance_to(inn), 12), glass_mat(0.3, 0.6), xf, "Nub"))
		var cube := Toon.add(self, Toon.soft_box(Vector3(5, 5, 5), 6.0), ice, Transform3D(Basis(Vector3.UP, a * 0.1), BowlTrack.round_at(a, 27.0, y + 3.2)), "Ice")
		_no_shadow(cube)


# --- The bowl and the arm --------------------------------------------------------------

func _bowl() -> void:
	var c := BowlTrack.BOWL
	var base := c.y
	# Where the arm leaves through its wall.
	var span := track.span_of("arm")
	var out_a := 0.0
	for i in range(span.x, span.y):
		var p := track.points[i]
		if Vector2(p.x - c.x, p.z - c.z).length() > BowlTrack.BOWL_OUT - 2.0:
			out_a = atan2(p.z - c.z, p.x - c.x)
			break
	var hole := func(a: float, h: float) -> bool:
		return absf(angle_difference(a, out_a)) < 0.36 and h < base + 11.0
	var r := BowlTrack.BOWL_R + track.road_width * 0.5
	var wall := PackedVector2Array([Vector2(r + 0.3, base - 1.2), Vector2(r + 0.6, base + 4.0), Vector2(BowlTrack.BOWL_OUT - 1.0, BowlTrack.BOWL_RIM),
		Vector2(BowlTrack.BOWL_OUT + 0.6, BowlTrack.BOWL_RIM + 0.4), Vector2(BowlTrack.BOWL_OUT + 1.0, base), Vector2(BowlTrack.BOWL_OUT - 2.0, base - 9.0),
		Vector2(16.0, base - 14.0)])
	Toon.add(self, lathe(wall, Vector3(c.x, 0, c.z), 64, hole, true), Toon.mat(QUARTZ, 3.0, 0.3), Transform3D.IDENTITY, "BowlWall")
	var pit := PackedVector2Array([Vector2(0.0, base - 9.0), Vector2(10.0, base - 8.5), Vector2(BowlTrack.BOWL_R - 7.3, base - 1.2)])
	Toon.add(self, lathe(pit, Vector3(c.x, 0, c.z), 48, Callable(), true), Toon.mat(QUARTZ.darkened(0.08), 3.0), Transform3D.IDENTITY, "BowlPit")
	# The red joint underneath, where it sits on the arm.
	var joint := PackedVector2Array([Vector2(16.5, base - 14.0), Vector2(14.0, base - 19.0), Vector2(11.0, base - 19.0), Vector2(11.0, base - 14.0)])
	Toon.add(self, lathe(joint, Vector3(c.x, 0, c.z), 32, Callable(), true), Toon.mat(RED, 3.0, 0.4), Transform3D.IDENTITY, "Joint")


## The arm: a glass tube round the road from the bowl into the bulb. Left out
## where it's inside the bulb or the bowl.
func _arm() -> void:
	var span := track.span_of("arm")
	var line := PackedVector3Array()
	var c := BowlTrack.BOWL
	for i in range(span.x - 4, span.y + 6, 2):
		var p := track.points[posmod(i, track.points.size())] + Vector3.UP * 3.0
		if Vector2(p.x - c.x, p.z - c.z).length() < BowlTrack.BOWL_OUT - 3.0:
			continue
		if Vector2(p.x, p.z).length() < BowlTrack.glass_r(p.y) - 6.0:
			continue
		line.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 28
	for k in line.size() - 1:
		var f0 := _frame(line, k)
		var f1 := _frame(line, k + 1)
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var q := [
				line[k] + (f0[0] * cos(a0) + f0[1] * sin(a0)) * BowlTrack.ARM_TUBE,
				line[k] + (f0[0] * cos(a1) + f0[1] * sin(a1)) * BowlTrack.ARM_TUBE,
				line[k + 1] + (f1[0] * cos(a1) + f1[1] * sin(a1)) * BowlTrack.ARM_TUBE,
				line[k + 1] + (f1[0] * cos(a0) + f1[1] * sin(a0)) * BowlTrack.ARM_TUBE,
			]
			var uv := [Vector2(float(s) / sides, k * 0.1), Vector2(float(s + 1) / sides, k * 0.1), Vector2(float(s + 1) / sides, (k + 1) * 0.1), Vector2(float(s) / sides, (k + 1) * 0.1)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[i])
				st.add_vertex(q[i])
	st.generate_normals()
	_no_shadow(Toon.add(self, st.commit(), glass_mat(0.08, 0.55), Transform3D.IDENTITY, "Arm"))
	# Red collars where it meets the bulb and the bowl.
	for end: int in [0, line.size() - 1]:
		var f := _frame(line, end)
		var fwd := (f[1] as Vector3).cross(f[0] as Vector3).normalized()
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, fwd)), line[end])
		# (An open ring round the glass: the road runs through the middle.)
		var inner := BowlTrack.ARM_TUBE + 0.15
		var outer := BowlTrack.ARM_TUBE + 1.4
		var ring := PackedVector2Array([Vector2(inner, -1.5), Vector2(outer, -1.5), Vector2(outer, 1.5), Vector2(inner, 1.5), Vector2(inner, -1.5)])
		var collar := Toon.add(self, lathe(ring, Vector3.ZERO, 40, Callable(), true), Toon.mat(RED, 3.0, 0.4), xf, "Collar%d" % end)
		collar.set_meta("fly_through", true)


## Across and up, square to the tube at line[k].
func _frame(line: PackedVector3Array, k: int) -> Array:
	var a := line[maxi(k - 1, 0)]
	var b := line[mini(k + 1, line.size() - 1)]
	var fwd := (b - a).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	return [right, up]
