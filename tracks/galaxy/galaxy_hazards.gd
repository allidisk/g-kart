class_name GalaxyHazards
extends Node3D
## What's going on round Galaxy Cruise. Nothing on the road is solid: carts
## bump, meteors spin you out, belts and wind push you sideways, so CPUs (who
## can't dodge) are slowed, never stuck.
##   Travelators: moving walkways on the promenade's S-bend (a boost while
##                you're on one).
##   Carts:       luggage trolleys rolling across the flat lower lane (bump).
##   Conveyors:   belts across the cargo bay and hangar (push sideways).
##   Rings:       boost rings on the star bridge and spar; pink ones down
##                the corkscrew.
##   Meteors:     on the moon a red target shows, then a meteor lands there
##                (spin-out).
##   Solar wind:  gusts across the sail spar (push sideways; the sails
##                billow first).
##   The pool's floating water, service bots on the promenade, the comet
##   jump's lip.

## Travelators: map point (the middle) and half length (m).
const TRAVELATORS := [[Vector2(468, 424), 11.0], [Vector2(520, 385), 12.0]]
const BELT_HALF := 2.2
## Luggage carts: map x, lane from/to (map y), speed m/s, phase.
const CARTS := [[480.0, 452.0, 489.0, 4.5, 0.0], [560.0, 489.0, 452.0, 4.0, 0.4]]
## Conveyors across the road: map point, push direction (+1 = to the right
## as you drive).
const CONVEYORS := [[Vector2(100, 352), 1.0], [Vector2(228, 470), -1.0], [Vector2(335, 400), 1.0]]
## Boost rings (map points) and the corkscrew's (metres into it).
const RINGS := [Vector2(945, 362), Vector2(858, 290), Vector2(858, 220), Vector2(850, 150), Vector2(392, 75), Vector2(215, 80)]
const HELIX_RINGS := [25.0, 80.0, 135.0, 190.0, 245.0]
## Meteors: seconds between them, warning time, at most at once.
const METEOR_EVERY := 1.5
const METEOR_WARN := 1.7
const METEOR_MAX := 4
const METEOR_R := 4.5
## Solar wind: cycle, gust length, push (m/s, toward +z: map south).
const WIND_CYCLE := 7.0
const WIND_GUST := 2.6
const WIND_PUSH := 5.5

var track: GalaxyTrack
var race: Node
var _t := 0.0
var _belts: Array = []      # {from, to}
var _carts: Array = []      # {node, a, b, speed, phase, pos}
var _conv: Array = []       # {off, dir}
var _rings: Array = []      # {off, node, pink}
var _meteors: Array = []    # {pos (local), t, ring, rock}
var _meteor_t := 0.0
var _moon := Vector2.ZERO   # offsets the meteors land between
var _spar := Vector2.ZERO
var _sails: Array = []
var _wind_fx: CPUParticles3D
var _blobs: Array = []
var _bots: Array = []
var _cool := {}
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: GalaxyTrack) -> void:
	track = t
	_rng.seed = 77
	var step := track.length() / track.points.size()
	var span := {}
	for i in track.points.size():
		var z := track.zones[i]
		if not span.has(z):
			span[z] = Vector2(i * step, i * step)
		span[z].y = (i + 1) * step
	_moon = span["moon"]
	_spar = span["spar"]
	for tv: Array in TRAVELATORS:
		var p: Vector2 = tv[0]
		_belt(track.off_near(p.x, p.y), float(tv[1]))
	for c: Array in CARTS:
		_cart(c)
	for c: Array in CONVEYORS:
		var p: Vector2 = c[0]
		_conveyor(track.off_near(p.x, p.y), float(c[1]))
	for p: Vector2 in RINGS:
		_ring(track.off_near(p.x, p.y), false)
	var helix: Vector2 = span["helix"]
	for d: float in HELIX_RINGS:
		_ring(helix.x + d, true)
	_sails_build()
	_water_blobs()
	_service_bots()
	_jump_lip()


# --- Building --------------------------------------------------------------------------------

