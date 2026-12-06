class_name StationProps
extends RefCounted
## Channel G Studios' set dressing: the start banner, the station building
## (hall decor, doors, the main block with its logo and dishes), the news
## studio by the zig-zag, the locker room, and the Field Report set (news
## van, camera, weather board, lamp posts and trees).

var sc: StationScenery
var t: StationTrack
var half := 8.0


func build(scenery: StationScenery) -> void:
	sc = scenery
	t = sc.t
	half = sc.half
	_start_banner()
	_hall_decor()
	_doorways()
	_main_block()
	_studio()
	_locker_room()
	_report_set()


func _m(c: Color, gloss := 0.3, emission := 0.0, outline := 3.0) -> ShaderMaterial:
	return Toon.mat(c, outline, gloss, emission)


func _add(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D, node_name := "", shadow := true) -> MeshInstance3D:
	var mi := Toon.add(parent, mesh, mat, xf, node_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _node(parent: Node3D, xf: Transform3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.transform = xf
	parent.add_child(n)
	return n


## First sample of a zone run that follows `prev` (e.g. where "path" starts after "station").
func _boundary(prev: String, next: String) -> int:
	var m := t.points.size()
	for i in m:
		if t.zones[i] == next and t.zones[(i - 1 + m) % m] == prev:
			return i
	return 0


## Transform across the road at sample i (+Z = back along the track, so a
## Label3D at +Z faces oncoming karts).
func _across(i: int, y := 0.0) -> Transform3D:
	var m := t.points.size()
	var fwd := t.points[(i + 1) % m] - t.points[(i - 1 + m) % m]
	fwd.y = 0.0
	var z := -fwd.normalized()
	return Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), t.points[i] + Vector3.UP * y)


# --- Start -------------------------------------------------------------------------

func _start_banner() -> void:
	var xf := _across(0)
	var root := _node(sc, xf, "StartLine")
	var black := _m(Color("1c1c22"), 0.0, 0.0, 0.0)
	var white := _m(Color("fafafa"), 0.0, 0.0, 0.0)
	var cells := 16
	var cw := t.road_width / cells
	for row in 2:
		for i in cells:
			_add(root, Toon.box(Vector3(cw, 0.02, cw)), black if (i + row) % 2 == 0 else white,
				Transform3D(Basis(), Vector3(-t.road_width * 0.5 + cw * (i + 0.5), 0.045, (row - 0.5) * cw)))
	# A banner hung from the ceiling, with an ON AIR light on top.
	_add(root, Toon.soft_box(Vector3(t.road_width - 1.0, 1.5, 0.3), 6.0), _m(Color("1b2a5a")), Transform3D(Basis(), Vector3(0, 4.7, 0)), "Banner", false)
	_add(root, Toon.soft_box(Vector3(t.road_width - 0.6, 0.14, 0.34), 6.0), _m(StationScenery.GOLD), Transform3D(Basis(), Vector3(0, 3.92, 0)), "", false)
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.tube(0.03, 0.03, 1.2, 6), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(s * 5.0, 5.9, 0)), "", false)
	for face: float in [1.0, -1.0]:
		var b := Basis(Vector3.UP, 0.0 if face > 0 else PI)
		sc.label(root, "CHANNEL G", 0.009, Color("ffd23f"), Transform3D(b, Vector3(0, 4.75, 0.17 * face)))
	var onair := _add(root, Toon.soft_box(Vector3(2.4, 0.5, 0.3), 6.0), _m(Color("e8242e"), 0.4, 0.8), Transform3D(Basis(), Vector3(0, 5.72, 0)), "OnAir", false)
	for face: float in [1.0, -1.0]:
		sc.label(onair, "ON AIR", 0.004, Color.WHITE, Transform3D(Basis(Vector3.UP, 0.0 if face > 0 else PI), Vector3(0, 0, 0.17 * face)), Color("7a0b10"))


# --- Station halls -----------------------------------------------------------------

