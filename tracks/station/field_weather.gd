class_name FieldWeather
extends Node3D
## The Field Report's weather: different every time you go through. Each
## race shuffles a forecast (one kind of weather per lap, no repeats), and
## each kart meets the weather of the lap it's on:
##   rain - the road goes dark and shiny, and puddles slow you as you splash through
##   snow - snow settles, and snowdrifts on the road slow you down
##   wind - leaves fly and gusts shove karts sideways
##   fog  - you can barely see the next bend
## What you see follows your own lap, fading in as you come out of the locker
## room and away as you go back into the station. A LIVE caption announces it.

const KINDS := ["rain", "snow", "wind", "fog"]
const TITLES := {"rain": "RAIN", "snow": "SNOW", "wind": "WINDY", "fog": "FOG", "clear": "SUNNY"}
const LINES := {"rain": "Puddles on the road!", "snow": "Watch out for snowdrifts!", "wind": "Strong gusts blowing across!", "fog": "Can't see a thing out here!", "clear": "Clear skies"}
## Puddle / snowdrift: radius (m), and the slow-down they give.
const HAZARD_R := 2.3
const PUDDLE_SLOW := Vector2(0.4, 0.72)    # seconds, top-speed multiplier
const DRIFT_SLOW := Vector2(0.55, 0.6)
## Wind: sideways shove (m/s^2 at full gust).
const GUST := 30.0

var track: StationTrack
var race: Node
## One kind per lap (index 0 = lap 1).
var forecast: Array[String] = []

var _start := 0.0     # report zone, offsets along the track
var _end := 0.0
var _shown := "clear"
var _blend := 0.0
var _puddles: Array[Node3D] = []
var _drifts: Array[Node3D] = []
var _hazard_at: Array[Vector3] = []
var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _leaves: GPUParticles3D
var _streaks: GPUParticles3D
var _snow_cover: MeshInstance3D
var _cover_mat: StandardMaterial3D
var _wind_dir := Vector3.RIGHT
var _t := 0.0
var _env: Environment
var _sun: DirectionalLight3D
var _base := {}
var _caption: Control
var _caption_t := 0.0
var _caption_title: Label
var _caption_line: Label
var _was_in := false
var _rng := RandomNumberGenerator.new()


func build(t: StationTrack) -> void:
	track = t
	_rng.randomize()
	for i in t.zone_starts.size():
		var z: Array = t.zone_starts[i]
		if z[1] == "report":
			_start = z[0]
			_end = (t.zone_starts[(i + 1) % t.zone_starts.size()] as Array)[0]
	var a := t.point_at(_start + 30.0)
	var b := t.point_at(_end - 60.0)
	_wind_dir = (b - a).normalized().cross(Vector3.UP)
	_build_hazards()
	_build_cover()
	_rain = _particles("Rain", 3200, 0.9, Vector3(0, -38, 0), Vector3(0, -24, 0), _streak_mesh(), Vector3(22, 1, 22))
	_snow = _particles("Snow", 2200, 6.0, Vector3(0.6, -1.6, 0), Vector3(0, -2.5, 0), _flake_mesh(), Vector3(26, 1, 26))
	(_snow.process_material as ParticleProcessMaterial).turbulence_enabled = true
	(_snow.process_material as ParticleProcessMaterial).turbulence_noise_strength = 1.4
	_leaves = _particles("Leaves", 800, 3.0, Vector3.ZERO, _wind_dir * 16.0 + Vector3.UP * 1.5, _leaf_mesh(), Vector3(26, 4, 26))
	var lp := _leaves.process_material as ParticleProcessMaterial
	lp.angular_velocity_min = -360.0
	lp.angular_velocity_max = 360.0
	lp.turbulence_enabled = true
	lp.turbulence_noise_strength = 3.0
	lp.particle_flag_rotate_y = true
	_streaks = _particles("WindStreaks", 160, 1.1, Vector3.ZERO, _wind_dir * 34.0, _streak_line(), Vector3(24, 3, 24))
	(_streaks.process_material as ParticleProcessMaterial).particle_flag_align_y = true
	_reroll()


