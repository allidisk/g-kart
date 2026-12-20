extends SceneTree
## Makes the final HUD portraits (ui/portraits/<id>.png), each in the art
## style of the character's own game rather than one uniform look:
##   Bingit Hockey   - the skater's own drawn skin, cropped (Flintdisk's, and
##                     Psychic Duck's for Gobby, with their OK)
##   Project Hop     - the paper head piece from their rig
##   Project Seedling- the Captain's paper card art
##   Project Echo    - the 3D render inside a glossy Frutiger Aero bubble
##   Tingot Clicker, Arlo the Robot
##                   - the 3D render turned into chunky pixel art
##   Share Simulator, Small Round World, Arena Cards
##                   - the 3D render as it is (their own games are 3D)
## Run after tools/gen_portraits.gd (which writes the 3D renders to
## ui/portraits_raw/):
##   godot --headless --path . --script res://tools/style_portraits.gd

const SIZE := 256
const RAW := "res://ui/portraits_raw/%s.png"
const OUT := "res://ui/portraits/%s.png"

const BINGIT := ["orange_guy", "blue_guy", "drakos", "gobby"]
const HOP := ["hop", "binn"]
const PIXEL := ["tingot", "helbob", "contestant", "arlo", "zip", "servo"]
const PLAIN := ["share_dude", "kip", "robin", "swat", "construction", "jojo", "nai", "twan", "hendrix", "elec"]


func _init() -> void:
	for id: String in BINGIT:
		_save(_bingit(id), id)
	for id: String in HOP:
		_save(_paper_head(id), id)
	_save(_captain(), "captain")
	_save(_aero(_raw("aero_guard")), "aero_guard")
	for id: String in PIXEL:
		_save(_pixel(_raw(id)), id)
	for id: String in PLAIN:
		_save(_raw(id), id)
	quit()


func _raw(id: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(RAW % id))


func _save(img: Image, id: String) -> void:
	img.save_png(ProjectSettings.globalize_path(OUT % id))
	print("wrote ", OUT % id)


# --- Bingit: crop the drawn skin -----------------------------------------------------