func _belt(off: float, half: float) -> void:
	_belts.append({"from": off - half, "to": off + half})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := off - half
	while o < off + half:
		var o2 := minf(o + 1.0, off + half)
		var a0 := track.point_at(o, -BELT_HALF) + Vector3.UP * 0.06
		var a1 := track.point_at(o, BELT_HALF) + Vector3.UP * 0.06
		var b0 := track.point_at(o2, -BELT_HALF) + Vector3.UP * 0.06
		var b1 := track.point_at(o2, BELT_HALF) + Vector3.UP * 0.06
		var u0 := o - off + half
		var u1 := o2 - off + half
		for v: Array in [[a0, Vector2(0, u0)], [b1, Vector2(1, u1)], [b0, Vector2(0, u1)], [a0, Vector2(0, u0)], [a1, Vector2(1, u0)], [b1, Vector2(1, u1)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
		o = o2
	var mat := ShaderMaterial.new()
	mat.shader = _belt_shader()
	mat.set_shader_parameter("speed", 4.0)
	Toon.add(self, st.commit(), mat, Transform3D.IDENTITY, "Travelator")
	# Handrails either side (low, glowing).
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var radii: Array = []
		var k := off - half
		while k <= off + half + 0.01:
			pts.append(track.point_at(k, s * (BELT_HALF + 0.3)) + Vector3.UP * 0.25)
			radii.append(0.12)
			k += 2.0
		Toon.add(self, Toon.sweep(pts, radii, 6), _mat(Color("ffc93c"), 0.0, 1.4))


static func _belt_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform float speed = 4.0;
void fragment() {
	float a = UV.y - TIME * speed;
	float c = abs(fract(a / 2.0) - 0.5 - abs(UV.x - 0.5) * 0.6);
	vec3 col = vec3(0.16, 0.17, 0.22);
	vec3 glow = vec3(0.0);
	if (c < 0.09) { col = vec3(1.0, 0.8, 0.2); glow = col * 0.9; }
	if (UV.x < 0.05 || UV.x > 0.95) { col = vec3(1.0, 0.8, 0.2); }
	ALBEDO = col;
	EMISSION = glow;
}
"""
	return s


func _cart(c: Array) -> void:
	var a := GalaxyTrack.m(float(c[0]), float(c[1]))
	var b := GalaxyTrack.m(float(c[0]), float(c[2]))
	var root := Node3D.new()
	add_child(root)
	Toon.add(root, Toon.soft_box(Vector3(2.6, 0.35, 1.6), 5.0), _mat(Color("cfd6e6"), 3.0), Transform3D(Basis(), Vector3(0, 0.55, 0)))
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			Toon.add(root, Toon.ball(0.22), _mat(Color("2a2a33"), 2.0), Transform3D(Basis(), Vector3(s * 1.0, 0.22, t * 0.6)))
	Toon.add(root, Toon.tube(0.06, 0.06, 1.6, 6), _mat(Color("cfd6e6"), 2.0), Transform3D(Basis(), Vector3(-1.25, 1.4, 0)))
	var cols := [Color("ff5aa8"), Color("5ad1ff"), Color("ffc93c"), Color("5ee08a")]
	var y := 0.75
	for k in 3:
		var sz := Vector3(1.9 - k * 0.35, 0.6, 1.3 - k * 0.2)
		Toon.add(root, Toon.soft_box(sz, 5.0), _mat(cols[(k + int(c[3])) % cols.size()], 3.0), Transform3D(Basis(Vector3.UP, k * 0.25), Vector3(0.1, y + sz.y * 0.5, 0)))
		y += sz.y
	_carts.append({"node": root, "a": a, "b": b, "speed": float(c[3]), "phase": float(c[4]), "pos": a})


func _conveyor(off: float, dir: float) -> void:
	_conv.append({"off": off, "dir": dir})
	var t := track.global_transform.affine_inverse() * track.transform_at(off)
	t.origin.y = track.point_at(off).y + 0.07
	var root := Node3D.new()
	root.transform = t
	add_child(root)
	var w := GalaxyScenery.HALL_HALF * 2.0
	var q := QuadMesh.new()
	q.size = Vector2(w, 4.0)
	var mat := ShaderMaterial.new()
	mat.shader = _conv_shader()
	mat.set_shader_parameter("dir", dir)
	Toon.add(root, q, mat, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), "Conveyor")
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(w, 0.12, 0.3)), _mat(Color("ffc93c"), 2.0), Transform3D(Basis(), Vector3(0, 0.02, s * 2.1)))


static func _conv_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform float dir = 1.0;
void fragment() {
	float x = UV.x * 20.0 - TIME * 4.0 * dir;
	float y = abs(UV.y - 0.5);
	float c = abs(fract(x / 3.0) - 0.5 + y * 0.8 * dir);
	vec3 col = vec3(0.2, 0.2, 0.24);
	if (fract(UV.y * 8.0) < 0.06) { col = vec3(0.14); }
	if (c < 0.08) { col = vec3(1.0, 0.8, 0.2); }
	ALBEDO = col;
}
"""
	return s


func _ring(off: float, pink: bool) -> void:
	var t := track.global_transform.affine_inverse() * track.transform_at(off)
	t.origin.y = track.point_at(off).y + 0.4
	var ring := TorusMesh.new()
	ring.inner_radius = 8.0
	ring.outer_radius = 8.9
	ring.rings = 48
	ring.ring_segments = 10
	var col := Color("ff6fd0") if pink else Color("7dffb0")
	var mi := Toon.add(self, ring, _mat(col, 0.0, 1.8), Transform3D(t.basis * Basis(Vector3.RIGHT, PI * 0.5), t.origin), "Ring")
	_rings.append({"off": off, "node": mi, "pink": pink})


## The solar sails up the masts (they billow in the gusts).
func _sails_build() -> void:
	var sail := StandardMaterial3D.new()
	sail.albedo_color = Color(1.0, 0.82, 0.3, 0.88)
	sail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sail.emission_enabled = true
	sail.emission = Color(1.0, 0.7, 0.2)
	sail.emission_energy_multiplier = 0.35
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for q: Vector2 in [Vector2(215, 120), Vector2(300, 108), Vector2(390, 118)]:
		var p := GalaxyTrack.m(q.x, q.y)
		for k in 2:
			# (Facing along the spar, so you see them square-on as you drive.)
			var holder := Node3D.new()
			holder.position = Vector3(p.x, GalaxyTrack.SPAR_Y + 26.0 + k * 18.0, p.y)
			holder.rotation.y = PI * 0.5
			add_child(holder)
			var root := Node3D.new()
			holder.add_child(root)
			var quad := QuadMesh.new()
			quad.size = Vector2(30.0 - k * 6.0, 15.0)
			quad.subdivide_width = 8
			quad.subdivide_depth = 4
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = sail
			root.add_child(mi)
			Toon.add(root, Toon.box(Vector3(32.0 - k * 6.0, 0.6, 0.6)), _mat(Color("7b86a6"), 3.0), Transform3D(Basis(), Vector3(0, 7.8, 0)))
			_sails.append(root)
	var fx := CPUParticles3D.new()
	fx.emitting = false
	fx.amount = 160
	fx.lifetime = 1.6
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var a := GalaxyTrack.m(170, 70)
	var b := GalaxyTrack.m(500, 70)
	fx.position = Vector3((a.x + b.x) * 0.5, GalaxyTrack.SPAR_Y + 3.0, a.y - 10.0)
	fx.emission_box_extents = Vector3((b.x - a.x) * 0.5, 3.0, 2.0)
	fx.direction = Vector3(0, 0, 1)
	fx.spread = 4.0
	fx.gravity = Vector3.ZERO
	fx.initial_velocity_min = 34.0
	fx.initial_velocity_max = 42.0
	var streak := BoxMesh.new()
	streak.size = Vector3(0.08, 0.08, 3.0)
	fx.mesh = streak
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.85, 0.95, 1.0, 0.7)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx.material_override = sm
	add_child(fx)
	_wind_fx = fx


## Blobs of water floating over the pool (zero gravity in the dome).
func _water_blobs() -> void:
	var c := GalaxyTrack.m(GalaxyScenery.DOME_C.x, GalaxyScenery.DOME_C.y)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.78, 1.0, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.3, 0.7, 1.0)
	m.emission_energy_multiplier = 0.3
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 10:
		var a := TAU * k / 10.0
		var r := _rng.randf_range(4.0, 16.0)
		var b := MeshInstance3D.new()
		b.mesh = Toon.ball(_rng.randf_range(0.8, 2.2), 10, 16)
		b.material_override = m
		var base := Vector3(c.x + cos(a) * r, _rng.randf_range(4.0, 12.0), c.y + sin(a) * r)
		b.position = base
		add_child(b)
		_blobs.append([b, base, _rng.randf() * TAU])


