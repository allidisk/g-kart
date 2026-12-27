class_name Race
extends Node3D
## A full race: 12 karts (you and 11 CPUs; just you in Time Trial) on The Rink. 3-2-1-GO countdown,
## laps counted at the start line, live places, a finish, and a results
## board. Enter races again; Esc goes back to the menu (Grand Prix: Enter goes
## on to the cup standings, Esc quits the cup).
##
## Command-line options (after --): --driver=<id>  --laps=<n>  --difficulty=<easy|normal|hard>
##   --autopilot (a CPU drives your kart)  --racelog / --cpulog (CPU tuning output)
##   --track=<id> (see TrackList: rink, station, seedling, heist)  --laps=<n> (default: the track's own)
##   --mode=<vs|time_trial|grand_prix>  (Time Trial: just you, no items, lap splits, saved bests;
##   Grand Prix: the next race of the cup, --cup=<id> to start one; see GrandPrix)
##   --launch=<s> (test the start boost: as if you held accelerate from s seconds before GO)
##   --build=<body>,<wheels>,<exhaust> (your kart's parts, for testing builds)
##   --cpubikes (testing: every CPU rides a bike, one of each in turn)
##   --clip (no HUD, TV camera: for recording menu videos, see tools/make_clips.sh;
##   --clip=attract cuts between all the racers, for the title attract reel)

const PLACE_NAMES := ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th", "11th", "12th"]
## Where the player starts on the grid (0 = pole).
const PLAYER_SLOT := 7
const COUNTDOWN := 3.0
## Seconds a kart must stay out of bounds before it is rescued.
const OOB_GRACE := 0.4
## Foot down (forwards or back) this long without getting WEDGED_REACH m
## anywhere: wedged in somewhere, so rescued wherever it is.
const WEDGED_TIME := 4.0
const WEDGED_REACH := 2.5
## Off the road and getting round slower than LOST_PACE m/s for LOST_TIME s:
## lost somewhere (over a wall, on the scenery, below a raised edge), so put
## back. Driving the rough or taking a shortcut is much quicker than that.
const LOST_TIME := 6.0
const LOST_PACE := 5.0
## Off the road with a wall or fence between you and it (hopped over a low
## fence, say), and getting round slower than WALLED_PACE m/s for WALLED_TIME s:
## put back. A shortcut over a wall is quick, so it never counts.
const WALLED_TIME := 3.0
const WALLED_PACE := 6.0
## On solid ground more than 4 m above or below your bit of the road this long.
const LEVEL_TIME := 1.5
var _kart_rids: Array[RID] = []
## Start boost: when you started holding accelerate, in seconds before GO.
## Press it right as the "2" appears (2 s before GO; a moment after allows for
## reaction time) = great start (big boost). A bit late, or a hair early =
## good start (small boost). Holding since "3" = the wheels spin and you start
## late. Let go and press again to re-time it.
const START_GREAT := Vector2(1.6, 2.05)
## Good start: from START_GOOD.x up to the great window, or just past it up to START_GOOD.y.
const START_GOOD := Vector2(1.15, 2.3)
const START_EARLY := 2.3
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
## You; in split screen, player 1 (`players` has everyone).
var player: Kart
## Everyone driving on this machine, player 1 first, and the device each uses.
var players: Array[Kart] = []
var devices: Array[int] = []
## Split screen (2 or more players here).
var split := false
var screens: SplitScreen
## Race time when the last player here finished (state "finished" starts then).
var done_at := 0.0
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
## The same, per player kart.
var start_results := {}
## CPU karts -> [start result, seconds before GO they rev up (-1 = they don't)].
var _cpu_start := {}

## "vs" or "time_trial" (GameSettings.mode, or --mode=).
var mode := "vs"
var time_trial := false
## Engine class (50 / 100 / 150cc). Time Trial is always 100cc (the records' class).
var cc := 100
## Grand Prix: this race is one of a cup (GrandPrix); points at the end.
var grand_prix := false
var _gp_done := false
## Time Trial: your finished laps (seconds), the bests before this run, what you beat.
var lap_times: Array[float] = []
var record := {}
var new_records: Array[String] = []
var _lap_start := 0.0
## Last countdown number beeped (3, 2, 1).
var _beeped := 4

var hud: RaceHUD
var items: ItemSystem

## Online (Online: a lobby's race): karts driven on other machines are
## puppets (Kart.remote); the host drives the CPUs and decides the finishes.
var online := false
## Battle: no laps; sides, a score and a clock (BattleRules: Kart Hockey,
## Hot Loot or Knockout, set by the arena).
var battle := false
var rules: BattleRules
## The rules if they're Kart Hockey (pucks and nets), else null.
var hockey: KartHockey
## Battle: 2 or 4 teams, or 0 = free-for-all.
var battle_teams := 4
## Which game: "hockey", "loot" or "knockout".
var battle_rules := "hockey"
## Battle: Kart -> side (a team, or in free-for-all each kart its own).
var team_of := {}
## Online: still waiting for everyone to load (the countdown starts together).
var waiting := false
var _peer_of := {}      # Kart -> peer id (0 = CPU)
var _loaded := {}       # host: peer ids that have loaded the race
var _snap_frame := 0
const NET_CHANNELS: Array[StringName] = [&"loaded", &"go", &"clock", &"snap", &"finish", &"box", &"use", &"pop"]
## Online: GO is announced this far ahead (s), so it can reach everyone in time.
const GO_LEAD := 0.5
## Longest anyone waits for their own game to run smoothly before saying so (ms).
const SETTLE_MAX := 6000
var _go_at := -1.0   # when GO is, on the host's clock (Online.host_now; -1: not known yet)


