class_name LandingArena
extends HeightArena
## Battle arena (every battle game): a Project Seedling landing zone, in the
## game's look. The Captain's ship has come down on a meadow clearing, and the
## planet's biomes meet here, one in each corner, each with its own hazard:
## - Meadow (the middle cross): rolling grass, two ponds (shallow: they slow
##   you), the ship on its raised pad, and a Bounceling hopping round a ring
##   (its shadow shows where it lands; land under it and you spin out),
## - Snow (north-west): a sheet of slippery ice, snowdrifts to hop off, a
##   steaming hot spring,
## - Desert (north-east): the Sandjaw's sand funnel that drags you in (and
##   chomps whoever reaches the bottom), dunes, and sandstorm gusts that sweep
##   across now and then (a dust wall rolls in first) and shove you east,
## - Marsh (south-west): sinking mud that slows you, the Bogmaw surfacing in
##   the big pool to spin out whoever's on top of it,
## - Giant garden (south-east): snapping plants that grab a kart for a moment,
##   and giant flower petals lying about as ramps.
## Kart Hockey's nets sit in the four corners (only for hockey); everyone
## starts in front of them. Mountains all round.
##
## Layout approved by the user (overhead map, 2026-12-07). Art and colours from
## Project Seedling (copied in: tracks/seedling/enemies, tracks/landing/sprout).

const SKY := preload("res://tracks/seedling/seedling_sky.gdshader")
const HALF := Vector2(90, 60)
const GROUND := SeedlingScenery.GROUND
const CREAM := Color(1.0, 0.95, 0.84)
const CORAL := Color(1.0, 0.5, 0.42)
const SKY_TEAL := Color(0.35, 0.75, 0.9)
const GRASS_DARK := Color(0.33, 0.64, 0.25)
const GRASS_LIGHT := Color(0.42, 0.72, 0.29)
const MUD := Color(0.36, 0.29, 0.17)
const WATER := Color(0.36, 0.66, 0.9)
const ICE := Color(0.75, 0.9, 1.0)

## The biome corners meet the meadow cross at |x| = 20, |z| = 15 (give or take a wobble).
const SPLIT := Vector2(20, 15)
const SHIP := Vector2(0, -44)
const PAD_R := 9.0
const PAD_SLOPE := 3.5
const PAD_H := 0.8
const HULL_R := 4.6
const PONDS := [[Vector2(-12, -6), Vector2(6, 4)], [Vector2(18, 8), Vector2(5, 3.5)]]
const POND_D := 0.5
const BOUNCE_C := Vector2(0, 14)
const BOUNCE_R := 10.0
const BOUNCE_EVERY := 2.4           # seconds between landings
const BOUNCE_HIT := 3.2
const ICE_SHEET := [Vector2(-52, -36), Vector2(18, 10)]
const DRIFTS := [[Vector2(-30, -50), Vector2(5, 3)], [Vector2(-74, -22), Vector2(5, 3)]]
const DRIFT_H := 1.3
const SPRING := Vector2(-36, -24)
const FUNNEL := Vector2(56, -36)
const FUNNEL_R := 9.0
const FUNNEL_D := 2.2
const DUNES := [[Vector2(34, -50), Vector2(7, 3)], [Vector2(78, -22), Vector2(6, 3)]]
const DUNE_H := 1.5
const GUST_EVERY := 14.0
const GUST_WARN := 2.5
const GUST_LEN := 3.5
const GUST_PUSH := 9.0
const MUD_POOLS := [[Vector2(-46, 36), Vector2(15, 9)], [Vector2(-30, 50), Vector2(6, 4)]]
const MUD_D := 0.3
const MUD_SLOW := 0.55
const BOG_EVERY := 6.0
const SNAPPERS := [Vector2(40, 30), Vector2(56, 22), Vector2(74, 24)]
const SNAP_R := 2.4
## Petal ramps: centre, half-length, half-width, heading (radians; the ramp
## rises along it).
const PETALS := [[Vector2(52, 40), 6.0, 3.5, -0.52], [Vector2(30, 52), 5.0, 3.0, 0.35]]
const PETAL_H := 1.7
const ITEM_SPOTS := [Vector2(0, -25), Vector2(0, 32), Vector2(-35, 0), Vector2(35, 0), Vector2(0, 52), Vector2(-65, 0), Vector2(65, 0),
	Vector2(-29, -39), Vector2(29, -39), Vector2(-29, 33), Vector2(29, 33)]

