class_name VoiceBank
extends RefCounted
## Each driver's sounds, all taken from their home game (copied into
## audio/voices/<id>/; where each came from is in audio/voices/SOURCES.md).
##
## Events:  hello (highlighted in the menu)  select (picked)  hit (spun out)
##          bump (kart into kart)  attack (your item got someone)
##          boost (a big drift turbo)  win (finished top 3)  lose (finished lower)
##
## babble: folder of a/e/i/o/u vowel clips. The character "talks" a short
##   phrase of them per event (CharacterVoice.PHRASES), the way they speak in
##   their own game's dialogue (Hop, Binn, Tingot, Helbob).
## sfx: event -> list of [file, gain dB]; one is picked at random each time,
##   played over any babble.
## pitch: the character's base pitch. The Bingit skaters share the hockey
##   sounds, pitched apart so they don't sound identical.

## Bingit Hockey: checks, stick swings, the puck shot, the goal crowd.
const _CHECK := ["bingit/checkHit.ogg", 8.0]
const _PUSH := ["bingit/checkPush.ogg", -2.0]
const _SWING := ["bingit/stickSwing.ogg", 6.0]
const _SHOT := ["bingit/puckShoot.ogg", 12.0]
const _CHEER := ["bingit/goalCheer.ogg", 1.0]
const _BOOM := ["bingit/bombExplode.ogg", -4.0]
const _UNLOCK := ["bingit/achievementUnlocked.ogg", 4.0]