func _ready() -> void:
	var args := _args()
	mode = str(args.get("mode", GameSettings.mode))
	online = Online.is_online() and not Online.lineup.is_empty()
	if online:
		mode = "online"
	elif mode == "online":
		mode = "vs"   # (left the lobby: an ordinary race)
	grand_prix = mode == "grand_prix"
	battle = mode == "battle" or (online and Online.race_mode == "battle")
	track_id = Online.race_track if online else str(args.get("track", GameSettings.track))
	if grand_prix:
		if not GrandPrix.active:   # (started from the command line: a fresh cup)
			GrandPrix.start(str(args.get("cup", GrandPrix.cup)))
		track_id = GrandPrix.track()
	if battle and not TrackList.is_arena(track_id):
		track_id = TrackList.ARENAS[0].id
	if battle:
		battle_rules = Online.race_game if online else str(args.get("rules", GameSettings.battle_game))
		battle_teams = BattleRules.fix_teams(battle_rules, Online.race_teams if online else int(args.get("teams", str(GameSettings.battle_teams))))
	laps = int(args.get("laps", str(TrackList.laps(track_id))))
	time_trial = mode == "time_trial"
	cc = 100 if time_trial else (Online.race_cc if online else int(args.get("cc", GameSettings.cc)))
	if time_trial:
		record = Records.best(track_id, laps)
	_make_environment()
	track = TrackList.make(track_id)
	track.name = "Track"
	if battle:   # (an arena builds what the game needs: nets only for hockey)
		track.set_meta("battle_rules", battle_rules)
	add_child(track)
	track.build()
	Kart.kill_y = track.global_position.y + track.kill_y
	Kart.air_test = Callable()   # (a track that wants its own sets it in attach)
	racing_line = RacingLine.new(track, track.line_margin)
	var diff := Online.race_difficulty if online else str(args.get("difficulty", GameSettings.difficulty))
	difficulty = {"easy": KartCPU.Difficulty.EASY, "hard": KartCPU.Difficulty.HARD}.get(diff, KartCPU.Difficulty.NORMAL)

	# The grid: [driver, kart build, "me" / "cpu" / "remote" (online: driven on
	# another machine), online peer id (0 = CPU)].
	var grid: Array = []
	_read_party(args)
	if online:
		for e: Dictionary in Online.lineup:
			var peer := int(e.peer)
			var role := "cpu" if peer == 0 and Online.is_host() else "remote"
			if peer == Online.local_id():
				role = "me"
			grid.append([Roster.find(str(e.driver)), e.build, role, peer, int(e.get("team", 0))])
	elif split:
		# The players (in a random order) sit together in the middle of the grid.
		for def in _field(GameSettings.party.map(func(e: Dictionary) -> String: return str(e.driver))):
			if GameSettings.party_index(def.id) < 0:
				grid.append([def, _cpu_build(def.id), "cpu", 0])
		var seats := range(GameSettings.party.size())
		seats.shuffle()
		var first := floori((Roster.GRID - seats.size()) / 2.0)
		for i: int in seats:
			var e := GameSettings.party[i]
			grid.insert(mini(first, grid.size()), [Roster.find(str(e.driver)), e.get("build", {}), "me", 1, i])
	else:
		var want := Roster.find(str(args.get("driver", GameSettings.driver))).id
		var roster := _field([want])
		var mine := 0
		for i in roster.size():
			if roster[i].id == want:
				mine = i
		# Everyone else in roster order, the player
		# slotted in mid-grid with their own build.
		for i in roster.size():
			if i != mine and not time_trial:
				var cpu_build := _cpu_build(roster[i].id)
				if args.has("cpubikes"):
					var bikes := KartParts.BODIES.keys().filter(func(id: String) -> bool: return KartParts.BODIES[id].has("bike"))
					cpu_build = KartParts.signature(roster[i].id)
					cpu_build.body = bikes[grid.size() % bikes.size()]
				if args.has("cpubuilds"):   # debug: --cpubuilds=body/wheels,body/wheels...
					var all := str(args.cpubuilds).split(",")
					var b := all[grid.size() % all.size()].split("/")
					cpu_build = {"body": b[0], "wheels": b[1]}
				grid.append([roster[i], cpu_build, "cpu", 0])
		var my_build: Dictionary = GameSettings.builds.get(roster[mine].id, {})
		if args.has("build"):   # debug: --build=body,wheels,exhaust
			var b := str(args.build).split(",")
			my_build = {"body": b[0], "wheels": b[1], "exhaust": b[2]}
		grid.insert(0 if time_trial else PLAYER_SLOT, [roster[mine], my_build, "me", 1])
	if split:
		players.resize(GameSettings.party.size())
		for e in GameSettings.party:
			devices.append(int(e.device))
		if battle:
			for i in players.size():
				_reserve_seat(i)
	for slot in grid.size():
		var def: CharacterDef = grid[slot][0]
		var role: String = grid[slot][2]
		var k := Kart.new()
		k.name = "Kart_" + def.id
		k.engine_cc = cc
		k.setup(def, grid[slot][1])
		if args.has("racelog"):
			print("BUILD %s %s %s/%s/%s" % [role, def.id, k.parts.body, k.parts.wheels, k.parts.exhaust])
		if role == "me" and args.has("forcebike"):   # (testing: kart vs bike handling, same stats)
			k.bike = "" if str(args.forcebike) == "none" else str(args.forcebike)
		k.remote = role == "remote"
		add_child(k)
		if battle:
			# (Online: the host decided the sides, the same for everyone.)
			var team: int = grid[slot][4] if online else _battle_team(int(grid[slot][4]) if role == "me" and split else (0 if role == "me" else -1), grid.size())
			team_of[k] = team
			k.global_transform = track.global_transform * (track.call("battle_spawn", team, _team_count(team) - 1, battle_teams) as Transform3D)
		else:
			# (--start=<m>: debug, the grid that far down the track, to test one stretch.)
			var start_at := float(str(args.get("start", "0")))
			k.global_transform = track.transform_at(start_at - 6.0 - slot * 6.0, 0.0 if time_trial else (-5.0 if slot % 2 == 0 else 5.0))
		k.heading = k.rotation.y
		k.spawn_transform = k.global_transform
		k.frozen = true
		k.set_meta("def", def)
		if online:
			_peer_of[k] = grid[slot][3]
		var is_player := role == "me"
		if is_player and not args.has("autopilot"):
			var hands := KartPlayerInput.new()
			if split:
				hands.device = devices[int(grid[slot][4])]
			k.add_child(hands)
		elif role != "remote":
			if battle:
				var bc := BattleCPU.new()
				bc.difficulty = difficulty
				k.add_child(bc)
			else:
				k.add_child(_make_cpu(def.id))
		if is_player:
			if split:
				players[int(grid[slot][4])] = k
			else:
				players = [k]
				devices = [GameInput.ANY]
				player = k
			k.voice.loud = true
		var ka := KartAudio.new()
		ka.name = "Audio"
		ka.loud = is_player
		k.add_child(ka)
		karts.append(k)
		info[k] = {"lap": 0, "offset": _offset(k), "finish": -1.0, "progress": 0.0}

	player = players[0]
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
	elif not split:
		var cam := ChaseCamera.new()
		cam.target = player
		cam.force_rear = str(args.get("cam", "")) == "rear"
		add_child(cam)
		cam.current = true
	items = ItemSystem.new()
	items.race = self
	add_child(items)
	track.attach(self)
	if battle:
		match battle_rules:
			"loot":
				rules = HotLoot.new()
			"knockout":
				rules = Knockout.new()
			_:
				hockey = KartHockey.new()
				rules = hockey
		rules.name = "Rules"
		rules.race = self
		add_child(rules)
	var music := RaceMusic.new()
	music.name = "Music"
	add_child(music)
	music.setup(self, track_id)
	if args.has("clip"):
		# Recording a preview clip: no HUD, TV camera.
		var clip_cam := ClipCamera.new()
		clip_cam.target = player
		if str(args.clip) == "attract":
			clip_cam.pool = karts   # the title screen's attract reel: cut between everyone
		add_child(clip_cam)
		clip_cam.current = true
	if args.has("overhead"):
		# Debug: --overhead=<metres across>: look straight down on the whole
		# track (ceilings and anything high hidden), no HUD. For layout checks.
		var top := Camera3D.new()
		top.projection = Camera3D.PROJECTION_ORTHOGONAL
		top.size = float(args.overhead) if str(args.overhead).is_valid_float() else 200.0
		add_child(top)
		top.look_at_from_position(track.to_global(Vector3(0, 150, 0)), track.to_global(Vector3.ZERO), -track.global_basis.z)
		top.current = true
		for n in track.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if (mi.global_transform * mi.get_aabb()).position.y > 6.0:
				mi.visible = false
	if split:
		screens = SplitScreen.new()
		screens.race = self
		add_child(screens)
	hud = RaceHUD.new()
	hud.race = self
	if split:
		hud.role = "board"   # (the views have their own; this one is the results)
	add_child(hud)
	hud.visible = not args.has("clip") and not args.has("overhead")
	if not args.has("clip"):
		var pause := PauseMenu.new()
		pause.race = self
		add_child(pause)
	if online:
		_net_start()


