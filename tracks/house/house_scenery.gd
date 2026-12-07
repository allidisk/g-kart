extends Node3D
## Hop's House scenery (see HouseTrack), all giant (the racers are toys):
## the cardboard track itself (square cornered, with its collision), floors,
## walls and ceilings of the four rooms, Hop's bed (green blanket, pillow,
## wooden posts, as in his room in Project Hop) and the moonlit window, the
## book stack, the alarm clock at 9:14, the laundry pile, the kitchen table and
## chairs, the couch (and the tunnel under it), the TV, and Hop's janitor gear
## in the hallway. Drawn like Hop's game: flat colours and thick black lines.
## Positions are in house units (HouseTrack.S to metres).

const FLOOR := preload("res://tracks/house/house_floor.gdshader")
const S := HouseTrack.S
## Wall height and thickness (house units).
const WALL_H := 50.0
const WALL_T := 2.0
const INK := 4.0
## The cardboard sits this far (m) over whatever it lies on (no z-fighting).
const LIFT := 0.1

var track: HouseTrack
var _half := 8.0
var _mats := {}
var _rng := RandomNumberGenerator.new()


func build(t: HouseTrack) -> void:
	track = t
	_half = t.road_width * 0.5
	_rng.seed = 914
	_environment()
	_cardboard()
	_floors()
	_walls()
	_bedroom()
	_kitchen()
	_living()
	_hallway()
	_lights()
	_turn_signs()


# --- Helpers ---------------------------------------------------------------------------

## House units to a metre position.
static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z) * S


func _toon(c: Color, outline := INK) -> Material:
	var key := "%s|%.1f" % [c.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline)
	return _mats[key]


func _floor_mat(style: int, w := 16.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLOOR
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("width", w)
	return m


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


## A box in house units: centre, size; optional collision ("wall", "road",
## "offroad", or "" for none).
func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size * S), mat, Transform3D(Basis(), centre * S))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size * S
		_solid(mi, b, surface)
	return mi


func _solid(mi: Node3D, shape: Shape3D, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


func _cylinder(base: Vector3, radius: float, height: float, mat: Material, surface := "") -> MeshInstance3D:
	var mi := Toon.add(self, Toon.tube(radius * S, radius * S, height * S, 16), mat, Transform3D(Basis(), (base + Vector3.UP * height * 0.5) * S))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius * S
		c.height = height * S
		_solid(mi, c, surface)
	return mi


## A smooth hump across the cardboard (house units: along-track offset in
## metres, height and length in house units, width in metres), drivable.
func _hump(offset: float, height: float, length: float, width: float, mat: Material) -> MeshInstance3D:
	var h := height * S
	var l := length * S
	var w := width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := PackedVector3Array()
	var steps := 10
	for s in steps:
		var z0 := -l * 0.5 + l * s / steps
		var z1 := -l * 0.5 + l * (s + 1) / steps
		var y0 := h * sin(PI * s / steps) + 0.15
		var y1 := h * sin(PI * (s + 1) / steps) + 0.15
		for p: Vector3 in [Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y1, z1)]:
			st.add_vertex(p)
		hull.append_array([Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(-w, 0.0, z0), Vector3(w, 0.0, z0)])
	hull.append_array([Vector3(-w, 0.15, l * 0.5), Vector3(w, 0.15, l * 0.5), Vector3(-w, 0.0, l * 0.5), Vector3(w, 0.0, l * 0.5)])
	st.generate_normals()
	var xf := track.transform_at(offset)
	xf.origin = track.point_at(offset)
	var mi := Toon.add(self, st.commit(), mat, track.global_transform.affine_inverse() * xf)
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	_solid(mi, shape, "road")
	return mi


# --- Light -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("10122a")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.62, 0.64, 0.85)
			env.ambient_light_energy = 0.55
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			# Moonlight, coming in from the bedroom window's side.
			var moon := n as DirectionalLight3D
			moon.light_color = Color(0.7, 0.75, 1.0)
			moon.light_energy = 0.35
			moon.rotation_degrees = Vector3(-55, 160, 0)