var _t := 0.0
var _ice_v := {}                     # Kart -> its sliding velocity on the ice (world)
var _cool := {}                      # "what|kart" -> seconds
var _bounce: AnimatedSprite3D
var _bounce_shadow: MeshInstance3D
var _bounce_from := Vector2.ZERO
var _bounce_to := Vector2.ZERO
var _bounce_t := 0.0
var _bounce_k := 0
var _sandjaw: AnimatedSprite3D
var _gust_wall: MeshInstance3D
var _gust_t := 0.0
var _bogmaw: AnimatedSprite3D
var _bog_t := 0.0
var _bog_at := Vector2.ZERO
var _snaps: Array[AnimatedSprite3D] = []
var _snap_shut: Array[float] = []
var _steam: CPUParticles3D


func _init() -> void:
	half = HALF
	road_width = 30.0
	line_margin = 6.0
	# (No road here: a loop round the meadow so the race has a line to measure.)
	control_points = [[-60, 0, -2, 0], [0, 0, -26, 0], [60, 0, 2, 0], [0, 0, 30, 0]]


func build() -> void:
	_sample()
	nets = ArenaNets.corners(HALF)
	_environment()
	_ground()
	_boundary()
	_water()
	_ship()
	_mountains()
	_snow()
	_desert()
	_marsh()
	_garden()
	_meadow()
	_make_nets()


func item_spots() -> Array:
	var out: Array = []
	for s: Vector2 in ITEM_SPOTS:
		out.append(Vector3(s.x, ground_y(s.x, s.y), s.y))
	return out


func puck_spots() -> Array:
	return [Vector2(0, 2), Vector2(-40, 4), Vector2(40, -4)]


func faceoff_spots() -> Array:
	return [Vector2(0, 2), Vector2(-40, 4), Vector2(40, -4), Vector2(0, 30), Vector2(0, -24)]


func loot_spot() -> Vector3:
	return Vector3(0, ground_y(0, 2), 2)


func loot_model() -> Node3D:
	return LootModel.seed_pod()


func loot_name() -> String:
	return "the seed pod"


func loot_title() -> String:
	return "Grab the Pod"


## CPUs steer round the hazards they can't drive through safely: the snapping
## plants and the bottom of the sand funnel (plus drops and steep steps).
func nav_blocked(c: Vector2, r: float) -> bool:
	for p: Vector2 in SNAPPERS:
		if c.distance_to(p) < SNAP_R + r + 1.0:
			return true
	if c.distance_to(FUNNEL) < 3.5 + r:
		return true
	return super.nav_blocked(c, r)


# --- Biomes ----------------------------------------------------------------------------

## Which biome (x, z) is in: "snow", "desert", "marsh", "garden" or "meadow".
static func biome(x: float, z: float) -> String:
	var w := 2.2 * sin(x * 0.21 + z * 0.13) + 1.6 * sin(z * 0.31 - x * 0.07)
	var east := x > SPLIT.x + w
	var west := x < -SPLIT.x - w
	var north := z < -SPLIT.y + w * 0.8
	var south := z > SPLIT.y - w * 0.8
	if west and north:
		return "snow"
	if east and north:
		return "desert"
	if west and south:
		return "marsh"
	if east and south:
		return "garden"
	return "meadow"


static func _in_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	return Vector2((p.x - c.x) / r.x, (p.y - c.y) / r.y).length()


## Height of a petal ramp at p (-INF off it, so it never fills in dips).
static func _petal(p: Vector2, pt: Array) -> float:
	var c: Vector2 = pt[0]
	var a: float = pt[3]
	var d := Vector2(cos(a), sin(a))
	var q := p - c
	var u := q.dot(d) / float(pt[1])            # -1 .. 1 along
	var v := q.dot(Vector2(-d.y, d.x)) / float(pt[2])
	if u * u + v * v > 1.0:
		return -INF
	var t := (u + 1.0) * 0.5
	return PETAL_H * t * t


func _height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# Gentle rolling ground everywhere.
	var h := 0.25 * sin(x * 0.09 + 0.7) * sin(z * 0.11 - 0.3)
	# The ship's pad: a raised disc with sloped edges.
	var dp := p.distance_to(SHIP)
	if dp < PAD_R + PAD_SLOPE:
		h = maxf(h, PAD_H * clampf((PAD_R + PAD_SLOPE - dp) / PAD_SLOPE, 0.0, 1.0))
	for pd: Array in PONDS:
		var e := _in_ellipse(p, pd[0], pd[1])
		if e < 1.0:
			h = minf(h, -POND_D * (1.0 - e * e))
	# Snow: drifts (the ice sheet is flat).
	if _in_ellipse(p, ICE_SHEET[0], ICE_SHEET[1]) < 1.0:
		h = 0.0
	for dr: Array in DRIFTS:
		var e := _in_ellipse(p, dr[0], dr[1])
		if e < 1.0:
			h = maxf(h, DRIFT_H * (1.0 - e * e))
	if p.distance_to(SPRING) < 3.0:
		h = -0.4
	# Desert: the funnel and the dunes.
	var df := p.distance_to(FUNNEL)
	if df < FUNNEL_R:
		var t := 1.0 - df / FUNNEL_R
		h = -FUNNEL_D * t * t * (3.0 - 2.0 * t)
	for du: Array in DUNES:
		var e := _in_ellipse(p, du[0], du[1])
		if e < 1.0:
			h = maxf(h, DUNE_H * (1.0 - e * e))
	# Marsh: the mud pools sit a little low.
	for mp: Array in MUD_POOLS:
		var e := _in_ellipse(p, mp[0], mp[1])
		if e < 1.0:
			h = minf(h, -MUD_D * minf((1.0 - e) * 4.0, 1.0))
	# Garden: the petal ramps.
	for pt: Array in PETALS:
		h = maxf(h, _petal(p, pt))
	return h


