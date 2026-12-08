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