func _lights() -> void:
	# A ceiling light in each room (the bedroom's is off: it's the moon and
	# the bedside lamp in there).
	for c: Array in [[Vector3(220, 46, 40), Color(1.0, 0.92, 0.75), 1.6], [Vector3(220, 46, 125), Color(1.0, 0.86, 0.65), 1.3],
			[Vector3(75, 46, 125), Color(1.0, 0.9, 0.7), 1.1], [Vector3(50, 20, 10), Color(1.0, 0.8, 0.5), 1.2]]:
		var l := OmniLight3D.new()
		l.position = (c[0] as Vector3) * S
		l.light_color = c[1]
		l.light_energy = c[2]
		l.omni_range = 150.0
		l.omni_attenuation = 0.6
		add_child(l)
	for c: Vector3 in [Vector3(220, WALL_H, 40), Vector3(220, WALL_H, 125), Vector3(75, WALL_H, 125)]:
		_cylinder(c - Vector3(0, 3, 0), 7.0, 3.0, _glow(Color(1.0, 0.95, 0.8), 1.4))


# --- The cardboard track ---------------------------------------------------------------

## The track itself: square-cornered strips between the corners, a look per
## zone (cardboard on the floors, a book's cover up the ramp, blanket on the
## bed, clothes down the laundry pile), with its collision. The gap off the
## end of the bed has none.
func _cardboard() -> void:
	var n := track.corners.size()
	var bodies := PackedVector3Array()
	var by_style := {}
	var along := 0.0
	for i in n:
		var j := (i + 1) % n
		var zone := track.corner_zones[i]
		var seg_len := track.corners[i].distance_to(track.corners[j])
		if zone == "gap":
			along += seg_len
			continue
		var style := 7 if zone == "laundry" else 4
		if not by_style.has(style):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_style[style] = st
		var st2: SurfaceTool = by_style[style]
		var y0 := track.heights[i] + LIFT
		var y1 := track.heights[j] + LIFT
		var l0 := track.mitre(i, -_half)
		var r0 := track.mitre(i, _half)
		var l1 := track.mitre(j, -_half)
		var r1 := track.mitre(j, _half)
		var quad := [Vector3(l0.x, y0, l0.y), Vector3(r0.x, y0, r0.y), Vector3(r1.x, y1, r1.y), Vector3(l1.x, y1, l1.y)]
		var uvs := [Vector2(0, along), Vector2(1, along), Vector2(1, along + seg_len), Vector2(0, along + seg_len)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st2.set_normal(Vector3.UP)
			st2.set_uv(uvs[k])
			st2.add_vertex(quad[k])
			bodies.append(quad[k])
		along += seg_len
	for style: int in by_style:
		var st3: SurfaceTool = by_style[style]
		st3.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Track_%d" % style
		mi.mesh = st3.commit()
		mi.material_override = _floor_mat(style, track.road_width)
		add_child(mi)
	var body := StaticBody3D.new()
	body.name = "TrackBody"
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(bodies)
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# --- Rooms -----------------------------------------------------------------------------

func _floors() -> void:
	for r: Array in [[HouseTrack.BEDROOM, 0], [HouseTrack.KITCHEN, 1], [HouseTrack.LIVING, 2], [HouseTrack.HALLWAY, 3]]:
		var rect: Rect2 = r[0]
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = rect.size * S
		mi.mesh = plane
		mi.position = Vector3(rect.get_center().x, 0.0, rect.get_center().y) * S
		mi.material_override = _floor_mat(int(r[1]))
		add_child(mi)
		# Ceiling.
		_box(Vector3(rect.get_center().x, WALL_H + 1.0, rect.get_center().y), Vector3(rect.size.x, 2.0, rect.size.y), _toon(Color("d6d2e4"), 0.0))


## The house's walls, with doorways where the track goes through.
func _walls() -> void:
	var colors := {"bedroom": Color("22295e"), "kitchen": Color("e9dca8"), "living": Color("8a6a9a"), "hallway": Color("c9b48a")}
	var trim := _toon(Color("f4f1e8"), 2.0)
	# [from, to (house units, along x or z), fixed coord, axis "x"/"z", colour key, doorways [[a, b]]]
	# (Walls meet without overlapping, and skirting boards stop short of the
	# ones they run into: no faces fighting at the junctions.)
	var walls := [
		[-1, 291, 0, "z", "kitchen", []],                # north
		[-1, 291, 170, "z", "hallway", []],              # south
		[1, 169, 0, "x", "hallway", []],                # west
		[1, 169, 290, "x", "kitchen", []],              # east
		[1, 81, 150, "x", "kitchen", [[15, 45]]],       # bedroom | kitchen
		[81, 169, 150, "x", "living", [[135, 165]]],    # hallway | living
		[1, 149, 80, "z", "hallway", [[1, 30]]],        # bedroom | hallway
		[151, 289, 80, "z", "living", [[261, 289]]],    # kitchen | living
	]
	for w: Array in walls:
		var a: float = w[0]
		var b: float = w[1]
		var fixed: float = w[2]
		var axis: String = w[3]
		var spans: Array = []
		var at := a
		for d: Array in w[5]:
			spans.append([at, float(d[0])])
			at = float(d[1])
			# Lintel over the doorway.
			var mid := (float(d[0]) + float(d[1])) * 0.5
			var len_d := float(d[1]) - float(d[0])
			var c := Vector3(mid, WALL_H - 6.0, fixed) if axis == "z" else Vector3(fixed, WALL_H - 6.0, mid)
			var sz := Vector3(len_d, 12.0, WALL_T) if axis == "z" else Vector3(WALL_T, 12.0, len_d)
			_box(c, sz, _toon(colors[w[4]], INK))
		spans.append([at, b])
		for sp: Array in spans:
			var s0: float = sp[0]
			var s1: float = sp[1]
			if s1 - s0 < 3.0:
				continue
			var mid := (s0 + s1) * 0.5
			var c := Vector3(mid, WALL_H * 0.5, fixed) if axis == "z" else Vector3(fixed, WALL_H * 0.5, mid)
			var sz := Vector3(s1 - s0, WALL_H, WALL_T) if axis == "z" else Vector3(WALL_T, WALL_H, s1 - s0)
			# Outer walls take the colour of the room they face; inner walls
			# get both sides' colour from the key (close enough at this scale).
			_box(c, sz, _toon(_room_color(c, colors), INK), "wall")
			var t0 := s0 + (0.45 if s0 == a and a > 0.0 else 0.0)
			var t1 := s1 - (0.45 if s1 == b and b < 290.0 else 0.0)
			var tm := (t0 + t1) * 0.5
			var tc := Vector3(tm, 0.8, fixed) if axis == "z" else Vector3(fixed, 0.9, tm)
			var ts := Vector3(t1 - t0, 1.6, WALL_T + 0.6) if axis == "z" else Vector3(WALL_T + 0.8, 1.8, t1 - t0)
			_box(tc, ts, trim)


func _room_color(c: Vector3, colors: Dictionary) -> Color:
	var p := Vector2(c.x, c.z)
	if HouseTrack.BEDROOM.grow(1.0).has_point(p) and not HouseTrack.HALLWAY.has_point(p + Vector2(0, -0.5)):
		return colors["bedroom"]
	if HouseTrack.KITCHEN.grow(1.0).has_point(p):
		return colors["kitchen"]
	if HouseTrack.LIVING.grow(1.0).has_point(p):
		return colors["living"]
	return colors["hallway"]


# --- Bedroom ---------------------------------------------------------------------------

func _bedroom() -> void:
	var bed := HouseTrack.BED
	var top := HouseTrack.BED_H
	var wood := _toon(Color("6b4a2a"))
	# Mattress and blanket (the blanket's top is offroad: soft; the track's
	# strip down the middle is the road).
	var c := Vector3(bed.get_center().x, top * 0.5, bed.get_center().y)
	_box(Vector3(c.x, top * 0.35, c.z), Vector3(bed.size.x, top * 0.7, bed.size.y), wood, "wall")
	var blanket := _box(Vector3(c.x, top * 0.85, c.z), Vector3(bed.size.x, top * 0.3, bed.size.y + 1.0), _floor_mat(5), "offroad")
	blanket.name = "Blanket"
	# Posts at the four corners (like Hop's bed), taller at the head.
	for corner: Vector2 in [bed.position, Vector2(bed.end.x, bed.position.y), Vector2(bed.position.x, bed.end.y), bed.end]:
		var head := corner.x < bed.get_center().x
		_cylinder(Vector3(corner.x, 0, corner.y), 1.4, top + (9.0 if head else 4.0), wood, "wall")
	# The pillow: a soft hump right across the bed, the track goes over it.
	_hump(track.off_near(bed.position.x + 7.0, bed.get_center().y), 2.2, 10.0, bed.size.y * S, _toon(Color("e6e6ea"), INK))
	# The stack of library books under the ramp, and a few strays.
	var ramp0 := 30.0
	var ramp1 := 58.0
	var colors := [Color("2a5bd7"), Color("c0392b"), Color("e0a030"), Color("3f8a5a"), Color("7a3f9a")]
	var layers := 6
	for k in layers:
		var y0 := HouseTrack.BED_H * k / layers
		var y1 := HouseTrack.BED_H * (k + 1) / layers
		# Each book starts where the ramp is already above its top (no lips).
		var x_start := lerpf(ramp0, ramp1, (y1 - 0.3) / HouseTrack.BED_H) + 0.6
		var len_b := ramp1 - x_start + 1.0
		_box(Vector3(x_start + len_b * 0.5, (y0 + y1) * 0.5 - 0.15, 30.0), Vector3(len_b, (y1 - y0) - 0.3, 13.0 + (k % 2) * 1.5), _toon(colors[k % colors.size()]), "wall")
		# Pages showing on the side.
		_box(Vector3(x_start + len_b * 0.5, (y0 + y1) * 0.5 - 0.15, 30.0 + 6.6 + (k % 2) * 0.75), Vector3(len_b - 1.0, (y1 - y0) - 0.9, 0.3), _toon(Color("f4ecd8"), 0.0))
	for k in 4:
		var p := Vector2(_rng.randf_range(20, 48), _rng.randf_range(44, 74))
		if absf(p.x - 16.0) < 16.0:
			continue
		_box(Vector3(p.x, 1.0, p.y), Vector3(10, 2.0, 7), _toon(colors[k % colors.size()]))
	# The nightstand and the alarm clock (9:14: Hop has overslept).
	var ns := Vector3(50, 0, 8)
	_box(ns + Vector3(0, 8, 0), Vector3(14, 16, 12), wood, "wall")
	var clock := _box(ns + Vector3(0, 19, 0), Vector3(10, 6, 5), _toon(Color("2c2c34")), "wall")
	clock.name = "AlarmClock"
	var face := Label3D.new()
	face.text = "9:14"
	face.font = UIStyle.num_font()
	face.font_size = 200
	face.pixel_size = 0.026
	face.modulate = Color(1.0, 0.25, 0.2) * 1.6
	face.outline_size = 0
	face.shaded = false
	face.double_sided = false
	face.position = Vector3(0, 0, 2.6 * S)
	clock.add_child(face)
	# A bedside lamp beside it.
	_cylinder(ns + Vector3(-4, 16, -2), 1.5, 8.0, _toon(Color("dcdce4")))
	_cylinder(ns + Vector3(-4, 24, -2), 3.5, 5.0, _glow(Color(1.0, 0.85, 0.55), 1.3))
	# The window over the bed, the moon and the hill outside (Hop's room).
	# (Everything sits proud of the wall face at z = 1, layer by layer.)
	var win := Vector3(85, 30, 1.0)
	_box(win + Vector3(0, 0, 0.15), Vector3(36, 28, 0.2), _toon(Color("2b1a40"), 0.0))
	_box(win + Vector3(0, -8, 0.3), Vector3(36, 10, 0.2), _toon(Color("2c6b2a"), 0.0))
	_cylinder(win + Vector3(-10, 6, 0.45), 3.0, 0.2, _glow(Color(1, 1, 1), 1.2)).rotation_degrees.x = 90.0
	var frame := _toon(Color("707070"))
	for k in 3:
		_box(win + Vector3(-18 + k * 18, 0, 0.9), Vector3(2.0, 30.4, 1.2), frame)
		_box(win + Vector3(0, -14 + k * 14, 0.9), Vector3(37.6, 2.0, 1.0), frame)
	# The laundry pile at the foot of the bed (the landing), heaped round
	# the strip: shirts, socks, a towel.
	var tones := [Color("4a73c0"), Color("d8d8e0"), Color("c04a4a"), Color("e0b040"), Color("5a5a6a")]
	for k in 26:
		var p := Vector3(_rng.randf_range(114, 140), 0, _rng.randf_range(14, 46))
		var t := clampf((p.x - 128.0) / 14.0, 0.0, 1.0)
		var hgt := lerpf(5.0, 0.6, t) * _rng.randf_range(0.5, 1.0)
		if absf(p.z - 30.0) < 7.0:
			hgt = minf(hgt, maxf(lerpf(5.0, 0.0, t) - 1.0, 0.3))
		var sc := Vector3(_rng.randf_range(5, 9), hgt, _rng.randf_range(4, 8))
		var mi := Toon.add(self, Toon.ball(0.5, 8, 12), _toon(tones[k % tones.size()]), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(sc * S), Vector3(p.x, hgt * 0.4, p.z) * S))
		mi.name = "Laundry"
	# A rug by the bed.
	var rug := MeshInstance3D.new()
	var rp := PlaneMesh.new()
	rp.size = Vector2(40, 24) * S
	rug.mesh = rp
	rug.position = v(85, 0.05, 60)
	rug.material_override = _toon(Color("3a5a9a"), 0.0)
	add_child(rug)


