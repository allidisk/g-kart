extends Node
## Looks at the PC when the game starts (on a thread, so it costs the player
## nothing), to warn about split screen with more than four players. Nothing
## is saved or sent anywhere, and nothing is ever locked: it's only a warning.
##
## Split screen leans hardest on the processor (it prepares every view, one
## after the other), and a name says little about speed, so besides reading
## the specs it times a very short sum on one core.
##
## Test: --fakespecs=low (pretend to be a slow PC), --hardware (print the scan).

signal scanned

## Recommended for 5 to 8 players (at that mode's 30 FPS). Measured on an
## i5-12600K / RTX 3060, which runs 8 views at about 40 FPS uncapped with the
## graphics card about a third busy: so ~80% of that processor's speed, and a
## modest separate graphics card.
const REC_CORES := 8          # (threads)
const REC_RAM_GB := 8.0
const REC_VRAM_GB := 4.0
## The timed sum, in ms: that PC takes REF_MS (always, to 0.01 ms) in a
## released build; up to REC_MS is fine. (The editor runs scripts slower.)
const REF_MS := 3.2
const EDITOR_SLOWER := 1.65
const REC_MS := REF_MS * 1.3
const LOOPS := 60000

var ready_yet := false
var cpu_name := ""
var cores := 0
var ram_gb := 0.0
var gpu_name := ""
var gpu_separate := true
## Graphics memory (GB); 0 = couldn't tell.
var vram_gb := 0.0
var speed_ms := 0.0

var _thread: Thread


func _ready() -> void:
	cpu_name = OS.get_processor_name().strip_edges()
	cores = OS.get_processor_count()
	ram_gb = float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	gpu_name = RenderingServer.get_video_adapter_name()
	gpu_separate = RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU \
		and RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_CPU
	if DisplayServer.get_name() == "headless":
		return
	_thread = Thread.new()
	_thread.start(_scan)


func _exit_tree() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null


func _scan() -> void:
	# The quickest of several goes: whatever else the PC is doing only slows it.
	var best := INF
	for i in 12:
		var t := Time.get_ticks_usec()
		_sum()
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
		OS.delay_msec(40)
	_done.call_deferred(best, _read_vram())


static func _sum() -> float:
	var x := 0.0
	for i in LOOPS:
		x += sin(float(i)) * 0.5
	return x


## Windows keeps each graphics card's memory size in the registry. The biggest one, in GB.
static func _read_vram() -> float:
	if OS.get_name() != "Windows":
		return 0.0
	var out: Array = []
	OS.execute("reg", ["query", "HKLM\\SYSTEM\\CurrentControlSet\\Control\\Class\\{4d36e968-e325-11ce-bfc1-08002be10318}",
		"/s", "/v", "HardwareInformation.qwMemorySize"], out)
	var best := 0
	for line in "".join(out).split("\n"):
		var at := line.find("0x")
		if at >= 0 and line.contains("qwMemorySize"):
			best = maxi(best, line.substr(at).strip_edges().hex_to_int())
	return best / 1073741824.0


func _done(ms: float, vram: float) -> void:
	speed_ms = ms / (EDITOR_SLOWER if OS.is_debug_build() else 1.0)
	vram_gb = vram
	if OS.get_cmdline_user_args().has("--fakespecs=low"):
		speed_ms = REC_MS * 2.0
		cores = 4
		vram_gb = 2.0
	ready_yet = true
	if OS.get_cmdline_user_args().has("--hardware"):
		print("HARDWARE %s (%d threads, %.2f ms)  %.1f GB RAM  %s (separate %s, %.1f GB)  below: %s" % [
			cpu_name, cores, speed_ms, ram_gb, gpu_name, gpu_separate, vram_gb, below_recommended()])
	scanned.emit()


## What falls short of the recommended specs for 5 to 8 players, in plain
## words (empty = this PC should be fine, or the scan hasn't finished).
func below_recommended() -> Array[String]:
	var out: Array[String] = []
	if not ready_yet:
		return out
	if speed_ms > REC_MS or cores < REC_CORES:
		out.append("Processor:  %s" % (cpu_name if cpu_name != "" else "slower than recommended"))
	if not gpu_separate:
		out.append("Graphics:  %s  (built in; a separate card is recommended)" % gpu_name)
	elif vram_gb > 0.0 and vram_gb < REC_VRAM_GB - 0.2:
		out.append("Graphics:  %s  (%d GB; %d GB recommended)" % [gpu_name, roundi(vram_gb), int(REC_VRAM_GB)])
	if ram_gb > 0.0 and ram_gb < REC_RAM_GB - 0.8:   # (a little is always set aside)
		out.append("Memory:  %d GB  (%d GB recommended)" % [roundi(ram_gb), int(REC_RAM_GB)])
	return out