## Little service bots gliding along the shopfronts.
func _service_bots() -> void:
	for row: Array in [[GalaxyScenery.MALL.position.y + 6.0, 0.0], [GalaxyScenery.MALL.end.y - 6.0, 0.5]]:
		var root := Node3D.new()
		add_child(root)
		Toon.add(root, Toon.capsule(0.7, 1.8), _mat(Color("f4f6fb"), 3.0), Transform3D(Basis(), Vector3(0, 1.3, 0)))
		Toon.add(root, Toon.box(Vector3(1.0, 0.35, 0.1)), _mat(Color("5ad1ff"), 0.0, 1.5), Transform3D(Basis(), Vector3(0, 1.9, -0.62)))
		Toon.add(root, Toon.tube(0.9, 0.9, 0.2, 16), _mat(Color("27346a"), 2.0), Transform3D(Basis(), Vector3(0, 0.3, 0)))
		Toon.add(root, Toon.box(Vector3(1.4, 0.1, 1.0)), _mat(Color("ffc93c"), 2.0), Transform3D(Basis(), Vector3(0, 1.4, -0.9)))
		_bots.append([root, float(row[0]), float(row[1])])


## The comet jump's lip: a glowing strip across the road and two beacons.
func _jump_lip() -> void:
	var off := track.gap_from - 0.5
	var t := track.global_transform.affine_inverse() * track.transform_at(off)
	t.origin.y = track.point_at(off).y + 0.06
	var root := Node3D.new()
	root.transform = t
	add_child(root)
	Toon.add(root, Toon.box(Vector3(track.road_width, 0.06, 1.0)), _mat(Color("ffb02e"), 0.0, 2.0))
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.tube(0.3, 0.4, 4.0, 10), _mat(Color("27346a"), 3.0), Transform3D(Basis(), Vector3(s * (track.road_width * 0.5 + 0.8), 2.0, 0)))
		Toon.add(root, Toon.ball(0.7), _mat(Color("ffb02e"), 0.0, 2.5), Transform3D(Basis(), Vector3(s * (track.road_width * 0.5 + 0.8), 4.3, 0)))


