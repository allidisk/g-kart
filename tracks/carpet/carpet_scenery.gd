extends Node3D
## Everything you see on Red Carpet Runway (a premiere night in Tingot's
## world):
## - the red carpet: gold stanchions and velvet ropes, cheering fans on risers
##   behind them, photographers whose camera flashes pop as you pass, and
##   searchlights sweeping the sky,
## - the theatre: its front with the marquee; inside, a marble lobby with
##   chandeliers and framed posters, the auditorium (rows of seats full of
##   audience either side of the aisle), the stage (wooden boards, footlights,
##   red curtains, spotlights, the giant gold trophy) and the black backstage
##   corridors with flight cases, costume racks and dressing-room doors,
## - the stage-door alley: the stars' trailers and string lights,
## - the after-party plaza: a lit fountain, tables under umbrellas, fireworks,
## - the boulevard: Tingot's billboards (Channel G, and the products he's
##   paid to smile at), palm trees, street lamps, the city behind,
## - the limo drop-off: limousines parked round its island.

const ROAD := preload("res://tracks/carpet/carpet_road.gdshader")
const SKY := preload("res://tracks/carpet/carpet_sky.gdshader")
const STYLE := {"carpet": 0, "alley": 1, "blvd": 1, "limo": 1, "party": 2}
const ROOM_FLOOR := {"lobby": 3, "aisle": 4, "stage": 5, "backstage": 6}
const BILLBOARDS := ["channel_g", "puff_pop", "brow_wow", "click_os"]

const GOLD := Color("f2b632")
const VELVET := Color("a3121f")
const NAVY := Color("1b2a5a")
const CREAM := Color("efe3c8")
const NIGHT_WALL := Color("2b2140")
const BLACK := Color("1c1c22")
const CURTAIN := Color("8e0f1c")
## Fans' and audience's clothes, and skin tones (they're everyday folk).
const CLOTHES := [Color("e84a5f"), Color("3a7bd5"), Color("f2b632"), Color("6cc04a"), Color("9b59b6"),
	Color("f4f1e8"), Color("2c2c34"), Color("ff8c42"), Color("2ec4b6")]
const SKIN := [Color("f1c7a3"), Color("d9a07a"), Color("a8714f"), Color("6e4630"), Color("ffe0c7")]

var track: CarpetTrack
var _rng := RandomNumberGenerator.new()
var _multi := {}
var _beams: Array[Node3D] = []
var _flashes: Array[MeshInstance3D] = []
var _flash_t: Array[float] = []
var _flash_lights: Array[OmniLight3D] = []
var _next_firework := 1.0
var _t := 0.0
var _half := 8.0
var _wall_lat := 10.0


func build(t: CarpetTrack) -> void:
	track = t
	_rng.seed = 20261206
	_half = t.road_width * 0.5
	_wall_lat = _half + CarpetTrack.HALL_SIDE
	_environment()
	_ground()
	_roads()
	_barriers()
	_carpet()
	_theatre_outside()
	_halls()
	_auditorium()
	_stage()
	_backstage_props()
	_alley()
	_party()
	_boulevard()
	_limos()
	_city()
	_flush()


# --- Helpers ---------------------------------------------------------------------------

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs := PackedVector2Array()) -> void:
	var n := (d - a).cross(b - a).normalized()
	var vs := [a, b, c, a, c, d]
	var idx := [0, 1, 2, 0, 2, 3]
	for k in 6:
		st.set_normal(n)
		if uvs.size() == 4:
			st.set_uv(uvs[idx[k]])
		st.add_vertex(vs[k])


