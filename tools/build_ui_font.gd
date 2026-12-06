extends SceneTree
## Builds G-Kart's UI font from Bingit Hockey's hand-drawn marker glyphs
## (copied into ui/font/glyphs/). Same packing as Bingit's own builder, but
## recoloured: white fill with a dark navy outline, so a label's font_color
## tints the fill and the outline stays dark and readable.
##   godot --headless --path . -s res://tools/build_ui_font.gd

const SOURCE_DIR := "res://ui/font/glyphs"
const OUT_DIR := "res://ui/font"
const OUTLINE := Color("1b1b40")
const PUNCTUATION := {
	"apostrophe": "'", "backslash": "\\", "colon": ":", "comma": ",",
	"exclamation": "!", "forwardslash": "/", "hyphen": "-", "percent": "%",
	"period": ".", "question": "?", "quotation": "\"", "semicolon": ";",
}
const LETTER_SPACING := 0.04
const SPACE_WIDTH := 0.35
const FALLBACK_FONT_NAMES := ["Segoe UI Black", "Arial Black", "Arial"]


func _initialize() -> void:
	var glyphs := _load_glyphs()
	var cell: int = glyphs.values()[0].get_width()
	var chars: Array = glyphs.keys()
	chars.sort()
	var columns := ceili(sqrt(chars.size()))
	var rows := ceili(float(chars.size()) / columns)
	var atlas := Image.create_empty(columns * cell, rows * cell, false, Image.FORMAT_RGBA8)
	var matrix := {}
	for i in chars.size():
		var c: String = chars[i]
		var image: Image = glyphs[c]
		image.convert(Image.FORMAT_RGBA8)
		_recolour(image)
		var cell_pos := Vector2i((i % columns) * cell, (i / columns) * cell)
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), cell_pos)
		var ink := image.get_used_rect()
		matrix[c] = {"rect": [cell_pos.x, cell_pos.y, cell, cell],
			"ink": [cell_pos.x + ink.position.x, cell_pos.y + ink.position.y, ink.size.x, ink.size.y]}
	var baseline := _find_baseline(matrix)
	atlas.save_png(OUT_DIR + "/ui_font_atlas.png")
	var font := _build_font(atlas, matrix, cell, baseline)
	ResourceSaver.save(font, OUT_DIR + "/ui_font.res", ResourceSaver.FLAG_COMPRESS)
	print("UI font: %d glyphs, cell %d, baseline %d" % [chars.size(), cell, baseline])
	quit()


## Light-blue fill -> white, blue outline -> navy (by brightness, so the
## anti-aliased edges blend smoothly).
func _recolour(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var p := image.get_pixel(x, y)
			if p.a <= 0.0:
				continue
			var t := clampf((p.get_luminance() - 0.70) / 0.12, 0.0, 1.0)
			var c := OUTLINE.lerp(Color.WHITE, t)
			c.a = p.a
			image.set_pixel(x, y, c)


func _load_glyphs() -> Dictionary:
	var glyphs := {}
	var dir := DirAccess.open(SOURCE_DIR)
	for file in dir.get_files():
		if file.get_extension().to_lower() != "png":
			continue
		var base := file.get_basename()
		var c: String = base if base.length() == 1 else PUNCTUATION.get(base.to_lower(), "")
		if c == "":
			continue
		var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE_DIR.path_join(file)))
		if image != null:
			glyphs[c.to_upper()] = image
	return glyphs


func _find_baseline(matrix: Dictionary) -> int:
	var bottoms: Array[int] = []
	for c: String in matrix:
		if c >= "A" and c <= "Z":
			var ink: Array = matrix[c]["ink"]
			bottoms.append(ink[1] + ink[3] - int(matrix[c]["rect"][1]))
	bottoms.sort()
	return bottoms[bottoms.size() / 2]


func _build_font(atlas: Image, matrix: Dictionary, cell: int, baseline: int) -> FontFile:
	var font := FontFile.new()
	font.fixed_size = cell
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.generate_mipmaps = true
	var size := Vector2i(cell, 0)
	font.set_texture_image(0, size, 0, atlas)
	font.set_cache_ascent(0, cell, baseline)
	font.set_cache_descent(0, cell, cell - baseline)
	for c: String in matrix:
		var ink: Array = matrix[c]["ink"]
		var uv := Rect2(ink[0], matrix[c]["rect"][1], ink[2], cell)
		var codes: Array[int] = [c.unicode_at(0)]
		if c.to_lower() != c:
			codes.append(c.to_lower().unicode_at(0))
		for code in codes:
			font.set_glyph_texture_idx(0, size, code, 0)
			font.set_glyph_uv_rect(0, size, code, uv)
			font.set_glyph_size(0, size, code, uv.size)
			font.set_glyph_offset(0, size, code, Vector2(0, -baseline))
			font.set_glyph_advance(0, cell, code, Vector2(ink[2] + cell * LETTER_SPACING, 0))
	font.set_glyph_texture_idx(0, size, 32, -1)
	font.set_glyph_size(0, size, 32, Vector2.ZERO)
	font.set_glyph_advance(0, cell, 32, Vector2(cell * SPACE_WIDTH, 0))
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(FALLBACK_FONT_NAMES)
	font.fallbacks = [fallback]
	return font
