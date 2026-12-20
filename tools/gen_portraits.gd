extends Node
## Renders a head-and-shoulders portrait of every driver, sat in their kart,
## to ui/portraits_raw/<id>.png (transparent background) for the HUD and menus.
## Frames each character automatically from the bounds of their model.
## Needs a renderer, so run it windowed (not --headless):
##   godot --path . res://tools/gen_portraits.tscn -- --noupdate [--only=<id>]

const SIZE := Vector2i(256, 256)
const OUT_DIR := "res://ui/portraits_raw"
## Per-driver framing nudges: [zoom (<1 = closer), raise the centre (m), move right (m), optional held expression].
const TWEAKS := {
	"share_dude": [0.8, 0.1, -0.14],
	"helbob": [1.3, 0.05, 0.0],
	"orange_guy": [1.12, 0.14, 0.0],
	"blue_guy": [1.12, 0.14, 0.0],
	"gobby": [1.14, 0.14, 0.0],
	"drakos": [1.12, 0.14, 0.0],
	"contestant": [1.1, 0.0, 0.0],
	"tingot": [1.15, -0.12, 0.0, "neutral"],
	"arlo": [1.3, 0.06, -0.06],
	"zip": [1.05, 0.0, -0.03],
	"servo": [0.8, 0.0, 0.0, "smug"],
	"kip": [1.2, -0.02, -0.08],
	"robin": [0.85, -0.2, 0.12, "neutral"],
	"swat": [0.6, 0.17, 0.0],
	"construction": [0.6, 0.17, 0.0],
	"jojo": [0.86, 0.0, 0.0, "happy"],
	"nai": [0.72, 0.08, 0.0, "happy"],
	"twan": [0.78, 0.1, 0.0, "smug"],
	"hendrix": [0.78, 0.1, 0.0, "smug"],
	"elec": [0.78, 0.1, 0.0, "neutral"],
}


## Drawn in a plain kart, so their own one doesn't crowd the picture.
const PLAIN_KART := ["arlo", "zip", "servo", "kip", "robin", "swat", "construction", "jojo", "nai", "twan", "hendrix", "elec"]


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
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
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.current = true

	for def in Roster.all():
		if only != "" and def.id != only:
			continue
		var k := Kart.new()
		k.setup(def, KartParts.DEFAULT if def.id in PLAIN_KART else {})
		vp.add_child(k)
		k.set_physics_process(false)
		# Run the driver's animation for a moment so everything (eyes riding
		# on the body, poses) settles into place.
		for i in 3:
			await get_tree().process_frame   # let drivers finish setting up (Share Dude's skeleton)
		var state := {"steer": 0.0, "throttle": 1.0, "speed_ratio": 0.6, "drifting": false, "drift_dir": 0,
			"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": []}
		var tw: Array = TWEAKS.get(def.id, [1.0, 0.0, 0.0])
		if tw.size() > 3:
			k.driver.forced_expression = str(tw[3])
		for i in 40:
			k.body.animate(0.0, 6.0, 1.0 / 30.0)
			k.driver.drive(state, 1.0 / 30.0)
			await get_tree().process_frame
		# Frame the top part of the driver (head and shoulders).
		var box := _bounds(k.driver)
		var top := box.end.y
		var h := box.size.y
		var frame_h := clampf(h * 0.62, 0.7, 1.6)
		var centre := Vector3(box.get_center().x, top - frame_h * 0.45, box.get_center().z)
		centre += Vector3(-float(tw[2]), float(tw[1]), 0.0)
		var dist := frame_h * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) * 1.12 * float(tw[0])
		cam.position = centre + Vector3(0.45, 0.12, -1.0).normalized() * dist
		cam.look_at(centre, Vector3.UP)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png(OUT_DIR + "/" + def.id + ".png")
		print("portrait ", def.id, "  driver height ", snappedf(h, 0.01))
		k.queue_free()
		await get_tree().process_frame
	get_tree().quit()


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