## A fresh forecast (also called again for each new race).
func _reroll() -> void:
	var pool: Array[String] = []
	forecast.clear()
	for lap in 12:
		if pool.is_empty():
			pool.assign(KINDS)
			pool.shuffle()
			# Never the same twice in a row across the reshuffle.
			if not forecast.is_empty() and pool[0] == forecast[-1]:
				pool.reverse()
		forecast.append(pool.pop_front())
	# Debug: --weather=<kind> makes every lap that weather.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weather="):
			var w := a.trim_prefix("--weather=")
			for i in forecast.size():
				forecast[i] = w


func weather_for_lap(lap: int) -> String:
	return forecast[clampi(lap - 1, 0, forecast.size() - 1)]


# --- Building ----------------------------------------------------------------------

func _build_hazards() -> void:
	var length := _end - _start
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.35, 0.5, 0.75, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic_specular = 1.0
	water.roughness = 0.05
	var snow := Toon.mat(Color("f4f8ff"), 2.0, 0.2)
	for k in 9:
		var off := _start + length * (0.12 + 0.8 * k / 8.0)
		var lane := rng.randf_range(-4.5, 4.5)
		var p := track.point_at(off, lane)
		_hazard_at.append(p)
		var puddle := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = HAZARD_R
		pm.bottom_radius = HAZARD_R
		pm.height = 0.02
		puddle.mesh = pm
		puddle.material_override = water
		puddle.position = p + Vector3.UP * 0.05
		puddle.scale = Vector3(1.0, 1.0, rng.randf_range(0.6, 0.9))
		puddle.rotation.y = rng.randf() * TAU
		puddle.visible = false
		puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puddle)
		_puddles.append(puddle)
		var drift := Node3D.new()
		drift.position = p
		drift.visible = false
		add_child(drift)
		for j in 3:
			var lump := Toon.add(drift, Toon.ball(1.1 - j * 0.2, 8, 12), snow, Transform3D(Basis(), Vector3((j - 1) * 0.9, 0.0, rng.randf_range(-0.4, 0.4))))
			lump.scale = Vector3(1.0, 0.45, 0.8)
		_drifts.append(drift)


## A white sheet over the grass of the Field Report, for settled snow.
func _build_cover() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in track.samples_in(["report"]):
		lo = lo.min(Vector2(track.points[i].x, track.points[i].z))
		hi = hi.max(Vector2(track.points[i].x, track.points[i].z))
	lo -= Vector2(40, 30)
	hi += Vector2(40, 40)
	var pm := PlaneMesh.new()
	pm.size = hi - lo
	_cover_mat = StandardMaterial3D.new()
	_cover_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.0)
	_cover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cover_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_cover_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_snow_cover = MeshInstance3D.new()
	_snow_cover.mesh = pm
	_snow_cover.material_override = _cover_mat
	_snow_cover.position = Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.y + hi.y) * 0.5)
	_snow_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow_cover.visible = false
	add_child(_snow_cover)


func _particles(node_name: String, amount: int, life: float, gravity: Vector3, vel: Vector3, mesh: Mesh, box: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.gravity = gravity
	m.direction = vel.normalized() if vel.length() > 0.0 else Vector3.DOWN
	m.initial_velocity_min = vel.length() * 0.8
	m.initial_velocity_max = vel.length() * 1.1
	m.spread = 8.0
	p.process_material = m
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _billboard(c: Color, fixed_y := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if fixed_y else BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	return m


func _streak_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.9)
	q.material = _billboard(Color(0.8, 0.9, 1.0, 0.55), true)
	return q


func _flake_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.13)
	var m := _billboard(Color(1, 1, 1, 0.95))
	q.material = m
	return q


## A long thin white dash that flies along with the wind.
func _streak_line() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(0.04, 2.2, 0.04)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.55)
	b.material = m
	return b


func _leaf_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.2)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("e08a2a")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	q.material = m
	return q


