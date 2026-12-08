extends Node3D
## G-Kart Circuit's gimmicks, one or two per land, all drive-over (nothing
## solid on the road: the CPUs can't dodge solid things):
##   ice      Bingit's ice keeps you sliding the way you were going
##   lasers   Echo's gallery: laser gates across half the road, switching
##            sides; touch a lit beam and you skid
##   speakers Hop's stage speakers thump on the beat (pushing you off the
##            stage side), and light-up pads pop you up on the beat
##   mushroom Seedling's mushroom caps bounce you high
##   bumps    Share's street has speed bumps (a little hop)
##   buzzers  Tingot's studio: drive over a giant buzzer for a boost
##   pads     Celebration Boulevard's boost pads

const BPM := 120.0
## Laser gates (map x on the gallery, y 410), their phase (s), the cycle.
const LASERS := [[250.0, 0.0], [190.0, 1.1], [130.0, 2.2]]
const LASER_CYCLE := 3.4
const SPEAKERS := [Vector2(105, 64), Vector2(150, 64), Vector2(195, 64), Vector2(240, 70)]
const SPEAKER_R := 10.0
const BEAT_PADS := [[Vector2(205, 85), 0.0], [Vector2(290, 85), 3.5], [Vector2(215, 153), -3.5]]
const MUSHROOMS := [[Vector2(548, 228), -4.0], [Vector2(668, 128), 4.0], [Vector2(659, 186), -3.5]]
const BUMPS := [820.0, 868.0]
const BUZZERS := [[Vector2(905, 440), -4.0], [Vector2(905, 440), 4.0], [Vector2(830, 560), -4.0], [Vector2(830, 560), 4.0]]

var race: Node
var track: GkcTrack
var _t := 0.0
var _ice_v := {}
var _cool := {}
var _lasers: Array = []     # {off, phase, beams: [Node3D left, Node3D right]}
var _speakers: Array = []   # {pos (local Vector2), node}
var _pads: Array = []       # {off, lane, node, mat, set}
var _shrooms: Array = []    # {off, lane, node}
var _bumps: Array = []      # offsets
var _buzzers: Array = []    # {off, lane, cap}
var _beat_n := -1
var _mats := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: GkcTrack) -> void:
	track = t
	for l: Array in LASERS:
		_laser(t.off_near(float(l[0]), 410.0), float(l[1]))
	for p: Vector2 in SPEAKERS:
		var q := GkcTrack.m(p.x, p.y)
		var n := Node3D.new()
		n.position = Vector3(q.x, 0.0, q.y)
		add_child(n)
		Toon.add(n, Toon.box(Vector3(4.5, 5.0, 3.5)), _mat(Color("1a1a22")), Transform3D(Basis(), Vector3(0, 2.5, 0)))
		for j in 2:
			Toon.add(n, Toon.tube(1.1, 1.1, 0.2, 20), _mat(Color("4a4a5a")), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.4 + j * 2.3, 1.8)))
		Toon.add(n, Toon.box(Vector3(4.6, 0.3, 3.6)), _mat(Color("ff5aa8")), Transform3D(Basis(), Vector3(0, 5.1, 0)))
		_speakers.append({"pos": q, "node": n})
	for b: Array in BEAT_PADS:
		var bp: Vector2 = b[0]
		_beat_pad(t.off_near(bp.x, bp.y), float(b[1]), _pads.size() % 2)
	for s: Array in MUSHROOMS:
		var sp: Vector2 = s[0]
		_mushroom(t.off_near(sp.x, sp.y), float(s[1]))
	for x: float in BUMPS:
		_bump(t.off_near(x, 38.0))
	for z: Array in BUZZERS:
		var zp: Vector2 = z[0]
		_buzzer(t.off_near(zp.x, zp.y), float(z[1]))
	# Celebration Boulevard's boost pads.
	var span := t.zone_span("blvd")
	if span != Vector2.ZERO:
		for p: Array in [[110.0, -3.5], [110.0, 3.5], [250.0, 0.0], [330.0, -4.0], [330.0, 4.0]]:
			t.add_boost_pad(span.x + float(p[0]), float(p[1]))
	var plaza := t.zone_span("plaza")
	if plaza != Vector2.ZERO:
		t.add_boost_pad(plaza.x + 55.0, 0.0)


func _mat(c: Color, emission := 0.0) -> Material:
	var key := "%s|%.1f" % [c.to_html(), emission]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, 2.0, 0.0, emission)
	return _mats[key]


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


## A node on the road at `off`, `lane` metres right, facing along it.
func _on_road(off: float, lane: float) -> Node3D:
	var n := Node3D.new()
	var xf := track.global_transform.affine_inverse() * track.transform_at(off, lane)
	n.transform = xf
	n.position.y = track.point_at(off, lane).y + 0.05
	add_child(n)
	return n