## Down the straight hall walls: the newsroom's doors (stormy weather desk,
## the shop, the arcade), wall monitors showing the game-show cards, framed
## cards and BREAKING NEWS buttons. All flat on the walls, in the station's
## own pixel art, so nothing sticks out into the road.
func _hall_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var doors := ["door_storm", "door_shop", "door_arcade"]
	var icons := ["icon_studio_audience", "icon_jackpot", "icon_commercial_break", "icon_hot_streak",
		"icon_bonus_round", "icon_directors_cut", "icon_second_chance", "icon_slow_mo", "icon_safety_net"]
	var frame := _m(Color("10172a"), 0.3)
	var screen := _m(StationScenery.MONITOR, 0.6, 0.45, 0.0)
	var line := _m(StationScenery.MONITOR_LINE, 0.2, 0.6, 0.0)
	var gold := _m(StationScenery.GOLD, 0.5)
	var n := 0
	var hall := t.hall
	for k in hall.size() - 1:
		var d := (hall[k + 1] - hall[k]).normalized()
		var right := Vector2(-d.y, d.x)
		var length := hall[k].distance_to(hall[k + 1])
		# (Clear of the corners: on the inside of a turn the wall only starts
		# half a hall-width along.)
		var along := half + 1.5
		while along < length - half - 1.5:
			var p := hall[k] + d * along
			along += 8.0
			var s := -1.0 if n % 2 == 0 else 1.0
			if Vector3(p.x, 0, p.y).length() < 14.0 or (s > 0.0 and k in StationTrack.STUDIO_SEGS):
				continue
			var w := p + right * s * (half - 0.03)
			var z := Vector3(-right.x * s, 0, -right.y * s)
			var root := _node(sc, Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), Vector3(w.x, 0, w.y)), "Decor")
			match n % 4:
				0:
					# One of the newsroom's doors, with an ON AIR light over it.
					_sprite(root, doors[(n / 4) % doors.size()], 0.125, Vector3(0, 1.62, 0.02))
					var on := rng.randf() < 0.6
					_add(root, Toon.box(Vector3(1.3, 0.4, 0.12)), _m(Color("e8242e") if on else Color("5a2a2e"), 0.4, 0.9 if on else 0.0), Transform3D(Basis(), Vector3(0, 3.65, 0.04)), "", false)
					sc.label(root, "ON AIR", 0.0022, Color.WHITE if on else Color("b08a8a"), Transform3D(Basis(), Vector3(0, 3.65, 0.11)), Color("7a0b10"))
				1, 3:
					# A wall monitor like the newsroom's: blue screen, light lines,
					# and one of the show's cards on it.
					_add(root, Toon.box(Vector3(3.4, 2.0, 0.12)), frame, Transform3D(Basis(), Vector3(0, 3.3, 0.02)), "", false)
					_add(root, Toon.box(Vector3(3.1, 1.7, 0.14)), screen, Transform3D(Basis(), Vector3(0, 3.3, 0.03)), "", false)
					_add(root, Toon.box(Vector3(1.2, 0.12, 0.16)), line, Transform3D(Basis(), Vector3(0.55, 3.75, 0.04)), "", false)
					_add(root, Toon.box(Vector3(1.4, 0.12, 0.16)), line, Transform3D(Basis(), Vector3(0.65, 3.45, 0.04)), "", false)
					_sprite(root, icons[rng.randi() % icons.size()], 0.11, Vector3(-0.85, 3.3, 0.12))
				2:
					# A BREAKING NEWS button on a gold plaque.
					_add(root, Toon.soft_box(Vector3(2.6, 3.0, 0.1), 4.0), gold, Transform3D(Basis(), Vector3(0, 2.9, 0.02)), "", false)
					_add(root, Toon.soft_box(Vector3(2.3, 2.7, 0.12), 4.0), frame, Transform3D(Basis(), Vector3(0, 2.9, 0.03)), "", false)
					_sprite(root, "news_button", 0.085, Vector3(0, 3.25, 0.1))
					sc.label(root, "BREAKING NEWS", 0.0017, Color.WHITE, Transform3D(Basis(), Vector3(0, 1.95, 0.1)), Color("7a0b10"), 120)
			n += 1


## A flat pixel-art sprite (copied from the station's own game) on a wall.
func _sprite(parent: Node3D, file: String, px: float, pos: Vector3) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = load("res://tracks/station/tingot/%s.png" % file)
	sp.pixel_size = px
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.double_sided = false
	sp.position = pos
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)
	return sp


## The doorways: glass doors out of the station, the loading-dock door back
## in from the Field Report, and the tunnel mouths of the locker room.
func _doorways() -> void:
	var exit_i := _boundary("station", "path")
	_frame(exit_i, 5.2, Color("8a93a3"), "EXIT", Color("2fbf71"))
	var back_i := _boundary("report", "station")
	_frame(back_i, 6.4, Color("f2b632"), "STUDIO ENTRANCE", Color("1b2a5a"))
	for z: Array in [["park", "locker"], ["locker", "report"]]:
		var i := _boundary(z[0], z[1])
		_frame(i, StationScenery.LOCKER_H, StationScenery.HOME_A, "HOME TEAM" if z[0] == "park" else "", StationScenery.HOME_A)


