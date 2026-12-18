class_name CupCrest
extends Control
## A cup's crest on the cup select screen: a shield in the cup's colours with
## its emblem (the same thing that tops its trophy: a hand, a TV remote, a
## rainbow, a star). A locked cup shows a padlock on grey instead.

const OUT := Color("1b1b40")   # (ink outline, the UI's navy)
const LOOK := {
	"handy": {"field": Color("2f6fd6"), "band": Color("ff5a5a")},
	"clicker": {"field": Color("9b3fd0"), "band": Color("ff8fd8")},
	"chill": {"field": Color("2f9e8f"), "band": Color("a8f0d8")},
	"rainbow": {"field": Color("6cc4ff"), "band": Color("ffffff")},
	"star": {"field": Color("232c74"), "band": Color("ffd23f")},
}

var cup := ""
var locked := false
var on := false:
	set(v):
		on = v
		queue_redraw()


func _init(id: String, is_locked: bool) -> void:
	cup = id
	locked = is_locked
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var w := size.x
	var h := size.y
	var look: Dictionary = LOOK.get(cup, {"field": Color("3a4a8a"), "band": Color.WHITE})
	var field: Color = Color("5a5e80") if locked else look.field
	var band: Color = Color("8a8eaa") if locked else look.band
	var rim := UIStyle.GOLD if on else (Color("b8bccf") if locked else Color.WHITE)
	if on:   # (a soft glow behind the picked one)
		draw_colored_polygon(_shield(w, h, -10.0), Color(UIStyle.GOLD, 0.25))
	draw_colored_polygon(_shield(w, h, 0.0), OUT)
	draw_colored_polygon(_shield(w, h, 5.0), rim)
	draw_colored_polygon(_shield(w, h, 12.0), field)
	# A band across the top, and a sheen down the left.
	var top := _shield(w, h, 12.0)
	var strip := PackedVector2Array()
	for p in top:
		strip.append(Vector2(p.x, minf(p.y, h * 0.2)))
	draw_colored_polygon(strip, band.darkened(0.05))
	draw_line(Vector2(12, h * 0.2), Vector2(w - 12, h * 0.2), OUT, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(20, h * 0.24), Vector2(w * 0.3, h * 0.24), Vector2(w * 0.24, h * 0.62), Vector2(20, h * 0.52)]),
		Color(1, 1, 1, 0.12))
	var c := Vector2(w * 0.5, h * 0.53)
	var s := w * 0.26
	if locked:
		_lock(c, s)
		return
	match cup:
		"handy": _hand(c, s)
		"clicker": _remote(c, s)
		"chill": _beanbag(c, s)
		"rainbow": _rainbow(c, s)
		_: _star(c, s)


