class_name Sfx
extends RefCounted
## The game's sound effects: every named sound, which file(s) it uses, how
## loud and how much its pitch wobbles. Play one with
##   Sfx.at(node, "wall")   (in the world, heard from where the camera is)
##   Sfx.ui("ui_move")      (flat: menus, countdown, your lap/finish)
## Files live under audio/ (see audio/sfx/SOURCES.md). Item sounds come from
## the item's home game where it had a fitting one (audio/voices/...), the
## rest from the Kenney CC0 packs. Music is not here.

const DIR := "res://audio/"
const K := "sfx/kenney_"

## name -> [files, volume dB, pitch wobble (±)]
const SOUNDS := {
	# Karts
	"hop": [[K + "interface/drop_001.ogg", K + "interface/drop_002.ogg"], -9.0, 0.08],
	"land": [[K + "impact/impactSoft_medium_000.ogg", K + "impact/impactSoft_medium_001.ogg", K + "impact/impactSoft_medium_002.ogg"], -10.0, 0.08],
	"tier_up": [[K + "digital/pepSound1.ogg"], -8.0, 0.0],
	"trick": [[K + "digital/phaseJump1.ogg", K + "digital/phaseJump3.ogg"], -7.0, 0.04],
	# Drivers' own victory-pose sounds.
	"cheer_stick": [["voices/bingit/stickSwing.ogg"], 2.0, 0.05],
	"cheer_whistle": [["voices/captain/whistle.ogg"], -3.0, 0.03],
	"cheer_sprout": [["voices/captain/sprout_join_1.ogg", "voices/captain/sprout_join_2.ogg", "voices/captain/sprout_join_3.ogg"], -6.0, 0.08],
	"cheer_badge": [["voices/aero_guard/bell.wav"], 0.0, 0.0],
	"cheer_poof": [[K + "interface/drop_002.ogg"], -4.0, 0.06],
	"cheer_pop": [[K + "interface/pluck_001.ogg"], -4.0, 0.06],
	"cheer_sweep": [[K + "interface/scratch_001.ogg", K + "interface/scratch_002.ogg", K + "interface/scratch_003.ogg"], -6.0, 0.08],
	# Neon Boardwalk's rides and bots (Arlo the Robot 2's own effects).
	"pier_bumper": [["voices/arlo/bumper.wav"], -5.0, 0.04],
	"pier_flipper": [["voices/arlo/flipper.wav"], -2.0, 0.03],
	"pier_pop": [["voices/arlo/explode.wav"], -5.0, 0.06],
	"pier_crush": [["voices/arlo/crush.wav"], -2.0, 0.05],
	"pier_shot": [["voices/arlo/eshot.wav"], -7.0, 0.05],
	"pier_snap": [["voices/arlo/snap.wav"], -9.0, 0.04],
	"pier_rev": [["voices/arlo/rev.wav"], -4.0, 0.05],
	"pier_clank": [["voices/arlo/clank.wav"], -5.0, 0.05],
	"pier_spring": [["voices/arlo/spring.wav"], -4.0, 0.03],
	# The mansion's piano keys (a C major scale; audio/sfx/piano, FreePats CC0).
	"piano_c4": [["sfx/piano/c4.ogg"], -4.0, 0.0],
	"piano_d4": [["sfx/piano/d4.ogg"], -4.0, 0.0],
	"piano_e4": [["sfx/piano/e4.ogg"], -4.0, 0.0],
	"piano_f4": [["sfx/piano/f4.ogg"], -4.0, 0.0],
	"piano_g4": [["sfx/piano/g4.ogg"], -4.0, 0.0],
	"piano_a4": [["sfx/piano/a4.ogg"], -4.0, 0.0],
	"piano_b4": [["sfx/piano/b4.ogg"], -4.0, 0.0],
	"piano_c5": [["sfx/piano/c5.ogg"], -4.0, 0.0],
	# Ramp-trick sounds.
	"trick_buzzer": [["voices/contestant/click.wav"], 0.0, 0.03],
	"trick_ding": [["voices/contestant/pickup.wav"], -3.0, 0.0],
	"dev_hearts": [["voices/devs/glass_001.ogg", "voices/devs/glass_004.ogg"], -2.0, 0.06],
	"dev_pound": [["voices/devs/impactWood_medium_000.ogg", "voices/devs/impactWood_medium_001.ogg", "voices/devs/impactWood_medium_002.ogg"], -2.0, 0.06],
	"dev_clap": [["voices/devs/impactGeneric_light_000.ogg", "voices/devs/impactGeneric_light_001.ogg", "voices/devs/impactGeneric_light_002.ogg"], 0.0, 0.04],
	"boost": [[K + "digital/phaserUp1.ogg", K + "digital/phaserUp3.ogg"], -6.0, 0.05],
	"wall": [[K + "impact/impactPlate_light_000.ogg", K + "impact/impactPlate_light_001.ogg", K + "impact/impactPlate_light_002.ogg", K + "impact/impactPlate_medium_000.ogg", K + "impact/impactPlate_medium_001.ogg"], -4.0, 0.08],
	"kart_hit": [[K + "impact/impactPunch_medium_000.ogg", K + "impact/impactPunch_medium_001.ogg", K + "impact/impactPunch_medium_002.ogg"], -5.0, 0.08],
	"spin": [[K + "digital/lowDown.ogg"], -6.0, 0.04],
	"hit": [[K + "impact/impactPunch_heavy_000.ogg", K + "impact/impactPunch_heavy_001.ogg", K + "impact/impactPunch_heavy_002.ogg"], -2.0, 0.06],
	# Item boxes
	"item_box": [[K + "interface/glass_001.ogg", K + "interface/glass_002.ogg", K + "interface/glass_003.ogg"], -3.0, 0.05],
	"roulette": [[K + "interface/tick_001.ogg", K + "interface/tick_002.ogg"], -10.0, 0.06],
	"roulette_done": [[K + "interface/confirmation_001.ogg"], -6.0, 0.0],
	# Items (by id, when used)
	"item_spikeball": [["voices/bingit/puckShoot.ogg"], -2.0, 0.05],
	"item_shockwave": [[K + "scifi/lowFrequency_explosion_000.ogg"], -2.0, 0.04],
	"item_homing_bomb": [[K + "scifi/laserLarge_000.ogg"], -5.0, 0.04],
	"item_aero_bubble": [[K + "scifi/forceField_000.ogg", K + "scifi/forceField_001.ogg"], -4.0, 0.04],
	"item_sonar_pulse": [["voices/aero_guard/alarm.wav"], -6.0, 0.0],
	"item_beat_boost": [[K + "digital/threeTone1.ogg"], -6.0, 0.0],
	"item_paper_plane": [[K + "digital/phaseJump1.ogg"], -6.0, 0.05],
	"item_sprout_swarm": [["voices/captain/sprout_join_1.ogg", "voices/captain/sprout_join_2.ogg", "voices/captain/sprout_join_3.ogg"], -3.0, 0.05],
	"item_captains_whistle": [["voices/captain/whistle.ogg"], -3.0, 0.0],
	"item_plant_bait": [[K + "scifi/slime_000.ogg", K + "scifi/slime_001.ogg"], -4.0, 0.05],
	"item_bag_of_chips": [[K + "interface/scratch_001.ogg", K + "interface/scratch_002.ogg"], -4.0, 0.05],
	"item_emergency_beverage": [[K + "interface/glass_004.ogg"], -4.0, 0.0],
	"item_slow_mo": [[K + "digital/zapThreeToneDown.ogg"], -5.0, 0.0],
	"item_double_or_nothing": [["voices/contestant/buy.wav"], -4.0, 0.0],
	"item_grappling_hook": [["voices/arena/grapple_0.ogg", "voices/arena/grapple_1.ogg"], 0.0, 0.05],
	"item_chain_lightning": [["sfx/baked/lightning.wav"], -1.0, 0.04],
	"item_star_pieces": [["voices/kip/star_piece_1.wav", "voices/kip/star_piece_2.wav", "voices/kip/star_piece_3.wav"], -4.0, 0.03],
	"item_star_shot": [["voices/kip/throw.wav"], -3.0, 0.08],
	"item_leap_star": [["voices/kip/charged.wav"], -3.0, 0.0],
	# Item results
	"hook_catch": [[K + "impact/impactMetal_medium_000.ogg", K + "impact/impactMetal_medium_001.ogg", K + "impact/impactMetal_medium_002.ogg"], -2.0, 0.05],
	"hook_miss": [[K + "impact/impactMetal_light_000.ogg", K + "impact/impactMetal_light_001.ogg"], -4.0, 0.05],
	"zap": [["sfx/baked/lightning.wav"], -3.0, 0.12],
	"star_hit": [["voices/kip/star_hit.wav"], -2.0, 0.03],
	"leap_launch": [["voices/kip/launch.wav"], 0.0, 0.0],
	"leap_land": [["voices/kip/star_land.wav"], -2.0, 0.03],
	"gust": [["voices/kip/gust.wav"], -2.0, 0.06],
	"fluff_pop": [["voices/kip/enemy_pop.wav"], -2.0, 0.08],
	"crystal_break": [[K + "impact/impactGlass_heavy_000.ogg", K + "impact/impactGlass_heavy_001.ogg"], 2.0, 0.06],
	"bubble_pop": [[K + "impact/impactGlass_light_000.ogg", K + "impact/impactGlass_light_001.ogg"], -3.0, 0.08],
	"explosion": [[K + "scifi/explosionCrunch_000.ogg", K + "scifi/explosionCrunch_001.ogg", K + "scifi/explosionCrunch_002.ogg"], 0.0, 0.05],
	"chips_slip": [["voices/share_dude/slip.wav"], -4.0, 0.06],
	"chomp": [[K + "impact/impactWood_heavy_000.ogg", K + "impact/impactWood_heavy_001.ogg"], -3.0, 0.06],
	"blind": [[K + "digital/phaserDown1.ogg"], -6.0, 0.04],
	"coin_win": [["voices/contestant/win.wav"], -3.0, 0.0],
	"coin_lose": [["voices/contestant/fail.wav"], -3.0, 0.0],
	# Race (flat, for you)
	"count": [[K + "digital/tone1.ogg"], -6.0, 0.0],
	"go": [[K + "digital/threeTone2.ogg"], -4.0, 0.0],
	"lap": [[K + "digital/twoTone1.ogg"], -5.0, 0.0],
	"final_lap": [[K + "digital/zapThreeToneUp.ogg"], -4.0, 0.0],
	"finish": [[K + "digital/powerUp12.ogg"], -3.0, 0.0],
	# Kart Hockey (Battle)
	"goal": [["voices/bingit/goalCheer.ogg"], 0.0, 0.0],
	"puck_hit": [["voices/bingit/checkHit.ogg"], -3.0, 0.08],
	"bumper": [["voices/bingit/checkPush.ogg"], -2.0, 0.08],
	"teleport": [[K + "scifi/forceField_003.ogg"], -5.0, 0.05],
	# Menus
	"ui_move": [[K + "interface/select_001.ogg", K + "interface/select_002.ogg"], -8.0, 0.03],
	"ui_ok": [[K + "interface/confirmation_002.ogg"], -6.0, 0.0],
	"ui_back": [[K + "interface/back_001.ogg"], -6.0, 0.0],
	"ui_start": [[K + "interface/confirmation_004.ogg"], -4.0, 0.0],
	"ui_error": [[K + "interface/error_004.ogg"], -6.0, 0.0],
}