func _laser(off: float, phase: float) -> void:
	var n := _on_road(off, 0.0)
	var half := track.road_width * 0.5
	var lat := GkcTrack.wall_lat("museum")
	# Emitter posts at the hall walls and in the middle of the road's edge.
	for x: float in [-half - 0.6, half + 0.6]:
		Toon.add(n, Toon.box(Vector3(0.5, 1.6, 0.5)), _mat(Color("3a3f5a")), Transform3D(Basis(), Vector3(x, 0.8, 0)))
		Toon.add(n, Toon.ball(0.22), _glow(Color("ff2a2a"), 2.0), Transform3D(Basis(), Vector3(x, 1.5, 0)))
	Toon.add(n, Toon.box(Vector3(0.3, 0.3, 0.3)), _mat(Color("3a3f5a")), Transform3D(Basis(), Vector3(0, 1.45, 0)))
	var beams: Array = []
	for s: float in [-1.0, 1.0]:
		var b := Node3D.new()
		n.add_child(b)
		for y: float in [0.45, 0.95]:
			var mi := Toon.add(b, Toon.box(Vector3(half, 0.09, 0.09)), _glow(Color("ff2a2a"), 3.0), Transform3D(Basis(), Vector3(s * half * 0.5, y, 0)))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		beams.append(b)
	_lasers.append({"off": off, "phase": phase, "beams": beams, "lat": lat})


## Which half of a laser gate is lit now: -1 left, 1 right, 0 none; and
## whether it's flickering (about to light).
func _laser_state(phase: float) -> Vector2:
	var u := fposmod(_t + phase, LASER_CYCLE)
	var h := LASER_CYCLE * 0.5
	var side := -1.0 if u < h else 1.0
	var v := u if u < h else u - h
	if v < 0.35:
		return Vector2(side, 1.0)   # (warning flicker)
	if v > h - 0.25:
		return Vector2(0.0, 0.0)
	return Vector2(side, 0.0)


func _beat_pad(off: float, lane: float, set_n: int) -> void:
	var n := _on_road(off, lane)
	var mat := _glow(Color("ff5aa8"), 0.2)
	Toon.add(n, Toon.box(Vector3(4.2, 0.08, 4.2)), _mat(Color("2a1f3a")), Transform3D())
	var top := Toon.add(n, Toon.box(Vector3(3.6, 0.1, 3.6)), mat, Transform3D(Basis(), Vector3(0, 0.05, 0)))
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pads.append({"off": off, "lane": lane, "mat": mat, "set": set_n, "lit": false})


func _mushroom(off: float, lane: float) -> void:
	var n := _on_road(off, lane)
	var cap := Node3D.new()
	n.add_child(cap)
	Toon.add(cap, Toon.ball(1.0), _mat(Color("e8423a")), Transform3D(Basis().scaled(Vector3(2.4, 0.45, 2.4)), Vector3(0, 0.0, 0)))
	for k in 6:
		var a := TAU * k / 6.0
		Toon.add(cap, Toon.ball(0.3), _mat(Color.WHITE), Transform3D(Basis().scaled(Vector3(1.0, 0.4, 1.0)), Vector3(cos(a) * 1.3, 0.34, sin(a) * 1.3)))
	_shrooms.append({"off": off, "lane": lane, "node": cap, "squash": 0.0})


func _bump(off: float) -> void:
	var n := _on_road(off, 0.0)
	for k in 8:
		var col := Color("ffd23a") if k % 2 == 0 else Color("1c1c22")
		var x := -track.road_width * 0.5 + track.road_width * (k + 0.5) / 8.0
		Toon.add(n, Toon.capsule(0.35, track.road_width / 8.0), _mat(col), Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 1.4)), Vector3(x, 0.0, 0)))
	_bumps.append(off)


func _buzzer(off: float, lane: float) -> void:
	var n := _on_road(off, lane)
	Toon.add(n, Toon.tube(1.6, 1.7, 0.12, 24), _mat(Color("ffd23a")), Transform3D(Basis(), Vector3(0, 0.06, 0)))
	var cap := Toon.add(n, Toon.ball(1.2), _mat(Color("e0281e"), 0.3), Transform3D(Basis().scaled(Vector3(1.0, 0.35, 1.0)), Vector3(0, 0.12, 0)))
	_buzzers.append({"off": off, "lane": lane, "cap": cap, "press": 0.0})