# --- Running ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_move_carts()
	_animate(delta)
	_tick_meteors(delta)
	for key: Array in _cool.keys():
		_cool[key] -= delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	if race == null:
		return
	var info: Dictionary = race.get("info")
	var gust := _gusting()
	for k: Kart in race.get("karts"):
		if k.remote or k.process_mode == Node.PROCESS_MODE_DISABLED or k.rescue_time > 0.0 or not info.has(k):
			continue
		var off: float = info[k].offset
		var lp := to_local(k.global_position)
		var road := track.point_at(off)
		if absf(lp.y - road.y) > 3.0:
			continue
		var right := track.point_at(off, 1.0) - road
		var lat := Vector2(lp.x - road.x, lp.z - road.z).dot(Vector2(right.x, right.z))
		for b in _belts:
			if off > float(b.from) and off < float(b.to) and absf(lat) < BELT_HALF + 0.4 and k.on_ground():
				k.give_boost(0.35)
		for c in _carts:
			if Vector2(lp.x, lp.z).distance_to(c.pos) < 2.6 and _ready_for(k, "cart", 1.2):
				_bump(k, Vector2(lp.x, lp.z) - (c.pos as Vector2), 11.0, 0.55)
		for c in _conv:
			if absf(off - float(c.off)) < 2.0 and k.on_ground():
				var target := Vector3(right.x, 0, right.z) * float(c.dir) * 7.0
				k.push = k.push.lerp(global_transform.basis * target, minf(delta * 10.0, 1.0))
		for r in _rings:
			if absf(off - float(r.off)) < 1.6 and absf(lat) < 7.6 and _ready_for(k, r, 1.5):
				k.give_boost(0.6 if r.pink else 0.9)
				(r.node as Node3D).scale = Vector3(1.25, 1.25, 1.25)
				Sfx.at(k, "boost", -6.0)
		if gust > 0.0 and off > _spar.x and off < _spar.y:
			var w := global_transform.basis * Vector3(0, 0, WIND_PUSH * gust)
			k.push = k.push.lerp(w, minf(delta * 6.0, 1.0))
		for m in _meteors:
			if float(m.t) >= METEOR_WARN and not bool(m.get("hit", false)):
				var mp: Vector3 = m.pos
				if Vector2(lp.x - mp.x, lp.z - mp.z).length() < METEOR_R and absf(lp.y - mp.y) < 3.0 and _ready_for(k, "meteor", 1.5):
					k.spin_out(1.0)
					if _log:
						print("METEOR %s" % k.name)