func _paint(x: float, z: float, h: float) -> Color:
	var p := Vector2(x, z)
	var b := biome(x, z)
	var n := 0.5 + 0.5 * sin(x * 0.53 + z * 0.29) * sin(z * 0.41 - x * 0.17)
	var col: Color = GROUND[b]
	col = col.lerp(col.darkened(0.12), n)
	if p.distance_to(SHIP) < PAD_R + PAD_SLOPE:
		if p.distance_to(SHIP) < PAD_R:
			return Color(0.62, 0.66, 0.74) if p.distance_to(SHIP) < PAD_R - 0.8 else CREAM
		return Color(0.55, 0.58, 0.66)
	for pt: Array in PETALS:
		if _petal(p, pt) >= 0.0:
			return Color(1.0, 0.82, 0.25).lerp(Color(1.0, 0.6, 0.2), clampf(h / PETAL_H, 0.0, 1.0))
	if _in_ellipse(p, ICE_SHEET[0], ICE_SHEET[1]) < 1.0:
		return ICE.lerp(Color.WHITE, n * 0.5)
	if p.distance_to(SPRING) < 3.6:
		return Color(0.6, 0.58, 0.56)
	if p.distance_to(FUNNEL) < FUNNEL_R:
		return Color(0.95, 0.8, 0.5).lerp(Color(0.72, 0.52, 0.28), clampf(-h / FUNNEL_D, 0.0, 1.0))
	for mp: Array in MUD_POOLS:
		if _in_ellipse(p, mp[0], mp[1]) < 1.0:
			return MUD.lerp(MUD.darkened(0.2), n)
	for pd: Array in PONDS:
		if _in_ellipse(p, pd[0], pd[1]) < 1.15:
			return Color(0.45, 0.4, 0.3)
	return col


# --- Dressing --------------------------------------------------------------------------

func _environment() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env.sky:
				var mat := ShaderMaterial.new()
				mat.shader = SKY
				env.sky.sky_material = mat
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.9, 0.95, 1.0)
			env.ambient_light_energy = 0.55
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.97, 0.9)
			sun.light_energy = 0.85
			sun.rotation_degrees = Vector3(-60, 30, 0)


## Water in the ponds and the hot spring (flat sheets just under the rim).
func _water() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(WATER, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic_specular = 0.8
	for pd: Array in PONDS:
		var c: Vector2 = pd[0]
		var r: Vector2 = pd[1]
		var w := Toon.add(self, Toon.tube(1.0, 1.0, 0.02, 32), m, Transform3D(Basis().scaled(Vector3(r.x * 1.05, 1, r.y * 1.05)), Vector3(c.x, -0.18, c.y)))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 3:
			var a := k * 2.2 + c.x
			_lily(Vector3(c.x + cos(a) * r.x * 0.5, -0.15, c.y + sin(a) * r.y * 0.5))
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.55, 0.85, 0.9, 0.85)
	hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hot.emission_enabled = true
	hot.emission = Color(0.3, 0.5, 0.55)
	var sp := Toon.add(self, Toon.tube(3.2, 3.2, 0.02, 24), hot, Transform3D(Basis(), Vector3(SPRING.x, -0.15, SPRING.y)))
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 9:
		var a := TAU * k / 9.0
		var rock := Toon.add(self, Toon.ball(0.8, 6, 10), _toon(Color(0.6, 0.62, 0.7), 2.0), Transform3D(Basis().scaled(Vector3(1, 0.6, 1)), Vector3(SPRING.x + cos(a) * 3.6, 0.15, SPRING.y + sin(a) * 3.6)))
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steam = CPUParticles3D.new()
	_steam.position = Vector3(SPRING.x, 0.2, SPRING.y)
	_steam.amount = 24
	_steam.lifetime = 2.5
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 2.0
	_steam.direction = Vector3.UP
	_steam.spread = 15.0
	_steam.gravity = Vector3(0, 0.6, 0)
	_steam.initial_velocity_min = 0.6
	_steam.initial_velocity_max = 1.2
	_steam.scale_amount_min = 1.2
	_steam.scale_amount_max = 2.2
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	_steam.mesh = puff
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1, 1, 1, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_steam.material_override = sm
	add_child(_steam)


