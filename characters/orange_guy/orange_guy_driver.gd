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
