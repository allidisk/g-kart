extends Node3D
## Test: drifting on the real tracks' uphills. For each track, finds the
## stretches that climb, drives a kart up each one (steering along the
## track) and presses drift with the stick held. Prints, per track, how many
## drifts started and lasted 1 s, and why the others didn't.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools/drift_track_test.tscn [-- --tracks=a,b]

const MIN_SLOPE := 0.06   # rise per metre (about 3.5 degrees)
const PER_TRACK := 10

var _kart: Kart
var _track: Track


func _ready() -> void:
	process_physics_priority = -10
	var ids: Array = TrackList.ids()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			ids = Array(a.trim_prefix("--tracks=").split(","))
	for id: String in ids:
		await _test_track(id)
	get_tree().quit()


func _test_track(id: String) -> void:
	_track = TrackList.make(id)
	add_child(_track)
	_track.build()
	Kart.kill_y = _track.global_position.y + _track.kill_y
	await get_tree().physics_frame
	var len := _track.length()
	var spots := []
	var o := 0.0
	while o < len - 20.0 and spots.size() < PER_TRACK:
		var rise := (_track.point_at(o + 10.0).y - _track.point_at(o).y) / 10.0
		if rise > MIN_SLOPE and (spots.is_empty() or o - float(spots[-1][0]) > 60.0):
			spots.append([o, rise])
		o += 5.0
	var started := 0
	var kept := 0
	var notes := []
	for s: Array in spots:
		var r: Dictionary = await _try(float(s[0]))
		started += 1 if r.drift else 0
		kept += 1 if r.kept else 0
		if not r.kept:
			notes.append("@%dm %.0f%%: %s" % [s[0], float(s[1]) * 100.0, r.why])
	print("DRIFTTRACK %-10s uphills %2d  started %2d  lasted %2d" % [id, spots.size(), started, kept])
	for n: String in notes:
		print("    ", n)
	_track.queue_free()
	await get_tree().physics_frame


func _steer_along() -> float:
	var here := _track.closest_offset(_track.to_local(_kart.global_position))
	var ahead := _track.point_at(here + 10.0)
	var to := ahead - _kart.global_position
	var fwd := -_kart.global_basis.z
	var ang := atan2(fwd.cross(Vector3(to.x, 0, to.z).normalized()).y, fwd.dot(Vector3(to.x, 0, to.z).normalized()))
	return clampf(ang * 2.5, -1.0, 1.0)


func _try(at: float) -> Dictionary:
	_kart = Kart.new()
	_kart.engine_cc = 150
	_kart.setup(Roster.all()[0])
	add_child(_kart)
	_kart.global_transform = _track.transform_at(at - 15.0)
	_kart.heading = _kart.rotation.y
	await get_tree().physics_frame
	_kart.speed = _kart.max_speed
	_kart.throttle = 1.0
	# Up the run-in, steering along the track.
	for i in 40:
		_kart.steer = _steer_along()
		await get_tree().physics_frame
	var r := {"drift": false, "kept": false, "why": ""}
	var ground := _kart.is_on_floor()
	var dir := 1.0 if _steer_along() >= 0.0 else -1.0
	_kart.drift_held = true
	_kart.steer = dir * 0.8
	var frames_air := 0
	var walls0 := _kart.bumps_wall
	for i in 60:
		await get_tree().physics_frame
		if not _kart.is_on_floor():
			frames_air += 1
		if _kart.drifting:
			r.drift = true
		elif r.drift and r.why == "":
			r.why = "dropped at %.2f s (wall bumps %d, speed %.1f, ground %s, held %s, surface %s)" % [i / 60.0, _kart.bumps_wall - walls0, _kart.speed, _kart.is_on_floor(), _kart.drift_held, _kart.surface]
	r.kept = _kart.drifting
	if not r.drift:
		r.why = "never started (ground at press %s, speed %.1f, surface %s)" % [ground, _kart.speed, _kart.surface]
	if r.why != "":
		r.why += " air frames %d/60" % frames_air
	_kart.queue_free()
	await get_tree().physics_frame
	return r