func _lily(p: Vector3) -> void:
	var pad := Toon.add(self, Toon.tube(1.0, 1.0, 0.06, 14), _toon(Color(0.5, 0.78, 0.35), 2.0), Transform3D(Basis(), p))
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The Captain's ship as the game builds it (ship.gd), big: a cream seed-pod
## capsule with a coral band and a porthole, three splayed legs and a sprout
## antenna. The hull is solid. Sprouts stand round the pad.
func _ship() -> void:
	var root := Node3D.new()
	root.name = "Ship"
	root.position = Vector3(SHIP.x, PAD_H, SHIP.y)
	root.scale = Vector3.ONE * 3.4
	root.rotation.y = 0.4
	add_child(root)
	Toon.add(root, Toon.capsule(1.35, 4.2), _toon(CREAM), Transform3D(Basis(), Vector3(0, 2.9, 0)))
	Toon.add(root, Toon.tube(1.39, 1.39, 0.45, 24), _toon(CORAL), Transform3D(Basis(), Vector3(0, 2.3, 0)))
	Toon.add(root, Toon.ball(0.5), _toon(SKY_TEAL.lightened(0.2), 2.0, 0.6), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.2, 3.5, 0)))
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		Toon.add(root, Toon.tube(0.14, 0.2, 2.0, 10), _toon(Color(0.5, 0.52, 0.6)),
			Transform3D(Basis(dir.cross(Vector3.UP).normalized(), 0.45), dir * 1.6 + Vector3.UP * 0.95))
	Toon.add(root, Toon.tube(0.06, 0.1, 0.9, 8), _toon(GRASS_DARK), Transform3D(Basis(), Vector3(0, 5.6, 0)))
	for side: float in [-1.0, 1.0]:
		Toon.add(root, Toon.ball(0.4, 8, 12), _toon(GRASS_LIGHT), Transform3D(Basis(Vector3.BACK, -side * 0.5).scaled(Vector3(1, 0.4, 1)), Vector3(side * 0.35, 6.1, 0)))
	var hull := _cylinder(Vector3(SHIP.x, PAD_H, SHIP.y), HULL_R, 14.0, _toon(CREAM), "wall")
	hull.visible = false
	# Sprouts gathered round the pad, watching the battle.
	var frames := _frames("res://tracks/landing/sprout/sprout_", [["idle", ["idle"], 2.0], ["walk", ["walk_1", "walk_2"], 5.0]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 22:
		var a := PI * 0.15 + rng.randf() * PI * 0.7 + (PI if k % 2 == 0 else 0.0)
		var r := PAD_R - 1.5 - rng.randf() * 2.0
		var at := SHIP + Vector2(cos(a), sin(a)) * r
		if at.y > SHIP.y + 3.0:
			continue
		var s := _sprite(frames, 0.012, 58, Vector3(at.x, PAD_H, at.y))
		s.play("walk" if k % 3 == 0 else "idle")
		s.speed_scale = rng.randf_range(0.7, 1.4)
		s.flip_h = at.x > SHIP.x


func _frames(prefix: String, anims: Array) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: Array in anims:
		frames.add_animation(anim[0])
		frames.set_animation_speed(anim[0], anim[2])
		for f: String in anim[1]:
			frames.add_frame(anim[0], load(prefix + f + ".svg"))
	return frames


func _enemy_frames(id: String) -> SpriteFrames:
	return _frames("res://tracks/seedling/enemies/%s/" % id, [["idle", ["idle"], 2.0], ["walk", ["walk_1", "walk_2"], 6.0], ["bite", ["bite"], 1.0]])


## A Seedling card sprite (faces the camera, turning about Y), feet on `at`.
func _sprite(frames: SpriteFrames, px: float, feet: float, at: Vector3) -> AnimatedSprite3D:
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = frames
	spr.pixel_size = px
	spr.offset = Vector2(0, feet)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.double_sided = true
	spr.shaded = false
	spr.position = at
	add_child(spr)
	return spr


## Mountains all round (rock, snow-capped in the north-west, sandy in the
## north-east), past the invisible walls.
func _mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var rock := Toon.ball(1.0, 7, 12)
	var pts: Array[Vector2] = []
	for k in 40:
		var t := float(k) / 40.0
		var per := 2.0 * (HALF.x * 2 + HALF.y * 2)
		var d := t * per
		var p: Vector2
		if d < HALF.x * 2:
			p = Vector2(-HALF.x + d, -HALF.y)
		elif d < HALF.x * 2 + HALF.y * 2:
			p = Vector2(HALF.x, -HALF.y + d - HALF.x * 2)
		elif d < HALF.x * 4 + HALF.y * 2:
			p = Vector2(HALF.x - (d - HALF.x * 2 - HALF.y * 2), HALF.y)
		else:
			p = Vector2(-HALF.x, HALF.y - (d - HALF.x * 4 - HALF.y * 2))
		pts.append(p)
	for p: Vector2 in pts:
		var out := Vector2(signf(p.x) if absf(p.x) >= HALF.x - 0.1 else 0.0, signf(p.y) if absf(p.y) >= HALF.y - 0.1 else 0.0)
		var at := p + out * rng.randf_range(9.0, 16.0)
		var r := rng.randf_range(9.0, 15.0)
		var b := biome(signf(p.x) * 60.0, signf(p.y) * 45.0) if absf(p.x) > SPLIT.x + 6.0 and absf(p.y) > SPLIT.y + 6.0 else "meadow"
		var col := Color(0.6, 0.6, 0.66)
		match b:
			"desert": col = Color(0.86, 0.66, 0.42)
			"garden": col = Color(0.45, 0.6, 0.4)
			"marsh": col = Color(0.42, 0.45, 0.36)
		var m := Toon.add(self, rock, _toon(col.lerp(col.darkened(0.2), rng.randf()), 3.0), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * rng.randf_range(0.9, 1.6), r)), Vector3(at.x, -2.0, at.y)))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if b == "snow" or (b == "meadow" and p.y < 0.0 and rng.randf() < 0.4):
			var cap := Toon.add(self, rock, _toon(Color(0.95, 0.98, 1.0), 3.0), Transform3D(Basis().scaled(Vector3(r * 0.6, r * 0.5, r * 0.6)), Vector3(at.x, -2.0 + r * 1.0, at.y)))
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Snow: pines round the edge, a snowman of rocks, the ice sheet's sparkle.
func _snow() -> void:
	for p: Vector2 in [Vector2(-95, -30), Vector2(-60, -65), Vector2(-24, -64), Vector2(-42, -66), Vector2(-95, -48)]:   # (outside the walls: a gap a kart can squeeze into traps CPUs)
		_pine(Vector3(p.x, ground_y(p.x, p.y), p.y), 9.0)