func _commit(st: SurfaceTool, mat: Material, node_name: String, shadows := false) -> MeshInstance3D:
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _shader(s: Shader, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _plain(c: Color, both_sides := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if both_sides:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _beam_mat(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(c, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


var _mats := {}


## Shared toon material per colour (so the multimeshes batch).
func _toon(c: Color, outline := 2.0, gloss := 0.0) -> Material:
	var key := "%s|%.1f|%.1f" % [c.to_html(), outline, gloss]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss)
	return _mats[key]


func _put(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var id := "%s|%d" % [key, mat.get_instance_id()]
	if not _multi.has(id):
		_multi[id] = [mesh, mat, []]
	(_multi[id][2] as Array).append(xf)


func _flush() -> void:
	for id: String in _multi:
		var e: Array = _multi[id]
		var xfs: Array = e[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		mm.instance_count = xfs.size()
		for n in xfs.size():
			mm.set_instance_transform(n, xfs[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = id.get_slice("|", 0).capitalize()
		mmi.multimesh = mm
		mmi.material_override = e[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_multi.clear()


func _v(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Sample i's point moved `lat` metres right (as you drive), `y` up.
func _at(i: int, lat: float, y := 0.0) -> Vector3:
	var m := track.points.size()
	var k := posmod(i, m)
	return track.points[k] + track.rights[k] * lat + Vector3.UP * y


## Basis facing back toward the road from side s (-1 left, +1 right) at sample i.
func _face_road(i: int, s: float) -> Basis:
	var r := track.rights[posmod(i, track.points.size())]
	return Basis.looking_at(r * s, Vector3.UP)


## Nearest flat distance from p to the road's centre line.
func _road_dist(p: Vector3) -> float:
	var best := INF
	for q in track.points:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best


func _static_box(at: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	body.transform = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _static_cylinder(at: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	body.position = at + Vector3.UP * height * 0.5
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _label(parent: Node3D, text: String, px: float, col: Color, xf: Transform3D, outline := Color("1b1b40"), size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.num_font()
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = outline
	l.outline_size = 24
	l.double_sided = false
	l.transform = xf
	parent.add_child(l)
	return l


# --- Night -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env and env.sky:
				env.sky.sky_material = _shader(SKY)
			env.ambient_light_color = Color(0.62, 0.56, 0.66)
			env.ambient_light_energy = 0.42
			env.glow_enabled = true
			env.glow_intensity = 0.4
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			var moon := n as DirectionalLight3D
			moon.light_color = Color(0.75, 0.7, 1.0)
			moon.light_energy = 0.32
			moon.rotation_degrees = Vector3(-60, 150, 0)
			moon.shadow_normal_bias = 2.0
			moon.shadow_blur = 1.5


# --- Ground and roads ------------------------------------------------------------------

func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	var mi := MeshInstance3D.new()
	mi.name = "Pavement"
	mi.mesh = plane
	mi.material_override = _shader(ROAD, {"style": 7})
	mi.position = Vector3(110, -0.02, -80)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# The after-party plaza: warm paving round the fountain.
	var disc := CylinderMesh.new()
	disc.top_radius = 44.0
	disc.bottom_radius = 44.0
	disc.height = 0.02
	disc.radial_segments = 64
	var pz := MeshInstance3D.new()
	pz.name = "Plaza"
	pz.mesh = disc
	pz.material_override = _shader(ROAD, {"style": 2})
	pz.position = _v(CarpetTrack.FOUNTAIN, -0.005)
	pz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pz)


func _roads() -> void:
	var sts := {}
	var m := track.points.size()
	var along := 0.0
	for i in m:
		var k := (i + 1) % m
		var seg := track.points[i].distance_to(track.points[k])
		var z := track.zones[i]
		if z == "hall" or not STYLE.has(z):
			along += seg
			continue
		var style: int = STYLE[z]
		if not sts.has(style):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[style] = st
		var s: SurfaceTool = sts[style]
		var lift := 0.035 if style == 0 else 0.03
		var a := track.points[i] + Vector3.UP * lift
		var b := track.points[k] + Vector3.UP * lift
		var ri := track.rights[i] * _half
		var rk := track.rights[k] * _half
		var vs := [a - ri, b - rk, b + rk, a - ri, b + rk, a + ri]
		var uvs := [Vector2(0, along), Vector2(0, along + seg), Vector2(1, along + seg), Vector2(0, along), Vector2(1, along + seg), Vector2(1, along)]
		for v in 6:
			s.set_normal(Vector3.UP)
			s.set_uv(uvs[v])
			s.add_vertex(vs[v])
		along += seg
	for style: int in sts:
		_commit(sts[style], _shader(ROAD, {"style": style, "width": track.road_width}), "Road_%d" % style)


## Low navy barriers with a gold top where the road has walls outside
## (the carpet's are velvet ropes instead; see _carpet).
func _barriers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := track.points.size()
	var lat := _half + 0.25
	for i in m:
		var k := (i + 1) % m
		var z := track.zones[i]
		if z == "hall" or z == "carpet" or track.zones[k] == "hall":
			continue
		for side in [1, 2]:
			if not (track.walls[i] & side) or not (track.walls[k] & side):
				continue
			var s := -1.0 if side == 1 else 1.0
			var a := _at(i, lat * s)
			var b := _at(k, lat * s)
			var ao := _at(i, (lat + 0.5) * s)
			var bo := _at(k, (lat + 0.5) * s)
			var up := Vector3.UP * 0.85
			var top := Vector3.UP * 1.0
			_quad(st, a + Vector3.DOWN * 0.1, b + Vector3.DOWN * 0.1, b + up, a + up)
			_quad(st, ao + up, bo + up, bo + Vector3.DOWN * 0.1, ao + Vector3.DOWN * 0.1)
			_quad(trim, a + up, b + up, b + top, a + top)
			_quad(trim, a + top, b + top, bo + top, ao + top)
			_quad(trim, ao + top, bo + top, bo + up, ao + up)
	_commit(st, _plain(NAVY), "Barriers")
	var gold := _plain(GOLD)
	gold.metallic = 0.6
	gold.roughness = 0.35
	_commit(trim, gold, "BarrierTrim")


# --- The red carpet ----------------------------------------------------------------------

func _carpet() -> void:
	var post := Toon.tube(0.07, 0.09, 1.0, 10)
	var knob := Toon.ball(0.11, 8, 12)
	var foot := Toon.tube(0.22, 0.25, 0.08, 14)
	var gold := _toon(GOLD, 2.0, 0.6)
	var rope_mat := _toon(VELVET, 1.5, 0.2)
	var m := track.points.size()
	var carpet: Array[int] = []
	for i in m:
		if track.zones[i] == "carpet":
			carpet.append(i)
	var lat := _half + 0.3
	var spacing := 6   # samples (~3 m) between stanchions
	var riser_st := SurfaceTool.new()
	riser_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var photo_i := 0
	for n in range(0, carpet.size(), spacing):
		var i := carpet[n]
		for s: float in [-1.0, 1.0]:
			var p := _at(i, lat * s)
			_put("stanchion", post, gold, Transform3D(Basis(), p + Vector3.UP * 0.5))
			_put("stanchion_knob", knob, gold, Transform3D(Basis(), p + Vector3.UP * 1.05))
			_put("stanchion_foot", foot, gold, Transform3D(Basis(), p + Vector3.UP * 0.04))
			if n + spacing < carpet.size():
				var q := _at(carpet[n + spacing], lat * s)
				var mid := (p + q) * 0.5 + Vector3.UP * 0.72
				var rope := _tube(PackedVector3Array([p + Vector3.UP * 0.95, mid, q + Vector3.UP * 0.95]), 0.05, 0.05, 6)
				Toon.add(self, rope, rope_mat, Transform3D.IDENTITY, "Rope")
		# Fans on risers behind the ropes; photographers at the front.
		for s: float in [-1.0, 1.0]:
			for row in 3:
				for j in 3:
					var along := float(j) / 3.0
					var idx := carpet[mini(n + int(along * spacing), carpet.size() - 1)]
					var rl := lat + 2.2 + row * 1.3 + _rng.randf_range(-0.2, 0.2)
					var base := _at(idx, rl * s) + Vector3.UP * (row * 0.45)
					_fan(base, _face_road(idx, s), row == 2 and _rng.randf() < 0.5)
			var ph := _at(i, (lat + 1.1) * s)
			if photo_i % 2 == 0:
				_photographer(ph, _face_road(i, s))
			photo_i += 1
	# The risers (stepped, carpeted navy).
	if not carpet.is_empty():
		for s: float in [-1.0, 1.0]:
			for row in 3:
				for n2 in carpet.size() - 1:
					var i0 := carpet[n2]
					var i1 := carpet[n2 + 1]
					var l0 := lat + 1.6 + row * 1.3
					var l1 := l0 + 1.3
					var y := row * 0.45 + 0.45
					var a := _at(i0, l0 * s, y)
					var b := _at(i1, l0 * s, y)
					var c := _at(i1, l1 * s, y)
					var d := _at(i0, l1 * s, y)
					_quad(riser_st, a, b, c, d)
					_quad(riser_st, _at(i0, l0 * s), _at(i1, l0 * s), b, a)
		_commit(riser_st, _plain(Color("2a2246")), "Risers")
	# Searchlights either side of the carpet, near the theatre.
	for p: Vector3 in [Vector3(60, 0, -26), Vector3(60, 0, 26), Vector3(140, 0, -28), Vector3(140, 0, 28)]:
		_searchlight(p)
	# A backdrop banner at the end of the carpet, on the theatre's front.
	for k in 2:
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.95, 0.85)
		fl.light_energy = 0.0
		fl.omni_range = 9.0
		add_child(fl)
		_flash_lights.append(fl)


func _fan(at: Vector3, face: Basis, arms_up: bool) -> void:
	var body := Toon.capsule(0.3, 1.25)
	var head := Toon.ball(0.24, 8, 12)
	var c: Color = CLOTHES[_rng.randi() % CLOTHES.size()]
	var sk: Color = SKIN[_rng.randi() % SKIN.size()]
	var bob := _rng.randf_range(-0.05, 0.08)
	_put("fan_body", body, _toon(c), Transform3D(face, at + Vector3.UP * (0.62 + bob)))
	_put("fan_head", head, _toon(sk), Transform3D(face, at + Vector3.UP * (1.45 + bob)))
	if arms_up:
		var arm := Toon.capsule(0.08, 0.6)
		var right := face.x
		for s: float in [-1.0, 1.0]:
			_put("fan_arm", arm, _toon(c), Transform3D(Basis(face.z, 0.35 * s) * face, at + right * 0.3 * s + Vector3.UP * (1.55 + bob)))
	elif _rng.randf() < 0.3:
		# A sign held up for their favourite driver.
		var placard := Toon.box(Vector3(0.8, 0.5, 0.04))
		_put("fan_sign", placard, _toon(Color("ffffff") if _rng.randf() < 0.5 else Color("ffd23f")), Transform3D(face, at + Vector3.UP * (1.9 + bob) - face.z * 0.2))


func _photographer(at: Vector3, face: Basis) -> void:
	var body := Toon.capsule(0.3, 1.2)
	var head := Toon.ball(0.23, 8, 12)
	_put("photo_body", body, _toon(Color("2c2c34")), Transform3D(face, at + Vector3.UP * 0.6))
	_put("photo_head", head, _toon(SKIN[_rng.randi() % SKIN.size()]), Transform3D(face, at + Vector3.UP * 1.38))
	var cam := Toon.box(Vector3(0.32, 0.22, 0.2))
	var lens := Toon.tube(0.07, 0.07, 0.18, 10)
	var cam_at := at + Vector3.UP * 1.4 - face.z * 0.3
	_put("camera", cam, _toon(Color("1b1b20"), 1.5, 0.5), Transform3D(face, cam_at))
	_put("lens", lens, _toon(Color("3a3a44"), 1.5, 0.6), Transform3D(face * Basis(Vector3.RIGHT, PI * 0.5), cam_at - face.z * 0.16))
	# Its flash (a bright burst, off until it fires).
	var q := QuadMesh.new()
	q.size = Vector2(1.4, 1.4)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _flash_tex()
	mat.albedo_color = Color(1.6, 1.6, 1.5)
	var fl := MeshInstance3D.new()
	fl.mesh = q
	fl.material_override = mat
	fl.position = cam_at + Vector3.UP * 0.18 - face.z * 0.05
	fl.visible = false
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	_flashes.append(fl)
	_flash_t.append(0.0)


var _flash_texture: Texture2D


## A soft starburst for the camera flashes.
func _flash_tex() -> Texture2D:
	if _flash_texture:
		return _flash_texture
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r := d.length()
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a
			var ray := maxf(clampf(1.0 - absf(d.x) * 14.0, 0.0, 1.0), clampf(1.0 - absf(d.y) * 14.0, 0.0, 1.0)) * clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a + ray, 0.0, 1.0)))
	_flash_texture = ImageTexture.create_from_image(img)
	return _flash_texture


func _searchlight(at: Vector3) -> void:
	var base := Toon.add(self, Toon.tube(0.8, 1.0, 1.0, 16), _toon(Color(0.3, 0.32, 0.38)), Transform3D(Basis(), at + Vector3.UP * 0.5))
	base.name = "SearchlightBase"
	var pivot := Node3D.new()
	pivot.position = at + Vector3.UP * 1.4
	add_child(pivot)
	var head := Node3D.new()
	head.rotation.x = deg_to_rad(60.0)
	pivot.add_child(head)
	Toon.add(head, Toon.tube(0.7, 0.55, 1.2, 16), _toon(Color(0.35, 0.37, 0.44)), Transform3D.IDENTITY)
	Toon.add(head, Toon.tube(0.62, 0.62, 0.05, 16), _glow(Color(1.0, 0.95, 0.8), 2.0), Transform3D(Basis(), Vector3.UP * 0.62))
	var beam := Toon.tube(7.0, 0.6, 180.0, 24)
	var bm := Toon.add(head, beam, _beam_mat(Color(1.0, 0.92, 0.75), 0.05), Transform3D(Basis(), Vector3.UP * 90.6))
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.rotation.y = _rng.randf() * TAU
	_beams.append(pivot)


# --- The theatre, outside ---------------------------------------------------------------

func _theatre_outside() -> void:
	var r := CarpetTrack.BUILDING
	var h := 16.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var dw := _wall_lat
	# West front (the carpet comes in at z = 0), with its doorway.
	_wall_x(st, x0, z0, -dw, h, -1.0)
	_wall_x(st, x0, dw, z1, h, -1.0)
	_quad(st, Vector3(x0, CarpetTrack.CEILING, -dw), Vector3(x0, CarpetTrack.CEILING, dw), Vector3(x0, h, dw), Vector3(x0, h, -dw))
	# North side (the stage door at x = 180), with its doorway.
	var sx := 180.0
	_wall_z(st, z0, x0, sx - dw, h, -1.0)
	_wall_z(st, z0, sx + dw, x1, h, -1.0)
	_quad(st, Vector3(sx + dw, CarpetTrack.CEILING, z0), Vector3(sx - dw, CarpetTrack.CEILING, z0), Vector3(sx - dw, h, z0), Vector3(sx + dw, h, z0))
	# East and south: plain.
	_wall_x(st, x1, z0, z1, h, 1.0)
	_wall_z(st, z1, x0, x1, h, 1.0)
	_commit(st, _plain(NIGHT_WALL), "TheatreWalls")
	# Roof.
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(roof, Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1))
	_commit(roof, _plain(Color("1a1428")), "TheatreRoof")
	# Gold cornice and a band of light round the top.
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in [[Vector3(x0, 0, z0), Vector3(x0, 0, z1)], [Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)], [Vector3(x0, 0, z1), Vector3(x1, 0, z1)]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var out := (a + b) * 0.5 - Vector3(r.get_center().x, 0, r.get_center().y)
		out = Vector3(signf(out.x) if absf(out.x) > absf(out.z) else 0.0, 0, signf(out.z) if absf(out.z) >= absf(out.x) else 0.0) * 0.3
		_quad(trim, a + out + Vector3.UP * (h - 1.2), b + out + Vector3.UP * (h - 1.2), b + out + Vector3.UP * h, a + out + Vector3.UP * h)
	_commit(trim, _glow(GOLD, 1.1), "Cornice")
	# The marquee over the front doors: a big lit box with bulbs and words.
	var mq := Node3D.new()
	mq.name = "Marquee"
	mq.position = Vector3(x0 - 4.0, 0, 0)
	add_child(mq)
	Toon.add(mq, Toon.box(Vector3(8.0, 2.6, 26.0)), _toon(Color("3a1d4a")), Transform3D(Basis(), Vector3(0, 10.6, 0)))
	Toon.add(mq, Toon.box(Vector3(8.4, 0.3, 26.4)), _glow(GOLD, 1.2), Transform3D(Basis(), Vector3(0, 9.2, 0)))
	Toon.add(mq, Toon.box(Vector3(8.4, 0.3, 26.4)), _glow(GOLD, 1.2), Transform3D(Basis(), Vector3(0, 12.0, 0)))
	var bulb := Toon.ball(0.16, 6, 8)
	var bulb_mat := _glow(Color(1.0, 0.92, 0.6), 2.2)
	for k in 40:
		var z := -12.6 + k * 0.65
		for y: float in [9.45, 11.75]:
			_put("bulb", bulb, bulb_mat, Transform3D(Basis(), mq.position + Vector3(-4.25, y, z)))
	_label(mq, "PREMIERE TONIGHT", 0.028, Color("ffd23f"), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-4.2, 10.6, 0)), Color("3a1d4a"), 160)
	for s: float in [-1.0, 1.0]:
		_label(mq, "PREMIERE", 0.022, Color("ffd23f"), Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, 10.6, 13.05 * s)), Color("3a1d4a"), 140)
	# Columns either side of the doors, and gold-lit banners along the front.
	for z: float in [-dw - 2.0, dw + 2.0, -dw - 12.0, dw + 12.0, -dw - 28.0, dw + 28.0]:
		if z < z0 or z > z1:
			continue
		Toon.add(self, Toon.tube(0.9, 1.0, 9.0, 16), _toon(CREAM, 2.0, 0.3), Transform3D(Basis(), Vector3(x0 - 1.2, 4.5, z)))
		Toon.add(self, Toon.box(Vector3(2.4, 0.6, 2.4)), _toon(GOLD, 2.0, 0.5), Transform3D(Basis(), Vector3(x0 - 1.2, 9.2, z)))
	for z: float in [-40.0, -60.0, -80.0, -100.0, -120.0]:
		Toon.add(self, Toon.box(Vector3(0.2, 9.0, 3.2)), _toon(VELVET), Transform3D(Basis(), Vector3(x0 - 0.15, 7.0, z)))
		Toon.add(self, Toon.box(Vector3(0.25, 0.3, 3.4)), _glow(GOLD, 1.1), Transform3D(Basis(), Vector3(x0 - 0.2, 11.6, z)))
	# A sign over the stage door.
	_label(self, "STAGE DOOR", 0.012, Color("ffd23f"), Transform3D(Basis(Vector3.UP, PI), Vector3(sx, CarpetTrack.CEILING + 1.2, z0 - 0.15)), Color("1b1b40"), 140)
	Toon.add(self, Toon.box(Vector3(7.0, 2.0, 0.2)), _toon(BLACK), Transform3D(Basis(), Vector3(sx, CarpetTrack.CEILING + 1.2, z0 - 0.05)))


## An outside wall along x = const from z a to z b (facing `out` in x).
func _wall_x(st: SurfaceTool, x: float, a: float, b: float, h: float, out: float) -> void:
	var p := Vector3(x, 0, a)
	var q := Vector3(x, 0, b)
	if out < 0.0:
		_quad(st, q, p, p + Vector3.UP * h, q + Vector3.UP * h)
	else:
		_quad(st, p, q, q + Vector3.UP * h, p + Vector3.UP * h)


func _wall_z(st: SurfaceTool, z: float, a: float, b: float, h: float, out: float) -> void:
	var p := Vector3(a, 0, z)
	var q := Vector3(b, 0, z)
	if out < 0.0:
		_quad(st, p, q, q + Vector3.UP * h, p + Vector3.UP * h)
	else:
		_quad(st, q, p, p + Vector3.UP * h, q + Vector3.UP * h)


# --- The halls: square corridors ---------------------------------------------------------------

func _halls() -> void:
	var l := CarpetTrack.hall_side(-_wall_lat)
	var r := CarpetTrack.hall_side(_wall_lat)
	var floors := {}
	var walls := {}
	var ceil_st := SurfaceTool.new()
	ceil_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hall := CarpetTrack.HALL
	for k in hall.size() - 1:
		var room: String = CarpetTrack.SEG_NAMES[k]
		var h0 := float(hall[k][2])
		var h1 := float(hall[k + 1][2])
		# Floor.
		var style: int = ROOM_FLOOR[room]
		if not floors.has(style):
			var fs := SurfaceTool.new()
			fs.begin(Mesh.PRIMITIVE_TRIANGLES)
			floors[style] = fs
		var a := _v(l[k], h0 + 0.03)
		var b := _v(l[k + 1], h1 + 0.03)
		var c := _v(r[k + 1], h1 + 0.03)
		var d := _v(r[k], h0 + 0.03)
		var along0 := 0.0
		var along1 := l[k].distance_to(l[k + 1])
		_quad(floors[style], a, b, c, d, PackedVector2Array([Vector2(0, along0), Vector2(0, along1), Vector2(1, along1), Vector2(1, along0)]))
		# Walls: full height, except the auditorium's open sides.
		for s: float in [-1.0, 1.0]:
			var line := l if s < 0.0 else r
			var p := _v(line[k], h0)
			var q := _v(line[k + 1], h1)
			var top := CarpetTrack.CEILING
			var col := CREAM
			match room:
				"aisle":
					top = 1.0   # (seat-row ends; the audience is beyond)
					col = Color("5a1420")
				"stage":
					if s < 0.0:
						top = 0.0   # (the stage's front edge: see _stage)
					else:
						top = 13.0
						col = CURTAIN
				"backstage":
					col = BLACK
			if top <= 0.0:
				continue
			var key := col.to_html()
			if not walls.has(key):
				var ws := SurfaceTool.new()
				ws.begin(Mesh.PRIMITIVE_TRIANGLES)
				walls[key] = [ws, col]
			var y0 := minf(h0, h1) - 0.6
			var ytop0 := top + (h0 if room == "aisle" else 0.0)
			var ytop1 := top + (h1 if room == "aisle" else 0.0)
			# (The stage's backdrop opens in the middle onto the giant trophy.)
			var pieces: Array = [[p, q]]
			if room == "stage" and s > 0.0:
				var mid_z := (p.z + q.z) * 0.5
				pieces = [[p, Vector3(p.x, p.y, mid_z + TROPHY_GAP)], [Vector3(q.x, q.y, mid_z - TROPHY_GAP), q]]
			for pc: Array in pieces:
				var pp: Vector3 = pc[0]
				var qq: Vector3 = pc[1]
				var ap := Vector3(pp.x, y0, pp.z)
				var bq := Vector3(qq.x, y0, qq.z)
				if s < 0.0:
					_quad(walls[key][0], bq, ap, Vector3(pp.x, ytop0, pp.z), Vector3(qq.x, ytop1, qq.z))
				else:
					_quad(walls[key][0], ap, bq, Vector3(qq.x, ytop1, qq.z), Vector3(pp.x, ytop0, pp.z))
		# Ceiling over the lobby and backstage (the auditorium has its own, higher).
		if room == "lobby" or room == "backstage":
			var y := CarpetTrack.CEILING
			_quad(ceil_st, _v(r[k], y), _v(r[k + 1], y), _v(l[k + 1], y), _v(l[k], y))
	for style: int in floors:
		_commit(floors[style], _shader(ROAD, {"style": style, "width": _wall_lat * 2.0}), "HallFloor_%d" % style)
	for key: String in walls:
		var mat := _plain(walls[key][1])
		_commit(walls[key][0], mat, "HallWalls_" + key)
	_commit(ceil_st, _plain(Color("2a1626")), "HallCeiling")
	_lobby_decor(l, r)


func _lobby_decor(l: PackedVector2Array, r: PackedVector2Array) -> void:
	var hall := CarpetTrack.hall_line()
	# Gold skirting and a gold picture rail on the cream walls.
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		for line: PackedVector2Array in [l, r]:
			for y: Vector2 in [Vector2(0.0, 0.5), Vector2(6.0, 6.3)]:
				var p := line[k]
				var q := line[k + 1]
				var inward := (hall[k] + hall[k + 1]) * 0.5 - (p + q) * 0.5
				var o := inward.normalized() * 0.05
				_quad(trim, _v(p + o, y.x), _v(q + o, y.x), _v(q + o, y.y), _v(p + o, y.y))
	var gold := _plain(GOLD)
	gold.metallic = 0.7
	gold.roughness = 0.3
	_commit(trim, gold, "LobbyTrim")
	# Chandeliers down the middle, and the posters on the walls.
	var crystal := _glow(Color(1.0, 0.93, 0.75), 2.0)
	var ball := Toon.ball(0.18, 6, 8)
	for k in 2:
		var a := hall[k]
		var b := hall[k + 1]
		var n := int(a.distance_to(b) / 20.0)
		for j in n:
			var c := a.lerp(b, (j + 0.5) / n)
			var at := _v(c, CarpetTrack.CEILING - 2.2)
			Toon.add(self, Toon.tube(0.04, 0.04, 1.6, 6), _toon(GOLD), Transform3D(Basis(), at + Vector3.UP * 1.4))
			Toon.add(self, TorusMesh.new(), _toon(GOLD, 1.5, 0.6), Transform3D(Basis().scaled(Vector3(2.4, 2.0, 2.4)), at))
			for t in 14:
				var ang := t * TAU / 14.0
				_put("crystal", ball, crystal, Transform3D(Basis(), at + Vector3(cos(ang) * 1.6, -0.25 - 0.25 * (t % 2), sin(ang) * 1.6)))
			_put("crystal", ball, crystal, Transform3D(Basis().scaled(Vector3.ONE * 2.0), at + Vector3.DOWN * 0.6))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.88, 0.65)
			lamp.light_energy = 1.4
			lamp.omni_range = 18.0
			lamp.position = at + Vector3.DOWN * 1.0
			add_child(lamp)
		# Posters in gold frames, on both walls.
		for j in n:
			for line: PackedVector2Array in [l, r]:
				var p := line[k].lerp(line[k + 1], (j + 0.5) / n)
				var inward := (a.lerp(b, (j + 0.5) / n) - p).normalized()
				var pos := _v(p + inward * 0.12, 3.6)
				var face := Basis.looking_at(-_v(inward), Vector3.UP)
				_poster(pos, face, BILLBOARDS[(j + k * 2 + (1 if line == r else 0)) % BILLBOARDS.size()], 2.6)


## A billboard picture in a gold frame (2:1), `h` metres tall, facing +Z of `face`.
func _poster(at: Vector3, face: Basis, id: String, h: float) -> void:
	var w := h * 2.0
	var frame := Toon.add(self, Toon.box(Vector3(w + 0.4, h + 0.4, 0.12)), _toon(GOLD, 1.5, 0.6), Transform3D(face, at))
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://tracks/carpet/billboards/%s.png" % id)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.transform = Transform3D(face, at + face.z * 0.07)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# --- The auditorium ----------------------------------------------------------------------------

const AUD := Rect2(230, -100, 60, 90)   # (x0, z0, w, d): between the lobby and the stage
const AUD_CEILING := 13.0
## Half the opening in the stage's backdrop where the giant trophy stands.
const TROPHY_GAP := 6.0


func _auditorium() -> void:
	var x0 := AUD.position.x
	var z0 := AUD.position.y
	var x1 := AUD.end.x
	var z1 := AUD.end.y
	# Floor, walls (inward), ceiling.
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(fl, Vector3(x0, 0.0, z0), Vector3(x1 + 30.0, 0.0, z0), Vector3(x1 + 30.0, 0.0, z1), Vector3(x0, 0.0, z1))
	_commit(fl, _plain(Color("2a0f16")), "AuditoriumFloor")
	var wl := SurfaceTool.new()
	wl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := AUD_CEILING
	var i := 0.3
	# (West wall: open where the aisle comes in from the lobby.)
	var gap := _wall_lat + 0.3
	_quad(wl, Vector3(x0 + i, 0, z1), Vector3(x0 + i, 0, -60.0 + gap), Vector3(x0 + i, h, -60.0 + gap), Vector3(x0 + i, h, z1))
	_quad(wl, Vector3(x0 + i, 0, -60.0 - gap), Vector3(x0 + i, 0, z0), Vector3(x0 + i, h, z0), Vector3(x0 + i, h, -60.0 - gap))
	_quad(wl, Vector3(x0, 0, z0 + i), Vector3(x1, 0, z0 + i), Vector3(x1, h, z0 + i), Vector3(x0, h, z0 + i))
	_quad(wl, Vector3(x1 + 30.0, 0, z1 - i), Vector3(x0, 0, z1 - i), Vector3(x0, h, z1 - i), Vector3(x1 + 30.0, h, z1 - i))
	_commit(wl, _plain(Color("5a1420")), "AuditoriumWalls")
	var cl := SurfaceTool.new()
	cl.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(cl, Vector3(x0, h, z1), Vector3(x1 + 30.0, h, z1), Vector3(x1 + 30.0, h, z0), Vector3(x0, h, z0))
	_commit(cl, _plain(Color("1e0c14")), "AuditoriumCeiling")
	# Gold box seats along the side walls.
	for s: float in [0.0, 1.0]:
		var z := z0 + 0.8 if s < 0.5 else z1 - 0.8
		for k in 4:
			var x := x0 + 8.0 + k * 13.0
			Toon.add(self, Toon.box(Vector3(9.0, 1.2, 1.6)), _toon(GOLD, 2.0, 0.4), Transform3D(Basis(), Vector3(x, 6.0, z)))
			Toon.add(self, Toon.box(Vector3(9.0, 0.3, 1.8)), _toon(VELVET), Transform3D(Basis(), Vector3(x, 6.75, z)))
	# Rows of seats facing the stage, either side of the aisle, mostly full.
	var seat := Toon.soft_box(Vector3(0.75, 0.9, 0.7), 5.0)
	var seat_mat := _toon(Color("b3192b"), 1.5)
	var aisle_z := -60.0
	var body := Toon.capsule(0.28, 0.95)
	var head := Toon.ball(0.22, 8, 12)
	var face := Basis.looking_at(Vector3.LEFT, Vector3.UP)   # (backs to the lobby, facing the stage)
	var row := 0
	var rows := int((x1 - 4.0 - (x0 + 2.0)) / 1.2) + 1
	var x := x0 + 2.0
	while x < x1 - 4.0:
		var rise := (rows - 1 - row) * 0.12   # (back rows highest)
		var z := z0 + 1.6
		while z < z1 - 1.6:
			if absf(z - aisle_z) > _wall_lat + 0.6:
				var at := Vector3(x, rise, z)
				_put("seat", seat, seat_mat, Transform3D(face, at + Vector3.UP * 0.45))
				if _rng.randf() < 0.82:
					var c: Color = CLOTHES[_rng.randi() % CLOTHES.size()]
					_put("aud_body", body, _toon(c), Transform3D(Basis(), at + Vector3(0.12, 0.95, 0)))
					_put("aud_head", head, _toon(SKIN[_rng.randi() % SKIN.size()]), Transform3D(Basis(), at + Vector3(0.12, 1.62, 0)))
			z += 0.95
		# Each row a step up (raked seating) on its own riser.
		if rise > 0.0:
			for side: float in [-1.0, 1.0]:
				var za := aisle_z + side * (_wall_lat + 0.3)
				var zb := z0 + 0.4 if side < 0.0 else z1 - 0.4
				var riser := Toon.box(Vector3(1.2, rise, absf(zb - za)))
				_put("riser", riser, _toon(Color("3a1018"), 1.0), Transform3D(Basis(), Vector3(x, rise * 0.5, (za + zb) * 0.5)))
		x += 1.2
		row += 1
	# Soft house lights.
	for p: Vector3 in [Vector3(245, 11, -30), Vector3(245, 11, -85), Vector3(275, 11, -30), Vector3(275, 11, -85)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.75, 0.6)
		lamp.light_energy = 1.2
		lamp.omni_range = 30.0
		lamp.position = p
		add_child(lamp)


# --- The stage ---------------------------------------------------------------------------------

func _stage() -> void:
	var hall := CarpetTrack.hall_line()
	var a := hall[3]   # (300, -60)
	var b := hall[4]   # (300, -110)
	var stage_h := CarpetTrack.STAGE
	var lip_x := a.x - _wall_lat
	# The stage's front: a dark face from the auditorium floor up to the boards,
	# with a row of footlights along its top edge.
	var front := SurfaceTool.new()
	front.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zn := AUD.position.y   # (north of here it's backstage)
	_quad(front, Vector3(lip_x, 0, zn), Vector3(lip_x, 0, a.y + _wall_lat), Vector3(lip_x, stage_h, a.y + _wall_lat), Vector3(lip_x, stage_h, zn))
	_commit(front, _plain(Color("2a1a10")), "StageFront")
	var foot := Toon.ball(0.14, 6, 8)
	var foot_mat := _glow(Color(1.0, 0.9, 0.6), 2.4)
	var z := zn + 0.5
	while z < a.y + _wall_lat:
		_put("footlight", foot, foot_mat, Transform3D(Basis(), Vector3(lip_x + 0.25, stage_h + 0.1, z)))
		z += 0.8
	# Curtains either side of the trophy (the backdrop wall is the curtain).
	var mid_z := (a.y + b.y) * 0.5
	var cx := a.x + _wall_lat
	for s: float in [-1.0, 1.0]:
		for k in 8:
			var fz := mid_z + s * (7.0 + k * 1.1)
			Toon.add(self, Toon.tube(0.55, 0.65, 12.0, 10), _toon(CURTAIN, 1.5), Transform3D(Basis(), Vector3(cx - 0.6, stage_h + 6.0, fz)))
	Toon.add(self, Toon.box(Vector3(1.2, 1.6, 2.0 * _wall_lat + 30.0)), _toon(CURTAIN, 1.5), Transform3D(Basis(), Vector3(cx - 0.6, AUD_CEILING - 0.8, mid_z)))
	Toon.add(self, Toon.box(Vector3(1.3, 0.3, 2.0 * _wall_lat + 30.0)), _toon(GOLD, 1.5, 0.6), Transform3D(Basis(), Vector3(cx - 0.6, AUD_CEILING - 1.7, mid_z)))
	# The giant trophy, in the curtains' opening (behind the stage's edge wall).
	var tr := Node3D.new()
	tr.name = "GiantTrophy"
	tr.position = Vector3(cx + 4.5, stage_h, mid_z)
	add_child(tr)
	var gold := _toon(Color("ffc93c"), 3.0, 0.8)
	Toon.add(tr, Toon.box(Vector3(4.0, 1.2, 4.0)), _toon(Color("2a1a10")), Transform3D(Basis(), Vector3(0, 0.6, 0)))
	Toon.add(tr, Toon.tube(1.4, 1.8, 0.8, 24), gold, Transform3D(Basis(), Vector3(0, 1.6, 0)))
	Toon.add(tr, Toon.tube(0.35, 0.6, 2.2, 16), gold, Transform3D(Basis(), Vector3(0, 3.1, 0)))
	Toon.add(tr, Toon.tube(2.2, 0.6, 3.2, 24), gold, Transform3D(Basis(), Vector3(0, 5.8, 0)))
	for s: float in [-1.0, 1.0]:
		var handle := TorusMesh.new()
		handle.inner_radius = 0.6
		handle.outer_radius = 0.95
		Toon.add(tr, handle, gold, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 6.0, 2.3 * s)))
	Toon.add(tr, Toon.ball(0.6), gold, Transform3D(Basis(), Vector3(0, 7.8, 0)))
	_label(tr, "★", 0.03, Color("fff0a0"), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-2.0, 5.6, 0)), Color("8a5a00"), 120)
	# Spotlights from the rig over the stage, and their beams.
	for k in 3:
		var sz := lerpf(-92.0, -66.0, k / 2.0)
		var from := Vector3(lip_x - 14.0, AUD_CEILING - 1.0, sz)
		var to := Vector3(a.x, stage_h, sz)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.95, 0.8) if k != 1 else Color(1.0, 0.75, 0.9)
		spot.light_energy = 6.0
		spot.spot_range = 40.0
		spot.spot_angle = 18.0
		add_child(spot)
		spot.look_at_from_position(from, to, Vector3.UP)
		var span := from.distance_to(to)
		var beam := Toon.tube(2.4, 0.3, span, 20)
		var bm := MeshInstance3D.new()
		bm.mesh = beam
		bm.material_override = _beam_mat(spot.light_color, 0.04)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bm)
		var dir := (to - from).normalized()
		bm.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, dir)), (from + to) * 0.5)
		Toon.add(self, Toon.tube(0.5, 0.4, 0.9, 12), _toon(Color("2c2c34")), Transform3D(Basis(Quaternion(Vector3.DOWN, dir)), from))
	# The trophy's own glow.
	var tl := OmniLight3D.new()
	tl.light_color = Color(1.0, 0.85, 0.45)
	tl.light_energy = 2.0
	tl.omni_range = 14.0
	tl.position = tr.position + Vector3(-3.0, 5.0, 0)
	add_child(tl)
	# The alcove it stands in: a starry backdrop and side panels.
	var back := Toon.add(self, Toon.box(Vector3(0.4, 13.0, TROPHY_GAP * 2.0 + 2.0)), _toon(Color("2a1446"), 1.0), Transform3D(Basis(), Vector3(cx + 9.6, stage_h + 6.0, mid_z)))
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var star := Toon.ball(0.12, 6, 8)
	var star_mat := _glow(Color(1.0, 0.9, 0.55), 2.0)
	for k in 40:
		_put("backdrop_star", star, star_mat, Transform3D(Basis(), Vector3(cx + 9.35, stage_h + _rng.randf_range(1.0, 12.5), mid_z + _rng.randf_range(-TROPHY_GAP, TROPHY_GAP))))
	for s: float in [-1.0, 1.0]:
		Toon.add(self, Toon.box(Vector3(9.6, 13.0, 0.4)), _toon(CURTAIN, 1.0), Transform3D(Basis(), Vector3(cx + 4.8, stage_h + 6.0, mid_z + s * (TROPHY_GAP + 0.8))))


