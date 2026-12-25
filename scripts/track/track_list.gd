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
	{"id": "cook", "name": "The Cooking Show", "laps": 3, "desc": "Toy-sized karts on Tingot's giant kitchen set: up the spatula, under the chopping knives, tossed over the burner by a frying pan, out through the oven and into a rain of tomatoes.", "clip": "res://ui/clips/track_cook.ogv"},
	{"id": "pasture", "name": "Windmill Pasture", "laps": 3, "desc": "Over the round tops of six tiny planets: gusty rope bridges, a road full of Fluffbuds, a Leap Star flight, a leap between turning sails, a bridge with planks missing and the hopper's glowing burrow.", "clip": "res://ui/clips/track_pasture.ogv"},
	{"id": "bowl", "name": "Share Bowl", "laps": 3, "desc": "Toy-sized karts inside a giant blown-glass piece while the dudes pass it round the circle: bubbles in the bulb, a corkscrew up the neck past sliding ice, a glide over the red rim into the white bowl and a dash down the glass arm.", "clip": "res://ui/clips/track_bowl.ogv"},
	{"id": "street", "name": "Main Street", "laps": 3, "desc": "Downtown, traffic and all: down Main Street under the sky bridge, round the Town Hall, the diner's block, the bus depot hairpin and the long church straight, then off the green jump pads over the road works and round the fountain plaza. The back alleys cut corners, if you've got a boost to get through the trash.", "clip": "res://ui/clips/track_street.ogv"},
	{"id": "apartment", "name": "Apartment Antics", "laps": 3, "desc": "Toy-sized karts all through Share Simulator's apartment building: out of the basement hangout and up the stairs, down the ground-floor hall and the lobby (the laundry room cuts the corner), up the stairwell, past the TV room, the landlord's door, the card table and the kitchen's rolling cans, then down the laundry chute onto a giant beanbag. The bathtub cuts a corner, if you've got a boost to get through the water.", "clip": "res://ui/clips/track_apartment.ogv"},
	{"id": "mansion", "name": "Midnight Mansion", "laps": 3, "desc": "Toy-sized karts through a mansion at night: up the grand staircase past the gallery's exhibits, down into the ballroom over piano keys that play as you cross, through the creaky swinging doors of the east wing, and round the glass conservatory under the aurora.", "clip": "res://ui/clips/track_mansion.ogv"},
	{"id": "pier", "name": "Neon Boardwalk", "laps": 3, "desc": "A seaside amusement pier at night: past the shooting gallery's tin ducks, through the pop bumpers and the arcade, off the giant flippers over the sea, up the roller coaster and down again, over the gap in the track and out through the buffer stop, then round the Ferris wheel.", "clip": "res://ui/clips/track_pier.ogv"},
	{"id": "library", "name": "Hop's Library", "laps": 3, "desc": "Toy-sized karts on the night shift at Hop and Binn's paper library, where everything moves to the beat: past the mop spills and the dust bunnies, up the book piles, along the bookcase and off the end onto the reading table, down an open book, over the waxed floor and home under the swinging lamps. The sun comes up on the last lap.", "clip": "res://ui/clips/track_library.ogv", "music": "res://audio/mus/overnight_library_loop.ogg", "music_intro_beats": 20, "music_bpm": [110.0, 110.0], "on_beat": true},
	{"id": "carpet", "name": "Red Carpet Runway", "laps": 3, "desc": "Down the red carpet, through the theatre and across the stage, out the stage door, round the after-party fountain and down the boulevard of billboards.", "clip": "res://ui/clips/track_carpet.ogv"},
	{"id": "mountain", "name": "Mount Bingit", "laps": 3, "desc": "One run, top to bottom: down the ridge, across the frozen lake, the forest switchbacks, the ski jump, the avalanche shed and the village to the lodge. Each lap is a stretch of the mountain.", "clip": "res://ui/clips/track_mountain.ogv"},
	{"id": "house", "name": "Hop's House", "laps": 3, "desc": "Shrunk to toy size, racing Hop's cardboard track through his house at night: up the books onto the bed, off into the laundry, under the kitchen table, under the couch and down the hallway.", "clip": "res://ui/clips/track_house.ogv"},
	{"id": "cave", "name": "Cave Circuit", "laps": 3, "desc": "Down from the cave mouth into the dark, lit by Glowbuds: the fungus grove, the crystal wall (break it with an item for a shortcut), the causeway over the deep pool, the Drip Bat cavern, the ledge and the leap into the sleeping Matriarch's arena, and the long ore climb back up.", "clip": "res://ui/clips/track_cave.ogv"},
	{"id": "dungeon", "name": "Bingit Quest", "laps": 3, "desc": "Down three floors of the dungeon from Bingit Hockey's secret quest: hunters, turret galleries, pinball bumpers, the shop, the maze and the incinerator. Each lap ends by dropping through the trapdoor to the floor below; the finish is in the secret room.", "clip": "res://ui/clips/track_dungeon.ogv"},
	{"id": "galaxy", "name": "Galaxy Cruise", "laps": 2, "desc": "A lap of a space cruise liner and the moon it's passing: the hangar, the promenade, round the pool dome, out of the bow onto the glass star bridge, across the moon (low gravity, meteors), the comet jump, the sail spar in the solar wind and down the engine corkscrew.", "clip": "res://ui/clips/track_galaxy.ogv"},
	{"id": "downhill", "name": "Rainbow Downhill", "laps": 1, "desc": "One run down a tiny planet in space: purple crystals, green jungle, gray moon rocks, cyan ice, glass bridges over the lava, the blue lagoon, lavender fields and yellow dunes. Designed by a friend of G-Kart.", "clip": "res://ui/clips/track_downhill.ogv"},
	{"id": "gkc", "name": "G-Kart Circuit", "laps": 2, "desc": "The grand finale: a lap of every game. Bingit's ice arena, Echo's museum and its roof jump, Hop's concert, Seedling's rocket garden, Share's house and Tingot's game show, each packed with its own fans, then every fan together on Celebration Boulevard.", "clip": "res://ui/clips/track_gkc.ogv"},
]