# --- Kitchen ---------------------------------------------------------------------------

func _kitchen() -> void:
	var tab := HouseTrack.TABLE
	var wood := _toon(Color("b07a4a"))
	var top := HouseTrack.TABLE_H
	_box(Vector3(tab.get_center().x, top, tab.get_center().y), Vector3(tab.size.x + 4, 1.6, tab.size.y + 4), wood, "wall")
	for corner: Vector2 in [tab.position, Vector2(tab.end.x, tab.position.y), Vector2(tab.position.x, tab.end.y), tab.end]:
		_cylinder(Vector3(corner.x, 0, corner.y), 1.1, top, _toon(Color("8a5a34")), "wall")
	# A tablecloth hanging over the sides (not down to the floor).
	_box(Vector3(tab.get_center().x, top + 0.9, tab.get_center().y), Vector3(tab.size.x + 5, 0.2, tab.size.y + 5), _toon(Color("e8e0f0"), 2.0))
	# A fruit bowl and a mug on top.
	_cylinder(Vector3(tab.get_center().x - 6, top + 0.9, tab.get_center().y), 4.0, 2.0, _toon(Color("e8e8ea")))
	for k in 4:
		Toon.add(self, Toon.ball(1.4 * S), _toon([Color("e8423a"), Color("ffd23f"), Color("6fe36f"), Color("ff8c12")][k]), Transform3D(Basis(), v(tab.get_center().x - 6 + (k % 2) * 2 - 1, top + 3.2 + (k / 2) * 1.2, tab.get_center().y + (k % 2) * 1.5 - 0.7)))
	_cylinder(Vector3(tab.get_center().x + 9, top + 0.9, tab.get_center().y - 5), 1.6, 3.0, _toon(Color("3a7bff")))
	# Two chairs pulled out round the zigzag.
	for ch: Array in [[Vector2(252, 34), 0.0], [Vector2(258, 74), 0.6]]:
		_chair(ch[0], ch[1])
	# Counters, the sink, the fridge along the walls.
	var counter := _toon(Color("f4f1e8"))
	_box(Vector3(200, 9, 6), Vector3(90, 18, 12), counter, "wall")
	_box(Vector3(200, 18.5, 6), Vector3(92, 1.0, 13), _toon(Color("5d6170")))
	_box(Vector3(215, 19, 6), Vector3(16, 0.6, 8), _toon(Color("9aa4b0")))
	_box(Vector3(160, 22, 6), Vector3(16, 44, 12), _toon(Color("e9eef4")), "wall")
	_box(Vector3(160, 30, 12.2), Vector3(1.0, 6, 0.6), _toon(Color("5d6170")))
	_box(Vector3(160, 12, 12.2), Vector3(1.0, 6, 0.6), _toon(Color("5d6170")))