func _physics_process(delta: float) -> void:
	if online:
		_net_send()
	if waiting:
		if _go_at < 0.0 or Online.host_now() < _go_at - COUNTDOWN:
			return
		waiting = false   # (3-2-1)
	if online and state == "countdown":
		# Counted down to the moment the host named, not by adding up frames: a
		# PC that stutters while the track comes in would fall behind the others.
		_clock = COUNTDOWN - (_go_at - Online.host_now())
	else:
		_clock += delta
	match state:
		"countdown":
			_time_launches()
			var n := ceili(countdown_left())
			if n < _beeped and n > 0:
				if online and n == 3 and _args().has("stall"):   # (test: see Online)
					OS.delay_msec(int(_args().stall))
				_beeped = n
				Sfx.ui("count")
			if _clock >= COUNTDOWN:
				state = "racing"
				if online:
					race_time = _clock - COUNTDOWN   # (late, after a stutter? Then the race is this old)
				if _args().has("racelog"):
					print("GO at %d ms (system clock)" % int(Time.get_unix_time_from_system() * 1000.0))
				Sfx.ui("go")
				for k in karts:
					k.frozen = false
				_launch_all()
				_cheer(1.0)
		"racing", "finished":
			race_time += delta
	if not battle:
		_track_progress()
	_update_jumbotron()
	for k in karts:
		for c in k.get_children():
			if c is KartCPU:
				# (Split screen: whichever player is nearest.)
				var gap := INF
				for p in players:
					var g := float(info[k].progress) - float(info[p].progress)
					if absf(g) < absf(gap):
						gap = g
				c.gap_to_player = gap


