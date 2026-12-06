class_name UIStyle
extends RefCounted
## G-Kart's look for screen UI: Bingit Hockey's hand-drawn marker font
## (recoloured white with a navy outline, so font_color tints the fill), the
## Old English Five logo font, Fredoka for numbers and Nunito for small
## text (both SIL Open Font License), chunky navy panels with coloured rims, and
## driver portraits.

const FONT := preload("res://ui/font/ui_font.res")
const LOGO_FONT := preload("res://fonts/old_english_five/OldEnglishFive.ttf")
const FREDOKA_FILE := preload("res://fonts/fredoka/Fredoka[wdth,wght].ttf")
const NUNITO_FILE := preload("res://fonts/nunito/Nunito[wght].ttf")

const NAVY := Color("1b1b40")
const PANEL := Color(0.09, 0.1, 0.27, 0.82)
const GOLD := Color("ffd23f")
const SILVER := Color("dfe8f5")
const BRONZE := Color("f0a35e")
const ICE := Color("bfe6ff")
const RED := Color("ff5a5a")
const GREEN := Color("6fe36f")

const SUFFIX := ["ST", "ND", "RD"]

static var _portraits := {}
static var _num_font: FontVariation
static var _small_font: FontVariation


## Fredoka SemiBold with even-width digits: clocks and times.
static func num_font() -> FontVariation:
	if _num_font == null:
		_num_font = _variation(FREDOKA_FILE, 600, true)
	return _num_font


## Nunito ExtraBold: small, readable text (game names, hints, descriptions).
static func small_font() -> FontVariation:
	if _small_font == null:
		_small_font = _variation(NUNITO_FILE, 800, false)
	return _small_font


static func _variation(file: FontFile, weight: int, tabular: bool) -> FontVariation:
	var ts := TextServerManager.get_primary_interface()
	var v := FontVariation.new()
	v.base_font = file
	v.variation_opentype = {ts.name_to_tag("wght"): weight}
	if tabular:
		v.opentype_features = {ts.name_to_tag("tnum"): 1}
	return v


## A label in the marker font. (The outline is drawn into the glyphs.)
static func label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A label for numbers (timers, times), outlined to match the marker font.
static func num_label(text: String, size: int, color := Color.WHITE) -> Label:
	return _outlined(text, num_font(), size, color)


## A label for small text, outlined to match the marker font.
static func small_label(text: String, size: int, color := Color.WHITE) -> Label:
	return _outlined(text, small_font(), size, color)


static func _outlined(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", NAVY)
	l.add_theme_constant_override("outline_size", maxi(roundi(size * 0.22), 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A label in the logo font, with a thick navy outline.
static func logo_label(text: String, size: int, color := GOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", LOGO_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", NAVY)
	l.add_theme_constant_override("outline_size", maxi(size / 7, 6))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_y", maxi(size / 18, 3))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Rounded navy panel with a coloured rim and a drop shadow.
static func panel_box(rim := Color(1, 1, 1, 0.9), radius := 18, rim_width := 4, fill := PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = rim
	sb.set_border_width_all(rim_width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


static func panel(rim := Color(1, 1, 1, 0.9), radius := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_box(rim, radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func place_color(place: int) -> Color:
	return [GOLD, SILVER, BRONZE][place] if place < 3 else Color.WHITE


## "1", "ST" for place index 0.
static func place_parts(place: int) -> PackedStringArray:
	var n := place + 1
	var suffix := "TH"
	if (n % 100) / 10 != 1 and n % 10 >= 1 and n % 10 <= 3:
		suffix = SUFFIX[n % 10 - 1]
	return PackedStringArray([str(n), suffix])


static func portrait(id: String) -> Texture2D:
	if not _portraits.has(id):
		var path := "res://ui/portraits/%s.png" % id
		_portraits[id] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[id]


static func time_text(s: float) -> String:
	if s < 0.0:
		return "-:--.--"
	return "%d:%05.2f" % [int(s / 60.0), fmod(s, 60.0)]


## Scale pop: overshoot then settle (pivot should be at the control's centre).
static func pop(c: Control, from := 1.6) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
