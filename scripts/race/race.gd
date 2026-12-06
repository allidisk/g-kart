class_name Race
extends Node3D
## A full race: 12 karts (you and 11 CPUs; just you in Time Trial) on The Rink. 3-2-1-GO countdown,
## laps counted at the start line, live places, a finish, and a results
## board. Enter races again; Esc goes back to the menu.
##
## Command-line options (after --): --driver=<id>  --laps=<n>  --difficulty=<easy|normal|hard>
##   --autopilot (a CPU drives your kart)  --racelog / --cpulog (CPU tuning output)
##   --track=<id> (see TrackList: rink, station)
##   --mode=<vs|time_trial>  (Time Trial: just you, no items, lap splits, saved bests)
##   --launch=<s> (test the start boost: as if you held accelerate from s seconds before GO)
##   --build=<body>,<wheels>,<exhaust> (your kart's parts, for testing builds)
##   --clip (no HUD, TV camera: for recording menu videos, see tools/make_clips.sh;
##   --clip=attract cuts between all the racers, for the title attract reel)

const PLACE_NAMES := ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th", "11th", "12th"]
## Where the player starts on the grid (0 = pole).
const PLAYER_SLOT := 7
const COUNTDOWN := 3.0
## Start boost: when you started holding accelerate, in seconds before GO.
## In the second half of "1" = great start (big boost), just before that =
## good start (small boost). Holding since back at "3" = the wheels spin and you
## start late. Let go and press again to re-time it.
const START_GREAT := Vector2(0.15, 0.55)
const START_GOOD := 0.9
const START_EARLY := 1.4
const START_BOOST := {"great": 1.1, "good": 0.5}
const START_STALL := 0.7
## CPUs try for a start boost with chance x + y * skill (about half the grid).
const CPU_TRY_START := Vector2(0.3, 0.35)

var laps := 3
var racing_line: RacingLine
var difficulty := KartCPU.Difficulty.NORMAL
var track: Track
## Which track (TrackList id).
var track_id := "rink"
var player: Kart
var karts: Array[Kart] = []
## Per kart: lap (0 until it first crosses the line), offset along the track,
## finish time (-1 = still racing), total progress.
var info := {}
var race_time := 0.0
var state := "countdown"   # countdown -> racing -> finished
var _clock := 0.0
var _finish_order: Array[Kart] = []
## Player karts holding accelerate in the countdown -> seconds left when they started.
var _launch := {}
## How your start went: "great", "good", "early" or "" (an ordinary start).
var start_result := ""
## CPU karts -> [start result, seconds before GO they rev up (-1 = they don't)].
var _cpu_start := {}

## "vs" or "time_trial" (GameSettings.mode, or --mode=).
var mode := "vs"
var time_trial := false
## Time Trial: your finished laps (seconds), the bests before this run, what you beat.
var lap_times: Array[float] = []
var record := {}
var new_records: Array[String] = []
var _lap_start := 0.0
## Last countdown number beeped (3, 2, 1).
var _beeped := 4

var hud: RaceHUD
var items: ItemSystem


