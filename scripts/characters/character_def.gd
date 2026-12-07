class_name CharacterDef
extends Resource
## One playable character: who they are, where they're from, their stats and
## the scene/script that builds them in a kart.

@export var id := ""
@export var display_name := ""
## The game they come from (for the select screen).
@export var from_game := ""
## Script extending Driver that builds and animates the character.
@export var driver_script: Script
@export var kart_paint := Color.WHITE
@export var kart_trim := Color("2b2f3a")
@export_group("Stats (1-5)")
@export_range(1, 5) var speed := 3
@export_range(1, 5) var acceleration := 3
@export_range(1, 5) var handling := 3
@export_range(1, 5) var weight := 3
## Mini-turbo: how fast drifts charge and how long their boosts last.
@export_range(1, 5) var turbo := 3


func make_driver() -> Driver:
	var d: Driver = driver_script.new()
	d.name = id
	return d
