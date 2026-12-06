extends BingitSkater
## Blue Guy, from Bingit Hockey (art by Flintdisk). A tall deep-blue block
## with spiky hair across the top and down the back, and enormous googly eyes.


func _init() -> void:
	color = Color("2433a8")
	height = 1.12
	# [y, half_width, half_depth, z_offset]; forward is -Z.
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.015, 0.12, 0.15, 0.0],
		[0.05, 0.18, 0.22, 0.0],
		[0.11, 0.2, 0.25, 0.0],
		[0.42, 0.2, 0.25, 0.0],
		[0.7, 0.19, 0.24, -0.01],
		[0.85, 0.18, 0.235, -0.01],
		[0.93, 0.16, 0.21, 0.0],
		[0.98, 0.11, 0.15, 0.0],
		[1.0, 0.02, 0.03, 0.0],
	]
	eye_y = 0.7
	eye_z = -0.27
	eye_spacing = 0.1
	eye_size = Vector3(0.14, 0.17, 0.1)
	pupil_size = 0.07


func _extras(_body: Node3D) -> void:
	# Spiky hair: sharp points across the top and down the back, as in his
	# Bingit art. Each spike is a cone rooted in the body, pointing outward
	# (straight up on top, swept back lower down).
	var mat := Toon.mat(color, outline, 0.0, 0.0, 0.0)
	var spikes := [
		# [angle_deg (90 = back, 270 = front), y, length, base radius, extra sweep back]
		[270.0, 0.95, 0.15, 0.07, -0.25],   # front tuft, leaning forward
		[90.0, 0.99, 0.2, 0.085, 0.0],       # crown
		[20.0, 0.97, 0.16, 0.07, 0.1],       # side tufts
		[160.0, 0.97, 0.16, 0.07, 0.1],
		[90.0, 0.88, 0.18, 0.08, 0.35],      # down the back
		[50.0, 0.84, 0.13, 0.06, 0.4],
		[130.0, 0.84, 0.13, 0.06, 0.4],
		[90.0, 0.74, 0.15, 0.07, 0.5],
		[90.0, 0.6, 0.12, 0.06, 0.55],
	]
	for s: Array in spikes:
		var y: float = s[1]
		var length: float = float(s[2]) * 0.8
		var p := surface(s[0], y, -0.03)
		var out := Vector3(p.x, 0.0, p.z).normalized()
		# Higher up = more upward; the sweep tips it back (+Z) or forward.
		var up := clampf((y - 0.6) / 0.4, 0.0, 1.0)
		var dir := (out * (1.0 - up * 0.85) + Vector3.UP * (0.25 + up) + Vector3.BACK * float(s[4])).normalized()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = s[3]
		cone.height = length
		cone.radial_segments = 10
		cone.rings = 1
		var axis := Vector3.UP.cross(dir)
		var b := Basis(axis.normalized(), Vector3.UP.angle_to(dir)) if axis.length() > 0.001 else Basis()
		add_part(cone, Transform3D(b, p + dir * (length * 0.5 - 0.02)), mat)
