class_name SeedlingHazards
extends Node3D
## A handful of Project Seedling's monsters wandering across the rocket
## track, each kept inside its home biome's stretch of road (they never leave
## it): Bounceling in the meadow, Shellbug on the forest floor, Ramhorn in
## the rocky highlands, Scuttlesting in the desert, Icebrute in the snow and
## Slugtrail in the giant garden (who leaves slime that makes you skid).
## Bump into one and it spins you out. Art: the game's own sprite frames.

## [name, biome, pixel size (the game's), metres along the biome to stand at, speed m/s]
const CAST := [
	["bounceling", "meadow", 0.0075, 0.55, 3.0],
	["shellbug", "forest", 0.0085, 0.45, 2.2],
	["ramhorn", "rocky", 0.0098, 0.35, 3.4],
	["scuttlesting", "desert", 0.0096, 0.55, 3.0],
	["icebrute", "snow", 0.0125, 0.5, 1.8],
	["slugtrail", "garden", 0.0105, 0.5, 1.2],
]
## Sprites are this much bigger than in the game (karts are big).
const SCALE := 1.8
const HIT_SPIN := 0.9
const SLIME_SKID := 0.7

var race: Node
var track: SeedlingTrack
var _mobs: Array[Dictionary] = []
var _slime: Array[Dictionary] = []   # {pos, life, node}
var _cooldown := {}                  # Kart -> seconds until it can be hit again
var _slime_mesh: Mesh
var _slime_mat: StandardMaterial3D


func build(t: SeedlingTrack) -> void:
	track = t
	for c: Array in CAST:
		var span := track.zone_span(str(c[1]))
		if span == Vector2.ZERO:
			continue
		_spawn(str(c[0]), str(c[1]), float(c[2]), span, float(c[3]), float(c[4]))
	_slime_mesh = Toon.tube(1.0, 1.0, 0.04, 16)
	_slime_mat = StandardMaterial3D.new()
	_slime_mat.albedo_color = Color(0.72, 0.9, 0.45, 0.8)
	_slime_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slime_mat.metallic_specular = 0.8
	_slime_mat.roughness = 0.1


func _spawn(id: String, biome: String, px: float, span: Vector2, at: float, speed: float) -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var dir := "res://tracks/seedling/enemies/%s/" % id
	for anim: Array in [["idle", ["idle"], 2.0], ["walk", ["walk_1", "walk_2"], 6.0], ["bite", ["bite"], 1.0]]:
		frames.add_animation(anim[0])
		frames.set_animation_speed(anim[0], anim[2])
		for f: String in anim[1]:
			frames.add_frame(anim[0], load(dir + f + ".svg"))
	var spr := AnimatedSprite3D.new()
	spr.name = id.capitalize()
	spr.sprite_frames = frames
	spr.pixel_size = px * SCALE
	spr.offset = Vector2(0, 116)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.double_sided = true
	spr.shaded = false
	spr.play("walk")
	add_child(spr)
	var shadow := MeshInstance3D.new()
	var disc := Toon.tube(1.0, 1.0, 0.02, 20)
	shadow.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.28)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	var size := 256.0 * px * SCALE
	shadow.scale = Vector3(size * 0.35, 1, size * 0.22)
	add_child(shadow)
	# Home spot: a fraction of the way through the biome, kept clear of its edges.
	var home := lerpf(span.x + 12.0, span.y - 12.0, at)
	_mobs.append({
		"id": id, "biome": biome, "spr": spr, "shadow": shadow, "home": home,
		"span": span, "speed": speed, "lane": 0.0, "along": 0.0, "dir": 1.0,
		"t": randf() * 10.0, "pause": 0.0, "bite": 0.0, "radius": size * 0.3 + 1.2,
		"slime_t": 0.0,
	})


func _physics_process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var half := track.road_width * 0.5 - 1.5
	for m in _mobs:
		var spr: AnimatedSprite3D = m.spr
		m.t += delta
		if m.bite > 0.0:
			m.bite -= delta
			if m.bite <= 0.0:
				spr.play("walk")
		elif m.pause > 0.0:
			m.pause -= delta
			if m.pause <= 0.0:
				spr.play("walk")
		else:
			# Pace across the road, wandering a little up and down it.
			m.lane += m.dir * m.speed * delta
			if absf(m.lane) > half:
				m.lane = clampf(m.lane, -half, half)
				m.dir = -m.dir
				m.pause = randf_range(0.6, 1.6)
				spr.play("idle")
			m.along = sin(m.t * 0.23) * 8.0
		# Never outside its biome.
		var off: float = clampf(m.home + m.along, m.span.x + 4.0, m.span.y - 4.0)
		var p := track.point_at(off, m.lane)
		var prev: Vector3 = spr.position
		spr.position = p
		(m.shadow as MeshInstance3D).position = p + Vector3.UP * 0.03
		# Face the way it walks (the frames face right).
		if cam and (p - prev).length() > 0.0005:
			var right := cam.global_transform.basis.x
			spr.flip_h = (p - prev).dot(right) < 0.0
		if m.id == "slugtrail" and m.pause <= 0.0 and m.bite <= 0.0:
			m.slime_t -= delta
			if m.slime_t <= 0.0:
				m.slime_t = 0.35
				_drop_slime(p)
	_tick_slime(delta)
	if race == null:
		return
	for k: Kart in _cooldown.keys():
		_cooldown[k] -= delta
		if _cooldown[k] <= 0.0:
			_cooldown.erase(k)
	for k: Kart in race.karts:
		if _cooldown.has(k) or k.airborne:
			continue
		var kp := to_local(k.global_position)
		for m in _mobs:
			var spr: AnimatedSprite3D = m.spr
			if Vector2(kp.x - spr.position.x, kp.z - spr.position.z).length() < float(m.radius):
				_cooldown[k] = 2.0
				m.bite = 0.8
				spr.play("bite")
				race.items.hit(k, HIT_SPIN)
				break
		if _cooldown.has(k):
			continue
		for s in _slime:
			if Vector2(kp.x - s.pos.x, kp.z - s.pos.z).length() < 1.6:
				_cooldown[k] = 1.5
				k.skid(SLIME_SKID)
				Sfx.at(k, "chips_slip", 0.0, 1.3, true)
				break


func _drop_slime(p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _slime_mesh
	mi.material_override = _slime_mat
	mi.position = p + Vector3.UP * 0.04
	mi.scale = Vector3(1.3, 1, 1.0)
	add_child(mi)
	_slime.append({"pos": p, "life": 7.0, "node": mi})


func _tick_slime(delta: float) -> void:
	for i in range(_slime.size() - 1, -1, -1):
		var s: Dictionary = _slime[i]
		s.life -= delta
		var n: MeshInstance3D = s.node
		if s.life < 1.0:
			n.scale = Vector3(1.3, 1, 1.0) * maxf(s.life, 0.05)
		if s.life <= 0.0:
			n.queue_free()
			_slime.remove_at(i)
