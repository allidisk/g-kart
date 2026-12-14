extends SceneTree
## Makes the item icons that aren't copied straight from a game, each drawn
## in the style of the item's own game (not one uniform G-Kart style):
##   Bingit Hockey    - Bingit's own 48px icons, copied in (not made here)
##   Project Echo     - glossy Frutiger Aero orbs (Echo's Aero.orb shading)
##   Project Hop      - paper cut-outs: flat colour, thick black line, white paper edge
##   Project Seedling - Seedling's sticker icons (Plant Bait and Captain's
##                      Whistle copied from its art/icons; Sprout Swarm drawn to match)
##   Share Simulator  - 24px pixel art in its UI palette, thin deep-purple outline
##   Tingot Clicker   - tiny 16px pixel art, dark outline
##   Arena Cards      - one of its cards: dark panel, purple Epic border, bold glyph
##   Small Round World - its HUD and dialogue icons: the Leap Star copied in, Star
##                      Pieces drawn like its counter (rainbow facets, dark line)
## Run: godot --headless --path . --script res://tools/gen_item_icons.gd

const OUT := "res://items/icons/%s.png"
const SRC := "res://items/icons_src/%s.svg"


func _init() -> void:
	# Seedling (stickers): copied SVGs rasterised, plus our Sprout Swarm.
	_save(_svg_file("plant_bait"), "plant_bait")
	_save(_svg_file("captains_whistle"), "captains_whistle")
	_save(_svg(_sticker(_sprout_swarm(), "#2b2b2b", 2.2, 7.0)), "sprout_swarm")
	# Hop (paper).
	_save(_svg(_sticker(_metronome(), "#111111", 3.4, 7.0)), "beat_boost")
	_save(_svg(_sticker(_paper_plane(), "#111111", 3.4, 7.0)), "paper_plane")
	# Echo (Aero orbs).
	_save(_orb_icon(Color("6fdcff"), _bubble_glyph()), "aero_bubble")
	_save(_orb_icon(Color("1f9bb8"), _sonar_glyph()), "sonar_pulse")
	# Share Simulator (pixel, its palette).
	_save(_pixel_out(_beverage(), SHARE_LINE, 2), "emergency_beverage")
	_save(_pixel_out(_chips(), SHARE_LINE, 2), "bag_of_chips")
	# Tingot Clicker (tiny pixel).
	_save(_pixel_out(_coin(), TINGOT_LINE, 3), "double_or_nothing")
	_save(_pixel_out(_stopwatch(), TINGOT_LINE, 3), "slow_mo")
	# Arena Cards (cards).
	_save(_svg(_card(_hook_glyph())), "grappling_hook")
	_save(_svg(_card(_bolt_glyph())), "chain_lightning")
	# Small Round World.
	var star := _svg_file("leap_star", 2.0)
	_save(star, "leap_star")
	_save(_svg(_star_pieces()), "star_pieces")
	quit()


func _save(img: Image, id: String) -> void:
	img.save_png(ProjectSettings.globalize_path(OUT % id))
	print("wrote ", OUT % id)


# --- SVG stickers / paper ----------------------------------------------------------

func _svg_file(id: String, zoom := 1.0) -> Image:
	return _svg(FileAccess.get_file_as_string(SRC % id), zoom)


func _svg(text: String, zoom := 1.0) -> Image:
	var img := Image.new()
	img.load_svg_from_string(text, zoom)
	img.convert(Image.FORMAT_RGBA8)
	return img


## The layered-stroke trick Seedling's icons use: a fat light border, then
## the dark line, then the flat fills, all from one shape group.
func _sticker(fig: String, line: String, line_w: float, border_w: float) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="128" height="128" viewBox="0 0 64 64">
<defs><g id="fig">%s</g></defs>
<use xlink:href="#fig" stroke="#fffdf6" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>
<use xlink:href="#fig" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>
<use xlink:href="#fig"/>
</svg>""" % [fig, border_w, line, line_w]


## Three little sprouts (Seedling's sprout, shrunk) running in a line.
func _sprout_swarm() -> String:
	var out := ""
	for s: Array in [[18.0, 40.0, 0.36], [44.0, 36.0, 0.36], [31.0, 20.0, 0.32]]:
		out += """<g transform="translate(%s %s) scale(%s) translate(-64 -70)">
