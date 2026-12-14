extends "res://characters/helbob/helbob_driver.gd"
## Helbob as Grocer Gus, who keeps the grocery on Tingot's cooking show: a
## flat-topped olive cap, an apron with a pocket, and a great brown moustache.
## The outfit is from G-Fighter (Flintdisk), where it's one of his costumes.


func _extras(body_node: Node3D) -> void:
	super._extras(body_node)
	var olive := Toon.mat(Color("7c8a3a"), outline, 0.0, 0.0, 0.0)
	var brim := Toon.mat(Color("3a3f22"), outline, 0.0, 0.0, 0.0)
	add_part(Toon.loft([[0.0, 0.3, 0.27, 0.0], [0.1, 0.31, 0.28, 0.0], [0.19, 0.335, 0.3, 0.0], [0.205, 0.3, 0.27, 0.0], [0.206, 0.02, 0.02, 0.0]], 2.2, 28), Transform3D(Basis(), Vector3(0, 0.88, 0)), olive)
	add_part(Toon.soft_box(Vector3(0.42, 0.035, 0.24), 2.4), Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 0.885, -0.33)), brim)
	_patch(0.06, 0.345, func(y: float) -> float: return 0.2 + 0.1 * sin((y - 0.06) / 0.285 * PI * 0.8), Toon.mat(Color("f4e8c8"), 3.0, 0.0, 0.0, 0.0), 0.012)
	_patch(0.12, 0.2, func(_y: float) -> float: return 0.1, Toon.mat(Color("e2d2a4"), 2.5, 0.0, 0.0, 0.0), 0.022)
	var brown := Toon.mat(Color("6a4226"), 3.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var tie := PackedVector3Array([front_point(side * 0.27, 0.22, 0.012), surface(270.0 + side * 60.0, 0.23, 0.012), surface(270.0 + side * 90.0, 0.24, 0.012), surface(90.0 - side * 40.0, 0.24, 0.012), surface(90.0, 0.24, 0.012)])
		add_part(Toon.sweep(Toon.smooth_path(tie, 5), _radii(21, 0.012, 0.012), 6), Transform3D.IDENTITY, Toon.mat(Color("f4e8c8"), 2.5, 0.0, 0.0, 0.0))
		var pts := PackedVector3Array([front_point(0.0, 0.5, 0.02), front_point(side * 0.07, 0.5, 0.03), front_point(side * 0.14, 0.475, 0.025), front_point(side * 0.2, 0.485, 0.02)])
		var thick: Array = []
		for i in 13:
			thick.append(lerpf(0.045, 0.008, pow(i / 12.0, 1.5)))
		add_part(Toon.sweep(Toon.smooth_path(pts, 4), thick, 10), Transform3D.IDENTITY, brown)


## A flat piece of cloth laid on his front, following the body: from height y0
## up to y1, `half` (a height -> half its width there).
func _patch(y0: float, y1: float, half: Callable, material: Material, out: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const R := 14
	const C := 10
	for r in R + 1:
		var y := lerpf(y0, y1, float(r) / R)
		var w: float = half.call(y)
		for c in C + 1:
			st.add_vertex(front_point((float(c) / C * 2.0 - 1.0) * w, y, out))
	for r in R:
		for c in C:
			var a := r * (C + 1) + c
			for k: int in [a, a + 1, a + C + 1, a + 1, a + C + 2, a + C + 1]:
				st.add_index(k)
	st.generate_normals()
	add_part(st.commit(), Transform3D.IDENTITY, material)
