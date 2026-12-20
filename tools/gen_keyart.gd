extends Node
## Renders title-screen key art: every driver staged in their own action pose
## (camera angle, kart tilt, drift sparks / boost flames, expression), to
## ui/keyart/<id>.png with a transparent background. These are posed shots
## for the title screen, not gameplay screenshots.
## Needs a renderer, so run it windowed (not --headless):
##   godot --path . res://tools/gen_keyart.tscn -- --noupdate [--only=<id>]

const SIZE := Vector2i(1024, 1024)
const OUT_DIR := "res://ui/keyart"

## Per driver. cam: [yaw round the kart in degrees (0 = dead ahead, + = to
## the kart's left), elevation in degrees (- = looking up at it), zoom (<1 = closer)].
## act: drift (with spark tier) / boost / air / cruise / float (victory hover).
## tilt: [roll, pitch (+ = nose up), yaw] of the kart in radians. expr: held face.
const POSES := {
	# Loud and keen: flat-out boost, nose up, from low down.
	"share_dude": {"act": "boost", "cam": [28, -9, 0.95], "tilt": [0.05, 0.12, 0.0], "expr": "excited", "steer": 0.2},
	# Calm and precise: a clean, tidy drift.
	"aero_guard": {"act": "drift", "tier": 2, "cam": [-38, 4, 1.0], "tilt": [0.08, 0.0, 0.0], "expr": "determined", "steer": 0.6},
	# Pushy: hard drift, hottest sparks.
	"orange_guy": {"act": "drift", "tier": 3, "cam": [30, -6, 0.9], "tilt": [-0.1, 0.03, 0.0], "expr": "determined", "steer": 0.9},
	# Steady: straight-line boost.
	"blue_guy": {"act": "boost", "cam": [-26, 0, 1.0], "tilt": [0.0, 0.06, 0.0], "expr": "determined", "steer": -0.1},
	# All aggression: diving inside, kart on its edge, seen from the ice.
	"gobby": {"act": "drift", "tier": 3, "cam": [34, -12, 0.88], "tilt": [-0.18, 0.05, 0.0], "expr": "angry", "steer": 1.0},
	# The skilled one: cool, low, boosting.
	"drakos": {"act": "boost", "cam": [-42, -10, 0.95], "tilt": [0.04, 0.1, 0.0], "expr": "determined", "steer": 0.15},
	# Loves drifting and jumping: big air, kart twisting.
	"hop": {"act": "air", "cam": [18, -14, 0.92], "tilt": [0.14, 0.26, 0.2], "expr": "excited", "steer": 0.7},
	# Can't be bothered: cruising along, no sparks, side-on.
	"binn": {"act": "cruise", "cam": [22, 2, 0.9], "tilt": [0.0, 0.0, 0.0], "expr": "neutral", "steer": 0.0},
	# Cheerful: a happy jump.
	"captain": {"act": "air", "cam": [-30, -11, 1.0], "tilt": [-0.08, 0.2, -0.1], "expr": "happy", "steer": -0.4},
	# Smug: floating cross-legged over his boosting kart.
	"tingot": {"act": "float", "cam": [34, -7, 1.05], "tilt": [0.0, 0.08, 0.0], "expr": "smug", "steer": 0.0},
	# Game-show energy: excited drift.
	"contestant": {"act": "drift", "tier": 2, "cam": [-32, -4, 0.9], "tilt": [0.1, 0.03, 0.0], "expr": "excited", "steer": -0.8},
	# Unhurried and pleased with himself: easy little drift.
	"helbob": {"act": "drift", "tier": 1, "cam": [30, 8, 1.0], "tilt": [-0.06, 0.0, 0.0], "expr": "smug", "steer": 0.5},
	# Cool hero: hard drift, hottest sparks.
	"arlo": {"act": "drift", "tier": 3, "cam": [-30, -6, 0.8], "tilt": [0.1, 0.03, 0.0], "expr": "determined", "steer": -0.8},
	# The eager sidekick: a happy jump.
	"zip": {"act": "air", "cam": [26, -10, 0.72], "tilt": [-0.08, 0.2, -0.1], "expr": "excited", "steer": 0.3},
	# The villain: flat out, grinning.
	"servo": {"act": "boost", "cam": [30, -8, 0.82], "tilt": [0.03, 0.1, 0.0], "expr": "smug", "steer": 0.15},
	# Little and quick: spinning the cart round a bend.
	"kip": {"act": "drift", "tier": 2, "cam": [30, -4, 0.78], "tilt": [-0.1, 0.04, 0.0], "expr": "happy", "steer": 0.7},
	# Serene and enormous: sailing through the air on the star, hair streaming.
	"robin": {"act": "air", "cam": [-28, -8, 0.72], "tilt": [0.08, 0.2, 0.1], "expr": "neutral", "steer": -0.3},
	# On the job: flat out in a straight line.
	"swat": {"act": "boost", "cam": [-32, -8, 0.8], "tilt": [0.03, 0.08, 0.0], "expr": "determined", "steer": 0.1},
	# Blade first.
	"construction": {"act": "drift", "tier": 3, "cam": [34, -3, 0.8], "tilt": [-0.08, 0.02, 0.0], "expr": "determined", "steer": 0.8},
	"jojo": {"act": "drift", "tier": 3, "cam": [-32, -4, 0.8], "tilt": [0.08, -0.02, 0.0], "expr": "happy", "steer": -0.7},
	"nai": {"act": "air", "cam": [28, -8, 0.74], "tilt": [0.1, -0.18, -0.12], "expr": "happy", "steer": 0.2},
	# Eyes on the road.
	"twan": {"act": "boost", "cam": [-22, -6, 0.84], "tilt": [0.02, 0.05, 0.0], "expr": "determined", "steer": 0.0},
	"hendrix": {"act": "drift", "tier": 1, "cam": [26, -10, 0.76], "tilt": [-0.06, 0.02, 0.0], "expr": "smug", "steer": 0.6},
	"elec": {"act": "air", "cam": [-26, -6, 0.84], "tilt": [0.05, 0.12, 0.06], "expr": "neutral", "steer": -0.1},
}


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.15
	vp.add_child(key)
	# A cool rim light from behind, for a bit of drama.
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("9fd8ff")
	rim.light_energy = 0.7
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.current = true

	for def in Roster.all():
		if only != "" and def.id != only:
			continue
		var pose: Dictionary = POSES.get(def.id, {"act": "boost", "cam": [30, -5, 1.0], "tilt": [0, 0, 0], "expr": "", "steer": 0.0})
		var k := Kart.new()
		k.setup(def)
		vp.add_child(k)
		k.set_physics_process(false)
		for i in 3:
			await get_tree().process_frame   # let drivers finish setting up
		var act: String = pose.act
		var tier: int = pose.get("tier", 0)
		var steer: float = pose.steer
		k.driver.forced_expression = str(pose.expr)
		var state := {"steer": steer, "throttle": 1.0, "speed_ratio": 1.0, "drifting": act == "drift",
			"drift_dir": 1 if steer >= 0.0 else -1, "drift_tier": tier, "boosting": act in ["boost", "float", "air"],
			"airborne": act == "air", "spinning": false, "events": [] as Array[String], "finished": act == "float"}
		var tilt: Array = pose.tilt
		var yaw := float(tilt[2])
		if act == "drift":
			yaw += -float(state.drift_dir) * Kart.DRIFT_ANGLE
		k.visual.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, float(tilt[1])) * Basis(Vector3.BACK, -float(tilt[0]))
		for s in k._sparks:
			s.amount = 60
			s.scale_amount_min = 1.4
			s.scale_amount_max = 2.4
			s.color = Kart.TIER_COLORS[tier]
		# Drive forward while the pose settles, so sparks and flames trail behind.
		var dt := 1.0 / 30.0
		var speed := 7.0   # slow enough that sparks and flames stay in frame
		for i in 45:
			k.position += -k.global_basis.z * speed * dt
			for s in k._sparks:
				s.emitting = act == "drift" and tier > 0
			for f in k._flames:
				f.emitting = bool(state.boosting)
			k.body.animate(steer, speed, dt)
			k.driver.drive(state, dt)
			_aim(cam, k, key, rim, pose)
			await get_tree().process_frame
		_aim(cam, k, key, rim, pose)
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(OUT_DIR + "/" + def.id + ".png")
		print("keyart ", def.id)
		k.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Frames the kart and driver from the pose's angle.
func _aim(cam: Camera3D, k: Kart, key: DirectionalLight3D, rim: DirectionalLight3D, pose: Dictionary) -> void:
	var box := _bounds(k.visual)
	var c: Array = pose.cam
	# Relative to where the kart body points (drifts swing it round).
	var fwd := -k.visual.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var dir := fwd.rotated(Vector3.UP, deg_to_rad(float(c[0])))
	var right := dir.cross(Vector3.UP).normalized()
	dir = dir.rotated(right, deg_to_rad(-float(c[1])))
	var centre := box.get_center()
	var radius := box.size.length() * 0.5
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * float(c[2]) * 0.92
	cam.global_position = centre + dir.normalized() * dist
	cam.look_at(centre, Vector3.UP)
	# Key light over the camera's shoulder, rim light from behind the kart.
	key.look_at_from_position(cam.global_position + Vector3.UP * 6.0 + right * 4.0, centre, Vector3.UP)
	rim.look_at_from_position(centre - dir * 6.0 + Vector3.UP * 3.0, centre, Vector3.UP)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		if c is CPUParticles3D:
			continue
		var vi := c as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		if b.size.length() < 0.001:
			continue
		out = b if first else out.merge(b)
		first = false
	return out
