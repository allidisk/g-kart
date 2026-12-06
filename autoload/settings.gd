extends Node
## The player's settings (the settings window: from the mode screen, or
## paused mid-race). Saved to user://settings.cfg and applied at startup.
##
## Volumes are 0..10 and set the level of their audio bus: Music (the songs),
## SFX (karts, items, menus) and Voices (the drivers). All three go to Master.

const PATH := "user://settings.cfg"
const SFX_BUS := "SFX"
const VOICE_BUS := "Voices"
const MAX_VOLUME := 10

## [key, label, kind] in the order the window lists them.
const ROWS := [
	["music", "Music", "volume"],
	["sfx", "Sound effects", "volume"],
	["voices", "Voices", "volume"],
	["fullscreen", "Fullscreen", "toggle"],
]
const DEFAULTS := {"music": 8, "sfx": 8, "voices": 8, "fullscreen": false}

var values := DEFAULTS.duplicate()


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key: String in DEFAULTS:
			values[key] = cfg.get_value("settings", key, DEFAULTS[key])
	apply()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	apply()
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("settings", key, values[key])
	cfg.save(PATH)


func apply() -> void:
	RaceMusic.music_bus()
	_bus_volume(RaceMusic.BUS, int(values.music))
	_bus_volume(SFX_BUS, int(values.sfx))
	_bus_volume(VOICE_BUS, int(values.voices))
	# (Headless runs and the editor's embedded game have no window to change.)
	if DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		var full := bool(values.fullscreen)
		var mode := DisplayServer.window_get_mode()
		var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if full != is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


## Makes the bus if it isn't there yet, and sets its level.
func _bus_volume(bus: String, level: int) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")
	var k := clampf(level / float(MAX_VOLUME), 0.0, 1.0)
	AudioServer.set_bus_mute(i, k <= 0.0)
	# (A gentle curve, so each step sounds about as big as the last.)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(k * k, 0.0001)))