func _pine(p: Vector3, h: float) -> void:
	_cylinder(p, 0.45, h * 0.4, _toon(Color(0.86, 0.5, 0.24).darkened(0.3)), "wall", 8)
	for k in 3:
		var cr := h * (0.34 - k * 0.07)
		var col := Color(0.24, 0.45, 0.4).lerp(Color(0.92, 0.96, 1.0), 0.15 + k * 0.28)
		Toon.add(self, Toon.tube(0.05, cr, h * 0.34, 12), _toon(col), Transform3D(Basis(), p + Vector3.UP * h * (0.42 + k * 0.21)))


## Desert: the Sandjaw in its funnel, cacti, and the dust wall of the gusts.
func _desert() -> void:
	_sandjaw = _sprite(_enemy_frames("sandjaw"), 0.012, 116, Vector3(FUNNEL.x, -FUNNEL_D - 0.6, FUNNEL.y))
	_sandjaw.play("idle")
	for p: Vector2 in [Vector2(95, -40), Vector2(46, -65), Vector2(94, -22)]:   # (outside the walls)
		_cactus(Vector3(p.x, ground_y(p.x, p.y), p.y), 0.7)
	_gust_wall = MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(6.0, 9.0, HALF.y - SPLIT.y + 4.0)
	_gust_wall.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.76, 0.48, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gust_wall.material_override = m
	_gust_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gust_wall.position = Vector3(SPLIT.x, 4.5, -(HALF.y + SPLIT.y) * 0.5)
	add_child(_gust_wall)
	_gust_t = GUST_EVERY * 0.5


func _cactus(p: Vector3, r: float) -> void:
	var h := r * 5.0
	var g := Color(0.36, 0.62, 0.36)
	_cylinder(p, r, h, _toon(g), "wall", 12)
	Toon.add(self, Toon.ball(r * 0.86, 8, 12), _toon(g), Transform3D(Basis(), p + Vector3.UP * h))
	for side: float in [-1.0, 1.0]:
		Toon.add(self, Toon.ball(1.0, 8, 12), _toon(Color(0.42, 0.68, 0.4)), Transform3D(Basis().scaled(Vector3(r * 0.5, r * 1.3, r * 0.5)), p + Vector3(side * r * 1.2, h * (0.55 if side > 0 else 0.4), 0)))


## Marsh: reeds round the mud, and the Bogmaw (hidden till it surfaces).
func _marsh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for mp: Array in MUD_POOLS:
		var c: Vector2 = mp[0]
		var r: Vector2 = mp[1]
		for k in 10:
			var a := rng.randf() * TAU
			var at := c + Vector2(cos(a) * r.x, sin(a) * r.y) * rng.randf_range(1.05, 1.25)
			if at.distance_to(Vector2(-75, 41)) < 12.0:      # (clear of the spawns)
				continue
			_reeds(Vector3(at.x, ground_y(at.x, at.y), at.y))
		for k in 3:
			var a := rng.randf() * TAU
			_lily(Vector3(c.x + cos(a) * r.x * 0.5, 0.0, c.y + sin(a) * r.y * 0.5))
	_bogmaw = _sprite(_enemy_frames("bogmaw"), 0.011, 116, Vector3(-46, -3.0, 36))
	_bogmaw.play("idle")
	_bog_t = BOG_EVERY


