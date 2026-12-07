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
	{"id": "carpet", "name": "Red Carpet Runway", "laps": 3, "desc": "Down the red carpet, through the theatre and across the stage, out the stage door, round the after-party fountain and down the boulevard of billboards.", "clip": "res://ui/clips/track_carpet.ogv"},
	{"id": "mountain", "name": "Mount Bingit", "laps": 3, "desc": "One run, top to bottom: down the ridge, across the frozen lake, the forest switchbacks, the ski jump, the avalanche shed and the village to the lodge. Each lap is a stretch of the mountain.", "clip": "res://ui/clips/track_mountain.ogv"},
	{"id": "house", "name": "Hop's House", "laps": 3, "desc": "Shrunk to toy size, racing Hop's cardboard track through his house at night: up the books onto the bed, off into the laundry, under the kitchen table, under the couch and down the hallway.", "clip": "res://ui/clips/track_house.ogv"},
	{"id": "cave", "name": "Cave Circuit", "laps": 3, "desc": "Down from the cave mouth into the dark, lit by Glowbuds: the fungus grove, the crystal wall (break it with an item for a shortcut), the causeway over the deep pool, the Drip Bat cavern, the ledge and the leap into the sleeping Matriarch's arena, and the long ore climb back up.", "clip": "res://ui/clips/track_cave.ogv"},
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
		"mountain":
			return MountainTrack.new()
		"cave":
			return CaveTrack.new()
		"house":
			return HouseTrack.new()
		"carpet":
			return CarpetTrack.new()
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
