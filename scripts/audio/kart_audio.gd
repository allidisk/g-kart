class_name KartAudio
extends Node3D
## A kart's own sounds in a race: the engine (pitch follows speed, revs on
## the grid), tyre squeal while drifting, the boost roar, and one-shots for
## hops, landings, bumps, spin-outs and mini-turbo tiers (Kart.sound_event).
## Positional, so CPU karts are heard where they are; yours is a bit louder.
## Not added on the menu turntable (no engines there).

const ENGINE := "sfx/baked/engine_loop.wav"
const SKID := "sfx/baked/skid_loop.wav"
const THRUST := "sfx/kenney_scifi/thrusterFire_000.ogg"
## Engine pitch at a standstill and at top speed.
const IDLE_PITCH := 0.75
const TOP_PITCH := 2.1
## Tier-up chime pitch for tiers 1, 2, 3.
const TIER_PITCH := [1.0, 1.0, 1.26, 1.5]
## Loop levels (dB) for your kart. CPU karts sit CPU_LOOPS_DB under that (twelve
## engines add up fast), and their hops, bumps and chimes CPU_SHOTS_DB under.
const ENGINE_DB := -17.0
const SKID_DB := -19.0
const THRUST_DB := -15.0
const CPU_LOOPS_DB := -12.0
const CPU_SHOTS_DB := -5.0

var kart: Kart
## The player's kart: louder.
var loud := false

var _engine: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _was_boosting := false
var _gain := 0.0   # 0 for you, CPU_LOOPS_DB for CPUs
var _last := {}   # one-shot -> time it last played (stops repeats piling up)


func _ready() -> void:
	kart = get_parent() as Kart
	_gain = 0.0 if loud else CPU_LOOPS_DB
	_engine = _loop(ENGINE, ENGINE_DB)
	_skid = _loop(SKID, SKID_DB)
	_thrust = _loop(THRUST, THRUST_DB)
	_engine.play()
	kart.sound_event.connect(_on_event)


func _loop(file: String, db: float) -> AudioStreamPlayer3D:
	var s := Sfx.load_file(file)
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		s = w
	elif s is AudioStreamOggVorbis:
		var o := (s as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		s = o
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = Sfx.UNIT_SIZE if loud else 3.5
	p.max_distance = Sfx.MAX_DISTANCE * 0.7
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.volume_db = db + _gain
	p.bus = Settings.SFX_BUS
	add_child(p)
	return p


func _process(delta: float) -> void:
	if kart == null:
		return
	var slow := 0.6 if kart.slowmo_time > 0.0 else 1.0
	# Engine: pitch with speed; revving on the grid sends it up too.
	var k := clampf(absf(kart.speed) / kart.max_speed, 0.0, 1.35)
	var rev := 0.55 if (kart.frozen or kart.hold_time > 0.0) and kart.throttle > 0.5 else 0.0
	var want := lerpf(IDLE_PITCH, TOP_PITCH, maxf(k, rev))
	if kart.boost_time > 0.0:
		want += 0.15
	if kart.airborne:
		want += 0.1   # (wheels free: it races a little)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, want * slow, minf(delta * 8.0, 1.0))
	var gas := clampf(absf(kart.throttle), 0.0, 1.0)
	_engine.volume_db = lerpf(_engine.volume_db, ENGINE_DB - 3.0 + gas * 3.0 + _gain, minf(delta * 5.0, 1.0))
	# Tyres squeal while drifting on the ground (higher as the turbo charges).
	var skidding := kart.drifting and not kart.airborne
	_fade(_skid, skidding, SKID_DB, delta)
	_skid.pitch_scale = (1.0 + kart.drift_tier * 0.07) * slow
	# Boost: a whoosh as it kicks in, a roar while it lasts.
	var boosting := kart.boost_time > 0.0
	if boosting and not _was_boosting:
		_once("boost", 0.4)
		_thrust.play(randf() * 3.0)
	_was_boosting = boosting
	_fade(_thrust, boosting, THRUST_DB, delta)
	_thrust.pitch_scale = slow


## Fade a loop in when `on`, out (then stop) when not.
func _fade(p: AudioStreamPlayer3D, on: bool, db: float, delta: float) -> void:
	var full := db + _gain
	if on:
		if not p.playing:
			p.volume_db = full - 18.0
			p.play()
		p.volume_db = move_toward(p.volume_db, full, delta * 90.0)
	elif p.playing:
		p.volume_db = move_toward(p.volume_db, full - 30.0, delta * 60.0)
		if p.volume_db <= full - 29.0:
			p.stop()


func _on_event(e: String) -> void:
	match e:
		"hop":
			_once("hop", 0.15)
		"land":
			_once("land", 0.25)
		"trick":
			Sfx.at(self, "trick", 0.0 if loud else CPU_SHOTS_DB, 1.0, true)
		"tier_up":
			Sfx.at(self, "tier_up", 0.0 if loud else CPU_SHOTS_DB, TIER_PITCH[kart.drift_tier], true)
		"wall":
			_once("wall", 0.3)
		"kart_hit":
			_once("kart_hit", 0.3)
		"spin":
			_once("spin", 0.5)
		"slingshot":   # (air drafting: out of the wake with a boost)
			Sfx.at(self, "boost", 0.0 if loud else CPU_SHOTS_DB, 1.3, true)
		"wheelie":     # (a bike's front comes up: a low rising whoop)
			Sfx.at(self, "boost", -3.0 if loud else CPU_SHOTS_DB, 0.7, true)


func _once(sound: String, cooldown: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -99.0)) < cooldown:
		return
	_last[sound] = now
	Sfx.at(self, sound, 0.0 if loud else CPU_SHOTS_DB, 1.0, true)
