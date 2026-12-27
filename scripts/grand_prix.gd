class_name GrandPrix
extends RefCounted
## Grand Prix: a cup of races back to back. Points for every place each race;
## most points after the last race wins the cup. Static, so the cup carries
## across scene changes (race -> standings -> next race -> ... -> podium).

## The cups, in menu order. Tracks are TrackList ids, raced in this order.
const CUPS := [
	{"id": "handy", "name": "The Handy Cup", "topper": "hand", "tracks": ["rink", "station", "seedling", "heist"]},   # (Bingit Hockey's cup)
	{"id": "clicker", "name": "The Clicker Cup", "topper": "remote", "tracks": ["cook", "pasture", "bowl", "street"]},   # (Tingot Clicker's cup)
	{"id": "chill", "name": "The Chill Cup", "topper": "beanbag", "tracks": ["apartment", "mansion", "pier", "library"]},   # (Share Simulator's cup)
	# Unlockable (no home game: tracks that extend the games' worlds): a trophy
	# in each of the "needs" cups opens it (see Unlocks.cup_open).
	{"id": "rainbow", "name": "Rainbow Cup", "topper": "rainbow", "needs": ["handy", "clicker", "chill"], "tracks": ["carpet", "mountain", "house", "cave"]},
	{"id": "star", "name": "Star Cup", "needs": ["rainbow"], "tracks": ["dungeon", "galaxy", "downhill", "gkc"]},
]
## Points for 1st, 2nd, ... 12th.
const POINTS := [15, 12, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]

## A cup is under way.
static var active := false
static var cup := "handy"
## Which race of the cup is next / being raced (0-based).
static var race_i := 0
## Your character id (highlighted on the standings and podium).
static var player := ""
## Character id -> total points.
static var points := {}
## Everyone racing in this cup: character ids, the same for every race of it.
static var field: Array[String] = []
## CPU character id -> the kart they drive in this cup (rolled in its first race).
static var builds := {}
## Character id -> points from the race just run.
static var gained := {}
## Character id -> place (0-based) in the race just run.
static var placed := {}
## Character id -> total before the race just run (for the standings count-up).
static var before := {}


static func cup_info(id: String = cup) -> Dictionary:
	for c: Dictionary in CUPS:
		if c.id == id:
			return c
	return CUPS[0]


## Start a fresh cup.
static func start(id: String) -> void:
	cup = id
	active = true
	race_i = 0
	points.clear()
	field.clear()
	builds.clear()
	gained.clear()
	placed.clear()
	before.clear()


static func race_count() -> int:
	return (cup_info().tracks as Array).size()


## The track for the race being run.
static func track() -> String:
	return str(cup_info().tracks[clampi(race_i, 0, race_count() - 1)])


static func is_last() -> bool:
	return race_i >= race_count() - 1


## A race is over: `order` = character ids, first place first.
static func award(order: Array[String]) -> void:
	before = points.duplicate()
	gained.clear()
	placed.clear()
	for i in order.size():
		var id := order[i]
		var p: int = POINTS[i] if i < POINTS.size() else 0
		gained[id] = p
		placed[id] = i
		points[id] = int(points.get(id, 0)) + p


## Move on to the next race (after the standings screen).
static func advance() -> void:
	race_i += 1


## Everyone, best first: [id, points]. Ties go to whoever placed higher in the
## last race.
static func table(use_before := false) -> Array:
	var src: Dictionary = before if use_before else points
	var ids: Array = points.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var pa := int(src.get(a, 0))
		var pb := int(src.get(b, 0))
		if pa != pb:
			return pa > pb
		return int(placed.get(a, 99)) < int(placed.get(b, 99)))
	var out: Array = []
	for id: String in ids:
		out.append([id, int(src.get(id, 0))])
	return out


## The cup is over (podium shown): back to normal races.
static func finish() -> void:
	active = false