# --- Backstage ---------------------------------------------------------------------------------

func _backstage_props() -> void:
	var hall := CarpetTrack.hall_line()
	var case_mesh := Toon.soft_box(Vector3(1.2, 1.0, 1.0), 10.0)
	var case_mat := _toon(Color("2c2c34"), 2.0, 0.4)
	var rim := Toon.box(Vector3(1.24, 0.08, 1.04))
	var rim_mat := _toon(Color("9aa0ad"), 1.5, 0.8)
	var rack_bar := Toon.tube(0.04, 0.04, 2.4, 6)
	var coat := Toon.soft_box(Vector3(0.5, 1.1, 0.12), 4.0)
	for k in [4, 5]:
		var a := hall[k]
		var b := hall[k + 1]
		var d := (b - a).normalized()
		var right := Vector2(-d.y, d.x)
		var length := a.distance_to(b)
		var j := 6.0
		var n := 0
		while j < length - 6.0:
			var c := a + d * j
			var s := -1.0 if n % 2 == 0 else 1.0
			var p := c + right * s * (_half + 1.2)
			var floor_y := CarpetTrack.hall_floor_at(c)
			var face := Basis.looking_at(-_v(right * s), Vector3.UP)
			match n % 3:
				0:
					for st in 2:
						var at := _v(p, floor_y + 0.5 + st * 1.0)
						_put("case", case_mesh, case_mat, Transform3D(face, at))
						_put("case_rim", rim, rim_mat, Transform3D(face, at + Vector3.UP * 0.2))
				1:
					var at2 := _v(p, floor_y)
					Toon.add(self, rack_bar, _toon(Color("9aa0ad")), Transform3D(face * Basis(Vector3.BACK, PI * 0.5), at2 + Vector3.UP * 2.0))
					for leg: float in [-1.1, 1.1]:
						Toon.add(self, Toon.tube(0.03, 0.03, 2.0, 6), _toon(Color("9aa0ad")), Transform3D(face, at2 + face.x * leg + Vector3.UP * 1.0))
					for cn in 6:
						var cc: Color = [Color("e84a5f"), Color("f2b632"), Color("3a7bd5"), Color("f4f1e8"), Color("9b59b6")][cn % 5]
						Toon.add(self, coat, _toon(cc), Transform3D(face, at2 + face.x * (-0.9 + cn * 0.36) + Vector3.UP * 1.35))
				_:
					# A dressing-room door with a gold star.
					var wall_p := c + right * s * (_wall_lat - 0.06)
					var at3 := _v(wall_p, floor_y)
					Toon.add(self, Toon.box(Vector3(1.6, 2.8, 0.1)), _toon(Color("5a4a7a")), Transform3D(face, at3 + Vector3.UP * 1.4))
					_label(self, "★", 0.012, Color("ffd23f"), Transform3D(face, at3 + Vector3.UP * 2.2 + face.z * 0.07), Color("8a5a00"), 120)
					var lamp := OmniLight3D.new()
					lamp.light_color = Color(1.0, 0.85, 0.6)
					lamp.light_energy = 0.9
					lamp.omni_range = 8.0
					lamp.position = at3 + Vector3.UP * 3.4 + face.z * 0.6
					add_child(lamp)
			j += 9.0
			n += 1
		# Work lights on the ceiling.
		var m := int(length / 18.0)
		for q in m:
			var c2 := a.lerp(b, (q + 0.5) / m)
			Toon.add(self, Toon.box(Vector3(3.0, 0.15, 0.6)), _glow(Color(0.85, 0.9, 1.0), 1.6), Transform3D(Basis(), _v(c2, CarpetTrack.CEILING - 0.1)))
			var wl := OmniLight3D.new()
			wl.light_color = Color(0.8, 0.86, 1.0)
			wl.light_energy = 1.0
			wl.omni_range = 14.0
			wl.position = _v(c2, CarpetTrack.CEILING - 1.0)
			add_child(wl)


