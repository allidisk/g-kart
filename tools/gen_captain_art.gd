extends SceneTree
## Writes the Captain's kart poses to characters/captain/art/<view>_<pose>.svg,
## plus expression faces for the driving poses in the views where his face
## shows: <view>_<pose>_<expression>.svg. Also saves a PNG contact sheet of the
## poses (user arg 1) and of the front-view expressions (user arg 2). Run:
##   godot --headless --path . --script res://tools/gen_captain_art.gd -- <sheet.png> <faces.png>
## (afterwards set svg/scale=2.0 and mipmaps/generate=true in the .import files.)

const FACE_VIEWS := ["side", "front3q", "front"]
const DRIVE_POSES := ["drive1", "drive2"]


func _init() -> void:
	var dir := "res://characters/captain/art"
	DirAccess.make_dir_recursive_absolute(dir)
	var args := OS.get_cmdline_user_args()
	var sheet := Image.create(256 * CaptainKartArt.POSES.size(), 256 * CaptainKartArt.VIEWS.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("bfe3a8"))
	var row := 0
	for view: String in CaptainKartArt.VIEWS:
		var col := 0
		for pose: String in CaptainKartArt.POSES:
			_blit(sheet, _write(dir, "%s_%s" % [view, pose], CaptainKartArt.svg(CaptainKartArt.VIEWS[view], pose)), col, row)
			col += 1
		row += 1
	sheet.save_png(args[0] if args.size() > 0 else "user://captain_sheet.png")

	var faces := Image.create(256 * Driver.EXPRESSIONS.size(), 256 * FACE_VIEWS.size(), false, Image.FORMAT_RGBA8)
	faces.fill(Color("bfe3a8"))
	row = 0
	for view: String in FACE_VIEWS:
		var col := 0
		for expr: String in Driver.EXPRESSIONS:
			for pose: String in DRIVE_POSES:
				var s := CaptainKartArt.svg(CaptainKartArt.VIEWS[view], pose, expr)
				if expr != "neutral":
					_write(dir, "%s_%s_%s" % [view, pose, expr], s)
				if pose == "drive1":
					_blit(faces, s, col, row)
			col += 1
		row += 1
	faces.save_png(args[1] if args.size() > 1 else "user://captain_faces.png")
	print("done")
	quit()


func _write(dir: String, name: String, s: String) -> String:
	var f := FileAccess.open(dir.path_join(name + ".svg"), FileAccess.WRITE)
	f.store_string(s)
	f.close()
	return s


func _blit(sheet: Image, s: String, col: int, row: int) -> void:
	var img := Image.new()
	if img.load_svg_from_string(s) == OK:
		img.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(img, Rect2i(0, 0, 256, 256), Vector2i(col * 256, row * 256))
	else:
		push_error("bad svg")
