class_name ChainLightning
extends Node3D
## Chain Lightning (Arena Cards): a bolt zaps a kart in front of you, then
## jumps on to two more close to it. Each one sputters along for a moment.
##
## Who it hits is worked out once, by whoever fired it (pick), and sent to
## the other machines, so the bolt goes the same way on every screen.

const REACH := 45.0      # to the first kart, in front (m)
const NEAR := 20.0       # ... or any way at all, if nobody's in front
const JUMP := 18.0       # from one kart to the next
const HITS := 3
const STEP := 0.14       # between jumps (s)
const ZAP_TIME := 1.8    # how long a zapped kart sputters (s)
const ZAP_SLOW := 0.55   # its top speed meanwhile
const ZAP_LOSS := 0.65   # the speed it keeps as it's hit
const BOLT := Color(0.45, 0.75, 1.0)

var system: ItemSystem
var kart: Kart
var victims: Array[Kart] = []
var _t := 0.0
var _next := 0


## Who a bolt from `k` would hit, in order.
static func pick(sys: ItemSystem, k: Kart) -> Array[Kart]:
	var out: Array[Kart] = []
	var free: Array[Kart] = []
	for o in sys.race.karts:
		if o != k and not o.finished and o.rescue_time <= 0.0 and not o.carried and not sys.race.same_team(o, k):
			free.append(o)
	var fwd := ItemSystem._flat_forward(k)
	var best: Kart = null
	var bd := INF
	for o in free:
		var d := ItemSystem._flat_dist(o.global_position, k.global_position)
		var to := o.global_position - k.global_position
		to.y = 0.0
		if d < REACH and d < bd and to.normalized().dot(fwd) > 0.6:
			bd = d
			best = o
	if best == null:
		best = _closest(free, k, NEAR)
	while best != null and out.size() < HITS:
		out.append(best)
		free.erase(best)
		best = _closest(free, best, JUMP)
	return out


static func _closest(of: Array[Kart], to: Kart, within: float) -> Kart:
	var best: Kart = null
	for o in of:
		var d := ItemSystem._flat_dist(o.global_position, to.global_position)
		if d < within:
			within = d
			best = o
	return best


func _physics_process(delta: float) -> void:
	_t += delta
	if victims.is_empty() and _next == 0:
		# Nobody near: it earths itself in the road ahead.
		_next = 1
		_bolt(kart, null, system.ground_below(kart.global_position + ItemSystem._flat_forward(kart) * 14.0 + Vector3.UP * 2.0))
	while _next < victims.size() and _t >= _next * STEP:
		var from := kart if _next == 0 else victims[_next - 1]
		var k := victims[_next]
		_next += 1
		_bolt(from, k, k.global_position)
		_zap(k, _next == 1)
	if _next >= victims.size() and _t > _next * STEP + 0.4:
		queue_free()


## (Only the first kart takes it as a real hit in a Battle: one item costing
## three karts a heart would be too much.)
func _zap(k: Kart, harm: bool) -> void:
	Sfx.at(k, "zap", 0.0, 1.0, true)
	if not k.remote:
		if not system.strike(k, kart, harm):
			return
		k.drifting = false
		k.drift_tier = 0
		k.boost_time = 0.0
		k.speed *= ZAP_LOSS
		k.slow_mult = minf(k.slow_mult, ZAP_SLOW) if k.slow_time > 0.0 else ZAP_SLOW
		k.slow_time = maxf(k.slow_time, ZAP_TIME)
		k._event("bump")
		if k.voice:
			k.voice.say("hit")
	elif system.has_bubble(k):
		return
	if k.driver:
		k.driver.express("shocked", ZAP_TIME)
	system._gloat(kart, k)
	var s := Sparks.new()
	s.kart = k
	system.add_child(s)
	if system._log:
		print("ZAP  %6.2f %s by %s" % [system.race.race_time, ItemSystem._id(k), ItemSystem._id(kart)])


func _bolt(from: Kart, to: Kart, at: Vector3) -> void:
	var b := Bolt.new()
	b.from = from
	b.to = to
	b.at = at
	system.add_child(b)


static func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A jagged streak through `pts` (local), `w` wide: a blue glow with a white
## core, two crossed ribbons each so it reads from any side.
static func _streak(im: ImmediateMesh, pts: PackedVector3Array, w: float, a: float) -> void:
	for layer: Array in [[w, Color(0.16, 0.42, 1.0, 0.8 * a)], [w * 0.55, Color(0.45, 0.8, 1.0, 0.95 * a)], [w * 0.25, Color(1, 1, 1, a)]]:
		for i in pts.size() - 1:
			var d := (pts[i + 1] - pts[i]).normalized()
			var s1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * float(layer[0]) * 0.5
			var s2 := d.cross(s1).normalized() * float(layer[0]) * 0.5
			for s: Vector3 in [s1, s2]:
				for v: Vector3 in [pts[i] - s, pts[i] + s, pts[i + 1] + s, pts[i] - s, pts[i + 1] + s, pts[i + 1] - s]:
					im.surface_set_color(layer[1])
					im.surface_add_vertex(v)


## One jump of the bolt, crackling between two karts for a moment.
class Bolt extends MeshInstance3D:
	const LIFE := 0.38
	var from: Kart
	var to: Kart
	var at := Vector3.ZERO
	var _t := 0.0
	var _jag := 0.0
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		mesh = _im
		material_override = ChainLightning._glow_mat()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		global_transform = Transform3D.IDENTITY

	func _process(delta: float) -> void:
		_t += delta
		if _t > LIFE or not is_instance_valid(from):
			queue_free()
			return
		_jag -= delta
		if _jag > 0.0:
			return
		_jag = 0.04
		if is_instance_valid(to):
			at = to.global_position + Vector3.UP * 0.7
		var a := from.global_position + Vector3.UP * 1.0
		var l := a.distance_to(at)
		var fade := 1.0 - pow(_t / LIFE, 3.0)
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := clampi(int(l / 1.6), 4, 18)
		for strand in 2:
			var pts := PackedVector3Array([a])
			var wild := (0.55 if strand == 0 else 1.0) * clampf(l / 12.0, 0.4, 1.0)
			for i in range(1, n):
				var s := float(i) / n
				# (arched a little, so it clears the karts in between)
				pts.append(a.lerp(at, s) + Vector3.UP * sin(s * PI) * l * 0.06 + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * wild)
			pts.append(at)
			ChainLightning._streak(_im, pts, 0.42 if strand == 0 else 0.16, fade)
		_im.surface_end()


## Little arcs snapping over a zapped kart until it shakes it off.
class Sparks extends MeshInstance3D:
	var kart: Kart
	var _t := 0.0
	var _jag := 0.0
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		mesh = _im
		material_override = ChainLightning._glow_mat()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(delta: float) -> void:
		_t += delta
		if _t > ChainLightning.ZAP_TIME or not is_instance_valid(kart) or kart.carried or kart.rescue_time > 0.0:
			queue_free()
			return
		global_position = kart.global_position
		_jag -= delta
		if _jag > 0.0:
			return
		_jag = 0.07
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 4:
			var a := randf() * TAU
			var p := Vector3(cos(a) * 0.9, randf_range(0.2, 1.2), sin(a) * 1.1)
			var pts := PackedVector3Array([p])
			for s in 4:
				p += Vector3(randf_range(-0.35, 0.35), randf_range(-0.1, 0.4), randf_range(-0.35, 0.35))
				pts.append(p)
			ChainLightning._streak(_im, pts, 0.13, clampf((ChainLightning.ZAP_TIME - _t) * 3.0, 0.0, 1.0))
		_im.surface_end()