func _ready() -> void:
	var args := _args()
	laps = int(args.get("laps", str(GameSettings.laps)))
	mode = str(args.get("mode", GameSettings.mode))
	track_id = str(args.get("track", GameSettings.track))
	time_trial = mode == "time_trial"
	if time_trial:
		record = Records.best(track_id, laps)
	_make_environment()
	track = TrackList.make(track_id)
	track.name = "Track"
	add_child(track)
	track.build()
	racing_line = RacingLine.new(track, track.line_margin)
	difficulty = {"easy": KartCPU.Difficulty.EASY, "hard": KartCPU.Difficulty.HARD}.get(str(args.get("difficulty", GameSettings.difficulty)), KartCPU.Difficulty.NORMAL)

	var roster := Roster.all()
	var want := str(args.get("driver", GameSettings.driver if GameSettings.driver != "" else roster[0].id))
	var mine := 0
	for i in roster.size():
		if roster[i].id == want:
			mine = i
	# Everyone else in roster order, the player slotted in mid-grid.
	var order: Array[CharacterDef] = []
	for i in roster.size():
		if i != mine:
			order.append(roster[i])
	var player_slot := PLAYER_SLOT
	if time_trial:
		order.clear()
		player_slot = 0
	order.insert(player_slot, roster[mine])
	for slot in order.size():
		var def := order[slot]
		var k := Kart.new()
		k.name = "Kart_" + def.id
		# Your kart is your build; CPUs drive their signature karts.
		var my_build: Dictionary = GameSettings.builds.get(def.id, {})
		if args.has("build"):   # debug: --build=body,wheels,exhaust
			var b := str(args.build).split(",")
			my_build = {"body": b[0], "wheels": b[1], "exhaust": b[2]}
		k.setup(def, my_build if slot == player_slot else {})
		add_child(k)
		k.global_transform = track.transform_at(-6.0 - slot * 6.0, 0.0 if time_trial else (-5.0 if slot % 2 == 0 else 5.0))
		k.heading = k.rotation.y
		k.spawn_transform = k.global_transform
		k.frozen = true
		k.set_meta("def", def)
		var is_player := slot == player_slot
		if is_player and not args.has("autopilot"):
			k.add_child(KartPlayerInput.new())
		else:
			k.add_child(_make_cpu(def.id))
		if is_player:
			player = k
			k.voice.loud = true
		var ka := KartAudio.new()
		ka.name = "Audio"
		ka.loud = is_player
		k.add_child(ka)
		karts.append(k)
		info[k] = {"lap": 0, "offset": _offset(k), "finish": -1.0, "progress": 0.0}

	for k in karts:
		for c in k.get_children():
			if c is KartCPU:
				c.others = karts
	_plan_cpu_starts()
	if str(args.get("cam", "")) == "top":
		# Debug: look straight down on the whole rink (under the roof and jumbotron).
		var top := Camera3D.new()
		top.projection = Camera3D.PROJECTION_ORTHOGONAL
		top.size = 125.0
		top.near = 0.5
		add_child(top)
		top.global_transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0, 6, 0))
		top.current = true
	else:
		var cam := ChaseCamera.new()
		cam.target = player
		cam.force_rear = str(args.get("cam", "")) == "rear"
		add_child(cam)
		cam.current = true
	items = ItemSystem.new()
	items.race = self
	add_child(items)
	track.attach(self)
	if args.has("clip"):
		# Recording a preview clip: no HUD, TV camera.
		var cc := ClipCamera.new()
		cc.target = player
		if str(args.clip) == "attract":
			cc.pool = karts   # the title screen's attract reel: cut between everyone
		add_child(cc)
		cc.current = true
	hud = RaceHUD.new()
	hud.race = self
	add_child(hud)
	hud.visible = not args.has("clip")


func _physics_process(delta: float) -> void:
	_clock += delta
	match state:
		"countdown":
			_time_launches()
			var n := ceili(countdown_left())
			if n < _beeped and n > 0:
				_beeped = n
				Sfx.ui("count")
			if _clock >= COUNTDOWN:
				state = "racing"
				Sfx.ui("go")
				for k in karts:
					k.frozen = false
				_launch_all()
				_cheer(1.0)
		"racing", "finished":
			race_time += delta
	_track_progress()
	_update_jumbotron()
	var mine: float = info[player].progress
	for k in karts:
		for c in k.get_children():
			if c is KartCPU:
				c.gap_to_player = float(info[k].progress) - mine


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_accept") and state == "finished":
		get_tree().reload_current_scene()
	elif Input.is_action_just_pressed("ui_cancel") and state == "finished":
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


# --- Start boost ---------------------------------------------------------------

## Note when each player starts holding accelerate (letting go resets it).
func _time_launches() -> void:
	for k in karts:
		if not _is_human(k):
			var plan: Array = _cpu_start.get(k, ["", -1.0])
			for c in k.get_children():
				if c is KartCPU:
					(c as KartCPU).grid_throttle = 1.0 if countdown_left() <= float(plan[1]) else 0.0
			continue
		if k.throttle > 0.5:
			if not _launch.has(k):
				_launch[k] = countdown_left()
		else:
			_launch.erase(k)


