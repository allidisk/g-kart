extends RigDriver
## Swat, from Arena Cards: helmet, visor, all business. There's no face to
## see, so feelings show in the body only.
##
## Trick: a tucked barrel roll. Victory pose: snaps to attention and salutes.

const HumanRig := preload("res://characters/swat/human_rig.gd")


func _init() -> void:
	model_scene = preload("res://characters/swat/swat.glb")
	HumanRig.setup(self)
	trick_time = 0.75
	cheer_time = 1.9
	cheer_gap = 1.6


func _setup() -> void:
	HumanRig.recolour(_model, 1.25)
	for sfx: String in [".L", ".R"]:
		curl_fingers(sfx, 0.9)


func _salute() -> float:
	return hold(cheer, 0.06, 0.94, 0.09)


func _lean_by(lean: float) -> float:
	return lerpf(lerpf(lean, 0.25, hold(trick, 0.0, 1.0, 0.2)), deg_to_rad(2.0), _salute())


func _head_by(ypr: Vector3) -> Vector3:
	return ypr.lerp(Vector3.ZERO, _salute())


func _hand_for(i: int, side: float, hand: Vector3) -> Vector3:
	# Salute: right hand flat to the brow of the helmet, left on the wheel.
	if i == 1:
		hand = hand.lerp(Vector3(0.17, 0.77, -0.17), _salute())
	return hand.lerp(Vector3(0.12 * side, 0.26, -0.2), hold(trick, 0.0, 1.0, 0.2))   # (arms tucked)


func _pole_for(i: int, side: float) -> Vector3:
	var down := super._pole_for(i, side)
	return down.lerp(Vector3(1.0, -0.15, 0.1), _salute()) if i == 1 else down


func _hand_dir(i: int, forearm: Vector3) -> Vector3:
	return forearm.normalized().lerp(Vector3(-0.75, 0.6, -0.1), _salute()) if i == 1 else forearm


func _leg_by(_i: int, side: float, thigh: Vector3, shin: Vector3) -> Array[Vector3]:
	var tuck := hold(trick, 0.0, 1.0, 0.2)
	return [thigh.lerp(Vector3(0.12 * side, 0.7, -0.7), tuck), shin.lerp(Vector3(0.05 * side, -0.9, -0.1), tuck)]


func _extra_pose(_delta: float) -> void:
	# The saluting hand goes flat.
	curl_fingers(".R", lerpf(0.9, 0.05, _salute()))


## Over once, sideways, clear of the seat.
func _trick_motion(p: float) -> Transform3D:
	var lift := Transform3D(Basis(), Vector3(0, 0.75 * sin(p * PI), 0))
	return lift * spin_about(Vector3(0, 0.4, 0), Basis(Vector3.BACK, -TAU * ease_cheer(p)))


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _on_cheer() -> void:
	express("neutral", cheer_time)
