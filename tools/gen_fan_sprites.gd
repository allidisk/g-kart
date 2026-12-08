extends Node
## Renders the G-Kart Circuit's 3D fans as flat sprites (the crowds are far too
## big to be real models): each driver out of their kart (only the driver
## shows), seen from the front, in two frames, sitting and at the top of their
## victory pose, plus colour variants (the saturated materials' hue turned).
## Out: tracks/gkc/fans/<id>_<variant>_a.png / _b.png and fans.json (the frame's
## height in metres, so every fan shows at their own size).
## Needs a renderer, so run it windowed (not --headless):
##   godot --path . res://tools/gen_fan_sprites.tscn

const SIZE := Vector2i(192, 192)
const OUT_DIR := "res://tracks/gkc/fans"
## Who, and the hue turns of their variants (0 = as they are).
const WHO := {
	"aero_guard": [0.0, 0.12, 0.42, 0.62, 0.8],
	"share_dude": [0.0, 0.3, 0.5, 0.72, 0.9],
	"contestant": [0.0, 0.2, 0.45, 0.7],
}


func _ready() -> void:
	get_tree().create_timer(200.0).timeout.connect(func() -> void: get_tree().quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 200, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.current = true
	var sizes := {}
	for id: String in WHO:
		var hues: Array = WHO[id]
		for v in hues.size():
			var k := Kart.new()
			k.setup(Roster.find(id))
			vp.add_child(k)
			k.set_physics_process(false)
			for i in 3:
				await get_tree().process_frame
			for vi in k.find_children("*", "VisualInstance3D", true, false):
				if not k.driver.is_ancestor_of(vi):
					(vi as VisualInstance3D).visible = false
			if float(hues[v]) != 0.0:
				_recolour(k.driver, float(hues[v]))
			var state := {"steer": 0.0, "throttle": 0.0, "speed_ratio": 0.0, "drifting": false, "drift_dir": 0,
				"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": [], "finished": false}
			k.driver.forced_expression = "happy"
			for i in 20:
				k.driver.drive(state, 1.0 / 30.0)
				await get_tree().process_frame
			var rest := _bounds(k.driver)
			var face0 := k.driver.global_basis
			# Into the victory pose: find its tallest moment.
			state["finished"] = true
			var best_t := 0
			var best_top := -INF
			var all := rest
			var n := int(ceil(k.driver.cheer_time * 30.0))
			for i in n:
				k.driver.drive(state, 1.0 / 30.0)
				await get_tree().process_frame
				var b := _bounds(k.driver)
				var fb := k.driver.global_basis
				if fb.z.normalized().dot(face0.z.normalized()) < 0.9 or fb.y.normalized().dot(face0.y.normalized()) < 0.9:
					continue   # (mid-spin: not facing the camera)
				all = all.merge(b)
				if b.end.y > best_top:
					best_top = b.end.y
					best_t = i
			# Frame: the whole pose range, bottom of the seat at the bottom.
			var frame_h := maxf(all.size.y, all.size.x) * 1.04
			var centre := Vector3(all.get_center().x, all.position.y + frame_h * 0.5, all.get_center().z)
			var dist := frame_h * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
			cam.position = centre + Vector3(0.0, 0.12, -1.0).normalized() * dist
			cam.look_at(centre, Vector3.UP)
			sizes[id] = frame_h
			# Frame b: replay the pose to its tallest moment.
			k.queue_free()
			await get_tree().process_frame
			var k2 := Kart.new()
			k2.setup(Roster.find(id))
			vp.add_child(k2)
			k2.set_physics_process(false)
			for i in 3:
				await get_tree().process_frame
			for vi in k2.find_children("*", "VisualInstance3D", true, false):
				if not k2.driver.is_ancestor_of(vi):
					(vi as VisualInstance3D).visible = false
			if float(hues[v]) != 0.0:
				_recolour(k2.driver, float(hues[v]))
			k2.driver.forced_expression = "happy"
			state["finished"] = false
			for i in 20:
				k2.driver.drive(state, 1.0 / 30.0)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_save(vp, "%s/%s_%d_a.png" % [OUT_DIR, id, v])
			state["finished"] = true
			for i in best_t + 1:
				k2.driver.drive(state, 1.0 / 30.0)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_save(vp, "%s/%s_%d_b.png" % [OUT_DIR, id, v])
			print("fan ", id, " ", v, "  frame ", snappedf(frame_h, 0.01), " m")
			k2.queue_free()
			await get_tree().process_frame
	var f := FileAccess.open(OUT_DIR + "/fans.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sizes, "\t"))
	f.close()
	get_tree().quit()


func _save(vp: SubViewport, path: String) -> void:
	var img := vp.get_texture().get_image()
	img.save_png(path)


## Turn the hue of every saturated colour (clothes, armour) by `turn`; skin
## tones, whites, greys and blacks stay.
func _recolour(n: Node, turn: float) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := c as GeometryInstance3D
		if gi.material_override:
			gi.material_override = _turned(gi.material_override, turn)
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.mesh:
				for s in mi.mesh.get_surface_count():
					var m := mi.get_active_material(s)
					if m:
						mi.set_surface_override_material(s, _turned(m, turn))


func _turned(m: Material, turn: float) -> Material:
	if m is ShaderMaterial:
		var sm := (m as ShaderMaterial)
		var out: ShaderMaterial = null
		for p: String in ["albedo", "base_color", "shadow_color", "color"]:
			var col: Variant = sm.get_shader_parameter(p)
			if col is Color and _shiftable(col):
				if out == null:
					out = sm.duplicate() as ShaderMaterial
				out.set_shader_parameter(p, _turn(col, turn))
		if out:
			return out
	elif m is StandardMaterial3D:
		var std := m as StandardMaterial3D
		if _shiftable(std.albedo_color):
			std = std.duplicate() as StandardMaterial3D
			std.albedo_color = _turn(std.albedo_color, turn)
			return std
	return m


static func _shiftable(c: Color) -> bool:
	if c.s < 0.35 or c.v < 0.2:
		return false
	var skin := c.h > 0.02 and c.h < 0.11 and c.s < 0.65 and c.v > 0.45
	return not skin


static func _turn(c: Color, turn: float) -> Color:
	return Color.from_hsv(fposmod(c.h + turn, 1.0), c.s, c.v, c.a)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var vi := c as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		if b.size.length() < 0.001:
			continue
		out = b if first else out.merge(b)
		first = false
	return out