func _reeds(p: Vector3) -> void:
	for k in 3:
		var q := p + Vector3(cos(k * 2.1) * 0.3, 0, sin(k * 2.1) * 0.3)
		var hk := 2.2 * (1.0 - k * 0.15)
		var reed := Toon.add(self, Toon.tube(0.04, 0.06, hk, 6), _toon(Color(0.42, 0.5, 0.24), 2.0), Transform3D(Basis(Vector3.FORWARD, 0.12 * (k - 1)), q + Vector3.UP * hk * 0.5))
		reed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Toon.add(self, Toon.ball(1.0, 6, 8), _toon(Color(0.45, 0.3, 0.18), 2.0), Transform3D(Basis().scaled(Vector3(0.14, 0.38, 0.14)), q + Vector3.UP * hk))


## Giant garden: snapping plants, giant flowers (solid stems) and the petals'
## flower heads, a flower pot.
func _garden() -> void:
	var frames := _enemy_frames("snapplant")
	for p: Vector2 in SNAPPERS:
		var s := _sprite(frames, 0.012, 116, Vector3(p.x, ground_y(p.x, p.y), p.y))
		s.play("idle")
		_snaps.append(s)
		_snap_shut.append(0.0)
		# A ring of leaves on the ground shows the plant's reach.
		for k in 8:
			var a := TAU * k / 8.0
			var leaf := Toon.add(self, Toon.ball(1.0, 6, 10), _toon(Color(0.25, 0.55, 0.28), 2.0), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(1.2, 0.12, 0.5)), Vector3(p.x + cos(a) * SNAP_R, ground_y(p.x, p.y) + 0.05, p.y + sin(a) * SNAP_R)))
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g: Array in [[Vector2(44, 66), 13.0, Color(1.0, 0.35, 0.55)], [Vector2(96, 14), 11.0, Color(0.6, 0.45, 1.0)], [Vector2(62, 67), 10.0, Color(1.0, 1.0, 1.0)]]:   # (outside the walls)
		_giant_flower(g[0], g[1], g[2])
	# Each petal ramp has the flower head it fell from beside its low end.
	for pt: Array in PETALS:
		var c: Vector2 = pt[0]
		var a: float = pt[3]
		var low := c - Vector2(cos(a), sin(a)) * (float(pt[1]) + 1.6)
		Toon.add(self, Toon.ball(1.2, 8, 12), _toon(Color(1.0, 0.55, 0.2), 2.0), Transform3D(Basis().scaled(Vector3(1, 0.35, 1)), Vector3(low.x, 0.25, low.y)))


func _giant_flower(p: Vector2, h: float, col: Color) -> void:
	var base := Vector3(p.x, ground_y(p.x, p.y), p.y)
	_cylinder(base, 0.5, h, _toon(Color(0.3, 0.62, 0.28)), "wall", 10)
	var s := h * 0.3
	for k in 6:
		var a := TAU * k / 6.0
		Toon.add(self, Toon.ball(1.0, 8, 14), _toon(col), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(1.0, 0.14, 0.7) * s), base + Vector3(cos(a) * 1.2 * s, h, sin(a) * 1.2 * s)))
	Toon.add(self, Toon.ball(1.0, 8, 14), _toon(Color(1.0, 0.82, 0.3)), Transform3D(Basis().scaled(Vector3(0.8, 0.22, 0.8) * s), base + Vector3.UP * (h + 0.04)))