## The shield outline, `inset` pixels in from the edge.
func _shield(w: float, h: float, inset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var l := inset
	var r := w - inset
	var t := inset
	pts.append(Vector2(l, t + 6))
	pts.append(Vector2(w * 0.5, t + (2.0 if inset >= 0 else 0.0)))
	pts.append(Vector2(r, t + 6))
	pts.append(Vector2(r, h * 0.52))
	# Down into the point at the bottom, curving in.
	var tip := Vector2(w * 0.5, h - inset * 1.25)
	for i in range(1, 12):
		var f := i / 12.0
		var a := Vector2(r, h * 0.52).lerp(Vector2(r, h * 0.8), f)
		var b := Vector2(r, h * 0.8).lerp(tip, f)
		pts.append(a.lerp(b, f))
	pts.append(tip)
	for i in range(11, 0, -1):
		var f := i / 12.0
		var a := Vector2(l, h * 0.52).lerp(Vector2(l, h * 0.8), f)
		var b := Vector2(l, h * 0.8).lerp(tip, f)
		pts.append(a.lerp(b, f))
	pts.append(Vector2(l, h * 0.52))
	return pts


## A round-ended stroke (with its outline drawn first when `ink` > 0).
func _capsule(a: Vector2, b: Vector2, r: float, col: Color) -> void:
	draw_line(a, b, col, r * 2.0)
	draw_circle(a, r, col)
	draw_circle(b, r, col)


func _hand(c: Vector2, s: float) -> void:
	# A raised open hand, palm out (the Handy Cup's trophy hand).
	var fingers := [[-0.56, -0.55], [-0.19, -0.78], [0.19, -0.8], [0.55, -0.6]]
	var palm := Rect2(c + Vector2(-0.78, -0.2) * s, Vector2(1.56, 1.25) * s)
	var thumb_a := c + Vector2(-0.55, 0.35) * s
	var thumb_b := c + Vector2(-1.15, -0.15) * s
	for pass_i in 2:
		var col := OUT if pass_i == 0 else Color("f4f6ff")
		var grow := 4.0 if pass_i == 0 else 0.0
		for f: Array in fingers:
			var base := c + Vector2(f[0], 0.0) * s
			var tip := c + Vector2(f[0] * 1.08, f[1]) * s
			_capsule(base, tip, s * 0.19 + grow, col)
		_capsule(thumb_a, thumb_b, s * 0.2 + grow, col)
		var box := StyleBoxFlat.new()
		box.bg_color = col
		box.set_corner_radius_all(int(s * 0.45))
		box.corner_radius_top_left = int(s * 0.2)
		box.corner_radius_top_right = int(s * 0.2)
		draw_style_box(box, palm.grow(grow))
	# Lines where the fingers meet the palm.
	for f: Array in fingers:
		var x: float = c.x + float(f[0]) * s
		draw_line(Vector2(x, c.y - 0.12 * s), Vector2(x, c.y + 0.02 * s), Color(OUT, 0.35), 2.0)


func _remote(c: Vector2, s: float) -> void:
	# A TV remote, tilted a little (the Clicker Cup's).
	draw_set_transform(c, -0.25, Vector2.ONE)
	var body := Rect2(Vector2(-0.48, -1.15) * s, Vector2(0.96, 2.3) * s)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("3b3d52")
	box.set_corner_radius_all(int(s * 0.36))
	box.border_color = OUT
	box.set_border_width_all(4)
	draw_style_box(box, body)
	draw_circle(Vector2(0, -0.78) * s, s * 0.17, OUT)
	draw_circle(Vector2(0, -0.78) * s, s * 0.13, UIStyle.RED)   # (power)
	draw_circle(Vector2(0, -0.25) * s, s * 0.26, Color("8d90b0"))   # (the pad)
	draw_circle(Vector2(0, -0.25) * s, s * 0.1, Color("3b3d52"))
	for row in 3:
		for col in 2:
			draw_circle(Vector2(-0.18 + col * 0.36, 0.25 + row * 0.27) * s, s * 0.09, Color("dfe3f5"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rainbow(c: Vector2, s: float) -> void:
	var cols := [Color("ff5a5a"), Color("ffa03f"), Color("ffd23f"), Color("6fe36f"), Color("4fa8ff"), Color("9b6bff")]
	var base := c + Vector2(0, 0.45 * s)
	var width := s * 0.15
	var outer := s * 1.12
	draw_arc(base, outer - width * 2.75, PI, TAU, 40, OUT, width * 6.0 + 8.0)
	for i in cols.size():
		draw_arc(base, outer - width * (i + 0.5), PI, TAU, 40, cols[i], width + 0.5)
	# A cloud at each foot.
	for side: float in [-1.0, 1.0]:
		var foot := base + Vector2(side * (outer - width * 3.0), 0.05 * s)
		for pass_i in 2:
			var col := OUT if pass_i == 0 else Color.WHITE
			var g := 4.0 if pass_i == 0 else 0.0
			draw_circle(foot + Vector2(-0.28, 0.05) * s, s * 0.24 + g, col)
			draw_circle(foot + Vector2(0.28, 0.05) * s, s * 0.24 + g, col)
			draw_circle(foot + Vector2(0, -0.12) * s, s * 0.3 + g, col)


func _star(c: Vector2, s: float, scale := 1.0) -> void:
	_star_at(c, s * 1.15 * scale, UIStyle.GOLD)
	_star_at(c + Vector2(-0.95, -0.85) * s, s * 0.28, Color.WHITE)
	_star_at(c + Vector2(0.95, 0.75) * s, s * 0.22, Color.WHITE)


func _star_at(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_colored_polygon(pts, col)
	draw_polyline(ring, OUT, maxf(r * 0.1, 2.5), true)


func _lock(c: Vector2, s: float) -> void:
	draw_arc(c + Vector2(0, -0.25) * s, s * 0.45, PI, TAU, 24, OUT, s * 0.3)
	draw_arc(c + Vector2(0, -0.25) * s, s * 0.45, PI, TAU, 24, Color("c9cde0"), s * 0.18)
	draw_line(c + Vector2(-0.45, -0.25) * s, c + Vector2(-0.45, 0.0) * s, Color("c9cde0"), s * 0.18)
	draw_line(c + Vector2(0.45, -0.25) * s, c + Vector2(0.45, 0.0) * s, Color("c9cde0"), s * 0.18)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("e7c35a")
	box.set_corner_radius_all(int(s * 0.18))
	box.border_color = OUT
	box.set_border_width_all(4)
	draw_style_box(box, Rect2(c + Vector2(-0.72, -0.1) * s, Vector2(1.44, 1.1) * s))
	draw_circle(c + Vector2(0, 0.35) * s, s * 0.14, OUT)
	draw_line(c + Vector2(0, 0.38) * s, c + Vector2(0, 0.66) * s, OUT, s * 0.12)


func _beanbag(c: Vector2, s: float) -> void:
	# A beanbag chair side-on: a fat lip at the front (left), the sat-in
	# seat, and the slumped back rising to a soft round top (right).
	var ctrl := [Vector2(-0.95, 0.82), Vector2(-1.08, 0.42), Vector2(-0.92, 0.12), Vector2(-0.55, 0.12), Vector2(-0.15, 0.06),
		Vector2(0.08, -0.32), Vector2(0.2, -0.72), Vector2(0.48, -0.98), Vector2(0.8, -0.88), Vector2(0.98, -0.5),
		Vector2(1.05, 0.12), Vector2(0.98, 0.62), Vector2(0.75, 0.84)]
	var curve := Curve2D.new()
	for i in ctrl.size():
		var prev: Vector2 = ctrl[posmod(i - 1, ctrl.size())]
		var next: Vector2 = ctrl[(i + 1) % ctrl.size()]
		var tan := (next - prev) * 0.18 * s
		curve.add_point(c + Vector2(ctrl[i]) * s, -tan, tan)
	curve.add_point(c + Vector2(ctrl[0]) * s, -(Vector2(ctrl[1]) - Vector2(ctrl[-1])) * 0.18 * s, Vector2.ZERO)
	var pts := curve.tessellate(4, 3.0)
	draw_colored_polygon(_grow(pts, 4.0), OUT)
	draw_colored_polygon(pts, Color("ff9a3c"))
	# The seat cushion and the crease where it meets the back.
	draw_colored_polygon(_blob(c + Vector2(-0.45, 0.2) * s, Vector2(0.5, 0.13) * s, 0.0), Color("ffb36a"))
	draw_arc(c + Vector2(-0.35, -0.2) * s, 0.5 * s, 0.6, 1.9, 14, Color(OUT, 0.5), 3.0)
	draw_arc(c + Vector2(0.15, 0.3) * s, 0.75 * s, -1.6, -0.5, 14, Color(OUT, 0.35), 2.5)   # (a seam)
	draw_circle(c + Vector2(0.62, -0.62) * s, 0.1 * s, Color(1, 1, 1, 0.55))

## An ellipse (centre, radii) tipped by `tilt` radians.
func _blob(c: Vector2, r: Vector2, tilt: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 36:
		var a := TAU * i / 36.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(tilt))
	return pts


func _grow(pts: PackedVector2Array, g: float) -> PackedVector2Array:
	if g == 0.0:
		return pts
	var mid := Vector2.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - mid).normalized() * g)
	return out