# --- Outside: alley, party, boulevard, limos, city ------------------------------------------------

func _zone_samples(z: String) -> Array[int]:
	var out: Array[int] = []
	for i in track.points.size():
		if track.zones[i] == z:
			out.append(i)
	return out


func _alley() -> void:
	var idx := _zone_samples("alley")
	if idx.is_empty():
		return
	var trailer := Toon.soft_box(Vector3(3.4, 3.4, 10.0), 8.0)
	var white := _toon(Color("f4f1e8"), 2.0, 0.3)
	var stripe := Toon.box(Vector3(3.46, 0.3, 10.02))
	var win := Toon.box(Vector3(3.5, 0.7, 1.4))
	var win_mat := _glow(Color(1.0, 0.85, 0.55), 1.3)
	var n := 0
	for j in range(14, idx.size() - 10, 30):
		var i := idx[j]
		for s: float in [-1.0, 1.0]:
			var at := _at(i, (_half + 4.5) * s)
			if _road_dist(at) < _half + 3.0 or CarpetTrack.BUILDING.grow(2.0).has_point(Vector2(at.x, at.z)):
				continue
			var fwd := track.points[(i + 1) % track.points.size()] - track.points[i]
			var b := Basis.looking_at(fwd.normalized(), Vector3.UP)
			_put("trailer", trailer, white, Transform3D(b, at + Vector3.UP * 2.2))
			var sc: Color = [Color("e84a5f"), Color("3a7bd5"), Color("9b59b6")][n % 3]
			_put("trailer_stripe", stripe, _toon(sc, 1.0), Transform3D(b, at + Vector3.UP * 1.6))
			for w: float in [-2.6, 2.6]:
				_put("trailer_win", win, win_mat, Transform3D(b, at + Vector3.UP * 2.9 + b.z * w))
			for w2: float in [-3.4, 3.4]:
				_put("trailer_wheel", Toon.tube(0.45, 0.45, 3.5, 12), _toon(Color("1b1b20")), Transform3D(b * Basis(Vector3.BACK, PI * 0.5), at + Vector3.UP * 0.45 + b.z * w2))
			var door_face := Basis.looking_at(-track.rights[i] * s, Vector3.UP)
			_label(self, "★", 0.016, Color("ffd23f"), Transform3D(door_face, at - track.rights[i] * s * 1.75 + Vector3.UP * 2.6), Color("8a5a00"), 120)
			_static_box(Transform3D(b, at + Vector3.UP * 1.7), Vector3(3.4, 3.4, 10.0))
			n += 1
	# String lights zig-zagging over the alley.
	_string_lights(idx, 9.0, 8)


