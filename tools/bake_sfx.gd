extends SceneTree
## Bakes the two looping kart sounds the sound packs don't have into .wav files
## under audio/sfx/baked/:
##   - engine_loop.wav: a small buzzy kart engine. Every frequency in it is a
##     whole number of cycles per second and the file is exactly 1 s long, so
##     it loops without a click. KartAudio raises its pitch with speed.
##   - skid_loop.wav: tyre squeal + scrub for drifting (also 1 s, seamless).
##   - lightning.wav: Chain Lightning's crackle (not a loop), by the same recipe
##     as Arena Cards' own (its scripts/autoload/sfx.gd "lightning").
## Run: godot --headless --path . --script res://tools/bake_sfx.gd

const RATE := 22050


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audio/sfx/baked"))
	_save(_engine(), "engine_loop.wav")
	_save(_skid(), "skid_loop.wav")
	_save(_lightning(), "lightning.wav")
	quit()


func _save(samples: PackedFloat32Array, file: String) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.save_to_wav("res://audio/sfx/baked/" + file)
	print("baked ", file)


## Sparse random spikes that die away, with the low end taken out.
func _lightning() -> PackedFloat32Array:
	seed(7)   # (the same crackle every bake)
	var out := PackedFloat32Array()
	out.resize(int(0.45 * RATE))
	var on := false
	for i in out.size():
		if i % 64 == 0:
			on = randf() < 0.25
		if on:
			out[i] = randf_range(-1.0, 1.0) * 0.9 * exp(-(i / float(RATE)) * 7.0)
	var a := 1.0 / (1.0 + TAU * 900.0 / RATE)   # (high-pass at 900 Hz)
	var was_in := 0.0
	var was_out := 0.0
	for i in out.size():
		var v := out[i]
		was_out = a * (was_out + v - was_in)
		was_in = v
		out[i] = was_out
	return out


## 48 Hz buzz (rich in harmonics, like a small single-cylinder engine), with
## a "putt-putt" firing pulse 24 times a second and a little grit.
func _engine() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var f0 := 48.0
	var lp := 0.0
	for i in RATE:
		var t := float(i) / RATE
		var s := 0.0
		for k in range(1, 36):
			s += sin(TAU * f0 * k * t + k * 0.7) / pow(k, 0.85)
		# Firing pulses: sharp attack, quick decay, 24 per second.
		var ph := fmod(t * 24.0, 1.0)
		var pulse := 0.55 + 0.45 * exp(-ph * 6.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		out[i] = s * pulse + lp * 0.6
	return out


## High squeal (wobbling 6 times a second) over filtered scrub noise.
func _skid() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lo := 0.0
	var band := 0.0
	for i in RATE:
		var t := float(i) / RATE
		var f := 1100.0
		# (phase of a 1100 Hz tone with ±40 Hz vibrato at 6 Hz; both whole numbers)
		var phase := TAU * f * t + 40.0 / 6.0 * sin(TAU * 6.0 * t)
		var squeal := sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)
		var n := rng.randf_range(-1.0, 1.0)
		lo += (n - lo) * 0.45
		band += (lo - band) * 0.25
		var scrub := lo - band
		# Fade the noise in and out at the ends so its loop point is smooth.
		var edge := clampf(minf(t, 1.0 - t) * 40.0, 0.0, 1.0)
		out[i] = squeal * 0.45 + scrub * 1.4 * edge
	return out