func _frame(i: int, h: float, col: Color, sign_text: String, sign_col: Color) -> void:
	var root := _node(sc, _across(i), "Doorway")
	var mat := _m(col, 0.4)
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.box(Vector3(0.7, h + 0.5, 0.9)), mat, Transform3D(Basis(), Vector3(s * (half + 0.25), (h + 0.5) * 0.5, 0)))
	_add(root, Toon.box(Vector3(t.road_width + 1.9, 0.8, 0.9)), mat, Transform3D(Basis(), Vector3(0, h + 0.1, 0)))
	if sign_text != "":
		var w := 0.9 + sign_text.length() * 0.42
		var sign_y := h - 0.75 if h > 5.0 else h + 1.0
		_add(root, Toon.soft_box(Vector3(w, 0.8, 0.2), 6.0), _m(sign_col, 0.3, 0.5), Transform3D(Basis(), Vector3(0, sign_y, 0)), "", false)
		for face: float in [1.0, -1.0]:
			sc.label(root, sign_text, 0.0036, Color.WHITE, Transform3D(Basis(Vector3.UP, 0.0 if face > 0 else PI), Vector3(0, sign_y, 0.12 * face)), sign_col.darkened(0.5))


## The station's main block, filling the space inside its halls, with big
## windows on the ballpark side, the CHANNEL G logo, dishes and a mast.
func _main_block() -> void:
	# Everything left of the halls, from the back door round to the exit,
	# closed off along the ballpark side.
	var poly := t.hall_side(-(half + StationScenery.WALL_T))
	var h := 8.2
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		push_warning("Station block outline would not triangulate")
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in tris.size():
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(poly[tris[k]].x, h, poly[tris[k]].y))
	var roof := _add(sc, st.commit(), _m(Color("7d8291"), 0.1, 0.0, 2.0), Transform3D.IDENTITY, "BlockRoof", false)
	roof.material_override = _two_sided(Color("7d8291"))
	# Walls round the outline (the ones along the halls hide behind the hall walls).
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		sc.quad(walls, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), StationScenery.NEWS_OUT)
	walls.generate_normals()
	_add(sc, walls.commit(), sc.vc_mat(), Transform3D.IDENTITY, "BlockWalls", false)
	# The long wall facing the ballpark (outline's closing edge): windows and logo.
	var a2 := poly[poly.size() - 1]
	var b2 := poly[0]
	var a3 := Vector3(a2.x, 0, a2.y)
	var b3 := Vector3(b2.x, 0, b2.y)
	var along := (b3 - a3)
	var length := along.length()
	var mid := (a3 + b3) * 0.5
	# Face outward (away from the block's middle).
	var centre := Vector3.ZERO
	for q in poly:
		centre += Vector3(q.x, 0, q.y)
	centre /= poly.size()
	var out := Vector3.UP.cross(along.normalized())
	if out.dot(mid - centre) < 0.0:
		out = -out
	var face := Node3D.new()
	face.name = "Facade"
	face.transform = Transform3D(Basis(out.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, out), mid + out * 0.05)
	sc.add_child(face)
	var glass := _m(Color("8fd3ff"), 0.9, 0.15)
	var cols := int(length / 4.5)
	for c in cols:
		for r in 2:
			_add(face, Toon.box(Vector3(3.2, 2.0, 0.1)), glass, Transform3D(Basis(), Vector3(-length * 0.5 + 2.25 + c * 4.5, 1.8 + r * 3.0, 0)), "", false)
	_add(face, Toon.box(Vector3(length, 0.4, 0.3)), _m(StationScenery.GOLD), Transform3D(Basis(), Vector3(0, 7.2, 0.1)), "", false)
	# Rooftop: the big logo sign, satellite dishes and the mast.
	var logo_at := mid - out * 6.0 + Vector3.UP * h
	var logo := _node(sc, Transform3D(face.transform.basis, logo_at), "Logo")
	_add(logo, Toon.box(Vector3(26.0, 0.4, 0.4)), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(0, 0.6, 0)))
	for s: float in [-1.0, 0.0, 1.0]:
		_add(logo, Toon.tube(0.12, 0.12, 2.0, 8), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(s * 10.0, 1.0, -0.3)))
	sc.label(logo, "CHANNEL G", 0.05, Color("ffd23f"), Transform3D(Basis(), Vector3(0, 4.0, 0)), Color("1b2a5a"), 200)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 4:
		var q: Vector2 = poly[rng.randi() % poly.size()].lerp(Vector2(centre.x, centre.z), 0.55)
		_dish(Vector3(q.x, h, q.y), rng.randf() * TAU, 1.4 + rng.randf() * 0.8)
	var mast_at := Vector3(centre.x, h, centre.z)
	_add(sc, Toon.tube(0.15, 0.5, 26.0, 8), _m(Color("e8423a")), Transform3D(Basis(), mast_at + Vector3.UP * 13.0), "Mast")
	for k in 4:
		_add(sc, Toon.tube(0.52 - k * 0.1, 0.55 - k * 0.1, 0.6, 8), _m(Color.WHITE), Transform3D(Basis(), mast_at + Vector3.UP * (4.0 + k * 5.5)))
	_add(sc, Toon.ball(0.5, 8, 12), _m(Color("ff3a3a"), 0.4, 1.0), Transform3D(Basis(), mast_at + Vector3.UP * 26.4), "MastLight", false)