func _chair(at: Vector2, yaw: float) -> void:
	var root := Node3D.new()
	root.position = v(at.x, 0, at.y)
	root.rotation.y = yaw
	add_child(root)
	var wood := _toon(Color("8a5a34"))
	var seat := 9.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := corner * 4.0
		var mi := Toon.add(root, Toon.tube(0.6 * S, 0.6 * S, seat * S, 10), wood, Transform3D(Basis(), v(p.x, seat * 0.5, p.y)))
		var c := CylinderShape3D.new()
		c.radius = 0.6 * S
		c.height = seat * S
		_solid(mi, c, "wall")
	Toon.add(root, Toon.box(v(10, 1.2, 10)), wood, Transform3D(Basis(), v(0, seat, 0)))
	Toon.add(root, Toon.box(v(10, 10, 1.0)), wood, Transform3D(Basis(), v(0, seat + 5.5, -4.6)))


# --- Living room -----------------------------------------------------------------------

func _living() -> void:
	var c := HouseTrack.COUCH
	var gap := HouseTrack.COUCH_GAP
	var fabric := _toon(Color("c0392b"))
	var dark := _toon(Color("8e2a20"))
	# The couch body sits up on its legs; the tunnel runs under it.
	_box(Vector3(c.get_center().x, gap + 5.0, c.get_center().y), Vector3(c.size.x, 10.0, c.size.y), fabric, "wall")
	_box(Vector3(c.get_center().x, gap + 10.6, c.get_center().y + 2.0), Vector3(c.size.x - 13.4, 2.2, c.size.y - 6), _toon(Color("d9503f")))
	_box(Vector3(c.get_center().x, gap + 16.0, c.position.y + 2.7), Vector3(c.size.x - 1.0, 14.0, 6.0), fabric, "wall")
	for s: float in [-1.0, 1.0]:
		_box(Vector3(c.get_center().x + s * (c.size.x * 0.5 - 2.7), gap + 13.0, c.get_center().y), Vector3(6.4, 8.0, c.size.y + 0.8), dark, "wall")
	for corner: Vector2 in [c.position + Vector2(2, 2), Vector2(c.end.x - 2, c.position.y + 2), Vector2(c.position.x + 2, c.end.y - 2), c.end - Vector2(2, 2)]:
		_cylinder(Vector3(corner.x, 0, corner.y), 1.0, gap, _toon(Color("3a2a1a")), "wall")
	# Skirts along the front and back: the tunnel's walls (a fringe).
	for z: float in [c.position.y + 0.5, c.end.y - 0.5]:
		_box(Vector3(c.get_center().x, gap * 0.5 + 0.6, z), Vector3(c.size.x - 4, gap - 1.2, 0.4), dark)
	# Dust bunnies and a lost sock under there.
	for k in 7:
		var p := Vector3(_rng.randf_range(c.position.x + 4, c.end.x - 4), 0.7, c.get_center().y + (5.0 if k % 2 == 0 else -5.0) * _rng.randf_range(0.9, 1.1))
		Toon.add(self, Toon.ball(0.9 * S, 6, 8), _toon(Color("9a9aa6"), 2.0), Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), p * S))
	_box(Vector3(c.position.x + 12, 0.4, c.get_center().y - 5.4), Vector3(5, 0.8, 2.4), _toon(Color("f4f1e8"), 2.0))
	# A light under the couch so you can see the tunnel.
	var l := OmniLight3D.new()
	l.position = v(c.get_center().x, gap - 1.0, c.get_center().y)
	l.light_color = Color(1.0, 0.7, 0.55)
	l.light_energy = 0.8
	l.omni_range = 40.0
	add_child(l)
	# The TV on its stand by the south wall, facing the room.
	var tv := Vector3(215, 0, 164)
	_box(tv + Vector3(0, 6, 0), Vector3(42, 12, 9), _toon(Color("3a2a1a")), "wall")
	_box(tv + Vector3(0, 23, 1), Vector3(40, 22, 2.5), _toon(Color("1c1c22")), "wall")
	var screen := _box(tv + Vector3(0, 23, -0.4), Vector3(37, 19, 0.3), _glow(Color(0.35, 0.6, 1.0), 1.3))
	screen.name = "TVScreen"
	var glow := OmniLight3D.new()
	glow.position = v(215, 23, 150)
	glow.light_color = Color(0.45, 0.65, 1.0)
	glow.light_energy = 1.4
	glow.omni_range = 70.0
	add_child(glow)
	# A floor lamp and a plant in the corners.
	_cylinder(Vector3(282, 0, 160), 0.8, 36, _toon(Color("2c2c34")))
	_cylinder(Vector3(282, 36, 160), 5.0, 6, _glow(Color(1.0, 0.85, 0.55), 1.2))
	_cylinder(Vector3(160, 0, 92), 4.0, 6, _toon(Color("b0703c")))
	for k in 6:
		Toon.add(self, Toon.ball(3.0 * S, 6, 8), _toon(Color("3f8a5a")), Transform3D(Basis().scaled(Vector3(0.6, 1.6, 0.6)), v(160 + cos(k) * 2.0, 10 + k * 0.6, 92 + sin(k) * 2.0)))