func _process(_delta: float) -> void:
	_watch_hitches()
	_watch_fps()
	_test_shot()
	if state != "finished":
		return
	if grand_prix:
		# On to the cup standings (a test run with --autopilot goes by itself).
		var since: float = race_time - done_at
		if (Input.is_action_just_pressed("ui_accept") and since > 2.2) or (_args().has("autopilot") and since > 9.0):
			_gp_next()
		elif Input.is_action_just_pressed("ui_cancel") and since > 2.2:
			GrandPrix.finish()   # (quit the cup)
			get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	if online:
		# The host takes everyone back to the lobby; anyone can leave.
		# (--lobby-return: a test, the host goes back by itself.)
		var auto_back: bool = _args().has("lobby-return") and _finish_order.size() == karts.size()
		if (Input.is_action_just_pressed("ui_accept") or auto_back) and Online.is_host():
			Sfx.ui("ui_ok")
			Online.back_to_lobby()
		elif Input.is_action_just_pressed("ui_cancel"):
			Sfx.ui("ui_back")
			Online.exit_online()
			get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	if Input.is_action_just_pressed("ui_accept"):
		get_tree().reload_current_scene()
	elif Input.is_action_just_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


# --- Online --------------------------------------------------------------------------

func _net_start() -> void:
	waiting = true
	Online.on(&"loaded", func(from: int, _d: Variant) -> void:
		_loaded[from] = true
		_net_check_loaded())
	# The host names the moment of GO on its own clock, which everyone knows
	# (Online.host_now), so everyone starts together however long this took.
	Online.on(&"go", func(_from: int, d: Array) -> void:
		Online.hint_clock(float(d[1]))
		_go_at = float(d[0]))
	# The host's race clock (guests' clocks follow it: a stutter while
	# loading mustn't leave yours behind).
	Online.on(&"clock", func(_from: int, d: Array) -> void:   # [race time, when that was]
		var host_now := float(d[0]) + Online.host_now() - float(d[1])
		if state != "countdown" and absf(host_now - race_time) > 0.05:
			race_time = host_now)
	Online.on(&"snap", _net_snap)
	Online.on(&"finish", func(_from: int, d: Array) -> void:
		var i: int = d[0]
		if i >= 0 and i < karts.size() and float(info[karts[i]].finish) < 0.0:
			_finish(karts[i], float(d[1])))
	Online.on(&"box", func(_from: int, i: int) -> void: items.net_box(i))
	Online.on(&"use", func(_from: int, d: Array) -> void: items.net_use(d))
	Online.on(&"pop", func(_from: int, i: int) -> void: items.net_pop(i))
	Online.peer_left.connect(_net_peer_left)
	_net_settle()
	if Online.is_host():
		# (Someone who never loads doesn't hold everyone up for ever.)
		get_tree().create_timer(20.0).timeout.connect(func() -> void:
			if waiting:
				_net_go())


## Say we're loaded once the race is running smoothly, not before its first
## frames are even drawn (the slowest there are): no stutter in the 3-2-1.
func _net_settle() -> void:
	var from := Time.get_ticks_msec()
	var calm := 0
	while calm < 10 and Time.get_ticks_msec() - from < SETTLE_MAX:
		var t := Time.get_ticks_msec()
		await get_tree().process_frame
		if not is_inside_tree():
			return
		calm = calm + 1 if Time.get_ticks_msec() - t < 100 else 0
	if Online.is_host():
		_loaded[1] = true
		_net_check_loaded()
	else:
		Online.send(1, &"loaded", true)


func _exit_tree() -> void:
	if online:
		for c in NET_CHANNELS:
			Online.off(c)
		if Online.peer_left.is_connected(_net_peer_left):
			Online.peer_left.disconnect(_net_peer_left)


## Host: everyone in the race has loaded it: GO (well, 3-2-1 first).
func _net_check_loaded() -> void:
	if not waiting:
		return
	for k: Kart in _peer_of:
		var p: int = _peer_of[k]
		if p != 0 and not _loaded.has(p) and Online.players.has(p):
			return
	_net_go()


func _net_go() -> void:
	if _go_at >= 0.0:
		return   # (already on its way)
	var now := Online.host_now()
	_go_at = now + GO_LEAD + COUNTDOWN
	Online.send(0, &"go", [_go_at, now])


## ~30 times a second: where the karts driven here are, for everyone else.
func _net_send() -> void:
	_snap_frame += 1
	if Online.is_host() and _snap_frame % 60 == 0 and state != "countdown" and not waiting:
		Online.send(0, &"clock", [race_time, Online.host_now()], false)   # (once a second)
	if _snap_frame % 2 != 0:
		return
	# (A few karts a packet: the host's 11 CPUs in one would be over the MTU.)
	var out: Array = []
	for i in karts.size():
		if not karts[i].remote and karts[i].process_mode != Node.PROCESS_MODE_DISABLED:
			out.append([i, karts[i].net_snapshot()])
			if out.size() == 4:
				Online.send(0, &"snap", out, false)
				out = []
	if not out.is_empty():
		Online.send(0, &"snap", out, false)