## Battle games (Battle mode): picked first, then an arena; every arena
## plays every game. clip: the menu video.
const GAMES := [
	{"id": "hockey", "name": "Kart Hockey", "desc": "Shove or blast the pucks into a rival team's net. Most goals at the buzzer wins.", "clip": "res://ui/clips/battle.ogv"},
	{"id": "loot", "name": "Hot Loot", "desc": "Grab the prize (each arena has its own: the TV remote in the Basement) and hang on to it: every second you hold it counts. Get hit by an item and you drop it. Most seconds at the buzzer wins.", "clip": "res://ui/clips/game_loot.ogv"},
	{"id": "knockout", "name": "Knockout", "desc": "Three hearts each; every item hit takes one. Knock a rival out for a point (they're back a moment later). Most knockouts at the buzzer wins.", "clip": "res://ui/clips/game_knockout.ogv"},
]


## Battle arenas (Battle mode). Same fields as tracks.
const ARENAS := [
	{"id": "rink_battle", "name": "The Rink", "desc": "Bingit's whole rink: wide open ice, bumpers, low walls, tunnels along the boards and a pair of teleporters.", "clip": "res://ui/clips/arena_rink.ogv", "music": "res://audio/mus/bingit_track_loop.ogg"},
	{"id": "basement", "name": "The Basement", "desc": "Share Simulator's basement hangout, shrunk to toy size: under the coffee table and the couch, round the seats, past the vending machine and the rumbling water heater.", "clip": "res://ui/clips/arena_basement.ogv"},
	{"id": "museum", "name": "The Museum", "desc": "Project Echo's museum: the atrium under the skylight, weaving round the gallery's paintings, the statues, the gem vault's blinking laser gates and the space hall's turntable round the meteorite.", "clip": "res://ui/clips/arena_museum.ogv"},
	{"id": "skatepark", "name": "Big Air Park", "desc": "Tingot's skate contest, live on TV: ride the half-pipe, the funbox, the bowl, the tabletop jump and the street deck, with kickers everywhere to trick off. The crowd's watching and the big screen shows whoever's got the most air.", "clip": "res://ui/clips/arena_skatepark.ogv"},
	{"id": "mosh", "name": "The Mosh Pit", "desc": "Front row at Hop and Binn's concert, and everything moves to the beat: speakers that thump you away, a beat floor that pops you up, a spinning mosh circle, crowd-surf lanes and a stage-dive off the catwalk.", "clip": "res://ui/clips/arena_mosh.ogv"},
	{"id": "landing", "name": "Landing Zone", "desc": "The Captain's ship has landed where the biomes meet: slide on the snow's ice, dodge the desert's sand funnel and sandstorms, the marsh's sinking mud, the garden's snapping plants, and the Bounceling hopping round the meadow.", "clip": "res://ui/clips/arena_landing.ogv"},
]


static func game_info(id: String) -> Dictionary:
	for g: Dictionary in GAMES:
		if g.id == id:
			return g
	return GAMES[0]


static func is_arena(id: String) -> bool:
	for t: Dictionary in ARENAS:
		if t.id == id:
			return true
	return false


static func ids() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in TRACKS:
		out.append(str(t.id))
	return out


static func info(id: String) -> Dictionary:
	for t: Dictionary in TRACKS + ARENAS:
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
		"dungeon":
			return DungeonTrack.new()
		"galaxy":
			return GalaxyTrack.new()
		"downhill":
			return RainbowTrack.new()
		"gkc":
			return GkcTrack.new()
		"house":
			return HouseTrack.new()
		"cook":
			return CookTrack.new()
		"pasture":
			return PastureTrack.new()
		"bowl":
			return BowlTrack.new()
		"street":
			return StreetTrack.new()
		"carpet":
			return CarpetTrack.new()
		"apartment":
			return ApartmentTrack.new()
		"library":
			return LibraryTrack.new()
		"pier":
			return PierTrack.new()
		"mansion":
			return MansionTrack.new()
		"heist":
			return HeistTrack.new()
		"rink_battle":
			return RinkBattleTrack.new()
		"museum":
			return MuseumArena.new()
		"landing":
			return LandingArena.new()
		"mosh":
			return MoshArena.new()
		"skatepark":
			return SkateArena.new()
		"basement":
			return BasementArena.new()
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
