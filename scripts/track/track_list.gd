class_name TrackList
extends RefCounted
## Every race track: id -> name and how to build it. The menu lists them in
## this order; records are saved per track id.

const TRACKS := [
	{"id": "rink", "name": "The Rink", "desc": "Round the boards of a packed hockey rink.", "clip": "res://ui/clips/track_rink.ogv"},
	{"id": "station", "name": "Channel G Studios", "desc": "Out of the TV station, round the ballpark, through the locker room and live into the field report.", "clip": "res://ui/clips/track_station.ogv"},
]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in TRACKS:
		out.append(str(t.id))
	return out


static func info(id: String) -> Dictionary:
	for t: Dictionary in TRACKS:
		if t.id == id:
			return t
	return TRACKS[0]


static func make(id: String) -> Track:
	match id:
		"station":
			return StationTrack.new()
		_:
			return RinkTrack.new()
