extends BingitSkater
## Orange Guy, from Bingit Hockey (art by Flintdisk). A tall orange block
## whose top bulges forward into a rounded lobe, with two big googly eyes
## on the front of it.


func _init() -> void:
	color = Color("ff8c12")
	height = 1.15
	# [y, half_width, half_depth, z_offset]; forward is -Z.
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.015, 0.12, 0.15, 0.0],
		[0.05, 0.19, 0.23, 0.0],
		[0.11, 0.21, 0.26, 0.0],
		[0.32, 0.21, 0.26, 0.0],
		[0.52, 0.205, 0.265, -0.015],
		[0.66, 0.205, 0.29, -0.06],
		[0.78, 0.2, 0.31, -0.1],
		[0.87, 0.185, 0.3, -0.125],
		[0.94, 0.155, 0.26, -0.135],
		[0.985, 0.1, 0.17, -0.13],
		[1.0, 0.02, 0.03, -0.12],
	]
	eye_y = 0.74
	eye_z = -0.39
	eye_spacing = 0.095
	trick_time = 0.75


# Cheer: the base one, a squishy Kirby-style top spin, stretched tall.


## Trick: the spring stretch. He shoots up tall like a jack-in-the-box, eyes
## popping, then drops back short and wide and wobbles back into shape.
func _trick_pose(p: float) -> Dictionary:
	if p < 0.4:
		return {"squash": 0.45, "wide": -0.2, "eye": 1.6, "bend": Vector2(0.0, -0.05)}
	if p < 0.6:
		return {"squash": -0.3, "wide": 0.3, "eye": 0.8}
	return {"squash": 0.0, "eye": 1.1}


## (Boinged up out of the seat while he's stretched.)
func _trick_motion(p: float) -> Transform3D:
	var up := sin(clampf(p / 0.55, 0.0, 1.0) * PI) * 0.22
	return Transform3D(Basis(), Vector3(0, up, 0))