func _net_snap(_from: int, data: Array) -> void:
	for e: Array in data:
		var i: int = e[0]
		if i >= 0 and i < karts.size() and karts[i].remote:
			karts[i].net_apply(e[1])


## Someone left mid-race: a CPU takes their kart over and races on. The host
## drives it from here on (and tells everyone where it is, like its other
## CPUs); everyone else's copy just keeps following the snapshots.
func _net_peer_left(id: int) -> void:
	for k: Kart in _peer_of:
		if _peer_of[k] != id:
			continue
		_peer_of[k] = 0
		if not Online.is_host():
			continue
		k.remote = false
		k.frozen = state == "countdown" or waiting
		k.velocity = k._net_vel
		if battle:
			var bc := BattleCPU.new()
			bc.difficulty = difficulty
			k.add_child(bc)
		else:
			var cpu := _make_cpu((k.get_meta("def") as CharacterDef).id)
			cpu.others = karts
			k.add_child(cpu)
		if _args().has("racelog"):
			print("TAKEOVER %s" % (k.get_meta("def") as CharacterDef).id)
	_net_check_loaded()


## Online: the player's name for a kart a person drives ("" for CPUs, and offline).
func player_name(k: Kart) -> String:
	if split:
		var i := players.find(k)
		return "P%d %s" % [i + 1, (k.get_meta("def") as CharacterDef).display_name] if i >= 0 else ""
	var p: int = _peer_of.get(k, 0)
	if p == 0 or not Online.players.has(p):
		return ""
	return str(Online.players[p].name)


## Grand Prix: points for this race (CPUs still out there are placed where
## they are), then the cup standings.
func _gp_next() -> void:
	if _gp_done:
		return
	_gp_done = true
	var ids: Array[String] = []
	for k in standings():
		ids.append((k.get_meta("def") as CharacterDef).id)
	GrandPrix.player = (player.get_meta("def") as CharacterDef).id
	GrandPrix.award(ids)
	if _args().has("racelog"):
		print("GP race %d/%d %s: %s" % [GrandPrix.race_i + 1, GrandPrix.race_count(), track_id, ", ".join(ids)])
	Sfx.ui("ui_ok")
	get_tree().change_scene_to_file("res://scenes/gp_standings.tscn")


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
				elif t >= START_GOOD.x and t <= START_GOOD.y:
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
		if is_local(k):
			start_results[k] = result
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
			_cpu_start[k] = ["good", randf_range(START_GOOD.x + 0.05, START_GREAT.x - 0.05)]
		else:
			_cpu_start[k] = ["early", randf_range(START_EARLY + 0.15, COUNTDOWN - 0.1)]


func _is_human(k: Kart) -> bool:
	return k.get_children().any(func(c: Node) -> bool: return c is KartPlayerInput)


# --- Laps and places ---------------------------------------------------------------

func _offset(k: Kart) -> float:
	if k.carried_off >= 0.0:   # (riding a Leap Star: high over the road, it knows where)
		return k.carried_off
	# (Searched near where it was last time: overpasses and crossroads.)
	var hint: float = info[k].offset if info.has(k) else -1.0
	return track.closest_offset(track.to_local(k.global_position), hint)


func _track_progress() -> void:
	var length := track.length()
	for k in karts:
		if k.process_mode == Node.PROCESS_MODE_DISABLED:
			continue   # (online: their player left)
		var d: Dictionary = info[k]
		var off := _offset(k)
		var was: float = d.offset
		if track.is_open():
			_open_progress(k, d, off)
		# Crossing the start line forwards (or backwards, to stop cheating).
		elif was > length * 0.75 and off < length * 0.25:
			d.lap += 1
			if is_local(k) and d.lap >= 2:
				if k == player:
					lap_times.append(race_time - _lap_start)
					_lap_start = race_time
				if d.lap < laps:
					Sfx.ui("lap")
				elif d.lap == laps:
					Sfx.ui("final_lap")
			if d.lap > laps and d.finish < 0.0 and (not online or Online.is_host()):   # (online, the host decides)
				_finish(k)
		elif was < length * 0.25 and off > length * 0.75:
			d.lap -= 1
		d.offset = off
		d.progress = track.open_unwrap(off) if track.is_open() else d.lap * length + off
		# Tuning log: who's still out there long after the winner.
		if _finish_order.size() > 0 and d.finish < 0.0 and Engine.get_physics_frames() % 600 == 0 and _args().has("racelog"):
			print("LATE %s lap=%d off=%.0f pos=%s v=%.1f" % [(k.get_meta("def") as CharacterDef).id, d.lap, off, k.global_position.round(), k.speed])
		# Out of bounds (tracks that set fall_limit / stray_limit): landed well
		# below the road (fell off something), or wandered far from it.
		if not k.remote and k.rescue_time <= 0.0 and state != "countdown":
			_out_of_bounds(k, d, off)
		# Respawn point follows you round (R puts you back on the track).
		if Engine.get_physics_frames() % 30 == 0 and not k.airborne and k.spin_time <= 0.0 and state != "countdown":
			k.spawn_transform = track.transform_at(off)