<rect x="61" y="24" width="6" height="24" rx="3" fill="#4f9a34"/>
<path d="M64 28 C50 10 32 13 28 22 C38 34 54 34 64 28 Z" fill="#6cc24a"/>
<path d="M64 28 C78 8 98 11 102 19 C92 33 74 34 64 28 Z" fill="#86dc5c"/>
<path d="M64 44 C92 44 100 70 98 88 C96 108 82 116 64 116 C46 116 32 108 30 88 C28 70 36 44 64 44 Z" fill="#b5e27a"/>
<ellipse cx="72" cy="76" rx="6" ry="9" fill="#222222"/>
<ellipse cx="90" cy="76" rx="6" ry="9" fill="#222222"/>
</g>""" % [s[0], s[1], s[2]]
	return out


## Hop's Beat Boost: a metronome mid-swing, in Hop's green and blue.
func _metronome() -> String:
	return """<path d="M22 56 L42 56 L36 10 L28 10 Z" fill="#2a78d6"/>
<path d="M25 50 L39 50 L35 18 L29 18 Z" fill="#f3efe2"/>
<path d="M32 46 L44 14" fill="none"/>
<rect x="37" y="22" width="9" height="7" rx="2" fill="#2ed99b" transform="rotate(22 41.5 25.5)"/>
<path d="M50 14 Q55 18 52 24 M54 8 Q61 15 57 24" fill="none"/>"""


## Hop's Paper Plane: folded paper, darker underside.
func _paper_plane() -> String:
	return """<path d="M6 30 L58 10 L30 54 L26 36 Z" fill="#f3efe2"/>
<path d="M26 36 L58 10 L30 54 Z" fill="#d9d2bd"/>
<path d="M26 36 L58 10" fill="none"/>
<path d="M4 50 Q10 46 14 48" fill="none"/>"""


# --- Echo: Aero orbs ----------------------------------------------------------------

## Project Echo's orb (same shading as its scripts/aero.gd), 128px, with a
## white glyph laid on before the glass shine.
func _orb_icon(color: Color, glyph_svg: String) -> Image:
	const S := 128
	var glyph := _svg(glyph_svg)
	var img := Image.create_empty(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / S * 2.0 - Vector2.ONE
			var d := p.length()
			if d > 1.0:
				continue
			var c := color.darkened(0.45 * smoothstep(0.2, 1.0, d))
			c = c.lerp(color.lightened(0.6), 0.75 * (1.0 - smoothstep(0.0, 0.8, (p - Vector2(0, 0.65)).length())))
			var g := glyph.get_pixel(x, y)
			c = c.lerp(Color(g.r, g.g, g.b), g.a * 0.95)
			var shine := (p - Vector2(0, -0.45)) / Vector2(0.72, 0.45)
			if shine.length() < 1.0:
				c = c.lerp(Color.WHITE, 0.7 * clampf(0.35 - p.y, 0.0, 1.0))
			c.a = 1.0 - smoothstep(0.94, 1.0, d)
			img.set_pixel(x, y, c)
	return img


func _bubble_glyph() -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">
<circle cx="32" cy="35" r="16" fill="none" stroke="#ffffff" stroke-width="3.5"/>
<path d="M22 31 Q24 24 31 22" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round"/>
<circle cx="47" cy="19" r="4" fill="none" stroke="#ffffff" stroke-width="2.5"/>
</svg>"""