# --- Hallway ---------------------------------------------------------------------------

func _hallway() -> void:
	# Hop's janitor gear (he works nights at the library): the mop bucket
	# with its mop, a wet-floor puddle, the broom lying across the track and
	# the dustpan in front of it, to jump it with.
	var bucket := Vector3(118, 0, 134)
	_cylinder(bucket, 6.0, 9.0, _toon(Color("ffd23f")), "wall")
	_cylinder(bucket + Vector3(0, 8.6, 0), 5.4, 0.6, _toon(Color("7fb4e0"), 0.0))
	var handle := Toon.add(self, Toon.tube(0.5 * S, 0.5 * S, 40.0 * S, 8), _toon(Color("d9a441")), Transform3D(Basis(Vector3.BACK, 0.35), v(124, 26, 134)))
	handle.name = "Mop"
	var puddle := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 9) * S
	puddle.mesh = pm
	puddle.position = v(128, 0.05, 137)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.6, 0.8, 1.0, 0.45)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.05
	wet.metallic_specular = 1.0
	puddle.material_override = wet
	add_child(puddle)
	# The dustpan: a ramp on the track.
	var pan_off := track.off_near(96.0, 150.0)
	_dustpan(pan_off)
	# The broom across the track, just past the dustpan: a rounded bump.
	var broom_off := track.off_near(80.0, 150.0)
	_hump(broom_off, 0.55, 1.6, track.road_width + 6.0, _toon(Color("d9a441")))
	var b := track.point_at(broom_off, _half + 6.0)
	Toon.add(self, Toon.soft_box(v(5, 3, 14), 3.0), _toon(Color("c0392b")), Transform3D(Basis(Vector3.UP, 0.0), b + Vector3(0, 1.5 * S, 0)))
	var a := track.point_at(broom_off, -_half - 30.0)
	Toon.add(self, Toon.tube(0.5 * S, 0.5 * S, 30.0 * S, 8), _toon(Color("d9a441")),
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), (a + track.point_at(broom_off, -_half - 3.0)) * 0.5 + Vector3.UP * 0.5 * S))
	# A coat rack and shoes by the front door (west wall).
	_box(Vector3(1.5, 30, 120), Vector3(1.0, 6, 26), _toon(Color("6b4a2a")))
	for k in 4:
		_box(Vector3(2.6, 29, 110 + k * 6.6), Vector3(1.4, 1.2, 1.2), _toon(Color("ffd23f")))
	for k in 3:
		_box(Vector3(4.0, 1.2, 92.0 + k * 9.0), Vector3(4, 2.4, 7), _toon([Color("2c2c34"), Color("c0392b"), Color("3a7bff")][k]))