const VOICES := {
	# --- Bingit Hockey ---
	"orange_guy": {"pitch": 1.0, "sfx": {
		"hello": [_PUSH], "select": [_PUSH], "hit": [_CHECK], "bump": [_PUSH],
		"attack": [_SWING], "boost": [_SHOT], "win": [_CHEER], "lose": [_CHECK]}},
	"blue_guy": {"pitch": 1.08, "sfx": {
		"hello": [_SWING], "select": [_SHOT], "hit": [_CHECK], "bump": [_CHECK],
		"attack": [_SHOT], "boost": [_SHOT], "win": [_UNLOCK], "lose": [_CHECK]}},
	"gobby": {"pitch": 0.88, "sfx": {
		"hello": [_SWING], "select": [_SWING], "hit": [_CHECK], "bump": [_PUSH],
		"attack": [_SWING], "boost": [_SWING], "win": [_CHEER], "lose": [_PUSH]}},
	# Drakos is the hulking bruiser: everything lower and heavier, the bomb blast as his roar.
	"drakos": {"pitch": 0.78, "sfx": {
		"hello": [_CHECK], "select": [_BOOM], "hit": [_CHECK], "bump": [_CHECK],
		"attack": [_SHOT], "boost": [_SHOT], "win": [_CHEER], "lose": [_CHECK]}},
	# --- Project Echo: the guard's whistle, the alarm, duty chimes ---
	"aero_guard": {"pitch": 1.0, "sfx": {
		"hello": [["aero_guard/bell.wav", 3.0]], "select": [["aero_guard/whistle.wav", -9.0]],
		"hit": [["aero_guard/alarm.wav", -10.0]], "bump": [["aero_guard/clunk.wav", 5.0]],
		"attack": [["aero_guard/whistle.wav", -9.0]], "boost": [["aero_guard/good.wav", 5.0]],
		"win": [["aero_guard/whistle.wav", -9.0]], "lose": [["aero_guard/bad.wav", -5.0]]}},
	# --- Project Hop: Hop's recorded babble; Binn's synthesized one ---
	"hop": {"pitch": 1.0, "babble": "hop", "babble_gain": 0.0, "variance": 0.07},
	"binn": {"pitch": 1.0, "babble": "binn", "babble_gain": -1.0, "variance": 0.09},
	# --- Project Seedling: only the Captain himself (his grunts, his whistle), never his sprouts ---
	"captain": {"pitch": 1.0, "sfx": {
		"hello": [["captain/whistle.ogg", 2.0]],
		"select": [["captain/whistle_hold.ogg", 0.0]],
		"hit": [["captain/captain_hurt_1.ogg", 0.0], ["captain/captain_hurt_2.ogg", 0.0], ["captain/captain_hurt_3.ogg", 0.0],
			["captain/captain_hurt_4.ogg", 1.0], ["captain/captain_hurt_5.ogg", 0.0]],
		"bump": [["captain/captain_hurt_2.ogg", -4.0], ["captain/captain_hurt_5.ogg", -4.0]],
		"attack": [["captain/whistle.ogg", 2.0]],
		"boost": [["captain/whistle.ogg", 2.0]],
		"win": [["captain/whistle_hold.ogg", 0.0]],
		"lose": [["captain/captain_down_1.ogg", 2.0], ["captain/captain_down_2.ogg", 2.0], ["captain/captain_down_3.ogg", 2.0]]}},
	# --- Share Simulator: the goofy noises (nothing from its grown-up side) ---
	"share_dude": {"pitch": 1.0, "sfx": {
		"hello": [["share_dude/hmm.wav", -1.0]], "select": [["share_dude/alert.wav", -2.0]],
		"hit": [["share_dude/slip.wav", -4.0]], "bump": [["share_dude/thump.wav", -1.0]],
		"attack": [["share_dude/squeak.wav", 1.0]], "boost": [["share_dude/squeak.wav", 1.0]],
		"win": [["share_dude/jingle.wav", 1.0]], "lose": [["share_dude/sad.wav", -9.0]]}},
	# --- Tingot Clicker: Tingot's and Helbob's dialogue voices, game-show stings ---
	"tingot": {"pitch": 1.0, "babble": "tingot", "babble_gain": 2.0, "variance": 0.08, "sfx": {
		"win": [["tingot/win.wav", 2.0]]}},
	"helbob": {"pitch": 0.85, "babble": "helbob", "babble_gain": 2.0, "variance": 0.06},
	"contestant": {"pitch": 1.0, "sfx": {
		"hello": [["contestant/pickup.wav", 2.0]], "select": [["contestant/buy.wav", 2.0]],
		"hit": [["contestant/hurt.wav", 2.0]], "bump": [["contestant/hurt.wav", -3.0]],
		"attack": [["contestant/win.wav", 2.0]], "boost": [["contestant/pickup.wav", 2.0]],
		"win": [["contestant/flawless.wav", 2.0]], "lose": [["contestant/fail.wav", 2.0]]}},
	# --- Small Round World: Kip never speaks, so it's all moves and chimes ---
	# --- Arlo the Robot: the game's own chip sound effects (tools/bake_arlo_sfx.gd) ---
	"arlo": {"pitch": 1.0, "sfx": {
		"hello": [["arlo/charged.wav", 0.0]], "select": [["arlo/blast_ready.wav", 0.0]],
		"hit": [["arlo/hurt.wav", 0.0]], "bump": [["arlo/clank.wav", 2.0], ["arlo/hit.wav", 2.0]],
		"attack": [["arlo/charge_fire.wav", 0.0]], "boost": [["arlo/dash.wav", 2.0]],
		"win": [["arlo/mod.wav", 0.0]], "lose": [["arlo/powerdown.wav", -2.0]]}},
	"zip": {"pitch": 1.25, "sfx": {
		"hello": [["arlo/pickup.wav", 0.0]], "select": [["arlo/chip.wav", 0.0]],
		"hit": [["arlo/hurt.wav", 0.0]], "bump": [["arlo/hit.wav", 2.0]],
		"attack": [["arlo/shoot.wav", 0.0]], "boost": [["arlo/rocket.wav", 0.0]],
		"win": [["arlo/checkpoint.wav", 0.0]], "lose": [["arlo/sputter.wav", -2.0]]}},
	"servo": {"pitch": 0.85, "sfx": {
		"hello": [["arlo/laugh.wav", 0.0]], "select": [["arlo/laugh.wav", 0.0]],
		"hit": [["arlo/hurt.wav", 0.0]], "bump": [["arlo/clank.wav", 2.0]],
		"attack": [["arlo/laugh.wav", 0.0]], "boost": [["arlo/rev.wav", 0.0]],
		"win": [["arlo/laugh.wav", 0.0]], "lose": [["arlo/powerdown.wav", -2.0]]}},
	"kip": {"pitch": 1.0, "sfx": {
		"hello": [["kip/coin.wav", -2.0]], "select": [["kip/charged.wav", -1.0]],
		"hit": [["kip/impactPunch_medium_000.ogg", 1.0]], "bump": [["kip/impactSoft_medium_000.ogg", 1.0], ["kip/impactSoft_medium_001.ogg", 1.0]],
		"attack": [["kip/coin.wav", -1.0]], "boost": [["kip/spin.wav", -1.0]],
		"win": [["kip/heart.wav", 1.0]], "lose": [["kip/out_of_lives.wav", -2.0]]}},
	# Robin: the lantern and the chime their words appear with, and falling stars.
	"robin": {"pitch": 1.0, "sfx": {
		"hello": [["robin/herder.wav", -2.0]], "select": [["robin/lantern.wav", -2.0]],
		"hit": [["robin/star_hit.wav", 0.0]], "bump": [["robin/star_land.wav", -4.0]],
		"attack": [["robin/star_piece_1.wav", 0.0], ["robin/star_piece_2.wav", 0.0]], "boost": [["robin/shooting_star.wav", -8.0]],
		"win": [["robin/heart.wav", 1.0]], "lose": [["robin/out_of_lives.wav", -3.0]]}},
	# --- Arena Cards: its knocks, thuds and round stings, never a gun ---
	"swat": {"pitch": 0.92, "sfx": {
		"hello": [["arena/grapple_0.ogg", 0.0]], "select": [["arena/round_start.ogg", 0.0]],
		"hit": [["arena/hurt_0.ogg", 2.0], ["arena/hurt_1.ogg", 2.0]], "bump": [["arena/impact_0.ogg", 1.0], ["arena/impact_1.ogg", 1.0]],
		"attack": [["arena/kill.ogg", 1.0]], "boost": [["arena/grapple_1.ogg", 1.0]],
		"win": [["arena/round_win.ogg", 1.0]], "lose": [["arena/round_lose.ogg", 1.0]]}},
	"construction": {"pitch": 1.06, "sfx": {
		"hello": [["arena/impact_2.ogg", 0.0]], "select": [["arena/pick.ogg", 2.0]],
		"hit": [["arena/hurt_2.ogg", 2.0], ["arena/hurt_3.ogg", 2.0], ["arena/hurt_4.ogg", 2.0]], "bump": [["arena/land_0.ogg", 1.0], ["arena/land_1.ogg", 1.0]],
		"attack": [["arena/impact_3.ogg", 2.0]], "boost": [["arena/hit_0.ogg", 1.0], ["arena/hit_1.ogg", 1.0]],
		"win": [["arena/round_win.ogg", 1.0]], "lose": [["arena/round_lose.ogg", 1.0]]}},
	# --- The devs: plain sounds (CC0 Kenney) until they record something ---
	"jojo": {"pitch": 1.0, "sfx": {
		"hello": [["devs/pluck_001.ogg", 0.0], ["devs/pluck_002.ogg", 0.0]], "select": [["devs/powerUp2.ogg", -4.0]],
		"hit": [["devs/impactPunch_medium_000.ogg", 2.0]], "bump": [["devs/impactSoft_medium_000.ogg", 2.0]],
		"attack": [["devs/threeTone1.ogg", -3.0]], "boost": [["devs/powerUp7.ogg", -5.0]],
		"win": [["devs/confirmation_002.ogg", 1.0]], "lose": [["devs/minimize_006.ogg", 0.0]]}},
	"nai": {"pitch": 1.3, "sfx": {
		"hello": [["devs/glass_001.ogg", 0.0], ["devs/glass_004.ogg", 0.0]], "select": [["devs/confirmation_004.ogg", 1.0]],
		"hit": [["devs/impactPunch_medium_001.ogg", 1.0]], "bump": [["devs/impactSoft_medium_001.ogg", 2.0]],
		"attack": [["devs/confirmation_001.ogg", 0.0]], "boost": [["devs/powerUp11.ogg", -5.0]],
		"win": [["devs/confirmation_004.ogg", 1.0]], "lose": [["devs/question_004.ogg", 0.0]]}},
	"twan": {"pitch": 0.85, "sfx": {
		"hello": [["devs/impactWood_medium_000.ogg", 0.0]], "select": [["devs/impactWood_medium_001.ogg", 3.0]],
		"hit": [["devs/impactPunch_medium_002.ogg", 3.0]], "bump": [["devs/impactPunch_medium_000.ogg", 0.0]],
		"attack": [["devs/twoTone2.ogg", -4.0]], "boost": [["devs/phaserUp5.ogg", -6.0]],
		"win": [["devs/confirmation_003.ogg", 1.0]], "lose": [["devs/error_004.ogg", 0.0]]}},
	"hendrix": {"pitch": 0.95, "sfx": {
		"hello": [["devs/question_001.ogg", 0.0]], "select": [["devs/question_003.ogg", 0.0]],
		"hit": [["devs/impactSoft_medium_002.ogg", 3.0]], "bump": [["devs/impactSoft_medium_000.ogg", 2.0]],
		"attack": [["devs/question_001.ogg", 2.0]], "boost": [["devs/pepSound3.ogg", -5.0]],
		"win": [["devs/question_003.ogg", 1.0]], "lose": [["devs/bong_001.ogg", 0.0]]}},
	"elec": {"pitch": 0.8, "sfx": {
		"hello": [["devs/select_002.ogg", 1.0]], "select": [["devs/maximize_006.ogg", 0.0]],
		"hit": [["devs/impactSoft_medium_001.ogg", 3.0]], "bump": [["devs/impactSoft_medium_002.ogg", 1.0]],
		"attack": [["devs/select_006.ogg", 1.0]], "boost": [["devs/maximize_006.ogg", 0.0]],
		"win": [["devs/confirmation_001.ogg", 1.0]], "lose": [["devs/select_002.ogg", 0.0]]}},
}

const DIR := "res://audio/voices/"


static func of(id: String) -> Dictionary:
	return VOICES.get(id, {})


static func stream(file: String) -> AudioStream:
	# (Godot keeps loaded files cached itself.)
	return load(DIR + file) as AudioStream if ResourceLoader.exists(DIR + file) else null


## The babble vowel clips for a character ("a".."u" -> stream).
static func vowels(folder: String) -> Dictionary:
	var out := {}
	for v in "aeiou":
		for ext in ["ogg", "wav"]:
			var s := stream("%s/%s.%s" % [folder, v, ext])
			if s:
				out[v] = s
				break
	return out