## Positional falloff (metres): close by is full volume, gone by MAX_DISTANCE.
const UNIT_SIZE := 9.0
const MAX_DISTANCE := 70.0
## Most world sounds playing at once (the rest are skipped).
const MAX_VOICES := 24
## Every one-shot sits this far under its listed level (headroom for music).
const LEVEL_DB := -4.0

static var _cache := {}
static var _playing := 0
## --sfxlog: print every sound as it starts (for testing without listening).
static var _log := OS.get_cmdline_user_args().has("--sfxlog")


## A file (relative to audio/), loaded once.
static func load_file(file: String) -> AudioStream:
	if not _cache.has(file):
		var path := DIR + file
		_cache[file] = load(path) as AudioStream if ResourceLoader.exists(path) else null
		if _cache[file] == null:
			push_warning("Sfx: missing " + path)
	return _cache[file]


## One of a sound's files, picked at random (null if unknown).
static func stream(sound: String) -> AudioStream:
	var def: Array = SOUNDS.get(sound, [])
	if def.is_empty():
		push_warning("Sfx: no sound called " + sound)
		return null
	return load_file(str((def[0] as Array).pick_random()))


## Play `sound` in the world at `where` (it rides along with `where` if `follow`).
## `db` and `pitch` adjust the sound's own settings.
static func at(where: Node3D, sound: String, db := 0.0, pitch := 1.0, follow := false) -> void:
	if where == null or not where.is_inside_tree() or _playing >= MAX_VOICES:
		return
	var s := stream(sound)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = UNIT_SIZE
	p.max_distance = MAX_DISTANCE
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_setup(p, sound, db, pitch)
	if follow:
		where.add_child(p)
	else:
		where.get_tree().current_scene.add_child(p)
		p.global_position = where.global_position
	_start(p, sound)


## Play `sound` flat (not in the world): menus, countdown, your laps.
static func ui(sound: String, db := 0.0, pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var s := stream(sound)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	_setup(p, sound, db, pitch)
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # (menu sounds play while paused too)
	tree.current_scene.add_child(p)
	_start(p, sound)


static func _setup(p: Node, sound: String, db: float, pitch: float) -> void:
	var def: Array = SOUNDS[sound]
	var wobble: float = def[2]
	p.set("volume_db", float(def[1]) + db + LEVEL_DB)
	p.set("pitch_scale", pitch * randf_range(1.0 - wobble, 1.0 + wobble))
	p.set("bus", Settings.SFX_BUS)


static func _start(p: Node, sound: String) -> void:
	_playing += 1
	p.connect("finished", func() -> void:
		_playing -= 1
		p.queue_free())
	p.tree_exiting.connect(func() -> void:
		if p.get("playing"):
			_playing -= 1)
	p.call("play")
	if _log:
		print("SFX %s" % sound)
