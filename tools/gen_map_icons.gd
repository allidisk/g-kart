extends SceneTree
## Makes the minimap's face icons (ui/map_icons/<id>.png): every driver in
## ONE uniform 2D clip-art style (unlike the HUD portraits, which follow each
## home game's look). From the 3D head renders in ui/portraits_raw/ (made by
## tools/gen_portraits.gd): cropped to the head, shrunk, flattened to a few
## solid colours (no shading gradients), specks cleaned up, then a white
## sticker rim and a thick navy outline round the silhouette.
##   godot --headless --path . --script res://tools/gen_map_icons.gd

const RAW := "res://ui/portraits_raw/%s.png"
const OUT := "res://ui/map_icons/%s.png"
## Working size of the face (px) and the final icon size.
const WORK := 84
const SIZE := 112
## Flat colours per face.
const COLOURS := 6
const RIM := 4      # white sticker rim (px, at final size)
const LINE := 5     # navy outline outside it
const NAVY := Color("1b1b40")
## How much of the render (from the top of the silhouette) is "the face", as
## a share of the image: [height share, extra zoom]. Default fits most.
const CROP := {"helbob": 0.8, "tingot": 0.75, "share_dude": 0.7, "aero_guard": 0.5,
	"arlo": 0.6, "zip": 0.66, "servo": 0.75, "kip": 0.9, "robin": 0.55, "swat": 0.55, "construction": 0.55,
	"jojo": 0.92, "nai": 0.85, "twan": 0.68, "hendrix": 0.78, "elec": 0.68}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui/map_icons"))
	for file in DirAccess.get_files_at("res://ui/portraits_raw"):
		if not file.ends_with(".png"):
			continue
		var id := file.get_basename()
		var img := Image.load_from_file(ProjectSettings.globalize_path(RAW % id))
		if img == null:
			push_error("no render for " + id)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var out := _icon(img, float(CROP.get(id, 0.68)))
		out.save_png(OUT % id)
		print("icon ", id)
	quit()


func _icon(src: Image, share: float) -> Image:
	# Crop: a square from the top of the silhouette, centred on it.
	var used := src.get_used_rect()
	var side := int(src.get_height() * share)
	var cx := used.get_center().x
	var r := Rect2i(int(cx - side * 0.5), used.position.y - 4, side, side)
	var face := Image.create(side, side, false, Image.FORMAT_RGBA8)
	face.blit_rect(src, r, Vector2i.ZERO)
	face.resize(WORK, WORK, Image.INTERPOLATE_LANCZOS)
	_flatten(face)
	_clean(face)
	# Onto the final canvas with room for the rim and outline.
	var pad := RIM + LINE + 2
	var inner := SIZE - pad * 2
	face.resize(inner, inner, Image.INTERPOLATE_NEAREST)
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var mask := PackedByteArray()
	mask.resize(SIZE * SIZE)
	for y in inner:
		for x in inner:
			if face.get_pixel(x, y).a > 0.5:
				mask[(y + pad) * SIZE + x + pad] = 1
	mask = _largest(mask)   # (no stray bits: a hand or wheel poking into the crop)
	var rim := _grow(mask, RIM)
	var line := _grow(rim, LINE)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			if mask[i]:
				var c := face.get_pixel(x - pad, y - pad)
				c.a = 1.0
				out.set_pixel(x, y, c)
			elif rim[i]:
				out.set_pixel(x, y, Color.WHITE)
			elif line[i]:
				out.set_pixel(x, y, NAVY)
	return out


## Flat colour: k-means over the opaque pixels, each pixel snapped to its
## cluster's colour (a touch brighter and more saturated, like clip art).
func _flatten(img: Image) -> void:
	var px: Array[Color] = []
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				px.append(c)
	if px.is_empty():
		return
	var centres: Array[Color] = []
	for k in COLOURS:
		centres.append(px[int(float(k) / COLOURS * px.size())])
	for it in 12:
		var sums: Array[Vector4] = []
		sums.resize(COLOURS)
		for k in COLOURS:
			sums[k] = Vector4.ZERO
		for c in px:
			var k := _nearest(centres, c)
			sums[k] += Vector4(c.r, c.g, c.b, 1.0)
		for k in COLOURS:
			if sums[k].w > 0.0:
				centres[k] = Color(sums[k].x / sums[k].w, sums[k].y / sums[k].w, sums[k].z / sums[k].w)
	for k in COLOURS:
		var c := centres[k]
		centres[k] = Color.from_hsv(c.h, minf(c.s * 1.15, 1.0), minf(c.v * 1.08 + 0.03, 1.0))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				img.set_pixel(x, y, centres[_nearest(centres, c)])
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))


func _nearest(centres: Array[Color], c: Color) -> int:
	var best := 0
	var bd := INF
	for k in centres.size():
		var d := Vector3(c.r - centres[k].r, c.g - centres[k].g, c.b - centres[k].b).length_squared()
		if d < bd:
			bd = d
			best = k
	return best


## Majority filter: a lone pixel takes its neighbours' colour (no specks).
func _clean(img: Image) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var me := src.get_pixel(x, y)
			if me.a < 0.5:
				continue
			var counts := {}
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var c := src.get_pixel(x + dx, y + dy)
					if c.a > 0.5:
						counts[c.to_html()] = int(counts.get(c.to_html(), 0)) + 1
			var best := me.to_html()
			for key: String in counts:
				if int(counts[key]) > int(counts.get(best, 0)):
					best = key
			if int(counts.get(me.to_html(), 0)) <= 2:
				img.set_pixel(x, y, Color.html(best))


## Only the biggest connected blob of the mask.
func _largest(mask: PackedByteArray) -> PackedByteArray:
	var label := PackedInt32Array()
	label.resize(SIZE * SIZE)
	var best := 0
	var best_n := 0
	var next := 0
	for start in SIZE * SIZE:
		if not mask[start] or label[start] != 0:
			continue
		next += 1
		var n := 0
		var stack := [start]
		label[start] = next
		while not stack.is_empty():
			var i: int = stack.pop_back()
			n += 1
			var x := i % SIZE
			var y := i / SIZE
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < SIZE and ny < SIZE:
					var j := ny * SIZE + nx
					if mask[j] and label[j] == 0:
						label[j] = next
						stack.append(j)
		if n > best_n:
			best_n = n
			best = next
	var out := PackedByteArray()
	out.resize(SIZE * SIZE)
	for i in SIZE * SIZE:
		out[i] = 1 if label[i] == best else 0
	return out


## The mask grown outward by `r` px (a round brush).
func _grow(mask: PackedByteArray, r: int) -> PackedByteArray:
	var out := mask.duplicate()
	for y in SIZE:
		for x in SIZE:
			if not mask[y * SIZE + x]:
				continue
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if dx * dx + dy * dy > r * r:
						continue
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and ny >= 0 and nx < SIZE and ny < SIZE:
						out[ny * SIZE + nx] = 1
	return out