func _dish(at: Vector3, yaw: float, size: float) -> void:
	var root := _node(sc, Transform3D(Basis(Vector3.UP, yaw), at), "Dish")
	_add(root, Toon.tube(0.12, 0.18, 1.2, 8), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(0, 0.6, 0)))
	var dish := _add(root, Toon.ball(size, 10, 18), _m(Color("f4f6fa"), 0.3), Transform3D(Basis(Vector3.RIGHT, -0.7).scaled(Vector3(1, 0.3, 1)), Vector3(0, 1.5, 0)))
	dish.scale = Vector3(1, 0.3, 1)
	_add(root, Toon.tube(0.03, 0.03, size * 1.1, 6), _m(Color("8a93a3")), Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 1.5 + size * 0.4, -size * 0.35)))


func _two_sided(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# --- News studio -------------------------------------------------------------------

## The news studio fills the inside of the U (seen through the glass on three
## sides as you go round): the news desk with the BREAKING NEWS button on it,
## a big screen, cameras and lights.
func _studio() -> void:
	var r := t.hall_side(half + 0.3)
	var a := r[1]
	var b := r[2]
	var c := r[3]
	var d := r[4]
	var poly := PackedVector2Array([a, b, c, d])
	var out2 := (a - b).normalized()   # toward the back wall
	var out := Vector3(out2.x, 0, out2.y)
	var back_mid := Vector3((a.x + d.x) * 0.5, 0, (a.y + d.y) * 0.5)
	var wall_b := Basis(Vector3.UP.cross(-out).normalized(), Vector3.UP, -out)   # +Z faces into the studio
	_add(sc, Toon.box(Vector3(a.distance_to(d) + 1.2, StationScenery.HALL_H, 0.6)), _m(Color("1e2233"), 0.1), Transform3D(wall_b, back_mid + out * 0.3 + Vector3.UP * StationScenery.HALL_H * 0.5), "StudioBack")
	var tris := Geometry2D.triangulate_polygon(poly)
	if not tris.is_empty():
		for y: float in [0.025, StationScenery.HALL_H]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for k in tris.size():
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(poly[tris[k]].x, y, poly[tris[k]].y))
			var mi := _add(sc, st.commit(), null, Transform3D.IDENTITY, "StudioFloor" if y < 1.0 else "Ceiling_Studio", false)
			mi.material_override = _two_sided(Color("2a3552") if y < 1.0 else Color("161d33"))
			# Roof over it, matching the halls.
			if y > 1.0:
				var roof := _add(sc, st.commit(), null, Transform3D(Basis(), Vector3.UP * 0.05), "Roof", false)
				roof.material_override = _two_sided(Color("4a5470"))
	# The set, facing out across the U.
	var set_b := Basis(Vector3.UP.cross(-out).normalized(), Vector3.UP, -out)
	var set_root := _node(sc, Transform3D(set_b, back_mid - out * 11.0), "NewsSet")
	# Big screen on the back wall.
	_add(set_root, Toon.box(Vector3(9.0, 3.6, 0.2)), _m(Color("15192a")), Transform3D(Basis(), Vector3(0, 3.0, -3.6)))
	_add(set_root, Toon.box(Vector3(8.6, 3.2, 0.22)), _m(Color("2f6bd8"), 0.4, 0.6, 0.0), Transform3D(Basis(), Vector3(0, 3.0, -3.55)))
	sc.label(set_root, "BREAKING NEWS", 0.0068, Color.WHITE, Transform3D(Basis(), Vector3(0, 3.4, -3.42)), Color("1b2a5a"), 140)
	sc.label(set_root, "LIVE", 0.006, Color("ffd23f"), Transform3D(Basis(), Vector3(-3.2, 1.9, -3.42)), Color("7a0b10"), 140)
	# The desk: a curved blue desk with a gold strip, and two chairs behind it.
	var desk := _add(set_root, Toon.tube(2.6, 2.6, 1.0, 24), _m(Color("2f4fa8"), 0.5), Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.45)), Vector3(0, 0.5, -1.4)))
	desk.scale = Vector3(1.0, 1.0, 0.45)
	var strip := _add(set_root, Toon.tube(2.62, 2.62, 0.14, 24), _m(StationScenery.GOLD, 0.6), Transform3D(Basis(), Vector3(0, 0.75, -1.4)))
	strip.scale = Vector3(1.0, 1.0, 0.46)
	var top := _add(set_root, Toon.tube(2.75, 2.75, 0.08, 24), _m(Color("f4f6fa"), 0.6), Transform3D(Basis(), Vector3(0, 1.04, -1.4)))
	top.scale = Vector3(1.0, 1.0, 0.5)
	# The big red BREAKING NEWS button on the desk.
	_add(set_root, Toon.tube(0.55, 0.62, 0.22, 20), _m(Color("4a5068"), 0.4), Transform3D(Basis(), Vector3(1.3, 1.19, -1.05)))
	var dome := _add(set_root, Toon.ball(0.48, 12, 20), _m(Color("e2433b"), 0.7, 0.25), Transform3D(Basis().scaled(Vector3(1, 0.55, 1)), Vector3(1.3, 1.3, -1.05)))
	dome.scale = Vector3(1, 0.55, 1)
	_add(set_root, Toon.box(Vector3(0.5, 0.06, 0.12)), _m(Color("fbeaea"), 0.2), Transform3D(Basis(), Vector3(1.3, 1.57, -1.05)), "", false)
	# Show cards up on the screen.
	for j in 3:
		_sprite(set_root, ["icon_jackpot", "icon_studio_audience", "icon_hot_streak"][j], 0.07, Vector3(1.6 + j * 1.0, 2.0, -3.4))
	for s: float in [-1.0, 1.0]:
		var chair := _node(set_root, Transform3D(Basis(), Vector3(s * 1.0, 0, -2.4)), "Chair")
		_add(chair, Toon.tube(0.05, 0.05, 0.6, 6), _m(Color("2a2a32")), Transform3D(Basis(), Vector3(0, 0.3, 0)))
		_add(chair, Toon.soft_box(Vector3(0.6, 0.12, 0.6), 4.0), _m(Color("e8242e")), Transform3D(Basis(), Vector3(0, 0.66, 0)))
		_add(chair, Toon.soft_box(Vector3(0.6, 0.8, 0.12), 4.0), _m(Color("e8242e")), Transform3D(Basis(), Vector3(0, 1.1, -0.28)))
		# Studio cameras on pedestals, pointed at the desk.
		var cam := _node(set_root, Transform3D(Basis(Vector3.UP, PI + s * 0.35), Vector3(s * 3.4, 0, 1.6)), "StudioCamera")
		_add(cam, Toon.tube(0.5, 0.6, 0.2, 10), _m(Color("2a2a32")), Transform3D(Basis(), Vector3(0, 0.1, 0)))
		_add(cam, Toon.tube(0.07, 0.07, 1.3, 8), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(0, 0.85, 0)))
		_add(cam, Toon.soft_box(Vector3(0.5, 0.5, 0.9), 4.0), _m(Color("2a2a32")), Transform3D(Basis(), Vector3(0, 1.65, 0)))
		_add(cam, Toon.tube(0.16, 0.18, 0.3, 12), _m(Color("15192a"), 0.8), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.65, -0.55)))
		_add(cam, Toon.box(Vector3(0.28, 0.2, 0.04)), _m(Color("e8242e"), 0.4, 1.0), Transform3D(Basis(), Vector3(0, 1.95, 0.0)))
		# Lights on stands.
		var lamp := _node(set_root, Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 4.6, 0, -2.6)), "StudioLight")
		_add(lamp, Toon.tube(0.04, 0.04, 3.2, 6), _m(Color("2a2a32")), Transform3D(Basis(), Vector3(0, 1.6, 0)))
		_add(lamp, Toon.soft_box(Vector3(0.9, 0.7, 0.4), 4.0), _m(Color("2a2a32")), Transform3D(Basis(), Vector3(0, 3.3, 0)))
		_add(lamp, Toon.box(Vector3(0.75, 0.55, 0.05)), _m(Color("fff6c8"), 0.0, 1.2), Transform3D(Basis(), Vector3(0, 3.3, 0.21)), "", false)