## GO: everyone gets their start. CPUs' timing comes down to their skill.
func _launch_all() -> void:
	if _args().has("launch"):   # debug: --launch=<s> = you started holding accelerate s seconds before GO
		_launch[player] = float(_args().launch)
	for k in karts:
		var result := ""
		if _is_human(k) or (k == player and _launch.has(k)):
			if _launch.has(k):
				var t: float = _launch[k]
				if t >= START_GREAT.x and t <= START_GREAT.y:
					result = "great"
				elif t > START_GREAT.y and t <= START_GOOD:
					result = "good"
				elif t > START_EARLY:
					result = "early"
		else:
			result = str(_cpu_start.get(k, [""])[0])
		if result in START_BOOST:
			k.give_boost(START_BOOST[result])
			if result == "great":
				k.voice.say("boost")
		elif result == "early":
			k.hold(START_STALL)
			if k.driver:
				k.driver.express("shocked", 1.2)
		if k == player:
			start_result = result
		if _args().has("racelog") and result != "":
			print("START %-11s %s" % [(k.get_meta("def") as CharacterDef).id, result])


## Each CPU's start is decided by its skill before the countdown, so it can
## rev up on the grid at the matching moment (and visibly jump the gun).
func _plan_cpu_starts() -> void:
	for k in karts:
		var skill := -1.0
		for c in k.get_children():
			if c is KartCPU:
				skill = (c as KartCPU)._skill
		if skill < 0.0:
			continue
		# Only some go for it (the better drivers more often); the rest just wait for GO.
		if randf() > CPU_TRY_START.x + CPU_TRY_START.y * skill:
			_cpu_start[k] = ["", -1.0]
			continue
		# Going for it: nail it, get it half right, or get twitchy, rev too
		# soon and burn out at GO.
		var r := randf()
		var great := 0.25 + 0.45 * skill
		if r < great:
			_cpu_start[k] = ["great", randf_range(START_GREAT.x + 0.05, START_GREAT.y - 0.05)]
		elif r < great + 0.3:
			_cpu_start[k] = ["good", randf_range(START_GREAT.y + 0.05, START_GOOD - 0.05)]
		else:
			_cpu_start[k] = ["early", randf_range(START_EARLY + 0.2, COUNTDOWN - 0.2)]


func _is_human(k: Kart) -> bool:
	return k.get_children().any(func(c: Node) -> bool: return c is KartPlayerInput)


# --- Laps and places ---------------------------------------------------------------

func _offset(k: Kart) -> float:
	return track.curve.get_closest_offset(track.to_local(k.global_position))


func _track_progress() -> void:
	var length := track.length()
	for k in karts:
		var d: Dictionary = info[k]
		var off := _offset(k)
		var was: float = d.offset
		# Crossing the start line forwards (or backwards, to stop cheating).
		if was > length * 0.75 and off < length * 0.25:
			d.lap += 1
			if k == player and d.lap >= 2:
				lap_times.append(race_time - _lap_start)
				_lap_start = race_time
				if d.lap < laps:
					Sfx.ui("lap")
				elif d.lap == laps:
					Sfx.ui("final_lap")
			if d.lap > laps and d.finish < 0.0:
				_finish(k)
		elif was < length * 0.25 and off > length * 0.75:
			d.lap -= 1
		d.offset = off
		d.progress = d.lap * length + off
		# Tuning log: who's still out there long after the winner.
		if _finish_order.size() > 0 and d.finish < 0.0 and Engine.get_physics_frames() % 600 == 0 and _args().has("racelog"):
			print("LATE %s lap=%d off=%.0f pos=%s v=%.1f" % [(k.get_meta("def") as CharacterDef).id, d.lap, off, k.global_position.round(), k.speed])
		# Respawn point follows you round (R puts you back on the track).
		if Engine.get_physics_frames() % 30 == 0 and not k.airborne and k.spin_time <= 0.0 and state != "countdown":
			k.spawn_transform = track.transform_at(off)