func _physics_process(delta: float) -> void:
	_t += delta
	var beat := _t * BPM / 60.0
	var bn := floori(beat)
	var on_beat := bn != _beat_n
	_beat_n = bn
	var frac := beat - bn
	_animate(delta, frac, bn)
	if race == null:
		return
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	var info: Dictionary = race.get("info")
	for k: Kart in race.get("karts"):
		if k.remote or k.rescue_time > 0.0:
			_ice_v.erase(k)
			continue
		var off: float = info[k].offset if info.has(k) else -1.0
		if off < 0.0:
			continue
		var lp := track.to_local(k.global_position)
		var zone := track.zone_at(off)
		var grounded := not k.airborne
		# Ice: you keep sliding the way you were going.
		if zone == "ice" and grounded:
			var want := k.velocity - k.push
			want.y = 0.0
			var v: Vector3 = _ice_v.get(k, want)
			if k.wall_frames > 0:
				v = want
			v = v.move_toward(want, 7.0 * delta)
			_ice_v[k] = v
			var slide := v - want
			k.push = Vector3(slide.x, k.push.y, slide.z)
		else:
			_ice_v.erase(k)
		if zone == "museum":
			for l: Dictionary in _lasers:
				var d := _along(off, float(l["off"]))
				if absf(d) > 1.3 or not grounded:
					continue
				var st := _laser_state(float(l["phase"]))
				if st.x == 0.0 or st.y > 0.0:
					continue
				var lat := _lateral(lp, float(l["off"]))
				if signf(lat) == st.x and _ready_for(k, "L%d" % int(float(l["off"])), 1.5):
					k.skid(0.5)
					if _log:
						print("LASER %s" % k.name)
		elif zone == "concert":
			if on_beat:
				for s: Dictionary in _speakers:
					var q: Vector2 = s["pos"]
					var dv := Vector2(lp.x, lp.z) - q
					if dv.length() < SPEAKER_R and grounded:
						var dir := dv.normalized()
						var push := track.global_transform.basis * Vector3(dir.x, 0.0, dir.y) * 9.0
						k.push += push
			for p: Dictionary in _pads:
				if not bool(p["lit"]):
					continue
				if absf(_along(off, float(p["off"]))) < 2.2 and absf(_lateral(lp, float(p["off"])) - float(p["lane"])) < 2.3 and grounded:
					if _ready_for(k, "P%d_%d" % [int(float(p["off"])), int(float(p["lane"]))], 0.8):
						k.launch(3.5, 0.35)
		elif zone == "garden":
			for s: Dictionary in _shrooms:
				if absf(_along(off, float(s["off"]))) < 2.3 and absf(_lateral(lp, float(s["off"])) - float(s["lane"])) < 2.4 and grounded:
					if _ready_for(k, "S%d" % int(float(s["off"])), 1.0):
						k.launch(6.0, 0.7)
						s["squash"] = 1.0
						if _log:
							print("SHROOM %s" % k.name)
		elif zone == "street":
			for b: float in _bumps:
				if absf(_along(off, b)) < 0.8 and grounded and k.speed > 8.0:
					if _ready_for(k, "bump%d" % int(b), 0.6):
						k.launch(2.2, 0.05)
		elif zone == "studio":
			for z: Dictionary in _buzzers:
				if absf(_along(off, float(z["off"]))) < 2.0 and absf(_lateral(lp, float(z["off"])) - float(z["lane"])) < 2.0:
					if _ready_for(k, "Z%d_%d" % [int(float(z["off"])), int(float(z["lane"]))], 1.0):
						k.give_boost(1.3)
						z["press"] = 1.0


func _animate(delta: float, frac: float, bn: int) -> void:
	for l: Dictionary in _lasers:
		var st := _laser_state(float(l["phase"]))
		var beams: Array = l["beams"]
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var on := st.x == side
			var flick := st.y > 0.0 and fmod(_t * 14.0, 1.0) < 0.5
			(beams[i] as Node3D).visible = on and (st.y == 0.0 or flick)
	var pulse := 1.0 - smoothstep(0.0, 0.3, frac)
	for s: Dictionary in _speakers:
		(s["node"] as Node3D).scale = Vector3.ONE * (1.0 + pulse * 0.08)
	for p: Dictionary in _pads:
		var lit := (bn % 2) == int(p["set"])
		p["lit"] = lit and frac < 0.6
		var m: StandardMaterial3D = p["mat"]
		m.emission_energy_multiplier = 3.0 * pulse if lit else 0.15
	for s: Dictionary in _shrooms:
		s["squash"] = maxf(float(s["squash"]) - delta * 3.0, 0.0)
		var q := float(s["squash"])
		(s["node"] as Node3D).scale = Vector3(1.0 + q * 0.3, 1.0 - q * 0.5, 1.0 + q * 0.3)
	for z: Dictionary in _buzzers:
		z["press"] = maxf(float(z["press"]) - delta * 2.5, 0.0)
		var cap: Node3D = z["cap"]
		cap.position.y = 0.12 - float(z["press"]) * 0.25


## Metres from `at` to `off` along the track (wrapped).
func _along(off: float, at: float) -> float:
	var len := track.length()
	return fposmod(off - at + len * 0.5, len) - len * 0.5


## Metres right of the centre line at offset `at`.
func _lateral(lp: Vector3, at: float) -> float:
	var p := track.point_at(at)
	var q := track.point_at(at + 1.0)
	var fwd := Vector3(q.x - p.x, 0.0, q.z - p.z).normalized()
	var right := fwd.cross(Vector3.UP)
	return (lp - p).dot(right)


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