func _sonar_glyph() -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">
<circle cx="32" cy="38" r="4" fill="#ffffff"/>
<path d="M22 30 A13 13 0 0 1 42 30" fill="none" stroke="#ffffff" stroke-width="3.5" stroke-linecap="round"/>
<path d="M15 24 A22 22 0 0 1 49 24" fill="none" stroke="#ffffff" stroke-width="3.5" stroke-linecap="round" opacity="0.8"/>
<path d="M9 18 A31 31 0 0 1 55 18" fill="none" stroke="#ffffff" stroke-width="3.5" stroke-linecap="round" opacity="0.55"/>
</svg>"""


# --- Pixel art (Share Simulator, Tingot Clicker) -----------------------------------

const SHARE_LINE := Color("23124f")
const TINGOT_LINE := Color("231a2e")


## Adds a 1px outline round the drawing, then scales it up with square pixels.
func _pixel_out(img: Image, line: Color, scale: int) -> Image:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, line)
					break
	img.resize(w * scale, h * scale, Image.INTERPOLATE_NEAREST)
	return img


func _fill(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(r, c)


## Share Sim's Emergency Beverage: a pink can, orange band, bolt.
func _beverage() -> Image:
	var img := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
	var pink := Color("ff4f8b")
	var pink_d := Color("c93a72")
	var orange := Color("ffb13b")
	var silver := Color("d7d3e8")
	_fill(img, Rect2i(7, 4, 10, 17), pink)
	_fill(img, Rect2i(15, 4, 2, 17), pink_d)
	_fill(img, Rect2i(8, 2, 8, 2), silver)
	_fill(img, Rect2i(8, 21, 8, 1), silver)
	_fill(img, Rect2i(7, 9, 10, 6), orange)
	_fill(img, Rect2i(8, 5, 1, 3), Color("ff9cc0"))
	for p: Vector2i in [Vector2i(12, 9), Vector2i(11, 10), Vector2i(10, 11), Vector2i(11, 11), Vector2i(12, 11), Vector2i(13, 11), Vector2i(12, 12), Vector2i(11, 13), Vector2i(10, 14)]:
		img.set_pixelv(p, SHARE_LINE)
	return img


## Share Sim's Bag of Chips: crimped purple bag, a big chip on the front.
func _chips() -> Image:
	var img := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
	var purple := Color("b45cff")
	var purple_d := Color("8a3fd1")
	var chip := Color("ffb13b")
	var chip_d := Color("e08a1e")
	_fill(img, Rect2i(5, 4, 14, 17), purple)
	_fill(img, Rect2i(16, 4, 3, 17), purple_d)
	# Crimped edges (zigzag) top and bottom.
	for x in range(5, 19):
		img.set_pixel(x, 3 if x % 2 == 0 else 4, purple_d)
		img.set_pixel(x, 21 if x % 2 == 0 else 20, purple_d)
	_fill(img, Rect2i(5, 6, 14, 2), Color("ff4f8b"))
	# A chip.
	for y in range(10, 18):
		for x in range(7, 17):
			var d := Vector2(x - 11.5, (y - 13.5) * 1.25).length()
			if d < 4.6:
				img.set_pixel(x, y, chip if d < 3.6 else chip_d)
	img.set_pixel(10, 12, chip_d)
	img.set_pixel(13, 14, chip_d)
	return img


## Tingot's Double or Nothing: a gold coin with a question mark.
func _coin() -> Image:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var gold := Color("ffd23f")
	var light := Color("fff09a")
	var dark := Color("c98a1c")
	for y in 16:
		for x in 16:
			var p := Vector2(x - 7.5, y - 7.5)
			if p.length() < 6.6:
				var c := gold
				if p.x + p.y < -5.0:
					c = light
				elif p.x + p.y > 5.0:
					c = dark
				img.set_pixel(x, y, c)
	# "?"
	for p: Vector2i in [Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4), Vector2i(9, 5), Vector2i(9, 6), Vector2i(8, 7), Vector2i(7, 8), Vector2i(7, 9), Vector2i(7, 11)]:
		img.set_pixelv(p, dark)
	return img


## Tingot's Slow-Mo Replay: a stopwatch.
func _stopwatch() -> Image:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var red := Color("e8413c")
	var face := Color("fff6e8")
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 8.5).length()
			if d < 6.0:
				img.set_pixel(x, y, face if d < 4.6 else red)
	_fill(img, Rect2i(6, 1, 4, 1), red)
	_fill(img, Rect2i(7, 2, 2, 1), Color("8a96aa"))
	# Hands.
	img.set_pixel(7, 6, TINGOT_LINE)
	img.set_pixel(7, 7, TINGOT_LINE)
	img.set_pixel(7, 8, TINGOT_LINE)
	img.set_pixel(8, 8, TINGOT_LINE)
	img.set_pixel(9, 8, TINGOT_LINE)
	return img


# --- Arena Cards --------------------------------------------------------------------

## One of its cards (hud.gd: near-black blue panel, border in the rarity's
## colour). Both of ours are Epics there, so both have the purple border.
func _card(glyph: String) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">
<g transform="rotate(-5 32 32)">
<rect x="9" y="3" width="46" height="58" rx="5" fill="#141721" stroke="#0a0b10" stroke-width="4"/>
<rect x="9" y="3" width="46" height="58" rx="5" fill="#141721" stroke="#cc66ff" stroke-width="2.6"/>
<rect x="18" y="53.5" width="28" height="2.6" rx="1.3" fill="#cc66ff"/>
%s
</g></svg>""" % glyph