func _finish(k: Kart) -> void:
	info[k].finish = race_time
	k.finished = true
	_finish_order.append(k)
	if _finish_order.size() == 1:
		_cheer(1.0)
	if k == player:
		state = "finished"
		Sfx.ui("finish")
		if time_trial:
			# (Autopilot and clip runs are tests: they never save.)
			new_records = Records.submit(track_id, laps, race_time, best_lap(), (k.get_meta("def") as CharacterDef).id, not _args().has("autopilot"))
		# Let the CPU take your kart round a victory lap.
		for c in k.get_children():
			if c is KartPlayerInput:
				c.queue_free()
		if not k.get_children().any(func(c: Node) -> bool: return c is KartCPU):
			var cpu := _make_cpu((k.get_meta("def") as CharacterDef).id)
			cpu.others = karts
			k.add_child(cpu)
	k.driver.express("happy" if _finish_order.size() <= 3 else "sad", 4.0)
	k.voice.say("win" if _finish_order.size() <= 3 or time_trial else "lose")
	if _args().has("racelog"):
		var t: Array = []
		for c in k.get_children():
			if c is KartCPU:
				t = c.turbos
		print("FINISH %d %-12s %s turbos=%s wall=%d touch=%.1fs kart=%d" % [_finish_order.size(), (k.get_meta("def") as CharacterDef).id, _time(race_time), t, k.bumps_wall, k.wall_frames / 60.0, k.bumps_kart])
	# Debug: --quit-on-finish ends the run once you're over the line (or, with
	# =all, once everyone is).
	var qf: String = str(_args().get("quit-on-finish", ""))
	if _args().has("quit-on-finish") and ((qf != "all" and k == player) or _finish_order.size() == karts.size()):
		get_tree().quit()


## Time Trial: your quickest finished lap (-1 if none yet).
func best_lap() -> float:
	return float(lap_times.min()) if not lap_times.is_empty() else -1.0


## Karts in race order: finishers first (by time), then by distance covered.
func standings() -> Array[Kart]:
	var out: Array[Kart] = karts.duplicate()
	out.sort_custom(func(a: Kart, b: Kart) -> bool:
		var fa: float = info[a].finish
		var fb: float = info[b].finish
		if fa >= 0.0 or fb >= 0.0:
			if fa >= 0.0 and fb >= 0.0:
				return fa < fb
			return fa >= 0.0
		return info[a].progress > info[b].progress)
	return out


# --- HUD ---------------------------------------------------------------------------

## Seconds left on the 3-2-1 countdown (0 once racing).
func countdown_left() -> float:
	return maxf(COUNTDOWN - _clock, 0.0)


func finish_count() -> int:
	return _finish_order.size()


func _time(s: float) -> String:
	return UIStyle.time_text(s)


# --- Setup -------------------------------------------------------------------------

func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		if i >= 0:
			out[s.substr(0, i)] = s.substr(i + 1)
		else:
			out[s] = true
	return out


## Indoor arena light: bright, no haze, soft glow.
func _make_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4aa3ff")
	sm.sky_horizon_color = Color("bfe6ff")
	sm.ground_horizon_color = Color("bfe6ff")
	sm.ground_bottom_color = Color("c4c4c4")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eef0f2")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


# --- Arena -------------------------------------------------------------------------

var _leader: Kart


func _cheer(amount: float) -> void:
	if track is RinkTrack and (track as RinkTrack).arena:
		(track as RinkTrack).arena.cheer(amount)


## The jumbotron follows whoever's in first; the crowd roars at lead changes.
func _update_jumbotron() -> void:
	if not (track is RinkTrack) or (track as RinkTrack).arena == null:
		return
	var jt := (track as RinkTrack).arena.jumbotron
	var lead := standings()[0]
	if lead != _leader:
		if _leader != null and state == "racing":
			_cheer(0.7)
		_leader = lead
		jt.cut_to(lead)
	var def: CharacterDef = lead.get_meta("def")
	jt.leader_name = def.display_name
	match state:
		"countdown":
			jt.caption = "GET READY"
		_:
			jt.caption = "LAP %d/%d" % [clampi(info[lead].lap, 1, laps), laps] if info[lead].finish < 0.0 else "WINNER!"


func _make_cpu(id: String) -> KartCPU:
	var cpu := KartCPU.new()
	cpu.line = racing_line
	cpu.id = id
	cpu.difficulty = difficulty
	return cpu