## Bulbs strung across the road between poles, every `every` samples.
func _string_lights(idx: Array[int], height: float, every: int) -> void:
	var bulb := Toon.ball(0.12, 6, 8)
	var mats := [_glow(Color(1.0, 0.85, 0.5), 2.2), _glow(Color(1.0, 0.5, 0.7), 2.2), _glow(Color(0.6, 0.85, 1.0), 2.2)]
	var pole := Toon.tube(0.1, 0.12, height, 8)
	for j in range(0, idx.size() - every, every):
		var i := idx[j]
		var k := idx[j + every]
		var a := _at(i, -(_half + 1.0), height)
		var b := _at(k, _half + 1.0, height)
		for p: Vector3 in [a, b]:
			_put("light_pole", pole, _toon(Color("2c2c34")), Transform3D(Basis(), Vector3(p.x, height * 0.5, p.z)))
		for t in 13:
			var f := t / 12.0
			var q := a.lerp(b, f) + Vector3.DOWN * sin(f * PI) * 1.4
			_put("string_bulb", bulb, mats[t % 3], Transform3D(Basis(), q))


func _party() -> void:
	var c := CarpetTrack.FOUNTAIN
	# The fountain: a round basin, two bowls, glowing water.
	var root := Node3D.new()
	root.name = "Fountain"
	root.position = _v(c)
	add_child(root)
	var stone := _toon(Color("efe3c8"), 2.0, 0.2)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.35, 0.75, 1.0, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.emission_enabled = true
	water.emission = Color(0.2, 0.55, 0.9)
	water.emission_energy_multiplier = 0.8
	water.roughness = 0.05
	Toon.add(root, Toon.tube(9.0, 9.3, 1.0, 48), stone, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	Toon.add(root, Toon.tube(8.4, 8.4, 0.1, 48), water, Transform3D(Basis(), Vector3(0, 0.95, 0)))
	Toon.add(root, Toon.tube(0.8, 1.1, 4.0, 16), stone, Transform3D(Basis(), Vector3(0, 2.5, 0)))
	Toon.add(root, Toon.tube(3.6, 1.2, 0.8, 32), stone, Transform3D(Basis(), Vector3(0, 4.6, 0)))
	Toon.add(root, Toon.tube(3.3, 3.3, 0.08, 32), water, Transform3D(Basis(), Vector3(0, 4.98, 0)))
	Toon.add(root, Toon.tube(0.45, 0.6, 2.4, 12), stone, Transform3D(Basis(), Vector3(0, 6.2, 0)))
	Toon.add(root, Toon.tube(1.8, 0.6, 0.5, 24), stone, Transform3D(Basis(), Vector3(0, 7.5, 0)))
	Toon.add(root, Toon.tube(0.25, 0.4, 2.6, 12), water, Transform3D(Basis(), Vector3(0, 8.6, 0)))
	var spray := Toon.tube(3.4, 1.6, 4.0, 24)
	Toon.add(root, spray, _beam_mat(Color(0.5, 0.8, 1.0), 0.18), Transform3D(Basis(), Vector3(0, 6.8, 0)))
	for k in 6:
		var a := k * TAU / 6.0
		var lamp := OmniLight3D.new()
		lamp.light_color = [Color(1.0, 0.5, 0.8), Color(0.5, 0.8, 1.0), Color(1.0, 0.85, 0.5)][k % 3]
		lamp.light_energy = 1.2
		lamp.omni_range = 10.0
		lamp.position = Vector3(cos(a) * 6.0, 1.6, sin(a) * 6.0)
		root.add_child(lamp)
	_static_cylinder(_v(c), 9.3, 2.0)
	# Tables under umbrellas round the plaza (clear of the road).
	var top := Toon.tube(1.1, 1.1, 0.1, 20)
	var cloth := Toon.tube(1.15, 1.25, 0.7, 20)
	var brolly := Toon.tube(0.05, 2.0, 0.7, 16)
	var stem := Toon.tube(0.05, 0.05, 2.6, 6)
	var cols := [Color("f48fb1"), Color("f4f1e8"), Color("f2b632")]
	for k in 22:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(13.0, 40.0)
		var p := _v(c + Vector2.from_angle(a) * d)
		if _road_dist(p) < _half + 4.0:
			continue
		_put("table_cloth", cloth, _toon(Color("f4f1e8")), Transform3D(Basis(), p + Vector3.UP * 0.4))
		_put("table_top", top, _toon(Color("f4f1e8")), Transform3D(Basis(), p + Vector3.UP * 0.78))
		_put("table_stem", stem, _toon(Color("9aa0ad")), Transform3D(Basis(), p + Vector3.UP * 1.3))
		_put("umbrella", brolly, _toon(cols[k % 3]), Transform3D(Basis(), p + Vector3.UP * 2.7))
		_static_cylinder(p, 1.2, 1.0)
		# Guests round it.
		for g in 2:
			var ga := a + g * PI + 0.6
			var gp := p + Vector3(cos(ga), 0, sin(ga)) * 1.7
			_fan(gp, Basis.looking_at(p - gp, Vector3.UP), false)
	_string_lights(_zone_samples("party"), 8.0, 10)


func _boulevard() -> void:
	var idx := _zone_samples("blvd")
	if idx.is_empty():
		return
	# Billboards on tall posts, angled to face oncoming karts: Channel G first.
	var n := BILLBOARDS.size()
	for k in n:
		var j := int((k + 0.5) / n * idx.size())
		var i := idx[j]
		var s := -1.0 if k % 2 == 0 else 1.0
		_billboard(i, s, BILLBOARDS[k])
	# One more of each by the limo drop-off and the plaza.
	var limo := _zone_samples("limo")
	if not limo.is_empty():
		_billboard(limo[int(limo.size() * 0.15)], 1.0, "puff_pop")
	var party := _zone_samples("party")
	if not party.is_empty():
		_billboard(party[int(party.size() * 0.3)], 1.0, "channel_g")
	# Palm trees and street lamps either side.
	for j in range(4, idx.size(), 12):
		var i := idx[j]
		for s: float in [-1.0, 1.0]:
			var p := _at(i, (_half + 3.0) * s)
			if j % 24 == 4:
				_palm(p)
			else:
				_lamp(p, _face_road(i, s))


func _billboard(i: int, s: float, id: String) -> void:
	var back := maxi(i - 40, 0)
	var at := _at(i, (_half + 9.0) * s)
	var look := _at(back, 0.0) - at   # toward karts coming up the road
	look.y = 0.0
	var face := Basis.looking_at(-look.normalized(), Vector3.UP)
	var root := Node3D.new()
	root.name = "Billboard_" + id
	root.transform = Transform3D(face, at)
	add_child(root)
	var w := 16.0
	var h := 8.0
	var y := 9.0
	for px: float in [-w * 0.3, w * 0.3]:
		Toon.add(root, Toon.tube(0.35, 0.45, y, 10), _toon(Color("3a3a44"), 2.0, 0.3), Transform3D(Basis(), Vector3(px, y * 0.5, -0.4)))
	Toon.add(root, Toon.box(Vector3(w + 0.8, h + 0.8, 0.5)), _toon(Color("f4f1e8"), 2.0), Transform3D(Basis(), Vector3(0, y + h * 0.5, -0.3)))
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://tracks/carpet/billboards/%s.png" % id)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.1, 1.1, 1.1)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = Vector3(0, y + h * 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# Lamps along the top, shining down on it.
	for k in 3:
		var lx := -w * 0.33 + k * w * 0.33
		Toon.add(root, Toon.tube(0.04, 0.04, 1.4, 6), _toon(Color("3a3a44")), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lx, y + h + 0.6, 0.6)))
		Toon.add(root, Toon.box(Vector3(0.7, 0.25, 0.4)), _glow(Color(1.0, 0.95, 0.8), 2.0), Transform3D(Basis(), Vector3(lx, y + h + 0.6, 1.3)))
	_static_box(Transform3D(face, at + Vector3.UP * 0.0 + face.z * -0.4 + Vector3.UP * 2.0), Vector3(w * 0.7, 4.0, 1.0))


