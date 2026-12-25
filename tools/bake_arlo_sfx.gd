extends SceneTree
## Bakes Arlo the Robot's sound effects to audio/voices/arlo/<name>.wav for
## Arlo, Zip and Dr. Servo's voices. Arlo plays its effects live on an
## emulated Genesis sound chip, so there are no files to copy; the effect
## scripts below are copied from ../arlo-robot-3/scripts/audio/sfx_data.gd
## and played here on a small square-wave + noise (SN76489-style) renderer.
## (Their FM parts are left out: only the PSG and noise parts are used.)
##   godot --headless --path . --script res://tools/bake_arlo_sfx.gd

const RATE := 44100
const CLOCK := 3579545.0
const OUT := "res://audio/voices/arlo/%s.wav"

## Steps: ["t", frames, hz_from, hz_to, att_from, att_to] tone,
## ["n", frames, mode, att_from, att_to] noise, ["r", frames] rest.
const SFX := {
	"shoot": [["psg3", [["t", 4, 1400, 700, 1, 8], ["t", 2, 700, 600, 9, 15]]]],
	"charged": [["psg2", [["t", 3, 1568, 1568, 3, 3], ["t", 3, 2093, 2093, 3, 4], ["t", 10, 2093, 2093, 6, 15]]]],
	"charge_fire": [["psg3", [["t", 4, 2000, 300, 0, 4], ["t", 8, 300, 120, 4, 15]]],
		["noise", [["n", 3, 4, 0, 3], ["n", 10, 5, 3, 15]]]],
	"rocket": [["noise", [["n", 4, 4, 1, 3], ["n", 14, 5, 3, 9]]], ["psg2", [["t", 14, 180, 520, 5, 12]]]],
	"dash": [["noise", [["n", 4, 4, 2, 5], ["n", 6, 5, 5, 15]]]],
	"hit": [["psg3", [["t", 3, 320, 160, 1, 5]]], ["noise", [["r", 3], ["n", 2, 4, 3, 15]]]],
	"clank": [["psg3", [["t", 2, 2400, 1800, 2, 6]]], ["noise", [["r", 2], ["n", 2, 4, 4, 15]]]],
	"hurt": [["psg2", [["t", 5, 900, 300, 0, 2], ["t", 7, 600, 200, 2, 15]]]],
	"pickup": [["psg2", [["t", 3, 880, 880, 1, 2], ["t", 3, 1320, 1320, 1, 2], ["t", 4, 1320, 1320, 3, 15]]]],
	"chip": [["psg2", [["t", 2, 1760, 1760, 1, 2], ["t", 3, 2637, 2637, 1, 3], ["t", 4, 2637, 2637, 4, 15]]]],
	"mod": [["psg2", [["t", 3, 523, 523, 1, 1], ["t", 3, 659, 659, 1, 1], ["t", 3, 784, 784, 1, 1],
		["t", 3, 1047, 1047, 1, 1], ["t", 3, 1319, 1319, 1, 2], ["t", 8, 1319, 1319, 3, 15]]]],
	"checkpoint": [["psg2", [["t", 4, 660, 660, 1, 2], ["t", 4, 990, 990, 1, 2], ["t", 4, 660, 660, 1, 2],
		["t", 8, 990, 990, 2, 15]]]],
	"blast_ready": [["psg2", [["t", 4, 1047, 1047, 1, 2], ["t", 4, 1319, 1319, 1, 2], ["t", 4, 1568, 1568, 1, 2],
		["t", 14, 2093, 2093, 1, 15]]]],
	"overclock": [["psg2", [["t", 30, 150, 3000, 3, 10]]], ["noise", [["n", 6, 4, 0, 1], ["n", 30, 4, 1, 15]]]],
	"powerdown": [["psg2", [["t", 36, 1800, 120, 2, 15]]]],
	"rev": [["psg3", [["t", 20, 70, 180, 4, 5], ["t", 10, 180, 120, 5, 15]]], ["noise", [["n", 28, 3, 6, 14]]]],
	"laugh": [["psg2", [["t", 5, 740, 520, 1, 6], ["r", 2], ["t", 5, 700, 490, 1, 6], ["r", 2], ["t", 5, 660, 460, 1, 6],
		["r", 2], ["t", 5, 620, 430, 1, 6], ["r", 2], ["t", 10, 600, 360, 1, 15]]],
		["psg3", [["t", 5, 1110, 780, 4, 9], ["r", 2], ["t", 5, 1050, 735, 4, 9], ["r", 2], ["t", 5, 990, 690, 4, 9],
		["r", 2], ["t", 5, 930, 645, 4, 9], ["r", 2], ["t", 10, 900, 540, 4, 15]]]],
	"sputter": [["noise", [["n", 4, 6, 3, 8], ["r", 6], ["n", 4, 6, 3, 8], ["r", 10], ["n", 4, 6, 4, 10], ["r", 14],
		["n", 6, 6, 5, 15]]]],
	"spring": [["psg2", [["t", 8, 300, 1200, 1, 5], ["t", 5, 1200, 1400, 7, 15]]]],
	"jump": [["psg2", [["t", 6, 260, 640, 2, 7], ["t", 2, 640, 700, 9, 15]]]],
	# Neon Boardwalk (from ../arlo-robot-2/scripts/audio/sfx_data.gd).
	"bumper": [["psg2", [["t", 2, 1760, 1760, 0, 0], ["t", 12, 1760, 1760, 1, 15]]],
		["psg3", [["t", 2, 2637, 2637, 2, 2], ["t", 12, 2637, 2637, 3, 15]]], ["noise", [["n", 3, 4, 2, 12]]]],
	"flipper": [["noise", [["n", 2, 5, 0, 4], ["n", 8, 6, 4, 15]]], ["psg2", [["t", 8, 220, 1100, 2, 12]]]],
	"explode": [["noise", [["n", 6, 4, 0, 3], ["n", 10, 5, 3, 8], ["n", 10, 6, 8, 15]]]],
	"crush": [["noise", [["n", 4, 5, 0, 4], ["n", 10, 6, 4, 15]]]],
	"eshot": [["psg3", [["t", 4, 520, 330, 3, 15]]]],
	"snap": [["psg3", [["t", 2, 1800, 1200, 2, 4], ["r", 2], ["t", 3, 1600, 900, 2, 15]]]],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audio/voices/arlo"))
	for name: String in SFX:
		_save(name, _render(SFX[name]))
	quit()


static func _amp(att: float) -> float:
	var a := int(round(att))
	return 0.0 if a >= 15 else pow(10.0, -a * 2.0 / 20.0)


## Per-frame [hz, amp, mode] for one part (60 frames a second).
static func _frames(steps: Array) -> Array:
	var out: Array = []
	for s: Array in steps:
		var n: int = s[1]
		for f in n:
			var k := float(f) / maxf(n - 1, 1)
			match str(s[0]):
				"t":
					out.append([lerpf(s[2], s[3], k), _amp(lerpf(s[4], s[5], k)), 0])
				"n":
					out.append([0.0, _amp(lerpf(s[3], s[4], k)), int(s[2])])
				_:
					out.append([0.0, 0.0, 0])
	return out


func _render(parts: Array) -> PackedFloat32Array:
	var chans := {}
	var frames := 0
	for p: Array in parts:
		chans[p[0]] = _frames(p[1])
		frames = maxi(frames, chans[p[0]].size())
	var per := RATE / 60
	var total := frames * per + RATE / 20
	var buf := PackedFloat32Array()
	buf.resize(total)
	for ch: String in chans:
		var fr: Array = chans[ch]
		var phase := 0.0
		var lfsr := 0x8000
		var nphase := 0.0
		var last_mode := -1
		for i in frames * per:
			var f := i / per
			if f >= fr.size():
				break
			var e: Array = fr[f]
			var amp: float = e[1]
			if amp <= 0.0:
				continue
			var v := 0.0
			if ch == "noise":
				var mode: int = e[2]
				if mode != last_mode:
					lfsr = 0x8000
					last_mode = mode
				# Shift rate: the chip's divider, or tone 3's when mode & 3 == 3.
				var np := float(16 << (mode & 3))
				if (mode & 3) == 3:
					var t3: Array = chans.get("psg3", [])
					var hz: float = t3[f][0] if f < t3.size() and float(t3[f][0]) > 0.0 else 600.0
					np = CLOCK / (32.0 * hz)
				nphase += CLOCK / 16.0 / (2.0 * np) / RATE
				while nphase >= 1.0:
					nphase -= 1.0
					var fbit := ((lfsr & 1) ^ ((lfsr >> 3) & 1)) if (mode & 4) else (lfsr & 1)
					lfsr = (lfsr >> 1) | (fbit << 15)
				v = amp if (lfsr & 1) else -amp
			else:
				phase = fmod(phase + float(e[0]) / RATE, 1.0)
				v = amp if phase < 0.5 else -amp
			buf[i] += v * 0.3
	return buf


func _save(name: String, buf: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.save_to_wav(ProjectSettings.globalize_path(OUT % name))
	print("wrote ", OUT % name)
