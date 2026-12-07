class_name PondHockey
extends Node3D
## The pond hockey game on Mount Bingit's frozen lake: three Bingits a side
## chasing a puck and shooting at the goals, playing their cards the way they
## look in Bingit Hockey:
##   Combat Roll - a split-second burst of speed, the skater spinning like a
##                 wheel as they go.
##   Schedule I  - a green cloud spreading out round the skater that puts the
##                 other team to sleep for a few seconds (Z's floating up).
## Positions are local metres on the ice (x along the rink, z across), with
## this node at the rink's centre.

const SPEED := 5.5
const ACCEL := 12.0
const ROLL_SPEED := 18.0
const ROLL_TIME := 0.35
## Spin while rolling (rad/s), as in Bingit Hockey.
const ROLL_SPIN := 40.0
const SLEEP := 3.0
const CLOUD_R := 5.5
const CLOUD_TIME := 0.7
const SKATER_H := 1.7
const Z_COLOR := Color(0.75, 0.82, 1.0)
const CLOUD_GREEN := Color(0.6, 1.0, 0.5, 0.9)
const CLOUD_PURPLE := Color(0.7, 0.4, 0.9, 0.0)

var half := Vector2(22, 11)
## The goal mouths' x (team 0 shoots at +goal_x, team 1 at -goal_x).
var goal_x := 19.0
var _skaters: Array[Dictionary] = []
var _puck: MeshInstance3D
var _puck_pos := Vector2.ZERO
var _puck_vel := Vector2.ZERO
var _reset := 0.0
var _clouds: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


## `cards`: per skater, "" / "roll" / "sleep". Skaters 0-2 are team 0.
func setup(rink_half: Vector2, goal: float, textures: Array[Texture2D], seed_value: int) -> void:
	half = rink_half
	goal_x = goal
	_rng.seed = seed_value
	var cards := ["roll", "sleep", "", "sleep", "roll", ""]
	for n in 6:
		var team := 0 if n < 3 else 1
		var tex := textures[_rng.randi() % textures.size()]
		var s := Sprite3D.new()
		s.texture = tex
		s.pixel_size = SKATER_H / float(tex.get_height())
		s.billboard = BaseMaterial3D.BILLBOARD_DISABLED   # (turned to the camera by hand, so it can spin)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = false
		s.double_sided = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(s)
		var side := -1.0 if team == 0 else 1.0
		var home := Vector2(side * (4.0 + (n % 3) * 4.0), ((n % 3) - 1) * 4.5)
		_skaters.append({"spr": s, "pos": home, "vel": Vector2.ZERO, "team": team, "home": home,
			"card": cards[n], "cd": _rng.randf_range(2.0, 7.0), "roll": 0.0, "roll_dir": Vector2.ZERO,
			"spin": 0.0, "sleep": 0.0, "zs": 0.0, "shot": 0.0})
	_puck = MeshInstance3D.new()
	_puck.mesh = Toon.tube(0.2, 0.2, 0.08, 16)
	_puck.material_override = Toon.mat(Color("1c1c22"), 1.5)
	add_child(_puck)


func _physics_process(delta: float) -> void:
	_puck_step(delta)
	for team in 2:
		var chaser := _chaser(team)
		for s: Dictionary in _skaters:
			if s.team == team:
				_skater_step(s, s == chaser, delta)
	for c: Dictionary in _clouds.duplicate():
		_cloud_step(c, delta)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for s: Dictionary in _skaters:
		var spr: Sprite3D = s.spr
		var p: Vector2 = s.pos
		spr.position = Vector3(p.x, SKATER_H * 0.5, p.y)
		var to_cam := cam.global_position - spr.global_position
		to_cam.y = 0.0
		if to_cam.length() < 0.01:
			continue
		# Face the camera (a sprite shows its +Z side), then spin in that plane.
		var b := Basis.looking_at(-to_cam.normalized(), Vector3.UP)
		spr.global_basis = b * Basis(Vector3.BACK, float(s.spin))
		var v: Vector2 = s.vel
		if v.length() > 0.5:
			spr.flip_h = (global_basis * Vector3(v.x, 0, v.y)).dot(cam.global_basis.x) < 0.0
	_puck.position = Vector3(_puck_pos.x, 0.05, _puck_pos.y)


## Whoever on `team` is nearest the puck and awake goes for it.
func _chaser(team: int) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for s: Dictionary in _skaters:
		if s.team != team or float(s.sleep) > 0.0:
			continue
		var d := (s.pos as Vector2).distance_to(_puck_pos)
		if d < bd:
			bd = d
			best = s
	return best