## A plastic dustpan lying on the track, its lip toward you: a launch ramp.
func _dustpan(offset: float) -> void:
	var w := 7.0
	var length := 10.0
	var height := 2.6
	var verts := PackedVector3Array([
		Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, -length), Vector3(-w, 0, -length),
		Vector3(-w, height, -length), Vector3(w, height, -length)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[verts[0], verts[4], verts[5], verts[1]], [verts[3], verts[2], verts[5], verts[4]]]:
		for p: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			st.add_vertex(p)
	for tri: Array in [[verts[0], verts[3], verts[4]], [verts[1], verts[5], verts[2]]]:
		for p: Vector3 in tri:
			st.add_vertex(p)
	st.generate_normals()
	var xf := track.global_transform.affine_inverse() * track.transform_at(offset)
	xf.origin = track.point_at(offset) + Vector3.UP * 0.15
	var mi := Toon.add(self, st.commit(), _toon(Color("3a7bff")), xf)
	mi.name = "Dustpan"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3a7bff")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mi.material_override = m
	# Its handle sticking out behind, and ribs on the slope.
	Toon.add(mi, Toon.box(Vector3(2.0, 1.4, 9.0)), _toon(Color("2a5bd7")), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, height + 1.5, -length - 3.0)))
	for i in 4:
		var f := 0.2 + i * 0.2
		Toon.add(mi, Toon.box(Vector3(w * 1.8, 0.05, 0.3)), _toon(Color("2a5bd7"), 0.0),
			Transform3D(Basis(Vector3.RIGHT, atan2(height, length)), Vector3(0, height * f + 0.04, -length * f)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = verts
	_solid(mi, shape, "road")


# --- Which way ---------------------------------------------------------------------------

## A flat chevron in the XY plane pointing +X, 1 m across.
static func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector2(-0.5, 0.5), Vector2(-0.1, 0.5), Vector2(0.4, 0.0), Vector2(0.0, 0.0)],
			[Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(-0.1, -0.5), Vector2(-0.5, -0.5)]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = q[k]
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(p.x, p.y, 0.0))
	return st.commit()