# --- Running -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if race == null:
		return
	_t += delta
	var info: Dictionary = race.get("info")
	var karts: Array = race.get("karts")
	var started := str(race.get("state")) != "countdown"
	# Gameplay: each kart meets its own lap's weather in the zone.
	var gust := (0.55 + 0.45 * sin(_t * 0.9)) * (0.6 + 0.4 * sin(_t * 2.3 + 1.0))
	for k: Kart in karts:
		if not started or not info.has(k):
			continue
		var d: Dictionary = info[k]
		if not _in_zone(float(d.offset), 0.0, 0.0):
			continue
		var kind := weather_for_lap(int(d.lap))
		match kind:
			"rain", "snow":
				for p in _hazard_at:
					if Vector2(k.global_position.x - p.x, k.global_position.z - p.z).length() < HAZARD_R and k.boost_time <= 0.0:
						var slow := PUDDLE_SLOW if kind == "rain" else DRIFT_SLOW
						k.slow_time = maxf(k.slow_time, slow.x)
						k.slow_mult = minf(k.slow_mult if k.slow_time > 0.0 else 1.0, slow.y)
			"wind":
				if not k.airborne:
					k.push += _wind_dir * GUST * gust * delta


func _process(delta: float) -> void:
	if race == null:
		return
	var player: Kart = race.get("player")
	var info: Dictionary = race.get("info")
	if player == null or not info.has(player):
		return
	var d: Dictionary = info[player]
	var off := float(d.offset)
	var kind := weather_for_lap(maxi(int(d.lap), 1))
	# How far into the weather we are (fades in and out at the zone's ends).
	var want := 0.0
	if _in_zone(off, 25.0, 6.0):
		var into := fposmod(off - (_start - 25.0), track.length())
		var left := fposmod((_end + 6.0) - off, track.length())
		want = clampf(into / 30.0, 0.0, 1.0) * clampf(left / 14.0, 0.0, 1.0)
	if kind != _shown:
		# Swap only once the old weather has faded right out.
		_blend = move_toward(_blend, 0.0, delta * 1.5)
		if _blend <= 0.0:
			_shown = kind
			_set_board(kind)
	else:
		_blend = move_toward(_blend, want, delta * (0.9 if want > _blend else 2.5))
	_apply(_shown, _blend, delta)
	# The LIVE caption as you come out into the open.
	var inside := _in_zone(off, 0.0, 0.0)
	if inside and not _was_in and str(race.get("state")) != "countdown":
		_show_caption(kind)
	_was_in = inside
	if _caption:
		_caption_t -= delta
		_caption.modulate.a = clampf(minf(_caption_t, 4.2 - _caption_t) * 3.0, 0.0, 1.0)
		_caption.visible = _caption_t > 0.0


func _in_zone(off: float, before: float, after: float) -> bool:
	var len_t := track.length()
	var s := fposmod(_start - before, len_t)
	var e := fposmod(_end + after, len_t)
	var o := fposmod(off, len_t)
	return (o >= s and o <= e) if s <= e else (o >= s or o <= e)


func _apply(kind: String, w: float, _delta: float) -> void:
	if _env == null:
		_find_env()
	var cam := get_viewport().get_camera_3d()
	var follow := Vector3.ZERO
	if cam:
		var f := -cam.global_basis.z
		f.y = 0.0
		follow = cam.global_position + f.normalized() * 12.0
	var rain := w if kind == "rain" else 0.0
	var snow := w if kind == "snow" else 0.0
	var wind := w if kind == "wind" else 0.0
	var fog := w if kind == "fog" else 0.0
	for pair: Array in [[_rain, rain, 22.0], [_snow, snow, 16.0], [_leaves, wind, 4.0], [_streaks, wind, 2.5]]:
		var p: GPUParticles3D = pair[0]
		var amt: float = pair[1]
		p.emitting = amt > 0.02
		p.amount_ratio = clampf(amt, 0.0, 1.0)
		p.global_position = follow + Vector3.UP * float(pair[2])
	if kind == "wind" and _leaves:
		_leaves.global_position = follow - _wind_dir * 18.0 + Vector3.UP * 3.0
		_streaks.global_position = follow - _wind_dir * 22.0 + Vector3.UP * 2.0
	# The road and grass.
	var floor_mat: ShaderMaterial = track.scenery.floors.get("report")
	if floor_mat:
		floor_mat.set_shader_parameter("wet", rain * 0.9)
		floor_mat.set_shader_parameter("snow", snow * 0.8)
	_cover_mat.albedo_color.a = snow * 0.85
	_snow_cover.visible = snow > 0.01
	for p in _puddles:
		p.visible = rain > 0.05
	for dr in _drifts:
		dr.visible = snow > 0.05
		dr.scale = Vector3.ONE * clampf(snow * 1.2, 0.05, 1.0)
	# Trees sway in the wind.
	for tree: Node in get_tree().get_nodes_in_group("report_tree"):
		var n := tree as Node3D
		if not n.has_meta("rest"):
			n.set_meta("rest", n.rotation)
		var rest: Vector3 = n.get_meta("rest")
		var sway := wind * (0.08 + 0.05 * sin(_t * 3.0 + n.position.x))
		n.rotation = rest + Vector3(_wind_dir.z, 0, -_wind_dir.x) * sway
	# Sky, sun and fog.
	if _env:
		var grey := maxf(rain, maxf(snow * 0.6, fog * 0.8))
		_env.ambient_light_energy = lerpf(float(_base.ambient), float(_base.ambient) * 0.85, grey)
		_env.fog_enabled = fog > 0.01 or rain > 0.01 or snow > 0.01
		_env.fog_light_color = Color(0.82, 0.85, 0.9)
		_env.fog_density = fog * 0.034 + rain * 0.008 + snow * 0.012
		_env.fog_sky_affect = clampf(fog + rain * 0.5, 0.0, 1.0)
		var sky: ProceduralSkyMaterial = (_env.sky.sky_material as ProceduralSkyMaterial) if _env.sky else null
		if sky:
			sky.sky_top_color = (_base.sky_top as Color).lerp(Color("7a8494"), grey)
			sky.sky_horizon_color = (_base.sky_horizon as Color).lerp(Color("aeb6c2"), grey)
	if _sun:
		_sun.light_energy = lerpf(float(_base.sun), float(_base.sun) * 0.5, maxf(rain, fog * 0.7))