func _gusting() -> float:
	var c := fposmod(_t, WIND_CYCLE)
	if c > WIND_CYCLE - 1.0:
		return 0.0
	if c < WIND_GUST:
		return clampf(c / 0.4, 0.0, 1.0) * clampf((WIND_GUST - c) / 0.4, 0.0, 1.0)
	return 0.0


func _move_carts() -> void:
	for c in _carts:
		var a: Vector2 = c.a
		var b: Vector2 = c.b
		var l := a.distance_to(b)
		var u := fposmod(_t * float(c.speed) / (l * 2.0) + float(c.phase), 1.0)
		var w := 1.0 - absf(1.0 - u * 2.0)
		var p := a.lerp(b, w)
		c.pos = p
		var n: Node3D = c.node
		n.position = Vector3(p.x, 0.0, p.y)
		n.rotation.y = 0.0 if u < 0.5 else PI


func _animate(delta: float) -> void:
	for r in _rings:
		var n: Node3D = r.node
		n.scale = n.scale.move_toward(Vector3.ONE, delta * 2.0)
	var g := _gusting()
	var c := fposmod(_t, WIND_CYCLE)
	var warn := c > WIND_CYCLE - 1.0
	_wind_fx.emitting = g > 0.2
	for s: Node3D in _sails:
		var target := 1.0 + g * 0.35 + (0.1 * sin(_t * 12.0) if warn else 0.0)
		s.scale = Vector3(1.0, 1.0, 1.0)
		s.rotation.x = lerpf(s.rotation.x, g * 0.45, minf(delta * 4.0, 1.0))
		(s.get_child(0) as Node3D).scale = Vector3(1.0, target, 1.0)
	for b: Array in _blobs:
		var n: MeshInstance3D = b[0]
		var base: Vector3 = b[1]
		var ph: float = b[2]
		n.position = base + Vector3(sin(_t * 0.5 + ph) * 1.2, sin(_t * 0.8 + ph * 2.0) * 0.9, cos(_t * 0.4 + ph) * 1.2)
		var sq := 1.0 + sin(_t * 2.0 + ph) * 0.12
		n.scale = Vector3(sq, 1.0 / sq, sq)
	for b: Array in _bots:
		var n: Node3D = b[0]
		var u := fposmod(_t * 0.03 + float(b[2]), 1.0)
		var w := 1.0 - absf(1.0 - u * 2.0)
		var x := lerpf(GalaxyScenery.MALL.position.x + 12.0, GalaxyScenery.MALL.end.x - 12.0, w)
		var p := GalaxyTrack.m(x, float(b[1]))
		n.position = Vector3(p.x, sin(_t * 3.0) * 0.1, p.y)
		n.rotation.y = -PI * 0.5 if u < 0.5 else PI * 0.5


