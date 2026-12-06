class_name RinkTrack
extends Track
## The Rink, from Bingit Hockey: its rounded 16:9 ice sheet with the
## hand-drawn markings (tracks/rink/ice_markings.png, copied from Bingit) and
## its dark boards, blown up to kart size (Bingit's 3840 x 2160 px rink at
## 40 px per metre, times SCALE). An island of boards in the middle turns the
## open ice into an oval: race round the rink, past the faceoff circles and
## blue lines.

## Markings laid out round the oval, in Bingit's hand-drawn style
## (tools/gen_rink_ice.gd; Bingit's original is tracks/rink/ice_markings.png).
const ICE_TEX := preload("res://tracks/rink/ice_track.png")
## Bingit Hockey's rink (RinkConfig): 3840 x 2160 px, 360 px corners, 40 px/m.
const BINGIT_SIZE := Vector2(3840, 2160)
const BINGIT_CORNER := 360.0
const PX_PER_M := 40.0
## Kart scale: karts need more room than skaters.
const SCALE := 2.0
## Bingit's board colour.
const BOARDS := Color(0.25, 0.25, 0.3)

## Ice half-size and corner radius in metres.
var half := BINGIT_SIZE / PX_PER_M * SCALE * 0.5
var corner := BINGIT_CORNER / PX_PER_M * SCALE
## Width of the racing lane between the outer boards and the island.
var lane_width := 26.0
var board_height := 1.2
var board_thick := 0.8
var arena: RinkArena


func _init() -> void:
	road_width = lane_width
	# Centre line: a rounded rectangle halfway across the lane, driven
	# anticlockwise seen from above. Starts partway down the near straight
	# so the starting grid fits behind it.
	var c := half - Vector2.ONE * lane_width * 0.5
	var r := corner + 10.0
	var pts: Array = []
	var start_x := c.x - r - 30.0
	pts.append([start_x, 0, c.y])
	for k in 4:
		pts.append([lerpf(start_x, c.x - r, (k + 1) / 5.0), 0, c.y])
	_arc(pts, Vector2(c.x - r, c.y - r), r, 90.0, 0.0)
	pts.append([c.x, 0, 0.0])
	_arc(pts, Vector2(c.x - r, -c.y + r), r, 0.0, -90.0)
	for k in 5:
		pts.append([lerpf(c.x - r, -c.x + r, (k + 0.5) / 5.0), 0, -c.y])
	_arc(pts, Vector2(-c.x + r, -c.y + r), r, -90.0, -180.0)
	pts.append([-c.x, 0, 0.0])
	_arc(pts, Vector2(-c.x + r, c.y - r), r, 180.0, 90.0)
	for k in 4:
		pts.append([lerpf(-c.x + r, start_x, (k + 0.5) / 5.0), 0, c.y])
	control_points = pts


## Corner points from angle a0 to a1 (degrees; 0 = +X, 90 = +Z), ends excluded
## where a straight already has them.
func _arc(pts: Array, centre: Vector2, r: float, a0: float, a1: float) -> void:
	for k in 5:
		var a := deg_to_rad(lerpf(a0, a1, k / 4.0))
		pts.append([centre.x + cos(a) * r, 0, centre.y + sin(a) * r])


func build() -> void:
	_sample()
	_build_ice()
	_build_boards()
	_build_start_line()
	_build_arena()


## Rounded-rectangle outline (XZ), grown by `grow` metres; `h`/`r` default
## to the ice sheet.
func outline(grow: float, h := Vector2.ZERO, r := -1.0) -> PackedVector2Array:
	if h == Vector2.ZERO:
		h = half
	if r < 0.0:
		r = corner
	r = minf(r, minf(h.x, h.y))
	var centres := [Vector2(h.x - r, h.y - r), Vector2(-h.x + r, h.y - r), Vector2(-h.x + r, -h.y + r), Vector2(h.x - r, -h.y + r)]
	var out := PackedVector2Array()
	for c in 4:
		for s in 13:
			var a := c * PI * 0.5 + s * PI * 0.5 / 12.0
			out.append(centres[c] + Vector2.from_angle(a) * (r + grow))
	return out


## The island in the middle: the ice minus the lane all round.
func island_outline(grow := 0.0) -> PackedVector2Array:
	return outline(grow, half - Vector2.ONE * lane_width, maxf(corner - lane_width, 6.0))


func wall_outlines() -> Array[PackedVector2Array]:
	return [outline(0.0), island_outline(0.0)]


# --- Ice ---------------------------------------------------------------------------

func _build_ice() -> void:
	var o := outline(0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(o)
	for i in tris.size():
		var p := o[tris[i]]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2((p.x + half.x) / (half.x * 2.0), (p.y + half.y) / (half.y * 2.0)))
		st.add_vertex(Vector3(p.x, 0.02, p.y))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ICE_TEX
	mat.albedo_color = Color(0.93, 0.97, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.roughness = 0.25
	mat.metallic_specular = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Ice")
	# The floor everywhere is driveable (the boards keep you on the ice).
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


# --- Boards ------------------------------------------------------------------------

func _build_boards() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Outer boards face in; the island's boards face out.
	_wall_ring(st, outline(0.0), outline(board_thick))
	_wall_ring(st, island_outline(0.0), island_outline(-board_thick))
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Boards")
	_static_body(mi, mesh, "wall")
	# Island top: ice too (it's still the rink), so the centre circle shows.
	var o := island_outline(-board_thick)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(o)
	for i in tris.size():
		var p := o[tris[i]]
		top.set_normal(Vector3.UP)
		top.set_uv(Vector2((p.x + half.x) / (half.x * 2.0), (p.y + half.y) / (half.y * 2.0)))
		top.add_vertex(Vector3(p.x, 0.03, p.y))
	var ice := (get_node("Ice") as MeshInstance3D).get_active_material(0)
	Toon.add(self, top.commit(), ice, Transform3D.IDENTITY, "IslandIce")


## A ring of boards between two outlines (`a` the face karts hit).
func _wall_ring(st: SurfaceTool, a: PackedVector2Array, b: PackedVector2Array) -> void:
	var up := board_height
	var cap := Color(0.92, 0.92, 0.95)
	for i in a.size():
		var j := (i + 1) % a.size()
		var a0 := Vector3(a[i].x, -0.3, a[i].y)
		var a1 := Vector3(a[j].x, -0.3, a[j].y)
		var b0 := Vector3(b[i].x, -0.3, b[i].y)
		var b1 := Vector3(b[j].x, -0.3, b[j].y)
		var h := Vector3.UP * (up + 0.3)
		st.set_color(BOARDS)
		_quad(st, a0, a1, a1 + h, a0 + h)
		_quad(st, b1, b0, b0 + h, b1 + h)
		# Light top rail, like a real dasher board cap.
		st.set_color(cap)
		_quad(st, a0 + h, a1 + h, b1 + h, b0 + h)
		# Yellow kick plate along the bottom of the face.
		st.set_color(Color("f2c230"))
		var k := Vector3.UP * 0.55
		var n := (Vector3(a[i].x - b[i].x, 0, a[i].y - b[i].y)).normalized() * 0.01
		_quad(st, a0 + n, a1 + n, a1 + n + k, a0 + n + k)


# --- Arena -------------------------------------------------------------------------

## Stands and crowd, walls, roof, rafters, banners and the jumbotron.
func _build_arena() -> void:
	arena = RinkArena.new()
	arena.name = "Arena"
	add_child(arena)
	arena.build(self)