func _find_env() -> void:
	for n in race.get_children():
		if n is WorldEnvironment:
			_env = (n as WorldEnvironment).environment
		elif n is DirectionalLight3D:
			_sun = n
	if _env:
		_base.ambient = _env.ambient_light_energy
		var sky: ProceduralSkyMaterial = (_env.sky.sky_material as ProceduralSkyMaterial) if _env.sky else null
		_base.sky_top = sky.sky_top_color if sky else Color.WHITE
		_base.sky_horizon = sky.sky_horizon_color if sky else Color.WHITE
	_base.sun = _sun.light_energy if _sun else 1.0


func _set_board(kind: String) -> void:
	var board: Label3D = track.scenery.get_meta("weather_board", null)
	var sub: Label3D = track.scenery.get_meta("weather_sub", null)
	if board:
		board.text = TITLES.get(kind, "")
	if sub:
		sub.text = LINES.get(kind, "")


# --- The LIVE caption --------------------------------------------------------------

func _show_caption(kind: String) -> void:
	if race.get("hud") == null:
		return
	if _caption == null:
		_make_caption()
	_caption_title.text = "FIELD REPORT: " + TITLES.get(kind, "")
	_caption_line.text = LINES.get(kind, "")
	_caption_t = 4.2


func _make_caption() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_caption = Control.new()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_caption.position = Vector2(40, -190)
	layer.add_child(_caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_caption.add_child(row)
	var live := PanelContainer.new()
	var red := StyleBoxFlat.new()
	red.bg_color = Color("e8242e")
	red.set_corner_radius_all(10)
	red.corner_radius_top_right = 0
	red.corner_radius_bottom_right = 0
	red.content_margin_left = 18
	red.content_margin_right = 18
	red.content_margin_top = 8
	red.content_margin_bottom = 8
	live.add_theme_stylebox_override("panel", red)
	live.add_child(UIStyle.num_label("LIVE", 34))
	row.add_child(live)
	var body := PanelContainer.new()
	var navy := UIStyle.panel_box(Color(1, 1, 1, 0.9), 10, 0, Color(0.09, 0.1, 0.27, 0.9))
	navy.corner_radius_top_left = 0
	navy.corner_radius_bottom_left = 0
	navy.content_margin_left = 18
	navy.content_margin_right = 22
	navy.content_margin_top = 4
	navy.content_margin_bottom = 6
	body.add_theme_stylebox_override("panel", navy)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	_caption_title = UIStyle.num_label("FIELD REPORT", 30, UIStyle.GOLD)
	_caption_line = UIStyle.small_label("", 22)
	col.add_child(_caption_title)
	col.add_child(_caption_line)
	body.add_child(col)
	row.add_child(body)