func _palm(at: Vector3) -> void:
	var trunk := _tube(PackedVector3Array([at, at + Vector3(0.4, 4.0, 0.2), at + Vector3(1.0, 8.5, 0.3)]), 0.45, 0.28, 10)
	Toon.add(self, trunk, _toon(Color("8a6a44")), Transform3D.IDENTITY, "PalmTrunk")
	var top := at + Vector3(1.0, 8.6, 0.3)
	var leaf := Toon.soft_box(Vector3(0.9, 0.12, 4.2), 3.0)
	for k in 7:
		var a := k * TAU / 7.0 + _rng.randf() * 0.3
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.45)
		_put("palm_leaf", leaf, _toon(Color("3f9a3a")), Transform3D(b, top + b.z * 2.0))
	_static_cylinder(at, 0.5, 3.0)


func _lamp(at: Vector3, face: Basis) -> void:
	_put("lamp_post", Toon.tube(0.12, 0.16, 7.0, 8), _toon(Color("2c2c34"), 2.0, 0.3), Transform3D(Basis(), at + Vector3.UP * 3.5))
	_put("lamp_arm", Toon.tube(0.07, 0.07, 2.0, 6), _toon(Color("2c2c34")), Transform3D(face * Basis(Vector3.RIGHT, PI * 0.5), at + Vector3.UP * 7.0 + face.z * 1.0))
	_put("lamp_head", Toon.ball(0.35, 8, 10), _glow(Color(1.0, 0.9, 0.7), 2.2), Transform3D(Basis(), at + Vector3.UP * 6.8 + face.z * 1.9))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.6)
	l.light_energy = 1.0
	l.omni_range = 12.0
	l.position = at + Vector3.UP * 6.0 + face.z * 2.0
	add_child(l)
	_static_cylinder(at, 0.25, 3.0)


