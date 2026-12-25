class_name RaceMusic
extends Node
## The race's music: the track's song (TrackList "music"), starting at GO and
## looping for the whole race. When you start the final lap it goes faster:
## - if the user made a final-lap version ("music_fast"), it crossfades to
##   that at the same point in the song (both are the same bars, so bar 20
##   of one becomes bar 20 of the other);
## - otherwise the song itself speeds up (FAST) without changing key: the
##   player runs faster, and a pitch shift on the Music bus brings the key
##   back down.
##
## On a track that moves to its song ("on_beat"), the song never speeds up and
## is held to the race's clock, which is what the track moves by (so it looks
## the same to everyone online).
##
## Songs are the user's own (audio/mus). Each loops from its very start, or
## from the end of its intro (TrackList.music_loop_from). The *_loop.ogg copies
## are seam-proofed: a 10 ms fade at both ends, or (with an intro) their last
## 10 ms blended into the 10 ms just before the loop point.

## Final-lap tempo when there's no fast version.
const FAST := 1.1
## How long the speed-up / crossfade takes (s).
const RAMP := 0.8
const SWAP := 0.12
const BUS := "Music"
## Music level (dB), under the sound effects.
const VOLUME_DB := -6.0

var race: Node
var _song: AudioStreamPlayer
var _fast_song: AudioStreamPlayer
var _shift: AudioEffectPitchShift
var _fast := false
var _t := 0.0
var _on_beat := false


func setup(r: Node, track_id: String) -> void:
	race = r
	_shift = music_bus()
	_on_beat = bool(TrackList.info(track_id).get("on_beat", false))
	_song = _make(TrackList.music(track_id), "Song", TrackList.music_loop_from(track_id))
	if _song:
		_fast_song = _make(TrackList.music(track_id, true), "FastSong", TrackList.music_loop_from(track_id, true))


func _make(path: String, node_name: String, loop_from := 0.0) -> AudioStreamPlayer:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamOggVorbis
	if stream == null:
		return null
	stream.loop = true
	stream.loop_offset = loop_from
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = stream
	p.bus = BUS
	p.volume_db = VOLUME_DB
	add_child(p)
	return p


## The Music bus (made on first use), with a pitch shift (off unless needed)
## that undoes the automatic speed-up's change of key.
static func music_bus() -> AudioEffectPitchShift:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
		var fx := AudioEffectPitchShift.new()
		fx.fft_size = AudioEffectPitchShift.FFT_SIZE_2048
		fx.oversampling = 4
		AudioServer.add_bus_effect(i, fx)
	var e := AudioServer.get_bus_effect(i, 0) as AudioEffectPitchShift
	e.pitch_scale = 1.0
	AudioServer.set_bus_effect_enabled(i, 0, false)
	return e


func _process(delta: float) -> void:
	if _song == null:
		return
	if not _fast and not _song.playing and str(race.get("state")) != "countdown":
		_song.play()
	if _on_beat:
		_hold_to_clock()
		return
	var you: Node = race.get("player")
	var info: Dictionary = race.get("info")
	var laps := int(race.get("laps"))
	# (Split screen: as soon as any player starts their last lap.)
	var last_lap := false
	for p: Node in (race.get("players") if race.get("players") else [you]):
		last_lap = last_lap or (p and info.has(p) and int(info[p].lap) >= laps)
	if not _fast and _song.playing and laps > 1 and last_lap:
		_fast = true
		if _fast_song:
			# Same bar and beat in the fast version (measured through the looping
			# part: the intros, if any, are different lengths).
			var a := _song.stream as AudioStreamOggVorbis
			var b := _fast_song.stream as AudioStreamOggVorbis
			var at := (_song.get_playback_position() - a.loop_offset) / (a.get_length() - a.loop_offset)
			_fast_song.volume_db = -60.0
			_fast_song.play(b.loop_offset + clampf(at, 0.0, 1.0) * (b.get_length() - b.loop_offset))
		else:
			AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(BUS), 0, true)
		if OS.get_cmdline_user_args().has("--racelog"):
			print("MUSIC final lap at %.2f: %s" % [float(race.get("race_time")), "fast version" if _fast_song else "speeding up"])
	if not _fast:
		return
	_t += delta
	if _fast_song:
		var k := clampf(_t / SWAP, 0.0, 1.0)
		_fast_song.volume_db = VOLUME_DB + linear_to_db(maxf(k, 0.001))
		_song.volume_db = VOLUME_DB + linear_to_db(maxf(1.0 - k, 0.001))
		if k >= 1.0 and _song.playing:
			_song.stop()
	else:
		var speed := lerpf(1.0, FAST, clampf(_t / RAMP, 0.0, 1.0))
		_song.pitch_scale = speed
		_shift.pitch_scale = 1.0 / speed


## Nudge the song (or, well out, jump it) to where the race's clock says it
## should be: so many seconds in, as heard, looping included.
func _hold_to_clock() -> void:
	if not _song.playing or not _song.can_process():
		return
	var s := _song.stream as AudioStreamOggVorbis
	var from := s.loop_offset
	var span := s.get_length() - from
	var want := float(race.get("race_time"))
	if want > from:
		want = from + fposmod(want - from, span)
	var heard := _song.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var out := want - heard
	if want >= from and heard >= from - 0.5:   # (either side of the loop)
		out = fposmod(out + span * 0.5, span) - span * 0.5
	if absf(out) > 0.25:
		_song.seek(maxf(want + AudioServer.get_output_latency(), 0.0))
		_song.pitch_scale = 1.0
	else:
		_song.pitch_scale = 1.0 + (clampf(out * 0.15, -0.01, 0.01) if absf(out) > 0.02 else 0.0)
