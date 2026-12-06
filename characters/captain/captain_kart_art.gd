class_name CaptainKartArt
extends RefCounted
## Draws the Captain (Project Seedling) as kart-driving paper cut-out poses,
## in his game's SVG style: flat fills, a thin ink line, and a thick white
## "paper" border around the whole figure (scripts/captain_look.gd there).
##
## Seedling only has him side-on (walking). For a kart he needs back, three-
## quarter, side and front views, so his parts (egg suit, collar, bubble
## helmet, head, leaf antenna, air tank, nub arms, legs) are placed in 3D
## here, measured off his side-view art, and each view is projected flat.
## Every pose is still a single flat drawing; the driver snaps between them.
##
## Space: X = his right, Y = up, Z = the way he faces; 1 unit = 1 px of his
## 256 px Seedling card. The body's centre sits where it does on that card.
##
## Run tools/gen_captain_art.gd to (re)write characters/captain/art/*.svg.

const SUIT := "#e8833a"
const SUIT_D := "#be6b2f"
const SUIT2 := "#f4d35e"
const HELMET := "#cfeef7"
const RIM := "#8a8f96"
const HAIR := "#4a3020"
const EYE := "#222222"
const SKIN := "#f2d2b0"
const BOOT := "#4a3a30"
const STEM := "#6b6f75"
const LEAF := "#7cc45a"
const CHEEK := "#f0a08a"
const INK := "#2b2b2b"
const CX := 128.0
const CY := 166.0

## View name -> yaw of the camera around him (0 = behind, 180 = in front).
const VIEWS := {"back": 0.0, "back3q": 45.0, "side": 90.0, "front3q": 135.0, "front": 180.0}
## Pose frames: "drive1"/"drive2" (engine jiggle), "cheer" (boost), "hurt" (spun out),
## "star" (star jump: his ramp trick).
const POSES := ["drive1", "drive2", "cheer", "hurt", "star"]

var _a := 0.0   # radians
var _items: Array = []   # [layer, svg]


static func svg(view_yaw_deg: float, pose: String, expr := "neutral") -> String:
	var art := CaptainKartArt.new()
	return art._draw(deg_to_rad(view_yaw_deg), pose, expr)


# --- Projection -----------------------------------------------------------------------

func _p(v: Vector3) -> Vector3:
	var x := v.x * cos(_a) + v.z * sin(_a)
	var z := -v.x * sin(_a) + v.z * cos(_a)
	return Vector3(CX + x, CY - v.y, -z)  # screen x, screen y, depth toward the camera


## How much a surface normal faces the camera (1 = straight at it).
func _facing(n: Vector3) -> float:
	return n.normalized().dot(Vector3(sin(_a), 0.0, -cos(_a)))


## Projected half-width of something with half-sizes hx (along X) and hz (along Z).
func _w(hx: float, hz: float) -> float:
	return sqrt(pow(hx * cos(_a), 2.0) + pow(hz * sin(_a), 2.0))


func _add(layer: float, s: String) -> void:
	_items.append([layer, s])


func _f(x: float) -> String:
	return "%.1f" % x


func _ellipsoid(layer: float, c: Vector3, r: Vector3, fill: String, tilt_deg := 0.0, extra := "") -> void:
	var p := _p(c)
	var rot := tilt_deg * cos(_a)  # a sideways tilt reads fully from behind/in front, not side-on
	var t := ' transform="rotate(%s %s %s)"' % [_f(-rot), _f(p.x), _f(p.y)] if absf(rot) > 0.1 else ""
	_add(layer, '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"%s%s/>' % [_f(p.x), _f(p.y), _f(maxf(_w(r.x, r.z), 1.5)), _f(r.y), fill, t, extra])