## Meadow: flowers and boulders round the edges, the Bounceling.
func _meadow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var flower_cols := [Color(1.0, 0.35, 0.55), Color(1.0, 0.85, 0.2), Color(1.0, 1.0, 1.0), Color(0.6, 0.45, 1.0), Color(1.0, 0.55, 0.2)]
	for k in 70:
		var p := Vector2(rng.randf_range(-HALF.x + 2, HALF.x - 2), rng.randf_range(-HALF.y + 2, HALF.y - 2))
		if biome(p.x, p.y) != "meadow" or p.distance_to(SHIP) < PAD_R + 4.0 or p.distance_to(BOUNCE_C) < BOUNCE_R + 3.0:
			continue
		var head := Toon.add(self, Toon.ball(0.25, 6, 10), _toon(flower_cols[rng.randi() % flower_cols.size()], 2.0), Transform3D(Basis().scaled(Vector3(1, 0.6, 1)), Vector3(p.x, ground_y(p.x, p.y) + 0.35, p.y)))
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bounce = _sprite(_enemy_frames("bounceling"), 0.0135, 116, Vector3(BOUNCE_C.x + BOUNCE_R, 0, BOUNCE_C.y))
	_bounce.play("idle")
	_bounce_shadow = MeshInstance3D.new()
	_bounce_shadow.mesh = Toon.tube(1.0, 1.0, 0.02, 24)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bounce_shadow.material_override = sm
	add_child(_bounce_shadow)
	_bounce_from = BOUNCE_C + Vector2(BOUNCE_R, 0)
	_bounce_to = _bounce_from
	_bounce_t = BOUNCE_EVERY
	# A trampled ring in the grass where it hops.
	for k in 36:
		var a := TAU * k / 36.0
		var at := BOUNCE_C + Vector2(cos(a), sin(a)) * BOUNCE_R
		var d := _box(Vector3(at.x, ground_y(at.x, at.y) + 0.03, at.y), Vector3(1.1, 0.02, 0.4), _toon(Color(0.55, 0.78, 0.4), 0.0))
		d.rotation.y = -a + PI * 0.5


# --- Moving parts ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_tick_bounceling(delta)
	_tick_gust(delta)
	_tick_bogmaw(delta)
	for i in _snap_shut.size():
		_snap_shut[i] = maxf(_snap_shut[i] - delta, 0.0)
		var anim := "bite" if _snap_shut[i] > 1.2 else ("idle" if _snap_shut[i] > 0.0 else "walk")
		if _snaps[i].animation != anim:
			_snaps[i].play(anim)
	if _race == null:
		return
	for key: String in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
	var gusting := _gust_t < 0.0 and _gust_t > -GUST_LEN
	for k: Kart in _karts():
		if k.rescue_time > 0.0:
			_ice_v.erase(k)
			continue
		var lp := _local(k)
		var flat := Vector2(lp.x, lp.z)
		var grounded := not k.airborne
		var b := biome(flat.x, flat.y)
		# Snow: the ice keeps you sliding the way you were going.
		var on_ice := grounded and _in_ellipse(flat, ICE_SHEET[0], ICE_SHEET[1]) < 1.0
		if on_ice:
			var want := k.velocity - k.push
			want.y = 0.0
			var v: Vector3 = _ice_v.get(k, want)
			if k.wall_frames > 0:
				v = want
			v = v.move_toward(want, 9.0 * delta)
			_ice_v[k] = v
			var slide := v - want
			k.push = Vector3(slide.x, k.push.y, slide.z)
		else:
			_ice_v.erase(k)
		# Ponds and the marsh mud slow you down.
		if grounded:
			var slow := 0.0
			for mp: Array in MUD_POOLS:
				if _in_ellipse(flat, mp[0], mp[1]) < 1.0:
					slow = MUD_SLOW
			for pd: Array in PONDS:
				if _in_ellipse(flat, pd[0], pd[1]) < 1.0:
					slow = 0.75
			if slow > 0.0:
				k.slow_time = maxf(k.slow_time, 0.15)
				k.slow_mult = slow
		# The sand funnel drags you to the bottom, where the Sandjaw chomps.
		var df := flat.distance_to(FUNNEL)
		if df < FUNNEL_R + 1.0 and grounded:
			var pull := (FUNNEL - flat).normalized() * lerpf(7.0, 3.0, df / FUNNEL_R)
			k.push = k.push.move_toward(global_transform.basis * Vector3(pull.x, 0, pull.y), 30.0 * delta)
			if df < 2.0 and _ready_for("jaw", k, 3.0):
				k.hold(0.9)
				_sandjaw.play("bite")
				Sfx.at(k, "chomp")
				if k.driver:
					k.driver.express("shocked", 1.0)
				get_tree().create_timer(0.9).timeout.connect(_spit.bind(k))
		# The sandstorm shoves everyone in the desert east.
		if gusting and b == "desert":
			k.push = k.push.move_toward(global_transform.basis * Vector3(GUST_PUSH, 0, 0), 25.0 * delta)
		# Snapping plants grab you.
		for i in SNAPPERS.size():
			if _snap_shut[i] <= 0.0 and flat.distance_to(SNAPPERS[i]) < SNAP_R and lp.y < ground_y(flat.x, flat.y) + 1.5:
				_snap_shut[i] = 3.0
				k.hold(1.0)
				Sfx.at(k, "chomp")
				if k.driver:
					k.driver.express("shocked", 1.0)
		# The Bogmaw: surfacing under you spins you out.
		if _bogmaw.visible and _bog_t > -1.4 and _bog_t < 0.0 and flat.distance_to(_bog_at) < 2.8 and grounded and _ready_for("bog", k, 2.0):
			k.spin_out(1.0)
			Sfx.at(k, "chomp")


