extends RigDriver
## Construction, from Arena Cards: hard hat, hi-vis vest, a fine moustache.
##
## Trick: tosses the hard hat, gives it a spin and catches it on the head.
## Victory pose: a hammer comes out, winds up and swings.

const HumanRig := preload("res://characters/swat/human_rig.gd")

var _hat: Node3D          # the hard hat, lifted off the model so it can fly
var _hat_on := Transform3D()     # where it sits, from the head bone
var _hammer: Node3D


func _init() -> void:
	model_scene = preload("res://characters/construction/construction.glb")
	HumanRig.setup(self)
	trick_time = 0.95
	cheer_time = 1.7
	cheer_gap = 1.1


func _setup() -> void:
	HumanRig.recolour(_model, 1.5)
	for sfx: String in [".L", ".R"]:
		curl_fingers(sfx, 0.9)
	_lift_hat()
	_make_hammer()


## The hat is one surface of the head mesh: copy it out into its own node
## (there's hair modelled underneath) and hide the original.
func _lift_hat() -> void:
	var head: MeshInstance3D = _model.find_child("Worker_Head", true, false)
	var surf := -1
	for i in head.mesh.get_surface_count():
		if head.mesh.surface_get_material(i).resource_name == "Worker_Yellow":
			surf = i
	var arrays := head.mesh.surface_get_arrays(surf)
	# Skinned vertices -> head-bone space (the hat only follows the head).
	var bind := Transform3D()
	for b in head.skin.get_bind_count():
		if head.skin.get_bind_name(b) == "Head" or head.skin.get_bind_bone(b) == int(_idx["Head"]):
			bind = head.skin.get_bind_pose(b)
	var to_driver := (_skel_x * _skel.get_bone_global_rest(_idx["Head"])) * bind
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var mid := Vector3.ZERO
	for i in verts.size():
		verts[i] = to_driver * verts[i]
		norms[i] = (to_driver.basis * norms[i]).normalized()
		mid += verts[i] / verts.size()
	for i in verts.size():
		verts[i] -= mid
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = verts
	plain[Mesh.ARRAY_NORMAL] = norms
	plain[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
	_hat = Toon.add(self, mesh, head.get_surface_override_material(surf), Transform3D.IDENTITY, "HardHat")
	var bone := _skel_x * _skel.get_bone_global_rest(_idx["Head"])
	_hat_on = Transform3D(bone.basis.orthonormalized(), bone.origin).affine_inverse() * Transform3D(Basis(), mid)
	var gone := ArrayMesh.new()   # (the head without its hat)
	for i in head.mesh.get_surface_count():
		if i != surf:
			gone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head.mesh.surface_get_arrays(i), [], {}, head.mesh.surface_get_format(i))
			gone.surface_set_material(gone.get_surface_count() - 1, head.get_surface_override_material(i))
	for i in head.mesh.get_surface_count():
		head.set_surface_override_material(i, null)
	head.mesh = gone


func _make_hammer() -> void:
	_hammer = Node3D.new()
	_hammer.name = "Hammer"
	add_child(_hammer)
	var steel := SoftToon.mat(Color("9aa3b0"))
	Toon.add(_hammer, Toon.tube(0.022, 0.026, 0.46, 10), SoftToon.mat(Color("b5763c")), Transform3D(Basis(), Vector3(0, 0.14, 0)), "Handle")
	Toon.add(_hammer, Toon.tube(0.034, 0.034, 0.2, 10), SoftToon.mat(Color("d8372c")), Transform3D(Basis(), Vector3(0, 0.0, 0)), "Grip")
	Toon.add(_hammer, Toon.soft_box(Vector3(0.1, 0.1, 0.16), 5.0), steel, Transform3D(Basis(), Vector3(0, 0.38, 0)), "Head")
	Toon.add(_hammer, Toon.tube(0.062, 0.062, 0.07, 14), steel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.38, -0.11)), "Face")
	Toon.add(_hammer, Toon.tube(0.0, 0.045, 0.14, 8), steel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.38, 0.13)), "Claw")
	_hammer.visible = false


## Trick: how far through the hat's flight (0 in hand .. 1 back on).
func _hat_air() -> float:
	return clampf((trick - 0.2) / 0.6, 0.0, 1.0)


func _cheer_on() -> float:
	return hold(cheer, 0.0, 1.0, 0.14)


## The swing: 0 wound up behind, 1 down in front (two goes).
func _swing() -> float:
	var p := clampf((cheer - 0.16) / 0.68, 0.0, 0.999) * 2.0
	var q := fmod(p, 1.0)
	return smoothstep(0.45, 0.62, q) - smoothstep(0.85, 1.0, q)


func _lean_by(lean: float) -> float:
	return lerpf(lean, lerpf(deg_to_rad(-14.0), deg_to_rad(16.0), _swing()), _cheer_on())


func _head_by(ypr: Vector3) -> Vector3:
	if trick >= 0.0:
		ypr = ypr.lerp(Vector3(0, 0.45, 0), hold(trick, 0.1, 0.9, 0.15))   # (watching the hat go up)
	return ypr


func _hand_for(i: int, side: float, hand: Vector3) -> Vector3:
	if i == 1:
		var brim := Vector3(0.2, 0.78, -0.08)
		var fling := Vector3(0.24, 1.02, -0.18)
		if trick >= 0.0:
			hand = hand.lerp(brim.lerp(fling, smoothstep(0.1, 0.25, trick)), hold(trick, 0.0, 1.0, 0.12))
		hand = hand.lerp(Vector3(0.3, 0.86, 0.1).lerp(Vector3(0.3, 0.3, -0.48), _swing()), _cheer_on())
	elif trick >= 0.0:
		hand = hand.lerp(Vector3(0.34 * side, 0.5, -0.3), hold(trick, 0.1, 0.9, 0.15))
	return hand


func _pole_for(i: int, side: float) -> Vector3:
	return super._pole_for(i, side).lerp(Vector3(side, 0.0, 0.2), maxf(_cheer_on(), hold(trick, 0.0, 1.0)))


func _extra_pose(_delta: float) -> void:
	# The hat: on the head, or somewhere above it and turning over.
	var head := _pose_of(_idx["Head"])
	var on := Transform3D(head.basis.orthonormalized(), head.origin) * _hat_on
	var air := _hat_air()
	if trick >= 0.0 and air > 0.0 and air < 1.0:
		var up := 4.0 * air * (1.0 - air)
		on = Transform3D(Basis(Vector3.RIGHT, TAU * air) * on.basis, on.origin + Vector3(0, up * 0.6, 0))
	_hat.transform = on
	# The hammer sits in the right fist.
	_hammer.visible = _cheer_on() > 0.02
	if _hammer.visible:
		var w := _pose_of(_idx["Wrist.R"])
		var along := w.basis.y.normalized()
		var tilt := lerpf(-0.5, 1.25, _swing())
		_hammer.transform = Transform3D(Basis(Vector3.RIGHT, -tilt).scaled(Vector3.ONE * _cheer_on()), w.origin + along * 0.07)


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY
