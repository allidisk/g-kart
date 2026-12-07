class_name CharacterVoice
extends Node3D
## A driver's sounds (VoiceBank): sits on their kart and plays their home
## game's noises when things happen: say("hit"), say("win") ...
## Positional in a race (CPUs far away are quiet or silent); `flat` for the
## menu turntable. Each event has a cooldown, and CPU voices share a limit
## so twelve karts don't all talk at once. The player's voice always plays.

## Babble phrases: [seconds in, vowel, pitch]. The character's own vowel clips
## are played in these little tunes: "hey!", "ah-ah!", "ha-ha-ha", a happy run up, a sad slide down, "yeah!".
const PHRASES := {
	"hello": [[0.0, "e", 1.05], [0.09, "i", 1.2]],
	"select": [[0.0, "e", 1.0], [0.09, "a", 1.1], [0.2, "i", 1.28]],
	"hit": [[0.0, "a", 1.35], [0.07, "a", 1.55]],
	"bump": [[0.0, "u", 0.95]],
	"attack": [[0.0, "a", 1.15], [0.11, "a", 1.22], [0.22, "a", 1.32]],
	"boost": [[0.0, "u", 1.0], [0.1, "o", 1.32]],
	"win": [[0.0, "e", 1.0], [0.08, "a", 1.1], [0.16, "i", 1.2], [0.26, "a", 1.3], [0.34, "o", 1.42], [0.46, "i", 1.58]],
	"lose": [[0.0, "o", 0.95], [0.16, "u", 0.85], [0.34, "u", 0.72]],
	"yeah": [[0.0, "e", 1.12], [0.09, "a", 1.34]],
}
## Seconds before the same event can play again.
const COOLDOWN := {"hello": 0.2, "select": 0.5, "hit": 1.0, "bump": 2.5, "attack": 1.5, "boost": 2.0, "win": 5.0, "lose": 5.0, "yeah": 1.0}
## The frequent ones, which CPU karts are rationed on (hits, attacks and finishes always play).
const CHATTER := ["hello", "bump", "boost", "yeah"]
## CPU voices: at most this many starts in any one second, across all karts.
const CPU_PER_SECOND := 3
## Positional falloff (metres).
const UNIT_SIZE := 7.0
const MAX_DISTANCE := 45.0

## Character id (VoiceBank key).
var id := ""
## The player's kart: a bit louder, never limited.
var loud := false
## Non-positional (menus).
var flat := false

var _def := {}
var _vowels := {}
var _players: Array[Node] = []
var _next := 0
var _queue: Array = []   # [time left, stream, pitch, gain]
var _last := {}          # event -> Time in seconds it last played
static var _cpu_starts: Array[float] = []
## --voicelog: print every sound as it starts (for testing without listening).
static var _log := OS.get_cmdline_user_args().has("--voicelog")


func _ready() -> void:
	_def = VoiceBank.of(id)
	if _def.has("babble"):
		_vowels = VoiceBank.vowels(str(_def.babble))
	for i in 4:
		var p: Node
		if flat:
			p = AudioStreamPlayer.new()
		else:
			var p3 := AudioStreamPlayer3D.new()
			p3.unit_size = UNIT_SIZE
			p3.max_distance = MAX_DISTANCE
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p = p3
		p.set("bus", Settings.VOICE_BUS)
		add_child(p)
		_players.append(p)


## Play this character's sound for `event` (see VoiceBank).
func say(event: String) -> void:
	if _def.is_empty() or not is_inside_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(event, -99.0)) < float(COOLDOWN.get(event, 1.0)):
		return
	if not loud and not flat and event in CHATTER:
		while not _cpu_starts.is_empty() and now - _cpu_starts[0] > 1.0:
			_cpu_starts.pop_front()
		if _cpu_starts.size() >= CPU_PER_SECOND:
			return
		_cpu_starts.append(now)
	_last[event] = now
	# Online: everyone else's copy of this kart says it too (sent in its snapshot).
	var k := get_parent() as Kart
	if k and not k.remote and Online.is_online() and k._net_events.size() < 32:
		k._net_events.append("say:" + event)
	if _log:
		print("VOICE %-11s %-7s%s" % [id, event, " (you)" if loud else ""])
	var base: float = _def.get("pitch", 1.0)
	var boost_db := 3.0 if loud else 0.0
	# Babble phrase.
	if not _vowels.is_empty() and PHRASES.has(event):
		var vary: float = _def.get("variance", 0.07)
		var gain: float = _def.get("babble_gain", 0.0)
		for b: Array in PHRASES[event]:
			var s: AudioStream = _vowels.get(b[1], _vowels.values()[0])
			_queue.append([float(b[0]), s, base * float(b[2]) * randf_range(1.0 - vary, 1.0 + vary), gain + boost_db])
	# Sound effect.
	var sfx: Dictionary = _def.get("sfx", {})
	if sfx.has(event):
		var pick: Array = (sfx[event] as Array).pick_random()
		var s := VoiceBank.stream(str(pick[0]))
		if s:
			_queue.append([0.0, s, base * randf_range(0.96, 1.04), float(pick[1]) + boost_db])


func _process(delta: float) -> void:
	var i := 0
	while i < _queue.size():
		_queue[i][0] -= delta
		if _queue[i][0] <= 0.0:
			_play(_queue[i][1], _queue[i][2], _queue[i][3])
			_queue.remove_at(i)
		else:
			i += 1


func _play(s: AudioStream, pitch: float, gain: float) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.set("stream", s)
	p.set("pitch_scale", pitch)
	p.set("volume_db", gain)
	p.call("play")
