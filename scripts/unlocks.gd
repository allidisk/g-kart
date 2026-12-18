class_name Unlocks
extends RefCounted
## What you unlock by playing: a driver or a kart body every RACES_EACH
## finished races (any mode, any place; a battle counts too; quitting early
## doesn't). Kept in user://unlocks.cfg.
##
## Everything always exists (online, someone else may drive what you haven't
## got yet): locked only means you can't pick it and it isn't among your CPU
## rivals. Testing: --unlockall, or --unlocks=<races> (neither is saved).

const PATH := "user://unlocks.cfg"
const RACES_EACH := 4   # (a cup's worth)
## In order. Some drivers bring the body of their own kart along.
const LIST := [
	{"driver": "kip", "body": "lantern_cart"},
	{"body": "school_bus"},
	{"driver": "construction", "body": "bulldozer"},
	{"body": "dump_truck"},
	{"driver": "swat", "body": "armoured"},
	{"driver": "robin", "body": "leap_star"},
	# The devs (their karts are built from parts everyone already has).
	{"driver": "jojo"},
	{"driver": "nai"},
	{"driver": "twan"},
	{"driver": "hendrix"},
	{"driver": "elec"},
]

static var _races := -1     # finished races (-1: not loaded yet)
static var _shown := 0      # how many of LIST the player has been shown
static var _save := true
## Grand Prix trophies: cup id -> your best place in it (0 = gold .. 2 = bronze).
## A cup with "needs" in GrandPrix.CUPS opens once each of those cups has one.
static var _trophies := {}
static var _all_cups := false
## The cups opened so far that the player has been shown (ids).
static var _cups_shown: Array = []


static func _load() -> void:
	if _races >= 0:
		return
	_races = 0
	for a in OS.get_cmdline_user_args():
		if a == "--unlockall":
			_races = RACES_EACH * LIST.size()
			_shown = LIST.size()
			_save = false
			_all_cups = true
		elif a.begins_with("--unlocks="):
			_races = a.trim_prefix("--unlocks=").to_int()
			_save = false
		elif a.begins_with("--trophies="):   # (testing: cups you've won a trophy in)
			for c: String in a.trim_prefix("--trophies=").split(",", false):
				_trophies[c] = 0
			_save = false
	if not _save:
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	_races = int(cfg.get_value("unlocks", "races", 0))
	_shown = clampi(int(cfg.get_value("unlocks", "shown", 0)), 0, LIST.size())
	_trophies = cfg.get_value("cups", "trophies", {})
	_cups_shown = cfg.get_value("cups", "shown", [])


static func _store() -> void:
	if not _save:
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("unlocks", "races", _races)
	cfg.set_value("unlocks", "shown", _shown)
	cfg.set_value("cups", "trophies", _trophies)
	cfg.set_value("cups", "shown", _cups_shown)
	cfg.save(PATH)


static func _got() -> int:
	_load()
	return clampi(floori(_races / float(RACES_EACH)), 0, LIST.size())


## Is this driver / kart part open? (`slot`: "driver" or a KartParts slot.)
static func is_open(slot: String, id: String) -> bool:
	for i in LIST.size():
		if str((LIST[i] as Dictionary).get(slot, "")) == id:
			return i < _got()
	return true


## How many more races until `id` opens (0 = it's open).
static func races_until(slot: String, id: String) -> int:
	_load()
	for i in LIST.size():
		if str((LIST[i] as Dictionary).get(slot, "")) == id:
			return maxi((i + 1) * RACES_EACH - _races, 0)
	return 0


## Races until the next unlock (0 = everything's open).
static func until_next() -> int:
	return 0 if _got() >= LIST.size() else (_got() + 1) * RACES_EACH - _races


## A race is done. Returns what it just opened ({} = nothing this time).
static func race_done() -> Dictionary:
	var had := _got()
	_races += 1
	_store()
	return LIST[had] if _got() > had else {}


## What's open that the player hasn't been shown yet, oldest first.
static func news() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(_shown, _got()):
		out.append(LIST[i])
	for c: Dictionary in GrandPrix.CUPS:
		if c.has("needs") and cup_open(str(c.id)) and not _all_cups and not _cups_shown.has(str(c.id)):
			out.append({"cup": str(c.id)})
	return out


static func mark_shown() -> void:
	_shown = _got()
	for c: Dictionary in GrandPrix.CUPS:
		if c.has("needs") and cup_open(str(c.id)) and not _cups_shown.has(str(c.id)):
			_cups_shown.append(str(c.id))
	_store()


## "Kip and the Lantern Cart" / "The School Bus".
static func text_of(u: Dictionary) -> String:
	if not u.has("body"):
		return Roster.find(str(u.driver)).display_name
	var kart := str(KartParts.BODIES[u.body].name)
	return "%s and the %s" % [Roster.find(str(u.driver)).display_name, kart] if u.has("driver") else "The %s" % kart


## The open parts for a slot, in the builder's order.
static func parts(slot: String) -> Array:
	return KartParts.table(slot).keys().filter(func(id: String) -> bool: return is_open(slot, id))


# --- Cups ------------------------------------------------------------------------

## Your best trophy in a cup: 0 gold, 1 silver, 2 bronze, -1 none yet.
static func trophy(cup: String) -> int:
	_load()
	return int(_trophies.get(cup, -1))


## A Grand Prix is over and you placed `place` (0-based). Keeps your best.
static func cup_done(cup: String, place: int) -> void:
	_load()
	if place < 0 or place > 2:
		return
	if trophy(cup) < 0 or place < trophy(cup):
		_trophies[cup] = place
		_store()


## Can this cup (and its tracks) be played?
static func cup_open(id: String) -> bool:
	_load()
	if _all_cups:
		return true
	for need: String in GrandPrix.cup_info(id).get("needs", []):
		if trophy(need) < 0:
			return false
	return true


## The open cups' ids (online: sent to the host, so the vote only offers
## tracks everyone has).
static func open_cups() -> Array:
	return GrandPrix.CUPS.filter(func(c: Dictionary) -> bool: return cup_open(str(c.id))).map(func(c: Dictionary) -> String: return str(c.id))


## Is this track in an open cup? (Tracks in no cup are always open.)
static func track_open(track: String) -> bool:
	for c: Dictionary in GrandPrix.CUPS:
		if track in (c.tracks as Array):
			return cup_open(str(c.id))
	return true


## "Win a trophy in the Handy Cup, the Clicker Cup and the Chill Cup to open it."
static func cup_hint(id: String) -> String:
	var names: PackedStringArray = []
	for need: String in GrandPrix.cup_info(id).get("needs", []):
		if trophy(need) < 0:
			if not cup_open(need):   # (a cup that's still locked itself stays nameless)
				return "Open the cup before this one first."
			names.append("the " + str(GrandPrix.cup_info(need).name).trim_prefix("The "))
	var list := names[0] if names.size() == 1 else ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]
	return "Win a trophy (top 3) in %s to open it." % list