## Out of bounds: rescue a kart that has landed more than track.fall_limit
## below the road (not over a jump's gap), or is beside a raised bit of it
## (track.edge_limit) or somewhere it's cut off from it (track.cut_off), or
## stayed more than track.stray_limit from it, for a moment.
func _out_of_bounds(k: Kart, d: Dictionary, off: float) -> void:
	var dt := get_physics_process_delta_time()
	var bad := false
	var road := track.point_at(off)
	var here := track.to_local(k.global_position)
	var i := int(fposmod(off, track.length()) / track.length() * track.points.size()) % track.points.size()
	if track.fall_limit > 0.0 and not k.airborne and not track.is_gap(i) and here.y < road.y - track.fall_limit:
		bad = true
	if track.edge_limit > 0.0 and k.offroad and not k.airborne and not track.is_gap(i) and here.y < road.y - track.edge_limit:
		bad = true
	if track.cut_off(here, off) and not k.airborne:
		bad = true
	if track.stray_limit > 0.0 and Vector2(here.x - road.x, here.z - road.z).length() > track.stray_limit:
		bad = true
	d.oob = float(d.get("oob", 0.0)) + dt if bad else 0.0
	if bad:
		d.why = "out"
	if absf(k.throttle) < 0.5 or k.frozen or k.spin_time > 0.0 or k.hold_time > 0.0 or here.distance_to(d.get("wedged_at", Vector3.INF)) > WEDGED_REACH:
		d.wedged_at = here
		d.wedged = 0.0
	else:
		d.wedged = float(d.wedged) + dt
		if float(d.wedged) > WEDGED_TIME:
			d.wedged = 0.0
			d.oob = OOB_GRACE + 1.0
			d.why = "wedged"
	var off_road := k.offroad or Vector2(here.x - road.x, here.z - road.z).length() > track.road_width * 0.5 + 1.0 or absf(here.y - road.y) > 4.0
	if not off_road or battle or k.carried or k.hold_time > 0.0 or k.frozen:
		d.lost = 0.0
	else:
		if float(d.get("lost", 0.0)) <= 0.0:
			d.lost_from = float(d.progress)
		d.lost = float(d.get("lost", 0.0)) + dt
		if float(d.lost) > LOST_TIME:
			if float(d.progress) - float(d.lost_from) < LOST_PACE * float(d.lost):
				d.oob = OOB_GRACE + 1.0
				d.why = "lost"
			d.lost = 0.0
	# Standing on something solid well above or below your bit of the road
	# (fallen onto another level of it, or up on the scenery): put back.
	if not battle and not k.carried and not k.airborne and not k.offroad and absf(here.y - road.y) > 4.0 and not track.is_gap(i) and not track.level_ok(here):
		d.level = float(d.get("level", 0.0)) + dt
		if float(d.level) > LEVEL_TIME:
			d.level = 0.0
			d.oob = OOB_GRACE + 1.0
			d.why = "level"
	else:
		d.level = 0.0
	if not battle and not k.carried and k.hold_time <= 0.0 and not k.airborne and _walled_off(k, here, off):
		if float(d.get("walled", 0.0)) <= 0.0:
			d.walled_from = float(d.progress)
		d.walled = float(d.get("walled", 0.0)) + dt
		if float(d.walled) > WALLED_TIME:
			if float(d.progress) - float(d.walled_from) < WALLED_PACE * float(d.walled):
				d.oob = OOB_GRACE + 1.0
				d.why = "walled"
			d.walled = 0.0
	elif not k.airborne:
		d.walled = 0.0
	if float(d.oob) > OOB_GRACE:
		d.oob = 0.0
		if _args().has("racelog"):
			print("RESCUE %6.2f %s at %s off=%.0f (%s)" % [race_time, (k.get_meta("def") as CharacterDef).id, k.global_position.round(), off, d.get("why", "")])
		k.rescue()



## Off the road, with something solid between you and the nearest bit of it.
func _walled_off(k: Kart, here: Vector3, off: float) -> bool:
	var half := track.road_width * 0.5
	var i := int(fposmod(off, track.length()) / track.length() * track.points.size()) % track.points.size()
	var lane := (here - track.points[i]).dot(track.rights[i])
	if absf(lane) < half + 0.5:
		return false
	if _kart_rids.size() != karts.size():
		_kart_rids.clear()
		for other in karts:
			_kart_rids.append(other.get_rid())
	var edge := track.to_global(track.point_at(off, clampf(lane, -half + 0.5, half - 0.5))) + Vector3.UP * 0.7
	var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP * 0.7, edge)
	q.exclude = _kart_rids
	var hit := k.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	# (A wall or fence, not a rise in the ground on the way.)
	return str((hit.collider as Object).get_meta("surface", "")) == "wall" or absf((hit.normal as Vector3).y) < 0.6


