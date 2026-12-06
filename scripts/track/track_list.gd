class_name TrackList
extends RefCounted
## Every race track: id -> name and how to build it. The menu lists them in
## this order; records are saved per track id. laps: how many laps a race
## there is (every mode).

const TRACKS := [
	{"id": "rink", "name": "The Rink", "laps": 3, "desc": "Round the boards of a packed hockey rink.", "clip": "res://ui/clips/track_rink.ogv", "music": "res://audio/mus/bingit_track_loop.ogg", "music_fast": "res://audio/mus/bingit_track_final_lap_loop.ogg"},
	{"id": "station", "name": "Channel G Studios", "laps": 3, "desc": "Out of the TV station, round the ballpark, through the locker room and live into the field report.", "clip": "res://ui/clips/track_station.ogv"},
	{"id": "seedling", "name": "Rocket Run", "laps": 3, "desc": "From the landing site round a rocket: meadow, forest, rocky highlands, a fire-vent jump over the marsh, desert, snow and the giant garden.", "clip": "res://ui/clips/track_seedling.ogv", "music": "res://audio/mus/rocket_raceway_loop.ogg", "music_fast": "res://audio/mus/rocket_raceway_fast_loop.ogg", "music_bpm": [132.0, 145.0], "music_intro_beats": 2.0},
	{"id": "heist", "name": "Heist Highway", "laps": 2, "desc": "Through the museum halls at night, up the ramp onto the roof, off the edge into the parking lot and back in through the front doors.", "clip": "res://ui/clips/track_heist.ogv"},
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
		"seedling":
			return SeedlingTrack.new()
		"heist":
			return HeistTrack.new()
		_:
			return RinkTrack.new()


## The track's song (res:// path), or "" for none yet; `fast` = its
## final-lap version, if the user made one.
static func music(id: String, fast := false) -> String:
	return str(info(id).get("music_fast" if fast else "music", ""))


## Where the song loops back to (s): after its intro ("music_intro_beats" at
## "music_bpm" [normal, fast]); 0 = loops from the start.
static func music_loop_from(id: String, fast := false) -> float:
	var d := info(id)
	var beats := float(d.get("music_intro_beats", 0.0))
	var bpm: Array = d.get("music_bpm", [120.0, 120.0])
	return beats * 60.0 / float(bpm[1 if fast else 0]) if beats > 0.0 else 0.0


## Laps for a race on this track.
static func laps(id: String) -> int:
	return int(info(id).get("laps", 3))