## At every turn: a cardboard sign with yellow chevrons standing past the
## corner (facing you, where it doesn't block any of the track), and arrows
## painted on the cardboard before it.
func _turn_signs() -> void:
	var chev := _chevron()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("ffd23f")
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var board_m := _toon(Color("c8a26a"))
	var leg_m := _toon(Color("a07a48"))
	var n := track.corners.size()
	for i in n:
		var a := track.corners[(i - 1 + n) % n]
		var b := track.corners[i]
		var c := track.corners[(i + 1) % n]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		if absf(d1.angle_to(d2)) < 0.3 or track.heights[i] > 0.01:
			continue
		var right := HouseTrack._right(d1)
		var turn := signf(right.dot(d2))
		# Painted arrows, two of them, on the way in.
		for back: float in [9.0, 20.0]:
			if back > (b - a).length() - 4.0:
				continue
			var p := b - d1 * back
			var yaw := atan2(-d2.y, d2.x)
			var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis().scaled(Vector3(6.0, 6.0, 1.0)), Vector3(p.x, track.heights[i] + LIFT + 0.03, p.y))
			var mi := MeshInstance3D.new()
			mi.mesh = chev
			mi.material_override = paint
			mi.transform = xf
			add_child(mi)
		# The sign, as close past the corner as fits.
		var width := 12.0 * S
		for ahead: float in [_half + 5.0, _half + 9.0, _half + 14.0]:
			var at := b + d1 * ahead
			if not _sign_fits(at, right, width * 0.5):
				continue
			var root := Node3D.new()
			root.name = "TurnSign"
			root.transform = Transform3D(Basis.looking_at(Vector3(d1.x, 0, d1.y)), Vector3(at.x, 0, at.y))
			add_child(root)
			var board := Toon.add(root, Toon.box(Vector3(width, 7.0 * S, 0.5 * S)), board_m, Transform3D(Basis(), Vector3(0, 6.5 * S, 0)))
			_solid(board, _box_shape(Vector3(width, 7.0 * S, 0.5 * S)), "wall")
			for s: float in [-1.0, 1.0]:
				var leg := Toon.add(root, Toon.box(Vector3(0.8, 3.0 * S, 0.8)), leg_m, Transform3D(Basis(), Vector3(s * width * 0.35, 1.5 * S, 0)))
				_solid(leg, _box_shape(Vector3(0.8, 3.0 * S, 0.8)), "wall")
			for k in 3:
				var cm := MeshInstance3D.new()
				cm.mesh = chev
				cm.material_override = paint
				cm.transform = Transform3D(Basis().scaled(Vector3(4.0 * S * turn, 5.0 * S, 1.0)), Vector3((k - 1) * 3.6 * S, 6.5 * S, 0.3 * S))
				board.get_parent().add_child(cm)
			break


static func _box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


## Does a sign at `at`, `half_w` either side along `right`, stay clear of all
## the cardboard and inside the house?
func _sign_fits(at: Vector2, right: Vector2, half_w: float) -> bool:
	var n := track.corners.size()
	for p: Vector2 in [at - right * half_w, at, at + right * half_w]:
		var h := p / S
		if h.x < 3.0 or h.y < 3.0 or h.x > 287.0 or h.y > 167.0:
			return false
		for i in n:
			var a := track.corners[i]
			var b := track.corners[(i + 1) % n]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if p.distance_to(a + ab * t) < _half + 2.5:
				return false
	return true
