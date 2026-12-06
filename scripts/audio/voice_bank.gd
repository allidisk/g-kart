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