## Meteors on the moon: a red target on the road, then the rock comes in
## on a slant and lands with a flash.
func _tick_meteors(delta: float) -> void:
	_meteor_t -= delta
	if _meteor_t <= 0.0 and _meteors.size() < METEOR_MAX and _moon.y > _moon.x:
		_meteor_t = METEOR_EVERY
		var off := _rng.randf_range(_moon.x + 12.0, _moon.y - 22.0)
		var p := track.point_at(off, _rng.randf_range(-4.5, 4.5))
		_meteors.append(_spawn_meteor(p))
	for m: Dictionary in _meteors.duplicate():
		m.t = float(m.t) + delta
		var t: float = m.t
		var ring: MeshInstance3D = m.ring
		var rock: Node3D = m.rock
		var mp: Vector3 = m.pos
		if t < METEOR_WARN:
			var pulse := 0.85 + 0.15 * sin(t * 18.0)
			ring.scale = Vector3(pulse, 1.0, pulse)
			var f := clampf((t - (METEOR_WARN - 0.7)) / 0.7, 0.0, 1.0)
			rock.visible = f > 0.0
			rock.position = mp + Vector3(-18.0, 40.0, -10.0) * (1.0 - f)
		elif not bool(m.get("landed", false)):
			m.landed = true
			rock.visible = false
			ring.visible = false
			m.flash = _flash(mp)
			Sfx.at(m.flash, "explosion", -8.0, 1.3)
		else:
			# (The blast counts for a moment.)
			if t > METEOR_WARN + 0.25:
				m.hit = true
			var fl: MeshInstance3D = m.flash
			var k := (t - METEOR_WARN) / 0.6
			fl.scale = Vector3.ONE * (1.0 + k * 3.0)
			fl.transparency = clampf(k, 0.0, 1.0)
			if k >= 1.0:
				ring.queue_free()
				rock.queue_free()
				fl.queue_free()
				_meteors.erase(m)


func _spawn_meteor(p: Vector3) -> Dictionary:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = METEOR_R - 0.5
	tm.outer_radius = METEOR_R
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _mat(Color("ff3c2e"), 0.0, 2.0)
	ring.scale = Vector3(1, 0.1, 1)
	ring.position = p + Vector3.UP * 0.08
	add_child(ring)
	var rock := Node3D.new()
	add_child(rock)
	Toon.add(rock, Toon.ball(1.5, 8, 12), _mat(Color("6d6880"), 3.0))
	var tail := MeshInstance3D.new()
	tail.mesh = Toon.tube(1.3, 0.1, 9.0, 10)
	var tm2 := StandardMaterial3D.new()
	tm2.albedo_color = Color(1.0, 0.6, 0.2, 0.6)
	tm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail.material_override = tm2
	var dir := Vector3(-18.0, 40.0, -10.0).normalized()
	tail.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)), dir * 4.5)
	rock.add_child(tail)
	rock.visible = false
	return {"pos": p, "t": 0.0, "ring": ring, "rock": rock}


func _flash(p: Vector3) -> MeshInstance3D:
	var f := MeshInstance3D.new()
	f.mesh = Toon.ball(METEOR_R * 0.6, 10, 16)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.75, 0.35)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.2)
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f.material_override = m
	f.position = p + Vector3.UP * 0.5
	add_child(f)
	return f


# --- Helpers ----------------------------------------------------------------------------------

func _ready_for(k: Kart, what: Variant, seconds: float) -> bool:
	var key := [k, what]
	if _cool.has(key):
		return false
	_cool[key] = seconds
	return true


func _bump(k: Kart, dir: Vector2, strength: float, slow: float) -> void:
	var d := global_transform.basis * Vector3(dir.x, 0, dir.y).normalized()
	k.push += d * strength * k.knock
	k.speed *= slow
	k.skid(0.35)
	Sfx.at(k, "kart_hit", 0.0, 1.0, true)


func _mat(c: Color, outline := 3.0, emission := 0.0) -> Material:
	var key := "%s|%.1f|%.1f" % [c.to_html(), outline, emission]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, 0.0, emission)
	return _mats[key]