func _limos() -> void:
	var idx := _zone_samples("limo")
	if idx.is_empty():
		return
	# The island inside the hook: a raised kerb and lawn with a valet's stand.
	var island := Vector2(-60, 25)
	Toon.add(self, Toon.tube(12.0, 12.4, 0.3, 40), _toon(Color("9aa0ad")), Transform3D(Basis(), _v(island, 0.15)), "Island")
	Toon.add(self, Toon.tube(11.4, 11.4, 0.34, 40), _toon(Color("4f9a3a")), Transform3D(Basis(), _v(island, 0.16)), "Lawn")
	Toon.add(self, Toon.box(Vector3(1.4, 1.2, 0.8)), _toon(VELVET), Transform3D(Basis(), _v(island, 0.9)), "ValetStand")
	_label(self, "VALET", 0.008, Color("ffd23f"), Transform3D(Basis(Vector3.UP, PI * 0.5), _v(island + Vector2(0.75, 0), 1.0)), Color("1b1b40"), 120)
	# Limos parked along the outside of the hook, nose to tail.
	var n := 0
	for j in range(6, idx.size() - 6, 22):
		var i := idx[j]
		var at := _at(i, _half + 4.0)
		if _road_dist(at) < _half + 2.5:
			continue
		var fwd := track.points[(i + 1) % track.points.size()] - track.points[i]
		_limo(at, Basis.looking_at(fwd.normalized(), Vector3.UP), n)
		n += 1
	# And two more waiting on the island.
	_limo(_v(island + Vector2(-3.5, 0)), Basis(Vector3.UP, 0.1), 9)
	_limo(_v(island + Vector2(3.5, 1)), Basis(Vector3.UP, 0.1), 10)