# --- Locker room -------------------------------------------------------------------

func _locker_room() -> void:
	var blue := _m(StationScenery.HOME_A.darkened(0.15), 0.3)
	var vent := _m(StationScenery.HOME_A.darkened(0.45), 0.1)
	var plate := _m(Color("f4f1e8"), 0.2)
	var bench := _m(Color("b07a48"), 0.2)
	for run: PackedInt32Array in sc.runs(["locker"]):
		for k in run.size() - 1:
			var i := run[k]
			for s: float in [-1.0, 1.0]:
				var root := _node(sc, Transform3D(sc.face_in(i, s), sc.at(i, s * (half - 0.03))), "Lockers")
				for d: float in [-0.38, 0.38]:
					_add(root, Toon.box(Vector3(0.7, 2.3, 0.08)), blue, Transform3D(Basis(), Vector3(d, 1.55, 0.02)), "", false)
					for v in 3:
						_add(root, Toon.box(Vector3(0.4, 0.04, 0.1)), vent, Transform3D(Basis(), Vector3(d, 2.45 - v * 0.1, 0.03)), "", false)
					_add(root, Toon.box(Vector3(0.3, 0.12, 0.1)), plate, Transform3D(Basis(), Vector3(d, 2.15, 0.03)), "", false)
				if k % 3 == 1:
					_add(root, Toon.box(Vector3(1.5, 0.12, 0.4)), bench, Transform3D(Basis(), Vector3(0, 0.45, 0.2)), "", false)
		# Team logo on the floor, a banner hung from the ceiling.
		var mid := run[run.size() / 2]
		_add(sc, Toon.tube(3.0, 3.0, 0.02, 32), _m(StationScenery.HOME_A, 0.3, 0.0, 0.0), Transform3D(Basis(), sc.at(mid, 0.0, 0.045)), "TeamLogo", false)
		_add(sc, Toon.tube(2.6, 2.6, 0.02, 32), _m(Color.WHITE, 0.3, 0.0, 0.0), Transform3D(Basis(), sc.at(mid, 0.0, 0.05)), "", false)
		sc.label(sc, "G", 0.04, StationScenery.HOME_A, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, 0.0), sc.at(mid, 0.0, 0.07)), Color.WHITE, 120)