func _hook_glyph() -> String:
	var hook := """<path d="M20 12 L29 23"/><path d="M29 23 L36 32"/>
<path d="M36 32 L40.5 37.5"/><path d="M48 31 Q50 43 40 44 Q29 45 27 34"/><path d="M40.5 37.5 L41 44"/>"""
	return """<g fill="none" stroke-linecap="round" stroke-linejoin="round">
<g stroke="#000000" stroke-width="8">%s</g>
<path d="M14 11 Q17 7 20 12 L29 23" stroke="#a58bd6" stroke-width="3.6"/>
<path d="M29 23 L40.5 37.5 L41 44 M48 31 Q50 43 40 44 Q29 45 27 34" stroke="#dfe6ef" stroke-width="4.6"/>
<path d="M28 24 L31.5 28.3" stroke="#cc66ff" stroke-width="6"/></g>""" % hook


func _bolt_glyph() -> String:
	return """<path d="M36 8 L19 31 L29 32 L23 49 L45 24 L34 23 L41 8 Z" fill="#99d9ff" stroke="#2f6fd0" stroke-width="2.4" stroke-linejoin="round"/>
<path d="M36.5 11 L24 28.5 L32.5 29.3 L29 40 L40 26 L30.5 25 L38 11 Z" fill="#f2fbff"/>
<g fill="none" stroke="#99d9ff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
<path d="M17 14 L21 17 L18 20 L22 23"/><path d="M47 33 L43 36 L47 39 L43 43"/></g>"""


# --- Small Round World --------------------------------------------------------------

## Star Pieces as its counter draws them (hud_icon.gd): a crystal shard, a
## fan of rainbow facets in a dark line. Three of them here: a handful.
func _star_pieces() -> String:
	var shard: Array[Vector2] = [Vector2(0, -22), Vector2(13, -6), Vector2(10, 14), Vector2(-2, 21), Vector2(-12, 9), Vector2(-11, -9)]
	var out := ""
	for s: Array in [[Vector2(18, 40), 0.72, -0.35, 0.55], [Vector2(46, 41), 0.72, 0.4, 0.25], [Vector2(32, 25), 0.95, 0.06, 0.0]]:
		var pts: Array[Vector2] = []
		for p in shard:
			pts.append((s[0] as Vector2) + (p * float(s[1])).rotated(float(s[2])))
		var mid := (s[0] as Vector2) + Vector2(1, 1)
		var ring := ""
		for p in pts:
			ring += "%.1f,%.1f " % [p.x, p.y]
		out += '<polygon points="%s" fill="#2a2140" stroke="#2a2140" stroke-width="5" stroke-linejoin="round"/>' % ring
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var c := Color.from_hsv(fmod(i / 6.0 + float(s[3]), 1.0), 0.6, 1.0)
			out += '<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#%s" stroke="#%s" stroke-width="0.4"/>' % [mid.x, mid.y, a.x, a.y, b.x, b.y, c.to_html(false), c.to_html(false)]
	return """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">%s</svg>""" % out