func _limo(at: Vector3, b: Basis, n: int) -> void:
	var paint := _toon(Color("111116") if n % 3 != 1 else Color("f4f1e8"), 2.5, 0.8)
	var root := Node3D.new()
	root.transform = Transform3D(b, at)
	add_child(root)
	Toon.add(root, Toon.soft_box(Vector3(2.2, 0.9, 9.0), 6.0), paint, Transform3D(Basis(), Vector3(0, 0.75, 0)))
	Toon.add(root, Toon.soft_box(Vector3(2.0, 0.7, 6.2), 6.0), paint, Transform3D(Basis(), Vector3(0, 1.4, 0.3)))
	Toon.add(root, Toon.box(Vector3(2.04, 0.4, 5.8)), _toon(Color("2a3448"), 1.0, 0.9), Transform3D(Basis(), Vector3(0, 1.45, 0.3)))
	Toon.add(root, Toon.box(Vector3(2.24, 0.06, 9.0)), _toon(Color("c9ccd6"), 1.0, 0.9), Transform3D(Basis(), Vector3(0, 0.95, 0)))
	for z: float in [-3.3, 3.3]:
		for x: float in [-1.0, 1.0]:
			Toon.add(root, Toon.tube(0.45, 0.45, 0.3, 14), _toon(Color("1b1b20")), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.45, z)))
	for x: float in [-0.7, 0.7]:
		Toon.add(root, Toon.box(Vector3(0.45, 0.2, 0.06)), _glow(Color(1.0, 0.95, 0.8), 1.8), Transform3D(Basis(), Vector3(x, 0.8, -4.5)))
		Toon.add(root, Toon.box(Vector3(0.45, 0.2, 0.06)), _glow(Color(1.0, 0.2, 0.2), 1.5), Transform3D(Basis(), Vector3(x, 0.8, 4.5)))
	_static_box(Transform3D(b, at + Vector3.UP * 0.9), Vector3(2.2, 1.8, 9.0))


## Tall buildings with lit windows all round, beyond the track.
func _city() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 wall : source_color = vec3(0.09, 0.08, 0.16);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 g = vec2(world.x + world.z, world.y) / vec2(2.5, 3.2);
	vec2 cell = floor(g);
	vec2 f = abs(fract(g) - 0.5);
	float win = step(f.x, 0.3) * step(f.y, 0.28);
	float lit = step(0.55, hash(cell));
	vec3 warm = mix(vec3(1.0, 0.8, 0.45), vec3(0.7, 0.85, 1.0), step(0.85, hash(cell + 7.0)));
	ALBEDO = mix(wall, warm * 1.4, win * lit);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var centre := Vector2(110, -80)
	for k in 40:
		var a := k * TAU / 40.0 + _rng.randf() * 0.1
		var d := _rng.randf_range(300.0, 360.0)
		var p := centre + Vector2.from_angle(a) * d
		var size := Vector3(_rng.randf_range(20, 45), _rng.randf_range(30, 110), _rng.randf_range(20, 40))
		var mi := MeshInstance3D.new()
		mi.mesh = Toon.box(size)
		mi.material_override = mat
		mi.position = _v(p, size.y * 0.5)
		mi.rotation.y = -a
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# Nearer, lower blocks behind the boulevard and the alley.
	for p2: Vector2 in [Vector2(-120, -60), Vector2(-120, 0), Vector2(-125, -120), Vector2(-115, 60), Vector2(60, -230), Vector2(130, -235), Vector2(200, -230), Vector2(-60, -240)]:
		var size2 := Vector3(_rng.randf_range(24, 34), _rng.randf_range(18, 40), _rng.randf_range(24, 34))
		var mi2 := MeshInstance3D.new()
		mi2.mesh = Toon.box(size2)
		mi2.material_override = mat
		mi2.position = _v(p2, size2.y * 0.5)
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi2)


# --- Live bits: searchlights, camera flashes, fireworks ---------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for i in _beams.size():
		_beams[i].rotation.y += delta * (0.3 if i % 2 == 0 else -0.24)
	# Camera flashes: a few pop at random every moment.
	var fired := 0
	for k in _flashes.size():
		_flash_t[k] -= delta
		_flashes[k].visible = _flash_t[k] > 0.0
		if _flash_t[k] < -0.3 and _rng.randf() < delta * 0.6:
			_flash_t[k] = 0.07
			if fired < _flash_lights.size():
				var fl := _flash_lights[fired]
				fl.position = _flashes[k].position
				fl.light_energy = 4.0
			fired += 1
	for fl in _flash_lights:
		fl.light_energy = move_toward(fl.light_energy, 0.0, delta * 50.0)
	# Fireworks over the after-party.
	_next_firework -= delta
	if _next_firework <= 0.0:
		_next_firework = _rng.randf_range(0.6, 1.6)
		_firework()


func _firework() -> void:
	var c := CarpetTrack.FOUNTAIN + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-50, 30))
	var at := _v(c, _rng.randf_range(45.0, 70.0))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 90
	p.lifetime = 1.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 16.0
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 6.0
	p.damping_max = 8.0
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _flash_tex()
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	p.mesh = q
	var col: Color = [Color(1.0, 0.4, 0.7), Color(1.0, 0.85, 0.3), Color(0.4, 0.8, 1.0), Color(0.6, 1.0, 0.5), Color(0.9, 0.5, 1.0)][_rng.randi() % 5]
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col * 2.0, 1.0))
	ramp.set_color(1, Color(col, 0.0))
	p.color_ramp = ramp
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## A tube along a smoothed path, its radius going from r0 to r1.
func _tube(ctrl: PackedVector3Array, r0: float, r1: float, sides: int) -> ArrayMesh:
	var path := Toon.smooth_path(ctrl, 4)
	var radii: Array = []
	for k in path.size():
		radii.append(lerpf(r0, r1, float(k) / maxf(path.size() - 1, 1)))
	return Toon.sweep(path, radii, sides)