# --- Field Report ------------------------------------------------------------------

## The Field Report set: a news van with its dish up, a camera on a tripod
## pointed at the reporter's spot, the weather board, an arch announcing it,
## lamp posts and trees. FieldWeather takes care of the sky.
var weather_board: Label3D
var weather_sub: Label3D


func _report_set() -> void:
	var run: PackedInt32Array = sc.runs(["report"])[0]
	# Arch over the road where you come out of the locker room.
	var arch := _node(sc, _across(run[6]), "ReportArch")
	for s: float in [-1.0, 1.0]:
		_add(arch, Toon.tube(0.3, 0.35, 7.0, 10), _m(Color("e8242e"), 0.4), Transform3D(Basis(), Vector3(s * (half + 1.2), 3.5, 0)))
	_add(arch, Toon.soft_box(Vector3(t.road_width + 3.4, 1.7, 0.4), 6.0), _m(Color("1b2a5a")), Transform3D(Basis(), Vector3(0, 6.6, 0)))
	_add(arch, Toon.soft_box(Vector3(2.6, 1.0, 0.5), 6.0), _m(Color("e8242e"), 0.4, 0.8), Transform3D(Basis(), Vector3(-half + 1.0, 6.6, 0.05)), "", false)
	for face: float in [1.0, -1.0]:
		var bf := Basis(Vector3.UP, 0.0 if face > 0 else PI)
		sc.label(arch, "FIELD REPORT", 0.0095, Color.WHITE, Transform3D(bf, Vector3(1.2 * face, 6.6, 0.22 * face)))
		sc.label(arch, "LIVE", 0.006, Color.WHITE, Transform3D(bf, Vector3((-half + 1.0) * face, 6.6, 0.27 * face)), Color("7a0b10"))
	# Lamp posts down both sides.
	var pole := _m(Color("2a2f45"), 0.4)
	var bulb := _m(Color("fff6c8"), 0.2, 0.9)
	var k := 3
	var n := 0
	while k < run.size() - 3:
		var s := -1.0 if n % 2 == 0 else 1.0
		var i := run[k]
		var p := sc.at(i, s * (half + 1.6))
		if sc.clear_of_road(p, 1.0):
			var lp := _node(sc, Transform3D(sc.face_in(i, s), p), "Lamp")
			_add(lp, Toon.tube(0.1, 0.14, 5.0, 8), pole, Transform3D(Basis(), Vector3(0, 2.5, 0)))
			_add(lp, Toon.tube(0.06, 0.06, 1.4, 6), pole, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 4.95, 0.65)))
			_add(lp, Toon.ball(0.3, 8, 12), bulb, Transform3D(Basis(), Vector3(0, 4.8, 1.3)), "", false)
		n += 1
		k += 16
	# The news van, camera and reporter's spot inside the first big bend.
	var van_at := StationTrack.napkin(1080, 1115)
	var look_at := StationTrack.napkin(1000, 1170)
	_van(van_at, sc.facing(van_at, look_at))
	var spot := StationTrack.napkin(1010, 1165)
	var road_pt := t.curve.get_closest_point(spot)
	var cam_at := spot + (spot - road_pt).normalized() * 5.0
	_camera_crew(cam_at, spot)
	# The weather board inside the bottom bend.
	var board_at := StationTrack.napkin(905, 1215)
	var board_look := t.curve.get_closest_point(board_at)
	_weather_board(board_at, sc.facing(board_at, board_look))
	_trees(run)