func _skater_step(s: Dictionary, chase: bool, delta: float) -> void:
	var pos: Vector2 = s.pos
	var vel: Vector2 = s.vel
	s.shot = maxf(float(s.shot) - delta, 0.0)
	# Asleep: slide to a stop, Z's rising.
	if float(s.sleep) > 0.0:
		s.sleep = float(s.sleep) - delta
		vel = vel.move_toward(Vector2.ZERO, 6.0 * delta)
		s.zs = float(s.zs) - delta
		if float(s.zs) <= 0.0 and float(s.sleep) > 0.3:
			s.zs = 1.0
			for k in 3:
				get_tree().create_timer(k * 0.18, false).timeout.connect(_float_z.bind(s.spr, k))
	elif float(s.roll) > 0.0:
		# Mid Combat Roll: straight line, flat out, spinning.
		s.roll = float(s.roll) - delta
		vel = (s.roll_dir as Vector2) * ROLL_SPEED
		s.spin = float(s.spin) + ROLL_SPIN * delta
		if float(s.roll) <= 0.0:
			s.spin = 0.0
			vel = (s.roll_dir as Vector2) * SPEED
	else:
		var target: Vector2 = _puck_pos if chase else (s.home as Vector2) + _puck_pos * 0.45
		var to := target - pos
		var want := to.normalized() * SPEED * clampf(to.length() / 2.0, 0.0, 1.0)
		vel = vel.move_toward(want, ACCEL * delta)
		# Cards.
		s.cd = float(s.cd) - delta
		if float(s.cd) <= 0.0:
			if s.card == "roll" and chase and to.length() > 4.0:
				s.roll = ROLL_TIME
				s.roll_dir = to.normalized()
				s.cd = _rng.randf_range(4.0, 8.0)
			elif s.card == "sleep" and _foe_near(s, CLOUD_R * 0.8):
				_clouds.append(_cloud(s))
				s.cd = _rng.randf_range(8.0, 13.0)
		# Shoot when on the puck.
		if chase and pos.distance_to(_puck_pos) < 0.9 and float(s.shot) <= 0.0 and _reset <= 0.0:
			var aim := Vector2((goal_x if s.team == 0 else -goal_x), _rng.randf_range(-2.5, 2.5)) - _puck_pos
			_puck_vel = aim.normalized().rotated(_rng.randf_range(-0.25, 0.25)) * _rng.randf_range(9.0, 14.0)
			s.shot = 0.8
	pos += vel * delta
	pos.x = clampf(pos.x, -half.x + 0.8, half.x - 0.8)
	pos.y = clampf(pos.y, -half.y + 0.8, half.y - 0.8)
	s.pos = pos
	s.vel = vel


func _foe_near(s: Dictionary, r: float) -> bool:
	for o: Dictionary in _skaters:
		if o.team != s.team and float(o.sleep) <= 0.0 and (o.pos as Vector2).distance_to(s.pos) < r:
			return true
	return false


func _puck_step(delta: float) -> void:
	if _reset > 0.0:
		_reset -= delta
		if _reset <= 0.0:
			_puck_pos = Vector2.ZERO
			_puck_vel = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		return
	_puck_pos += _puck_vel * delta
	_puck_vel *= 1.0 - 0.5 * delta
	# Into a goal?
	if absf(_puck_pos.x) > goal_x and absf(_puck_pos.y) < 0.9:
		_puck_vel = Vector2.ZERO
		_reset = 1.5
		return
	if absf(_puck_pos.x) > half.x - 0.3:
		_puck_pos.x = signf(_puck_pos.x) * (half.x - 0.3)
		_puck_vel.x = -_puck_vel.x * 0.8
	if absf(_puck_pos.y) > half.y - 0.3:
		_puck_pos.y = signf(_puck_pos.y) * (half.y - 0.3)
		_puck_vel.y = -_puck_vel.y * 0.8


# --- Schedule I ------------------------------------------------------------------------

func _cloud(s: Dictionary) -> Dictionary:
	var at: Vector2 = s.pos
	var root := Node3D.new()
	root.position = Vector3(at.x, 0.05, at.y)
	add_child(root)
	# The spreading ring.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.55, 0.9, 0.45, 0.85)
	ring.material_override = rm
	root.add_child(ring)
	# The cloud itself: puffs bursting out, green fading to purple.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 60
	p.lifetime = 1.4
	p.direction = Vector3(1, 0.25, 0)
	p.spread = 180.0
	p.flatness = 0.7
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = CLOUD_R / CLOUD_TIME
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	var grad := Gradient.new()
	grad.set_color(0, CLOUD_GREEN)
	grad.set_color(1, CLOUD_PURPLE)
	grad.add_point(0.6, Color(0.55, 0.95, 0.45, 0.75))
	p.color_ramp = grad
	var q := SphereMesh.new()
	q.radius = 0.5
	q.height = 1.0
	q.radial_segments = 8
	q.rings = 4
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	q.material = pm
	p.mesh = q
	p.position = Vector3(0, 0.6, 0)
	root.add_child(p)
	p.emitting = true
	return {"root": root, "ring": ring, "mat": rm, "at": at, "t": 0.0, "team": s.team, "hit": [s]}


func _cloud_step(c: Dictionary, delta: float) -> void:
	c.t = float(c.t) + delta
	var f := minf(float(c.t) / CLOUD_TIME, 1.0)
	var reach := CLOUD_R * f
	var ring: MeshInstance3D = c.ring
	ring.scale = Vector3.ONE * maxf(reach, 0.05)
	var rm: StandardMaterial3D = c.mat
	rm.albedo_color.a = 0.85 * (1.0 - f)
	for o: Dictionary in _skaters:
		if o.team == c.team or o in c.hit:
			continue
		if (o.pos as Vector2).distance_to(c.at) <= reach + 0.4:
			(c.hit as Array).append(o)
			o.sleep = SLEEP
			o.roll = 0.0
			o.spin = 0.0
			o.zs = 0.0
	if float(c.t) > 1.6:
		(c.root as Node3D).queue_free()
		_clouds.erase(c)


## One Z of a wave (small, medium, big), drifting up and to the side, fading.
func _float_z(spr: Sprite3D, index: int) -> void:
	if not is_inside_tree():
		return
	var z := Label3D.new()
	z.text = "Z"
	z.font = UIStyle.FONT
	z.font_size = [64, 84, 108][index]
	z.pixel_size = 0.011
	z.modulate = Z_COLOR
	z.outline_size = 0
	z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	z.no_depth_test = false
	add_child(z)
	z.position = spr.position + Vector3(0.35 + index * 0.1, SKATER_H * 0.5 + 0.2, 0)
	var tw := z.create_tween().set_parallel()
	tw.tween_property(z, "position", z.position + Vector3(0.5 + index * 0.1, 1.2, 0), 1.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(z, "modulate:a", 0.0, 1.3).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(z.queue_free)