func _box(layer: float, c: Vector3, half: Vector3, rad: float, fill: String) -> void:
	var p := _p(c)
	var w := absf(half.x * cos(_a)) + absf(half.z * sin(_a))
	_add(layer, '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % [_f(p.x - w), _f(p.y - half.y), _f(w * 2.0), _f(half.y * 2.0), _f(minf(rad, w)), fill])


## A stick between two points (the antenna stem).
func _stick(layer: float, a: Vector3, b: Vector3, width: float, fill: String) -> void:
	var pa := _p(a)
	var pb := _p(b)
	var d := Vector2(pb.x - pa.x, pb.y - pa.y)
	var ang := rad_to_deg(atan2(d.x, -d.y))
	_add(layer, '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s" transform="rotate(%s %s %s)"/>' % [
		_f(pa.x - width * 0.5), _f(pa.y - d.length()), _f(width), _f(d.length()), _f(width * 0.5), fill, _f(ang), _f(pa.x), _f(pa.y)])


# --- The Captain ------------------------------------------------------------------------

func _draw(a: float, pose: String, expr := "neutral") -> String:
	_a = a
	_items.clear()
	var bob := -2.5 if pose == "drive2" else 0.0  # upper body settles on the second frame
	var up := Vector3(0, bob, 0)
	var body_c := Vector3(0, bob * 0.5, 0)
	var helm_c := Vector3(0, 72, 4) + up
	var head_c := Vector3(0, 66, 12) + up
	var cam := Vector3(sin(a), 0, -cos(a))  # toward the camera

	# Depth-sorted pieces around the body get layers either side of it (10).
	var tank_c := Vector3(0, 11, -47) + up
	var tank_front := _p(tank_c).z > 0.0

	# Legs: sat down, thighs forward into the kart's nose, boots at the pedals
	# (or, in the star jump, flung out wide).
	for side: float in [-1.0, 1.0]:
		if pose == "star":
			var leg := Vector3(30 * side, -50, 8)
			var foot := Vector3(46 * side, -72, 8)
			_ellipsoid(12.0, leg, Vector3(10, 22, 10), SUIT if side > 0 else SUIT_D, 35.0 * side)
			_ellipsoid(12.5, foot, Vector3(10, 9, 12), BOOT)
			continue
		var thigh := Vector3(17 * side, -34, 24)
		var boot := Vector3(19 * side, -40, 50)
		var near := _p(thigh).z > 0.0
		_ellipsoid(12.0 if near else 2.0, thigh, Vector3(11, 10, 24), SUIT if side > 0 else SUIT_D)
		_ellipsoid(12.5 if near else 2.5, boot, Vector3(10, 9, 13), BOOT)

	# Arms (little nubs, like his side art): on the wheel, up in a cheer, or flailing.
	for side: float in [-1.0, 1.0]:
		var c: Vector3
		var r := Vector3(11, 11, 20)
		var tilt := 0.0
		match pose:
			"star":   # flung out wide
				c = Vector3(50 * side, 30, 2) + up
				r = Vector3(11, 22, 11)
				tilt = -58.0 * side
			"cheer":
				c = Vector3(42 * side, 36, 4) + up
				r = Vector3(11, 22, 11)
				tilt = -30.0 * side
			"hurt":
				c = Vector3(44 * side, 26 if side > 0 else 6, 2) + up
				r = Vector3(11, 20, 11)
				tilt = (-55.0 if side > 0 else 70.0) * side
			_:
				c = Vector3(34 * side, 4, 28) + up
		var near := _p(c).z > _p(Vector3(0, c.y, 0)).z - 6.0
		_ellipsoid(13.0 if near else 3.0, c, r, SUIT_D if side < 0 else SUIT, tilt)

	# Body (egg suit), collar ring, chest panel.
	_ellipsoid(10.0, body_c, Vector3(40, 44, 42), SUIT)
	_ellipsoid(11.0, Vector3(0, 24, 2) + up, Vector3(33, 6, 33), RIM)
	var panel_n := Vector3(0, 0.1, 1)
	var pf := _facing(panel_n)
	if pf > 0.08:
		_box(11.5, Vector3(0, 4, 41) + up * 0.5, Vector3(15, 10, 0.5), 4.0, SUIT2)

	# Air tank on his back (with its valve).
	var tl := 14.0 if tank_front else 1.0
	_box(tl, tank_c, Vector3(13, 29, 11), 7.0, SUIT2)
	_box(tl + 0.1, tank_c + Vector3(0, 33, 0), Vector3(9, 5, 6), 3.0, RIM)

	# Leaf antenna poking out of the helmet top.
	var stem_a := helm_c + Vector3(0, 42, 1)
	var stem_b := helm_c + Vector3(0, 74, 9)
	_stick(15.0, stem_a, stem_b, 6.0, STEM)
	_ellipsoid(15.1, stem_b + Vector3(0, 1, 3), Vector3(6, 8, 15), LEAF, 0.0,
		' transform="rotate(%s %s %s)"' % [_f(-25.0 * sin(a)), _f(_p(stem_b + Vector3(0, 1, 3)).x), _f(_p(stem_b + Vector3(0, 1, 3)).y)])

	# Bubble helmet glass, head inside it, face, hair tuft, then rim + shine.
	_ellipsoid(16.0, helm_c, Vector3(48, 48, 48), HELMET)
	_ellipsoid(17.0, head_c, Vector3(31, 31, 31), SKIN)
	_ellipsoid(18.5, head_c + Vector3(0, 27, -5), Vector3(10, 6, 12), HAIR)
	_face(head_c, pose, expr)
	var hp := _p(helm_c)
	_add(19.0, '<circle cx="%s" cy="%s" r="48" fill="none" stroke="%s" stroke-width="5"/>' % [_f(hp.x), _f(hp.y), RIM])
	_add(19.1, '<ellipse cx="%s" cy="%s" rx="12" ry="6" fill="#ffffff" stroke="none" transform="rotate(-30 %s %s)"/>' % [
		_f(hp.x - 22), _f(hp.y - 24), _f(hp.x - 22), _f(hp.y - 24)])

	_items.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var fig := ""
	for it: Array in _items:
		fig += it[1]
	var s := '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="256" height="256" viewBox="0 0 256 256">'
	s += '<!-- Captain (Project Seedling), kart pose "%s", seen from %d deg (0 = behind). Generated by characters/captain/captain_kart_art.gd -->' % [pose, roundi(rad_to_deg(a))]
	s += '<defs><g id="fig">%s</g></defs>' % fig
	s += '<use xlink:href="#fig" stroke="#fffdf6" stroke-width="14" stroke-linejoin="round"/>'
	s += '<use xlink:href="#fig" stroke="%s" stroke-width="3" stroke-linejoin="round"/></svg>' % INK
	return s


## Face features sit on the head sphere and only show on the side facing us.
## `expr` is one of Driver.EXPRESSIONS; the cheer pose always grins and the
## hurt (spun-out) pose always has dizzy X eyes. He has no brows, so moods are
## in his eyelids (skin-coloured cuts across the eye) and his mouth.
func _face(head_c: Vector3, pose: String, expr := "neutral") -> void:
	if pose == "cheer" or pose == "star":
		expr = "happy"
	elif pose == "hurt":
		expr = "dizzy"
	var r := 31.0
	var hp := _p(head_c)
	for side: float in [-1.0, 1.0]:
		var d := Vector3(0.36 * side, 0.2, 0.91).normalized()
		var f := _facing(d)
		if f < 0.12:
			continue
		var p := _p(head_c + _flat(d) * (r - 1.0))
		var sx := maxf(f, 0.3)
		var inner := signf(hp.x - p.x)   # screen direction toward his nose
		if inner == 0.0:
			inner = -side
		match expr:
			"dizzy":  # X eyes
				var w := 5.0 * sx
				_add(18.0, '<path d="M%s %s L%s %s M%s %s L%s %s" fill="none" stroke="%s" stroke-width="2.8" stroke-linecap="round"/>' % [
					_f(p.x - w), _f(p.y - 5), _f(p.x + w), _f(p.y + 5), _f(p.x - w), _f(p.y + 5), _f(p.x + w), _f(p.y - 5), EYE])
			"happy":  # ^ eyes
				var w := 6.0 * sx
				_add(18.0, '<path d="M%s %s Q%s %s %s %s" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % [
					_f(p.x - w), _f(p.y + 3), _f(p.x), _f(p.y - 7), _f(p.x + w), _f(p.y + 3), EYE])
			"wince":  # > <, each pointing in toward his nose
				var w := 5.0 * sx
				_add(18.0, '<path d="M%s %s L%s %s L%s %s" fill="none" stroke="%s" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>' % [
					_f(p.x - inner * w), _f(p.y - 5), _f(p.x + inner * w), _f(p.y), _f(p.x - inner * w), _f(p.y + 5), EYE])
			_:
				var ry := 7.0
				var rx := 5.0
				match expr:
					"excited":
						rx = 6.0; ry = 8.5
					"shocked":
						rx = 5.5; ry = 9.5
				_add(18.0, '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % [_f(p.x), _f(p.y), _f(rx * sx), _f(ry), EYE])
				if expr == "excited" or expr == "shocked":
					_add(18.1, '<circle cx="%s" cy="%s" r="%s" fill="#ffffff" stroke="none"/>' % [_f(p.x - 1.6 * sx), _f(p.y - 3.2), _f(1.7 * sx)])
				# Eyelid: skin cut across the top of the eye. [height from the eye
				# centre (- = higher), slant in px (+ = inner corner lower)].
				var lid := {"determined": [-1.5, 3.0], "smug": [0.5, -0.5], "angry": [-0.5, 5.5], "sad": [-1.5, -5.0]}
				if lid.has(expr):
					var hy: float = lid[expr][0]
					var sl: float = lid[expr][1]
					var w := 9.0 * sx
					var yi := p.y + hy + sl   # inner end
					var yo := p.y + hy - sl   # outer end
					_add(18.2, '<path d="M%s %s L%s %s L%s %s L%s %s Z" fill="%s" stroke="none"/>' % [
						_f(p.x + inner * w), _f(yi), _f(p.x - inner * w), _f(yo), _f(p.x - inner * w), _f(p.y - 14), _f(p.x + inner * w), _f(p.y - 14), SKIN])
		# Cheeks
		var cd := Vector3(0.62 * side, -0.22, 0.75).normalized()
		var cf := _facing(cd)
		if cf > 0.15:
			var cp := _p(head_c + _flat(cd) * (r - 1.0))
			_add(17.5, '<ellipse cx="%s" cy="%s" rx="%s" ry="5" fill="%s" stroke="none"/>' % [_f(cp.x), _f(cp.y), _f(5.0 * maxf(cf, 0.3)), CHEEK])
	# Mouth: drawn through three points on the sphere so it wraps in every view.
	var ml := Vector3(-0.27, -0.42, 0.87).normalized()
	var mr := Vector3(0.27, -0.42, 0.87).normalized()
	var mm := Vector3(0, -0.55, 0.83).normalized()
	if _facing(mm) < 0.12:
		return
	var a := _p(head_c + _flat(ml) * r)
	var b := _p(head_c + _flat(mr) * r)
	var m := _p(head_c + _flat(mm) * r)
	if _facing(ml) < 0.0:
		a = m.lerp(b, -0.4)
	if _facing(mr) < 0.0:
		b = m.lerp(a, -0.4)
	var line := '<path d="%s" fill="none" stroke="%s" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>'
	match expr:
		"happy", "excited":  # open grin
			var low := _p(head_c + _flat(Vector3(0, -0.75, 0.66).normalized()) * r)
			var deep := 14.0 if expr == "excited" else 10.0
			_add(18.0, '<path d="M%s %s Q%s %s %s %s Z" fill="#ffffff" stroke="%s" stroke-width="2"/>' % [
				_f(a.x), _f(a.y), _f(low.x), _f(low.y + deep), _f(b.x), _f(b.y), INK])
		"dizzy":  # wobbly line
			var pts := ""
			for k in 7:
				var q := a.lerp(b, k / 6.0)
				pts += "%s%s %s " % ["M" if k == 0 else "L", _f(q.x), _f(q.y + 1.5 + (2.5 if k % 2 == 0 else -2.5))]
			_add(18.0, line % [pts, INK])
		"shocked":  # round "o"
			_add(18.0, '<ellipse cx="%s" cy="%s" rx="%s" ry="7" fill="%s"/>' % [_f(m.x), _f(m.y + 2), _f(maxf(5.5 * _facing(mm), 2.0)), INK])
		"determined":  # firm flat line
			var a2 := a.lerp(m, 0.25)
			var b2 := b.lerp(m, 0.25)
			_add(18.0, line % ["M%s %s L%s %s" % [_f(a2.x), _f(a2.y + 2), _f(b2.x), _f(b2.y + 2)], INK])
		"smug":  # one-sided smirk
			_add(18.0, line % ["M%s %s Q%s %s %s %s" % [_f(a.x), _f(a.y + 2), _f(m.x), _f(m.y + 2), _f(b.x), _f(b.y - 4)], INK])
		"angry", "wince":  # gritted teeth
			var a2 := a.lerp(m, 0.15)
			var b2 := b.lerp(m, 0.15)
			var tt := minf(a2.y, b2.y) - 1.0
			_add(18.0, '<path d="M%s %s L%s %s L%s %s L%s %s Z" fill="#ffffff" stroke="%s" stroke-width="2"/>' % [
				_f(a2.x), _f(tt), _f(b2.x), _f(tt), _f(b2.x), _f(tt + 7), _f(a2.x), _f(tt + 7), INK])
			_add(18.1, line % ["M%s %s L%s %s" % [_f(a2.x), _f(tt + 3.5), _f(b2.x), _f(tt + 3.5)], INK])
		"sad":  # frown
			_add(18.0, line % ["M%s %s Q%s %s %s %s" % [_f(a.x), _f(a.y + 5), _f(m.x), _f(m.y - 5), _f(b.x), _f(b.y + 5)], INK])
		_:  # neutral smile
			_add(18.0, line % ["M%s %s Q%s %s %s %s" % [_f(a.x), _f(a.y), _f(m.x), _f(m.y + 4), _f(b.x), _f(b.y)], INK])


## His Seedling side art cheats the face round toward the viewer (the eye sits
## well inside the head outline), so features hug a flatter face.
func _flat(d: Vector3) -> Vector3:
	return Vector3(d.x, d.y, d.z * 0.55)