## Point-to-point tracks: the laps are gates down the run. Passing one counts
## as crossing the line (lap times, the lap/final-lap calls); the last one is
## the finish. Backing up past a gate takes the lap away again.
func _open_progress(k: Kart, d: Dictionary, off: float) -> void:
	var u := track.open_unwrap(off)
	var now := 0
	if u >= track.open_finish:
		now = laps + 1
	elif u >= 0.0:
		now = 1
		for g in range(1, laps):
			if u >= track.lap_gate(g, laps):
				now = g + 1
	while d.lap < now:
		d.lap += 1
		if is_local(k) and d.lap >= 2:
			if k == player:
				lap_times.append(race_time - _lap_start)
				_lap_start = race_time
			if d.lap < laps:
				Sfx.ui("lap")
			elif d.lap == laps:
				Sfx.ui("final_lap")
		if d.lap > laps and d.finish < 0.0 and (not online or Online.is_host()):
			_finish(k)
	if now < d.lap and d.finish < 0.0:
		d.lap = now
	if Engine.get_physics_frames() % 600 == 0 and _args().has("racelog"):
		print("RUN %-11s lap=%d at=%.0f/%.0f pos=%s v=%.1f t=%.0f" % [(k.get_meta("def") as CharacterDef).id, d.lap, u, track.open_finish, k.global_position.round(), k.speed, race_time])


func _finish(k: Kart, at := -1.0) -> void:
	info[k].finish = race_time if at < 0.0 else at
	if online and Online.is_host():
		Online.send(0, &"finish", [karts.find(k), info[k].finish])
	k.won = _finish_order.size() < 3 or time_trial   # (top three celebrate)
	k.finished = true
	_finish_order.append(k)
	_order_at = -1
	if _finish_order.size() == 1:
		_cheer(1.0)
	if is_local(k):
		# (Split screen: the race is over once everyone here is home.)
		if players.all(func(p: Kart) -> bool: return info[p].finish >= 0.0):
			state = "finished"
			done_at = race_time if at < 0.0 else at
			count_race()
		Sfx.ui("finish")
		if time_trial:
			# (Autopilot and clip runs are tests: they never save.)
			new_records = Records.submit(track_id, laps, race_time, best_lap(), (k.get_meta("def") as CharacterDef).id, not _args().has("autopilot"))
		# Let the CPU take your kart round a victory lap.
		for c in k.get_children():
			if c is KartPlayerInput:
				c.queue_free()
		if not k.get_children().any(func(c: Node) -> bool: return c is KartCPU) and not track.is_open():
			var cpu := _make_cpu((k.get_meta("def") as CharacterDef).id)
			cpu.others = karts
			k.add_child(cpu)
	# Point-to-point tracks: no victory lap; park in your own spot instead.
	if track.is_open() and not k.remote:
		for c in k.get_children():
			if c is KartCPU or c is KartPlayerInput:
				c.queue_free()
		var park := KartPark.new()
		park.name = "Park"
		park.target = track.global_transform * track.park_spot(_finish_order.size() - 1)
		k.add_child(park)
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
	if _args().has("quit-on-finish") and ((qf != "all" and state == "finished") or _finish_order.size() == karts.size()):
		get_tree().quit()


## Time Trial: your quickest finished lap (-1 if none yet).
func best_lap() -> float:
	return float(lap_times.min()) if not lap_times.is_empty() else -1.0


## Karts in race order: finishers first (by time), then by distance covered.
func standings() -> Array[Kart]:
	# (Asked for many times a frame, by every HUD and map: sorted once a step.)
	if _order_at != Engine.get_physics_frames() or _order.size() != karts.size():
		_order = _sort_standings()
		_order_at = Engine.get_physics_frames()
	return _order.duplicate()


var _order: Array[Kart] = []
var _order_at := -1


func _sort_standings() -> Array[Kart]:
	var out: Array[Kart] = karts.duplicate()
	if battle and rules and not rules.score.is_empty():
		# Battle: by side score, then each kart's own points.
		out.sort_custom(func(a: Kart, b: Kart) -> bool:
			var sa: float = rules.score[int(team_of[a])]
			var sb: float = rules.score[int(team_of[b])]
			if sa != sb:
				return sa > sb
			if team_of[a] != team_of[b]:
				return int(team_of[a]) < int(team_of[b])
			return float(rules.points.get(a, 0.0)) > float(rules.points.get(b, 0.0)))
		return out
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

## Test (--shot=<seconds>:<png>, needs a window): save a picture of the
## screen at that race time, then quit.
var _shot_done := false
func _test_shot() -> void:
	if _shot_done:
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var bits := a.trim_prefix("--shot=").split(":", true, 1)
			if race_time >= float(bits[0]):
				_shot_done = true
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(bits[1])
				print("SHOT %s" % bits[1])
				get_tree().quit()


## --hitchlog: print every frame that took over 50 ms (real time), with the
## race clock, to find freezes (first-use shader compiles, loads, ...).
var _last_us := 0
func _watch_hitches() -> void:
	if not _args().has("hitchlog"):
		return
	var now := Time.get_ticks_usec()
	if _last_us > 0 and now - _last_us > 50000:
		print("HITCH %4d ms  t=%6.2f state=%s" % [(now - _last_us) / 1000, race_time, state])
	_last_us = now