func _bingit(id: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://ui/portrait_src/bingit/%s.png" % id))
	img.convert(Image.FORMAT_RGBA8)
	var r := _drawn_rect(img)
	# Head and upper body: a square from the top of the drawing, centred on
	# the body (the middle of the ink in the top half, so the stick
	# sticking out to one side doesn't pull it off-centre).
	# Gobby's ears are wide, so his crop pulls back further.
	var side := int(maxf(r.size.x, r.size.y) * (0.92 if id == "gobby" else 0.72))
	var sum := 0.0
	var n := 0.0
	for y in range(r.position.y, r.position.y + r.size.y / 2):
		for x in range(r.position.x, r.end.x):
			if img.get_pixel(x, y).a > 0.5:
				sum += x
				n += 1.0
	var cx := int(sum / maxf(n, 1.0))
	var sq := Rect2i(cx - side / 2, r.position.y - side / 16, side, side)
	return _fit(_crop(img, sq), 0.0)


# --- Hop: the paper head ---------------------------------------------------------

func _paper_head(id: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://characters/%s/rig/head_neutral.png" % id))
	img.convert(Image.FORMAT_RGBA8)
	return _fit(_crop(img, _drawn_rect(img)), 0.06)


# --- Seedling: the Captain's card ------------------------------------------------

func _captain() -> Image:
	var svg := FileAccess.get_file_as_string("res://characters/captain/art/front3q_drive1_happy.svg")
	var img := Image.new()
	img.load_svg_from_string(svg, 2.0)
	img.convert(Image.FORMAT_RGBA8)
	var r := _drawn_rect(img)
	var side := int(r.size.x * 1.0)
	return _fit(_crop(img, Rect2i(r.position.x + (r.size.x - side) / 2, r.position.y, side, side)), 0.02)


# --- Echo: glossy Aero bubble -------------------------------------------------------

## The same orb shading Project Echo's UI uses (scripts/aero.gd), drawn
## behind the character, with the glass shine laid back over the top.
func _aero(render: Image) -> Image:
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var color := Color("2fb8e6")
	var inner := render.duplicate() as Image
	inner.resize(int(SIZE * 0.92), int(SIZE * 0.92), Image.INTERPOLATE_LANCZOS)
	var off := (SIZE - inner.get_width()) / 2
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / SIZE * 2.0 - Vector2.ONE
			var d := p.length()
			if d > 1.0:
				continue
			var c := color.darkened(0.45 * smoothstep(0.2, 1.0, d))
			c = c.lerp(color.lightened(0.6), 0.75 * (1.0 - smoothstep(0.0, 0.8, (p - Vector2(0, 0.65)).length())))
			# Character inside the glass.
			var ix := x - off
			var iy := y - off + 6
			if ix >= 0 and iy >= 0 and ix < inner.get_width() and iy < inner.get_height() and d < 0.93:
				var s := inner.get_pixel(ix, iy)
				c = c.lerp(Color(s.r, s.g, s.b), s.a)
			# Glass shine on top.
			var shine := (p - Vector2(0, -0.5)) / Vector2(0.7, 0.4)
			if shine.length() < 1.0:
				c = c.lerp(Color.WHITE, 0.55 * clampf(0.3 - p.y, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, shine.length())))
			# Bright rim.
			if d > 0.93:
				c = c.lerp(Color(0.85, 0.97, 1.0), 0.7)
			c.a = 1.0 - smoothstep(0.97, 1.0, d)
			out.set_pixel(x, y, c)
	return out


# --- Tingot: chunky pixel art -------------------------------------------------------

## Shrinks the render to a tiny sprite, hard-edged with a few colour steps
## and a dark outline, then blows it back up with square pixels.
func _pixel(render: Image) -> Image:
	const N := 42
	var dark := Color("231a2e")
	var w := render.get_width()
	var small := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	# Average each block of the render (a true box filter, so shading
	# speckle smooths out instead of aliasing).
	for y in N:
		for x in N:
			var acc := Color(0, 0, 0, 0)
			var cover := 0.0
			var cnt := 0.0
			for sy in range(int(float(y) * w / N), int(float(y + 1) * w / N)):
				for sx in range(int(float(x) * w / N), int(float(x + 1) * w / N)):
					var s := render.get_pixel(sx, sy)
					acc += Color(s.r, s.g, s.b, 0) * s.a
					cover += s.a
					cnt += 1.0
			if cover / cnt < 0.5:
				continue
			var c := Color(acc.r / cover, acc.g / cover, acc.b / cover)
			# Few colours: keep the hue, step saturation and brightness.
			if c.v < 0.22:
				c = dark
			else:
				c = Color.from_hsv(roundf(c.h * 24.0) / 24.0, roundf(c.s * 4.0) / 4.0, clampf(roundf(c.v * 6.0) / 6.0, 0.0, 1.0))
			small.set_pixel(x, y, c)
	var src := small.duplicate() as Image
	for y in N:
		for x in N:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and src.get_pixel(q.x, q.y).a > 0.0:
					small.set_pixel(x, y, dark)
					break
	# Blow up with square pixels (6x = 252), centred on the 256 canvas.
	small.resize(N * 6, N * 6, Image.INTERPOLATE_NEAREST)
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	out.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i(2, 2))
	return out


# --- Helpers -----------------------------------------------------------------------

## Bounds of what's drawn (non-transparent pixels).
func _drawn_rect(img: Image) -> Rect2i:
	var x0 := img.get_width()
	var y0 := img.get_height()
	var x1 := -1
	var y1 := -1
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.1:
				continue
			x0 = mini(x0, x)
			y0 = mini(y0, y)
			x1 = maxi(x1, x)
			y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)




## Crop to `r` (may run past the edges: padded with transparency).
func _crop(img: Image, r: Rect2i) -> Image:
	var out := Image.create_empty(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for y in r.size.y:
		for x in r.size.x:
			var sx := r.position.x + x
			var sy := r.position.y + y
			if sx < 0 or sy < 0 or sx >= img.get_width() or sy >= img.get_height():
				continue
			var c := img.get_pixel(sx, sy)
			out.set_pixel(x, y, c)
	return out


## Square it up (centred, transparent padding) with a `margin` fraction, at SIZE.
func _fit(img: Image, margin: float) -> Image:
	var side := maxi(img.get_width(), img.get_height())
	side = int(side * (1.0 + margin * 2.0))
	var sq := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	sq.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((side - img.get_width()) / 2, (side - img.get_height()) / 2))
	sq.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return sq
