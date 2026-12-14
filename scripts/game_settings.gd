class_name GameSettings
extends RefCounted
## Choices made in the menus, carried into the race (static, so they survive
## scene changes). Command-line options still win when given.

## Character id the player drives ("" = the first in the roster).
static var driver := ""
static var difficulty := "normal"
## Engine class for Grand Prix and VS Race (50, 100 or 150; see Kart.CLASSES).
static var cc := 100
## "vs" (VS Race) or "time_trial".
static var mode := "vs"
## Track id (see TrackList).
static var track := "rink"
## Battle: 2 or 4 teams, or 0 = free-for-all (see BattleRules.team_options).
static var battle_teams := 4
## Battle: which game ("hockey", "loot" or "knockout"; see TrackList.GAMES).
static var battle_game := "hockey"
## (Laps are set per track: TrackList.laps.)
## Kart builds the player has made, per driver id (KartParts ids). A driver
## with no entry drives their signature build.
static var builds := {}


# --- Split screen ---------------------------------------------------------------------

const MAX_PARTY := 8
## One colour per player (their view's frame, tag and map ring).
const PARTY_COLORS := [Color("ff5a5a"), Color("4d9bff"), Color("ffd23f"), Color("6fe36f"),
	Color("ff8c12"), Color("c77dff"), Color("2ed9d0"), Color("ff7ac0")]
## Everyone playing on this screen: [{driver, build, device}], player 1 first.
## Empty = an ordinary one-player game.
static var party: Array[Dictionary] = []


static func is_split() -> bool:
	return party.size() > 1


## Which player (0 = player 1) drives character `id` in split screen, or -1.
static func party_index(id: String) -> int:
	for i in party.size():
		if str(party[i].driver) == id:
			return i
	return -1


## "P1  " before a split-screen player's name, "" for everyone else.
static func party_tag(id: String) -> String:
	var i := party_index(id)
	return "P%d  " % (i + 1) if i >= 0 and is_split() else ""