func _ready_for(what: String, k: Kart, cool: float) -> bool:
	var key := "%s|%d" % [what, k.get_instance_id()]
	if float(_cool.get(key, 0.0)) > 0.0:
		return false
	_cool[key] = cool
	return true


## The Sandjaw spits a kart back out of its funnel.
func _spit(k: Kart) -> void:
	if not is_instance_valid(k):
		return
	_sandjaw.play("idle")
	var out := (_local(k) - Vector3(FUNNEL.x, 0, FUNNEL.y))
	out.y = 0.0
	if out.length() < 0.1:
		out = Vector3(-1, 0, 1)
	k.launch(9.0, 0.5)
	_shove(k, out.normalized() * 14.0)


## The Bounceling hops from point to point round its ring; its shadow grows
## where it'll land, and a landing on a kart spins it out.
func _tick_bounceling(delta: float) -> void:
	if _bounce == null:
		return
	_bounce_t -= delta
	var hop := 1.1
	var u := clampf(1.0 - _bounce_t / hop, 0.0, 1.0) if _bounce_t < hop else 0.0
	var at := _bounce_from.lerp(_bounce_to, u)
	var y := ground_y(at.x, at.y) + 4.0 * sin(u * PI)
	_bounce.position = Vector3(at.x, y, at.y)
	var land := ground_y(_bounce_to.x, _bounce_to.y)
	var grow := clampf(u * 1.2, 0.3, 1.0) * BOUNCE_HIT
	_bounce_shadow.position = Vector3(_bounce_to.x, land + 0.04, _bounce_to.y)
	_bounce_shadow.scale = Vector3(grow, 1, grow)
	if _bounce.animation != ("walk" if u > 0.0 else "idle"):
		_bounce.play("walk" if u > 0.0 else "idle")
	if _bounce_t <= 0.0:
		# Landed: squash whoever's under it, then pick the next spot.
		if _race:
			for k: Kart in _karts():
				var lp := _local(k)
				if Vector2(lp.x, lp.z).distance_to(_bounce_to) < BOUNCE_HIT and k.rescue_time <= 0.0:
					k.spin_out(1.1)
					var away := Vector2(lp.x, lp.z) - _bounce_to
					away = away.normalized() if away.length() > 0.1 else Vector2.RIGHT
					_shove(k, Vector3(away.x, 0, away.y) * 10.0)
					Sfx.at(k, "land")
		_bounce_k += 1
		_bounce_from = _bounce_to
		var a := TAU * _bounce_k / 7.0 + 0.4 * sin(_bounce_k * 1.7)
		_bounce_to = BOUNCE_C + Vector2(cos(a), sin(a)) * BOUNCE_R
		_bounce_t = BOUNCE_EVERY
		_bounce.flip_h = _bounce_to.x < _bounce_from.x


## The sandstorm: every GUST_EVERY seconds a dust wall rolls in from the
## west edge of the desert, then the gust blows for GUST_LEN.
func _tick_gust(delta: float) -> void:
	_gust_t -= delta
	if _gust_t < -GUST_LEN:
		_gust_t = GUST_EVERY
	var m := _gust_wall.material_override as StandardMaterial3D
	var x := SPLIT.x
	var a := 0.0
	if _gust_t < GUST_WARN and _gust_t >= 0.0:
		a = (1.0 - _gust_t / GUST_WARN) * 0.35       # (rolling in, thickening)
	elif _gust_t < 0.0:
		var u := -_gust_t / GUST_LEN
		x = lerpf(SPLIT.x, HALF.x, u)
		a = 0.55 * (1.0 - u * 0.6)
	_gust_wall.position.x = x
	m.albedo_color = Color(0.92, 0.76, 0.48, a)
	_gust_wall.visible = a > 0.01


## The Bogmaw lurks in the big mud pool, surfacing somewhere new every few
## seconds (bubbles first).
func _tick_bogmaw(delta: float) -> void:
	_bog_t -= delta
	var c: Vector2 = MUD_POOLS[0][0]
	var r: Vector2 = MUD_POOLS[0][1]
	if _bog_t <= -1.6:
		_bog_t = BOG_EVERY
		var a := randf() * TAU
		_bog_at = c + Vector2(cos(a) * r.x, sin(a) * r.y) * randf_range(0.0, 0.7)
	var up := 0.0
	if _bog_t < 0.0:
		up = 1.0
	elif _bog_t < 1.0:
		up = (1.0 - _bog_t) * 0.35      # (eyes peek out first)
	_bogmaw.visible = up > 0.0
	_bogmaw.position = Vector3(_bog_at.x, lerpf(-2.6, -MUD_D, up), _bog_at.y)
	var anim := "bite" if _bog_t < 0.0 else "idle"
	if _bogmaw.animation != anim:
		_bogmaw.play(anim)