func _van(at: Vector3, b: Basis) -> void:
	var root := _node(sc, Transform3D(b, at), "NewsVan")
	var white := _m(Color("f4f6fa"), 0.4)
	var blue := _m(Color("2f6bd8"), 0.4)
	_add(root, Toon.soft_box(Vector3(2.6, 2.5, 5.4), 6.0), white, Transform3D(Basis(), Vector3(0, 1.75, 0.4)))
	_add(root, Toon.soft_box(Vector3(2.5, 1.7, 1.6), 6.0), white, Transform3D(Basis(), Vector3(0, 1.35, -2.7)))
	_add(root, Toon.box(Vector3(2.3, 0.8, 0.1)), _m(Color("8fd3ff"), 0.9, 0.2), Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 1.85, -3.45)))
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.box(Vector3(0.02, 0.5, 5.4)), blue, Transform3D(Basis(), Vector3(s * 1.31, 1.4, 0.4)), "", false)
		var lb := Basis(Vector3.UP, s * PI * 0.5)
		sc.label(root, "CHANNEL G NEWS", 0.0055, Color("1b2a5a"), Transform3D(lb, Vector3(s * 1.33, 2.2, 0.4)), Color.WHITE, 140)
		for z: float in [-2.5, 1.8]:
			_add(root, Toon.tube(0.45, 0.45, 0.35, 16), _m(Color("23232b")), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 1.2, 0.45, z)))
	# Dish on its mast, pointing at the sky.
	_add(root, Toon.tube(0.1, 0.12, 2.6, 8), _m(Color("8a93a3")), Transform3D(Basis(), Vector3(0, 4.2, 1.6)))
	var dish := _add(root, Toon.ball(1.2, 10, 18), _m(Color("f4f6fa"), 0.3), Transform3D(Basis(Vector3.RIGHT, 0.8), Vector3(0, 5.6, 1.6)))
	dish.scale = Vector3(1, 0.3, 1)
	_add(root, Toon.box(Vector3(1.2, 0.5, 0.06)), _m(Color("e8242e"), 0.4, 0.9), Transform3D(Basis(), Vector3(0, 3.2, -3.0)), "", false)
	sc.label(root, "LIVE", 0.0045, Color.WHITE, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 3.2, -3.04)), Color("7a0b10"))


func _camera_crew(at: Vector3, spot: Vector3) -> void:
	var root := _node(sc, Transform3D(sc.facing(at, spot), at), "Camera")
	var dark := _m(Color("2a2a32"), 0.4)
	for k in 3:
		var a := k * TAU / 3.0
		_add(root, Toon.tube(0.03, 0.03, 1.7, 6), dark, Transform3D(Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), 0.25), Vector3(cos(a) * 0.3, 0.8, sin(a) * 0.3)))
	_add(root, Toon.soft_box(Vector3(0.5, 0.55, 1.0), 4.0), dark, Transform3D(Basis(), Vector3(0, 1.75, 0)))
	_add(root, Toon.tube(0.18, 0.2, 0.4, 12), _m(Color("15192a"), 0.8), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.75, 0.65)))
	_add(root, Toon.box(Vector3(0.3, 0.2, 0.05)), _m(Color("e8242e"), 0.4, 1.0), Transform3D(Basis(), Vector3(0, 2.1, 0.1)), "", false)
	# The reporter's spot: a mic on a stand and a big umbrella.
	var mic := _node(sc, Transform3D(sc.facing(spot, at), spot), "ReporterSpot")
	_add(mic, Toon.tube(0.03, 0.03, 1.5, 6), dark, Transform3D(Basis(), Vector3(0, 0.75, 0)))
	_add(mic, Toon.ball(0.1, 8, 10), dark, Transform3D(Basis(), Vector3(0, 1.55, 0)))
	_add(mic, Toon.box(Vector3(0.22, 0.14, 0.14)), _m(Color("2f6bd8"), 0.4), Transform3D(Basis(), Vector3(0, 1.4, 0)))
	_add(mic, Toon.tube(0.03, 0.03, 2.4, 6), dark, Transform3D(Basis(), Vector3(0.8, 1.2, 0)))
	var umb := _add(mic, Toon.ball(1.3, 8, 16), _m(Color("e8242e"), 0.3), Transform3D(Basis(), Vector3(0.8, 2.4, 0)))
	umb.scale = Vector3(1.0, 0.35, 1.0)


