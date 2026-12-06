extends SceneTree
## Draws The Rink's ice markings to follow the race track, in Bingit Hockey's
## hand-drawn style (wobbly marker strokes, same pinks and blues, pale skate
## scratches), and saves tracks/rink/ice_track.png. The texture covers the
## whole ice sheet (192 x 108 m), like Bingit's own ice markings.
## Needs a renderer, so run it windowed (not --headless):
##   godot --path . --script res://tools/gen_rink_ice.gd

const OUT := "res://tracks/rink/ice_track.png"
const SIZE := Vector2i(2560, 1440)
const PINK := Color8(255, 155, 155)
const BLUE := Color8(155, 159, 255)
const SCRATCH := Color8(240, 240, 255)
const PINK_W := 22.0
const BLUE_W := 24.0


class Painter extends Node2D:
	var rink: RinkTrack
	var noise := FastNoiseLite.new()
	var rng := RandomNumberGenerator.new()
	var ppm := 0.0

	func px(p: Vector2) -> Vector2:
		return (p + rink.half) * ppm

	## A marker stroke through metre-space points: resampled, then nudged
	## sideways by smooth noise so it looks hand-drawn.
	func stroke(pts: PackedVector2Array, color: Color, width: float, closed := false, wobble := 5.0) -> void:
		var p := PackedVector2Array()
		for q in pts:
			p.append(px(q))
		if closed:
			p.append(p[0])
		var dense := PackedVector2Array()
		for i in p.size() - 1:
			var n := maxi(1, int(p[i].distance_to(p[i + 1]) / 14.0))
			for k in n:
				dense.append(p[i].lerp(p[i + 1], k / float(n)))
		dense.append(p[p.size() - 1])
		var seed := rng.randf() * 1000.0
		var out := PackedVector2Array()
		var along := 0.0
		for i in dense.size():
			if i > 0:
				along += dense[i].distance_to(dense[i - 1])
			var t := (dense[mini(i + 1, dense.size() - 1)] - dense[maxi(i - 1, 0)]).normalized()
			var nrm := Vector2(-t.y, t.x)
			out.append(dense[i] + nrm * noise.get_noise_2d(along * 0.25, seed) * wobble * 1.6)
		if closed:
			out[out.size() - 1] = out[0]
		draw_polyline(out, color, width, true)
		# Round marker ends.
		if not closed:
			draw_circle(out[0], width * 0.5, color)
			draw_circle(out[out.size() - 1], width * 0.5, color)
		for i in range(1, out.size() - 1, 3):
			draw_circle(out[i], width * 0.5, color)

	func line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
		stroke(PackedVector2Array([a, b]), color, width)

	## A wobbly blob of a dot (faceoff spots).
	func dot(c: Vector2, r_m: float, color: Color) -> void:
		var pts := PackedVector2Array()
		var s := rng.randf() * 100.0
		for k in 20:
			var a := k / 20.0 * TAU
			var r := r_m * ppm * (1.0 + noise.get_noise_2d(cos(a) * 30.0, s + sin(a) * 30.0) * 0.25)
			pts.append(px(c) + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, color)

	func circle(c: Vector2, r: float, color: Color, width: float) -> void:
		var pts := PackedVector2Array()
		var s := rng.randf() * 100.0
		for k in 96:
			var a := k / 96.0 * TAU
			# Slightly lumpy, like a freehand circle (smooth noise, not jitter).
			pts.append(c + Vector2(cos(a), sin(a)) * r * (1.0 + noise.get_noise_2d(cos(a) * 25.0 + s, sin(a) * 25.0) * 0.12))
		stroke(pts, color, width, true, 2.0)

	## Bingit-style faceoff circle: wobbly ring, tick marks top and bottom
	## (and left/right on the big ones), L brackets round a centre dot.
	func faceoff(c: Vector2, r: float) -> void:
		circle(c, r, PINK, PINK_W)
		for s: float in [-1.0, 1.0]:
			for x: float in [-0.3, 0.3]:
				line(c + Vector2(r * x, s * r), c + Vector2(r * x, s * (r + 1.6)), PINK, PINK_W * 0.9)
			line(c + Vector2(s * r, -r * 0.18), c + Vector2(s * (r + 1.5), -r * 0.2), PINK, PINK_W * 0.9)
			line(c + Vector2(s * r, r * 0.18), c + Vector2(s * (r + 1.5), r * 0.2), PINK, PINK_W * 0.9)
		dot(c, r * 0.13, PINK)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := c + q * r * 0.24
			stroke(PackedVector2Array([corner + Vector2(0, q.y * r * 0.3), corner, corner + Vector2(q.x * r * 0.32, 0)]), PINK, PINK_W * 0.9, false, 1.5)

	func _draw() -> void:
		noise.frequency = 0.02
		rng.seed = 41
		ppm = SIZE.x / (rink.half.x * 2.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color.WHITE)

		# Skate scratches first, running round the lane like karts do.
		var cl := rink.points
		for i in 100:
			var k := rng.randi() % cl.size()
			var p := Vector2(cl[k].x, cl[k].z)
			var r := Vector2(rink.rights[k].x, rink.rights[k].z)
			var f := Vector2(-r.y, r.x)
			var start := p + r * rng.randf_range(-11.0, 11.0)
			var len := rng.randf_range(4.0, 11.0)
			var pts := PackedVector2Array()
			for s in 6:
				pts.append(start + f * len * s / 5.0 + r * sin(s * 1.3 + i) * 0.5)
			stroke(pts, SCRATCH, rng.randf_range(16.0, 24.0), false, 3.0)
		# A few on the island too.
		for i in 18:
			var c := Vector2(rng.randf_range(-60, 60), rng.randf_range(-22, 22))
			var pts := PackedVector2Array()
			for s in 5:
				pts.append(c + Vector2(s * 2.0, sin(s * 1.5 + i) * 0.6))
			stroke(pts, SCRATCH, 20.0, false, 3.0)

		# Lane edges: blue lines hugging the boards and the island.
		stroke(rink.outline(-2.2), BLUE, BLUE_W, true)
		stroke(rink.island_outline(2.2), BLUE, BLUE_W, true)
		# Dashed pink centre line round the oval.
		var dash := PackedVector2Array()
		var n := cl.size()
		for i in n:
			var on := (i / 5) % 2 == 0
			if on:
				dash.append(Vector2(cl[i].x, cl[i].z))
			elif dash.size() > 1:
				stroke(dash, PINK, PINK_W * 0.8, false, 3.0)
				dash = PackedVector2Array()
			else:
				dash = PackedVector2Array()

		# Lines across the lane: red at the finish and halfway, blue at each
		# corner entry, with faceoff spots beside the blue lines.
		var lane_in := rink.half.y - rink.lane_width + 1.0
		var lane_out := rink.half.y - 1.0
		var finish_x: float = rink.control_points[0][0]
		for s: float in [1.0, -1.0]:
			var rx := finish_x if s > 0.0 else -finish_x
			line(Vector2(rx, s * lane_in), Vector2(rx, s * lane_out), PINK, PINK_W * 1.1)
			for bx: float in [-58.0, 58.0]:
				line(Vector2(bx, s * lane_in), Vector2(bx, s * lane_out), BLUE, BLUE_W)
		# Faceoff circles in the four corners, on the racing line.
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var c := Vector2(rink.half.x - rink.lane_width * 0.6, rink.half.y - rink.lane_width * 0.6)
			faceoff(c * q, 9.0)

		# The island keeps centre ice: the red line and the big centre circle.
		var ih := rink.half - Vector2.ONE * rink.lane_width
		line(Vector2(0, -ih.y + 1.5), Vector2(0, ih.y - 1.5), PINK, PINK_W * 1.1)
		circle(Vector2.ZERO, 13.0, PINK, PINK_W)
		for x: float in [-1.0, 1.0]:
			line(Vector2(x * ih.x * 0.55, -ih.y + 1.5), Vector2(x * ih.x * 0.55, ih.y - 1.5), BLUE, BLUE_W)
			for y: float in [-1.0, 1.0]:
				faceoff(Vector2(x * ih.x * 0.8, y * ih.y * 0.45), 6.0)


func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var rink := RinkTrack.new()
	rink._sample()
	var p := Painter.new()
	p.rink = rink
	vp.add_child(p)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(OUT)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		img.save_png(args[0])
	print("wrote ", OUT)
	rink.free()
	quit()
