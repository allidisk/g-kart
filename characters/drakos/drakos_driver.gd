extends BingitSkater
## Drakos, from Bingit Hockey (art by Flintdisk). A tall grey block with a
## wavy red stripe running over his head and down his right side past the
## eye, and a stitched scar on the back of his head.

const STRIPE := Color("e0281e")


func _init() -> void:
	color = Color("9a9ca3")
	height = 1.15
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.015, 0.13, 0.16, 0.0],
		[0.05, 0.2, 0.24, 0.0],
		[0.12, 0.22, 0.27, 0.0],
		[0.45, 0.21, 0.26, 0.0],
		[0.75, 0.2, 0.25, 0.0],
		[0.88, 0.19, 0.235, 0.0],
		[0.95, 0.16, 0.2, 0.0],
		[0.99, 0.1, 0.12, 0.0],
		[1.0, 0.02, 0.03, 0.0],
	]
	eye_y = 0.72
	eye_z = -0.29
	eye_spacing = 0.095
	eye_size = Vector3(0.12, 0.14, 0.085)
	pupil_size = 0.058
	body_painter = _paint


## Red stripe: a wavy band down his right side (just behind the eye), which
## carries on up over the crown of his head.
func _paint(angle: float, y: float) -> Color:
	if y < 0.32:
		return color
	var centre := 335.0 + sin(y * 9.0) * 8.0
	var width := 14.0 + (y - 0.32) * 8.0
	var d := absf(wrapf(angle - centre, -180.0, 180.0))
	if d < width or y > 0.985:
		return STRIPE
	return color


func _extras(_body: Node3D) -> void:
	# A stitched scar: one line with little cross stitches, back of the head.
	var stitch := Toon.mat(Color("3d3d46"), 0.0, 0.0, 0.0, 0.0)
	var top := surface(150.0, 0.93, 0.005)
	var bottom := surface(150.0, 0.7, 0.006)
	var d := top - bottom
	var up := d.normalized()
	var normal := Vector3(bottom.x, 0.0, bottom.z).normalized()
	var x := up.cross(normal).normalized()
	add_part(Toon.box(Vector3(0.015, d.length(), 0.012)), Transform3D(Basis(x, up, normal), (top + bottom) * 0.5), stitch)
	for i in 4:
		var p := bottom.lerp(top, (i + 0.5) / 4.0)
		var n := Vector3(p.x, 0.0, p.z).normalized()
		add_part(Toon.box(Vector3(0.07, 0.014, 0.012)), Transform3D(Basis(x, up, normal), p + n * 0.003), stitch)