func _weather_board(at: Vector3, b: Basis) -> void:
	var root := _node(sc, Transform3D(b, at), "WeatherBoard")
	var dark := _m(Color("2a2f45"), 0.4)
	for s: float in [-1.0, 1.0]:
		_add(root, Toon.tube(0.15, 0.18, 4.0, 8), dark, Transform3D(Basis(), Vector3(s * 3.4, 2.0, 0)))
	_add(root, Toon.box(Vector3(7.6, 4.0, 0.3)), dark, Transform3D(Basis(), Vector3(0, 5.4, 0)))
	_add(root, Toon.box(Vector3(7.2, 3.6, 0.32)), _m(Color("2f6bd8"), 0.5, 0.5, 0.0), Transform3D(Basis(), Vector3(0, 5.4, 0.01)))
	sc.label(root, "WEATHER", 0.006, Color("ffd23f"), Transform3D(Basis(), Vector3(0, 6.6, 0.2)), Color("1b2a5a"), 140)
	weather_board = sc.label(root, "SUNNY", 0.011, Color.WHITE, Transform3D(Basis(), Vector3(0, 5.3, 0.2)), Color("1b2a5a"), 140)
	weather_sub = sc.label(root, "", 0.0045, Color("dff2ff"), Transform3D(Basis(), Vector3(0, 4.15, 0.2)), Color("1b2a5a"), 120)
	sc.set_meta("weather_board", weather_board)
	sc.set_meta("weather_sub", weather_sub)


func _trees(run: PackedInt32Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in run:
		lo = lo.min(Vector2(t.points[i].x, t.points[i].z))
		hi = hi.max(Vector2(t.points[i].x, t.points[i].z))
	lo -= Vector2(25, 15)
	hi += Vector2(25, 25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var trunk := _m(Color("8a5a35"))
	var leaves: Array[ShaderMaterial] = [_m(Color("3fae4a")), _m(Color("5cc84f")), _m(Color("2f9a5a"))]
	var avoid := [StationTrack.napkin(1080, 1115), StationTrack.napkin(1010, 1165), StationTrack.napkin(905, 1215)]
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(lo.x, hi.x), 0, rng.randf_range(lo.y, hi.y))
		if not sc.clear_of_road(p, 5.0):
			continue
		# Not inside the station or on the ballpark side of it.
		if p.z < StationTrack.napkin(0, 940).z:
			continue
		var near_set := false
		for q: Vector3 in avoid:
			if p.distance_to(q) < 9.0:
				near_set = true
		if near_set:
			continue
		placed += 1
		var tree := _node(sc, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.6)), p), "Tree")
		tree.add_to_group("report_tree")
		_add(tree, Toon.tube(0.25, 0.35, 2.0, 8), trunk, Transform3D(Basis(), Vector3(0, 1.0, 0)))
		var lm := leaves[rng.randi() % leaves.size()]
		if rng.randf() < 0.6:
			_add(tree, Toon.ball(1.6, 8, 12), lm, Transform3D(Basis(), Vector3(0, 3.0, 0)), "Leaves")
			_add(tree, Toon.ball(1.1, 8, 12), lm, Transform3D(Basis(), Vector3(0.6, 3.9, 0.3)), "Leaves")
		else:
			_add(tree, Toon.tube(0.0, 1.6, 3.2, 10), lm, Transform3D(Basis(), Vector3(0, 3.2, 0)), "Leaves")
			_add(tree, Toon.tube(0.0, 1.2, 2.4, 10), lm, Transform3D(Basis(), Vector3(0, 4.6, 0)), "Leaves")