## --fpslog: uncap the frame rate and print it every 5 s of racing (average,
## and the slowest 1% of frames).
var _fps_us := PackedInt32Array()
var _fps_last := 0
func _watch_fps() -> void:
	if not _args().has("fpslog"):
		return
	var now := Time.get_ticks_usec()
	if _fps_last == 0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	elif state != "countdown":
		_fps_us.append(now - _fps_last)
	_fps_last = now
	var total := 0
	for u in _fps_us:
		total += u
	if total > 5000000:
		_fps_us.sort()
		print("FPS t=%.0f avg=%.0f low=%.0f  players=%d size=%s" % [race_time, _fps_us.size() * 1000000.0 / total, 1000000.0 / _fps_us[int(_fps_us.size() * 0.99)], players.size(), get_window().size])
		_fps_us.clear()
		print("  process %.1f ms, physics %.1f ms a tick, draw calls %d, objects %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])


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
	var who := player_name(lead)
	jt.leader_name = who if who != "" else def.display_name
	if battle and rules and not rules.side_names.is_empty():
		var side := int(team_of[lead])
		jt.leader_name = rules.side_names[side].to_upper() + (" TEAM" if battle_teams > 0 else "")
		jt.caption = "GET READY" if state == "countdown" else rules.score_text()
		return
	match state:
		"countdown":
			jt.caption = "GET READY"
		_:
			jt.caption = "LAP %d/%d" % [clampi(info[lead].lap, 1, laps), laps] if info[lead].finish < 0.0 else "WINNER!"


## Battle: teammates (never true outside Battle).
func same_team(a: Kart, b: Kart) -> bool:
	return battle and team_of.has(a) and team_of.has(b) and int(team_of[a]) == int(team_of[b])


## Is kart k driven by someone at this machine?
func is_local(k: Kart) -> bool:
	return k in players


## The HUD that is showing kart k's view (null: nobody here drives it).
func hud_of(k: Kart) -> RaceHUD:
	var i := players.find(k)
	if i < 0:
		return null
	if not split:
		return hud
	return screens.huds[i] if screens and i < screens.huds.size() else null


## Split screen: who is playing. --split=<n> (a test) makes up n players; add
## --autopilot and CPUs drive them.
func _read_party(args: Dictionary) -> void:
	if args.has("split"):
		GameSettings.party.clear()
		for i in clampi(int(args.split), 2, GameSettings.MAX_PARTY):
			GameSettings.party.append({"driver": Roster.all()[i].id, "build": {}, "device": i})
	split = GameSettings.is_split() and not online and not time_trial and not args.has("clip")


## The kart a CPU drives: mostly their own parts, the odd one swapped. In a
## Grand Prix they keep it for the whole cup. (--cpuown: always their own.)
func _cpu_build(id: String) -> Dictionary:
	if _args().has("cpuown"):
		return KartParts.signature(id)
	if not grand_prix:
		return KartParts.cpu_build(id)
	if not GrandPrix.builds.has(id):
		GrandPrix.builds[id] = KartParts.cpu_build(id)
	return GrandPrix.builds[id]


## Who's in this race: the players and their rivals (a cup keeps the same ones).
func _field(who: Array) -> Array[CharacterDef]:
	if grand_prix and not GrandPrix.field.is_empty() and who.all(func(id: String) -> bool: return id in GrandPrix.field):
		return Roster.all().filter(func(d: CharacterDef) -> bool: return d.id in GrandPrix.field)
	var out := Roster.field(who)
	if grand_prix:
		GrandPrix.field.assign(out.map(func(d: CharacterDef) -> String: return d.id))
	return out


## A race or battle finished by someone here: it counts towards the next
## unlock (tests on autopilot don't, unless --countraces).
func count_race() -> void:
	if not unlocked.is_empty() or _counted or (_args().has("autopilot") and not _args().has("countraces")):
		return
	_counted = true
	unlocked = Unlocks.race_done()


## What this race unlocked ({} = nothing), for the results.
var unlocked := {}
var _counted := false


## Battle in split screen: players are dealt out over the teams in turn.
var _reserved := {}   # team -> players still to be placed on it


func _player_team(i: int) -> int:
	return i % battle_teams if battle_teams > 0 else i


func _reserve_seat(i: int) -> void:
	var t := _player_team(i)
	_reserved[t] = int(_reserved.get(t, 0)) + 1


## Battle: which side the next kart joins (me = which player, -1 = a CPU). You're always on the first
## (red); everyone else fills the teams in turn, evenly. Free-for-all: every
## kart is its own side (you're side 0).
func _battle_team(me: int, total: int) -> int:
	if not split and _reserved.is_empty():
		_reserved[0] = 1
	if me >= 0:
		var mine := _player_team(me)
		_reserved[mine] = int(_reserved[mine]) - 1
		return mine
	if battle_teams <= 0:
		var side := maxi(GameSettings.party.size(), 1) if split else 1
		while side in team_of.values():
			side += 1
		return side
	var counts: Array[int] = []
	counts.resize(battle_teams)
	for t: int in team_of.values():
		counts[t] += 1
	var best := -1
	var order: Array[int] = []
	for t in battle_teams:
		order.append((t + 1) % battle_teams)
	for t: int in order:
		# (A team keeps a place for each of its players until they're on it.)
		var cap: int = ceili(total / float(battle_teams)) - int(_reserved.get(t, 0))
		if counts[t] >= cap:
			continue
		if best < 0 or counts[t] < counts[best]:
			best = t
	return maxi(best, 0)


func _team_count(team: int) -> int:
	var n := 0
	for t: int in team_of.values():
		if t == team:
			n += 1
	return n


func _make_cpu(id: String) -> KartCPU:
	var cpu := KartCPU.new()
	cpu.line = racing_line
	cpu.id = id
	cpu.difficulty = difficulty
	return cpu


## A command-line option's value ("" if not given).
func args_get(key: String) -> String:
	return str(_args().get(key, ""))
