extends SceneTree
## Bakes the character sounds that their home games make in code (no audio
## files there) into .wav files under audio/voices/, so every character's
## sounds are plain files like the rest:
##   - Binn: babble vowels, from Project Hop's formant vowel synth (scripts/audio/voice.gd),
##     at Binn's voice settings (pitch 290 Hz, 0.07 s).
##   - Aero Guard: Project Echo's sound bank (scripts/sound_bank.gd): the guard's
##     whistle trill, the alarm, the duty chimes, the "robot" drone and the clunk.
## Run: godot --headless --path . --script res://tools/bake_voices.gd

const RATE := 22050
const FORMANTS := {
	"a": [[730.0, 1.0], [1090.0, 0.55], [2440.0, 0.2]],
	"e": [[530.0, 1.0], [1840.0, 0.5], [2480.0, 0.2]],
	"i": [[300.0, 1.0], [2290.0, 0.45], [3010.0, 0.2]],
	"o": [[570.0, 1.0], [840.0, 0.65], [2410.0, 0.12]],
	"u": [[320.0, 1.0], [870.0, 0.4], [2240.0, 0.1]],
}


func _initialize() -> void:
	for v: String in FORMANTS:
		_save(_vowel(v, 290.0, 0.07), "binn/%s.wav" % v)
	_save(_trill(), "aero_guard/whistle.wav")
	_save(_beeps(), "aero_guard/alarm.wav")
	_save(_ring(0.5, 880.0), "aero_guard/good.wav")
	_save(_tone(0.25, 180.0, 120.0, 0.4), "aero_guard/bad.wav")
	_save(_tone(0.6, 140.0, 190.0, 0.3), "aero_guard/robot.wav")
	_save(_ring(0.18, 150.0), "aero_guard/clunk.wav")
	_save(_ring(0.4, 1320.0), "aero_guard/bell.wav")
	quit()


func _save(w: AudioStreamWAV, path: String) -> void:
	w.save_to_wav("res://audio/voices/" + path)
	print("baked ", path)


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


# --- Project Hop: formant vowels ---------------------------------------------------

func _vowel(v: String, f0: float, dur: float) -> AudioStreamWAV:
	var amps: Array[float] = []
	var k := 1
	while k * f0 < 5000.0:
		var f := k * f0
		var a := 0.03 / k
		for fm: Array in FORMANTS[v]:
			var bw: float = fm[0] * 0.1 + 50.0
			a += fm[1] * exp(-pow((f - fm[0]) / bw, 2.0))
		amps.append(a)
		k += 1
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var peak := 0.0001
	var phase := 0.0
	for i in n:
		var p := float(i) / n
		phase += TAU * f0 * (1.0 + 0.05 * (1.0 - p)) / RATE
		var s := 0.0
		for h in amps.size():
			s += amps[h] * sin(phase * (h + 1))
		s *= minf(1.0, i / (RATE * 0.006)) * pow(1.0 - p, 1.5)
		buf[i] = s
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(buf[i] / peak * 0.6 * 32767.0))
	return _wav(data)


# --- Project Echo: sound bank ------------------------------------------------------

func _beeps() -> AudioStreamWAV:
	var count := int(RATE * 0.75)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var on := 1.0 if fmod(t, 0.25) < 0.14 else 0.0
		data.encode_s16(i * 2, int(sin(TAU * 1900.0 * t) * on * 0.6 * 32767))
	return _wav(data)


func _tone(length: float, from: float, to: float, volume: float) -> AudioStreamWAV:
	var count := int(RATE * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		phase += TAU * lerpf(from, to, float(i) / count) / RATE
		data.encode_s16(i * 2, int((sin(phase) + 0.4 * sin(phase * 2.0)) / 1.4 * volume * 32767))
	return _wav(data)


func _ring(length: float, pitch: float) -> AudioStreamWAV:
	var count := int(RATE * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		data.encode_s16(i * 2, int((sin(TAU * pitch * t) + 0.5 * sin(TAU * pitch * 2.76 * t)) / 1.5 * 0.35 * exp(-t * 5.0 / length) * 32767))
	return _wav(data)


func _trill() -> AudioStreamWAV:
	var count := int(RATE * 0.8)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		phase += TAU * (2300.0 + 160.0 * sin(TAU * 28.0 * t)) / RATE
		data.encode_s16(i * 2, int(sin(phase) * 0.5 * minf(t * 40.0, 1.0) * minf((0.8 - t) * 12.0, 1.0) * 32767))
	return _wav(data)
