extends Node3D
## Main Street's road works jump and the things you knock about.
##
## The jump (the napkin's green arc): the street's dug up; a row of Arena
## Cards' glowing green jump pads at the edge of the pit flings anyone who
## drives over the edge up and across (Kart.launch: floaty, boosted). Fall
## short and you're rescued onto the far side.
##
## Cones and trash cans along the church straight's gutters: drive into one and
## it goes flying (a little slower for you), and it's back a few seconds later.

const LAUNCH_UP := 12.0
const LAUNCH_FLOAT := 2.0
const PAD_GREEN := Color(0.2, 1.0, 0.6)

var track: StreetTrack
var race: Node
var _knock: Array[Dictionary] = []
var _cool := {}
var _t := 0.0
var _pads: Array[MeshInstance3D] = []
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: StreetTrack) -> void:
	track = t
	_jump_pads()
	# Cones in pairs along the church straight's gutters; trash cans by the depot.
	var rng := RandomNumberGenerator.new()
	rng.seed = 334
	for x: float in [262.0, 240.0, 214.0, 160.0, 138.0]:
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.75:
				_add_knock("cone", t.off_near(x + rng.randf_range(-3, 3), 334), s * rng.randf_range(6.6, 7.6))
	for p: Vector3 in [Vector3(306, 0, 300), Vector3(306, 0, 270), Vector3(188, 0, 250), Vector3(97, 0, 300)]:
		_add_knock("can", t.off_near(p.x, p.z), (1.0 if int(p.z) % 20 == 0 else -1.0) * 7.4)


## A row of glowing pads across the road where it ends at the pit, and chevrons.
func _jump_pads() -> void:
	var off := track.gap_from - 4.0
	var root := Node3D.new()
	root.name = "JumpPads"
	var t := track.global_transform.affine_inverse() * track.transform_at(off)
	t.origin.y = 0.04
	root.transform = t
	add_child(root)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = PAD_GREEN
	glow.emission_enabled = true
	glow.emission = PAD_GREEN
	glow.emission_energy_multiplier = 2.0
	var rim := Toon.mat(Color("2b3036"), 2.5, 0.3)
	for x: float in [-6.0, 0.0, 6.0]:
		Toon.add(root, Toon.tube(2.5, 2.6, 0.12, 28), rim, Transform3D(Basis(), Vector3(x, 0.04, 0)))
		_pads.append(Toon.add(root, Toon.tube(2.15, 2.15, 0.1, 28), glow, Transform3D(Basis(), Vector3(x, 0.09, 0))))
	var chev := StandardMaterial3D.new()
	chev.albedo_color = PAD_GREEN
	chev.emission_enabled = true
	chev.emission = PAD_GREEN
	chev.emission_energy_multiplier = 1.2
	for k in 3:
		for s: float in [-1.0, 1.0]:
			Toon.add(root, Toon.box(Vector3(3.2, 0.03, 0.45)), chev,
				Transform3D(Basis(Vector3.UP, -s * 0.55), Vector3((k - 1) * 6.0 + s * 0.8, 0.06, 4.0)))


func _add_knock(kind: String, off: float, lane: float) -> void:
	var node := Node3D.new()
	node.name = kind.capitalize()
	var tf := track.global_transform.affine_inverse() * track.transform_at(off, lane)
	tf.origin.y = 0.03
	node.transform = tf
	add_child(node)
	if kind == "cone":
		var orange := Toon.mat(Color("ff6a1a"), 2.0)
		var white := Toon.mat(Color("f2f2ee"), 2.0)
		Toon.add(node, Toon.box(Vector3(0.75, 0.08, 0.75)), orange, Transform3D(Basis(), Vector3(0, 0.04, 0)))
		Toon.add(node, Toon.tube(0.06, 0.3, 0.9, 12), orange, Transform3D(Basis(), Vector3(0, 0.5, 0)))
		Toon.add(node, Toon.tube(0.15, 0.2, 0.18, 12), white, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	else:
		var metal := Toon.mat(Color("7d858c"), 2.0, 0.4)
		Toon.add(node, Toon.tube(0.42, 0.38, 1.0, 14), metal, Transform3D(Basis(), Vector3(0, 0.5, 0)))
		Toon.add(node, Toon.tube(0.46, 0.46, 0.1, 14), metal, Transform3D(Basis(), Vector3(0, 1.05, 0)))
	_knock.append({"node": node, "home": node.transform, "kind": kind, "fly": -1.0, "v": Vector3.ZERO, "spin": Vector3.ZERO, "back": 0.0})


func _physics_process(delta: float) -> void:
	_t += delta
	_fly(delta)
	if race == null:
		return
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
		if float(_cool[key]) <= 0.0:
			_cool.erase(key)
	var info: Dictionary = race.get("info")
	for k: Kart in race.get("karts"):
		if k.remote or k.process_mode == Node.PROCESS_MODE_DISABLED or k.rescue_time > 0.0 or k.carried or not info.has(k):
			continue
		var lp := to_local(k.global_position)
		var off: float = info[k].offset
		# The pit's edge: launched if you're on the ground on the road.
		var road := track.point_at(track.gap_from - 1.0)
		var fwd := (track.point_at(track.gap_from) - road).normalized()
		var along := (lp - road).dot(fwd)
		var lat := absf((lp - road).dot(fwd.cross(Vector3.UP)))
		if along > -2.5 and along < 1.0 and lat < track.road_width * 0.5 + 0.5 and lp.y > -0.5 and lp.y < 1.5 and not _cool.has([k, "jump"]):
			_cool[[k, "jump"]] = 2.5
			k.launch(LAUNCH_UP, LAUNCH_FLOAT)
			Sfx.at(k, "boost", -4.0)
			if _log:
				print("STREETJUMP %s v=%.1f off=%.0f" % [k.name, k.speed, off])
		# Cones and cans.
		for c in _knock:
			if float(c.fly) >= 0.0 or float(c.back) > 0.0:
				continue
			var n: Node3D = c.node
			if Vector2(lp.x - n.position.x, lp.z - n.position.z).length() < (1.2 if c.kind == "cone" else 1.4) and absf(lp.y - n.position.y) < 1.5:
				var kf := -k.global_basis.z
				var kv := global_transform.basis.inverse() * kf
				c.fly = 0.0
				c.v = Vector3(kv.x, 0, kv.z).normalized() * maxf(k.speed, 8.0) * 0.8 + Vector3.UP * 7.0
				c.spin = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
				k.speed *= 0.93 if c.kind == "cone" else 0.85
				Sfx.at(k, "kart_hit", -8.0, 1.4)


func _fly(delta: float) -> void:
	for c in _knock:
		var n: Node3D = c.node
		if float(c.fly) >= 0.0:
			c.fly = float(c.fly) + delta
			c.v = (c.v as Vector3) + Vector3.DOWN * 22.0 * delta
			n.position += (c.v as Vector3) * delta
			n.rotation += (c.spin as Vector3) * delta
			if float(c.fly) > 1.4:
				n.visible = false
				c.fly = -1.0
				c.back = 7.0
		elif float(c.back) > 0.0:
			c.back = float(c.back) - delta
			if float(c.back) <= 0.0:
				n.transform = c.home
				n.scale = Vector3.ONE * 0.01
				n.visible = true
		if n.visible and n.scale.x < 1.0 and float(c.fly) < 0.0:
			n.scale = Vector3.ONE * minf(n.scale.x + delta * 3.0, 1.0)
