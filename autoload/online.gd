extends Node
## Online races (the "Online" mode). Over Steam (SteamService: a friends-only
## lobby + SteamMultiplayerPeer), or, when Steam isn't running, over the local
## network by address (ENet) - the same messages either way.
##
## Who runs what:
##   Every player drives their own kart for real and tells everyone where it
##   is (Race sends snapshots); everyone else's karts are puppets that follow
##   those snapshots (Kart.remote). The host also drives the CPU racers, and
##   decides the finishing order. Items run everywhere, but only ever hurt
##   karts driven on that machine (ItemSystem.strike), so every hit lands
##   once, on the victim's own screen.
##
## Lobby: `players` (peer id -> {name, driver, build}) lives here, so it
## survives scene changes (lobby <-> driver select <-> race). The host picks
## the track (GameSettings.track) and starts the race; everyone loads it,
## and the countdown starts together once all have.
##
## Every message goes through send(to, channel, data) and arrives at the
## handler registered with on(channel, callable(from, data)).
##   to = 0 everyone else, 1 the host, or a peer id
##
## Command line (after --), for testing on one PC:
##   --host               host on the LAN (ENet, port 24750)
##   --join=127.0.0.1     join that host
##   --autostart=N        host: start the vote once N players are in
##   --battle=GAME[,TEAMS]  host: the autostarted vote is for a battle (hockey/loot/knockout; 4/2/0)
##   --vote=ID            vote for this track / arena as soon as the vote opens
##   --quit-after=S       quit after S seconds (testing someone leaving mid-race)
##   --name=NAME
##   --lag=MS             everything that arrives here is held this long (give it to both)
##   --stall=MS           freeze this long as the countdown starts (a slow PC loading)

signal players_changed
signal peer_left(id: int)
signal failed(reason: String)      ## couldn't host / join / lost the host
signal connected                   ## we're in a lobby (hosting, or joined and welcomed)
signal vote_changed

enum Mode { OFFLINE, HOST, CLIENT }

const PORT := 24750
const MAX_PLAYERS := 8
const LOBBY_SCENE := "res://scenes/lobby.tscn"
const RACE_SCENE := "res://scenes/race.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
## Grid slots humans start in (the rest go to CPUs), in join order.
const HUMAN_SLOTS := [7, 8, 6, 9, 5, 10, 4, 11]
const VOTE_TIME := 20.0
const RANDOM := "random"
## How long the draw's roulette spins (s), and the chance of a 100cc race.
const ROULETTE_TIME := 3.6
const RARE_100CC := 0.05

var mode: Mode = Mode.OFFLINE
## "Steam" or "LAN" while online.
var transport := ""
var my_name := "Player"
## peer id -> {"name": String, "driver": String, "build": Dictionary}
var players := {}
## The race being run: [{"driver", "build", "peer"}] in grid order (peer 0 = CPU).
var lineup: Array = []
var race_track := ""
var race_difficulty := "normal"
## Set while a race is on (people joining mid-race wait in the lobby).
var racing := false
## Races started this session (tests: --lobby-return).
var races_run := 0
## The track vote (before every race): open, seconds left, peer id -> track id
## (or RANDOM), and once drawn {pick (peer id), track, cc, votes}.
var voting := false
var vote_left := 0.0
var votes := {}
var vote_result := {}
var race_cc := 150
## What the vote (and the race it starts) is for: "race" (a track) or "battle"
## (an arena, with the host's battle game and teams). The host sets
## lobby_* in the lobby; the vote and the race carry them to everyone.
var vote_mode := "race"
var race_mode := "race"
var race_game := "hockey"
var race_teams := 4
var lobby_game := "hockey"
var lobby_teams := 4
## Guests: round trip to the host (ms), measured every second (ping / pong).
var rtt_ms := 0.0
var _ping_t := 0.0
## Guests: how far the host's clock is ahead of ours (us), from the pings.
## The last few are kept as [round trip, offset], and the quickest one counts:
## a ping held up by a busy moment (loading a track) says little.
const SYNC_KEEP := 20
var _sync: Array = []
var _offset_us := 0

var _handlers := {}
var _held: Array = []
var _autostart := 0
var _autostart_mode := "race"
var _auto_vote := ""
var _pending_steam := false
## How long we've been stuck "Connecting..." (gives up at CONNECT_LIMIT).
var _busy_t := 0.0
const CONNECT_LIMIT := 15.0
var _name_from_args := false
var _lag := 0.0   # (test: --lag)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_name()   # (the name you typed last time; Steam's wins when it's running)
	# Your Steam name, once Steam is started (opening Online).
	_use_steam_name()
	SteamService.started.connect(_use_steam_name)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_host)
	multiplayer.connection_failed.connect(func() -> void:
		_reset()
		failed.emit("Couldn't reach the host"))
	multiplayer.server_disconnected.connect(func() -> void:
		_reset()
		failed.emit("Lost the connection to the host")
		get_tree().paused = false
		get_tree().change_scene_to_file(LOBBY_SCENE))
	SteamService.lobby_ready.connect(_on_steam_lobby_ready)
	SteamService.lobby_entered.connect(_on_steam_lobby_entered)
	SteamService.lobby_failed.connect(func(why: String) -> void:
		_pending_steam = false
		failed.emit(why))
	# A friend's invite (or "Join game"): drop what we're doing and go.
	SteamService.join_requested.connect(func(lobby: int) -> void:
		leave()
		GameSettings.mode = "online"
		join_steam(lobby)
		get_tree().paused = false
		get_tree().change_scene_to_file(LOBBY_SCENE))

	on(&"hello", _on_hello)
	on(&"players", func(_from: int, data: Dictionary) -> void:
		players = data
		players_changed.emit())
	on(&"welcome", func(_from: int, _data: Variant) -> void:
		connected.emit())
	on(&"start", _on_start)
	on(&"vote_start", _on_vote_start)
	on(&"vote", _on_vote)
	on(&"votes", func(_from: int, v: Dictionary) -> void:
		votes = v
		vote_changed.emit())
	on(&"vote_result", _on_vote_result)
	on(&"ping", func(from: int, t: int) -> void: send(from, &"pong", [t, Time.get_ticks_usec()], false))
	on(&"pong", func(_from: int, d: Array) -> void:
		var now := Time.get_ticks_usec()
		var trip := now - int(d[0])
		var r := trip / 1000.0
		rtt_ms = r if rtt_ms <= 0.0 else lerpf(rtt_ms, r, 0.3)
		_sync.append([trip, int(d[1]) + floori(trip * 0.5) - now])
		if _sync.size() > SYNC_KEEP:
			_sync.pop_front()
		var best: Array = _sync[0]
		for s: Array in _sync:
			if s[0] < best[0]:
				best = s
		_offset_us = best[1])
	on(&"track", func(_from: int, id: String) -> void:
		GameSettings.track = id
		players_changed.emit())
	on(&"lobby", func(_from: int, _data: Variant) -> void:
		racing = false
		get_tree().paused = false
		get_tree().change_scene_to_file(LOBBY_SCENE))

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--name="):
			_name_from_args = true
			my_name = a.trim_prefix("--name=")
		elif a.begins_with("--quit-after="):   # (testing: leave mid-race)
			get_tree().create_timer(a.trim_prefix("--quit-after=").to_float()).timeout.connect(get_tree().quit)
		elif a.begins_with("--lag="):
			_lag = a.trim_prefix("--lag=").to_float() / 1000.0
		elif a.begins_with("--autostart="):
			_autostart = a.trim_prefix("--autostart=").to_int()
		elif a.begins_with("--battle="):
			var b := a.trim_prefix("--battle=").split(",")
			_autostart_mode = "battle"
			lobby_game = b[0]
			if b.size() > 1:
				lobby_teams = b[1].to_int()
		elif a.begins_with("--vote="):
			_auto_vote = a.trim_prefix("--vote=")
	var args := OS.get_cmdline_user_args()
	var join_at := ""
	for a in args:
		if a.begins_with("--join="):
			join_at = a.trim_prefix("--join=")
	if "--host" in args or join_at != "" or SteamService.launch_lobby != 0:
		GameSettings.mode = "online"
		if GameSettings.driver == "":
			GameSettings.driver = Roster.all()[0].id
		(func() -> void:
			if "--host" in args:
				host_lan()
			elif join_at != "":
				join_lan(join_at)
			else:
				join_steam(SteamService.launch_lobby)
			get_tree().change_scene_to_file(LOBBY_SCENE)).call_deferred()


# --- Session ---------------------------------------------------------------------------

func is_online() -> bool:
	return mode != Mode.OFFLINE


## The host's clock, in seconds: the same moment reads the same on every machine.
func host_now() -> float:
	return (Time.get_ticks_usec() + _offset_us) / 1000000.0


## A time the host just sent: good enough until the first ping is back.
func hint_clock(sent: float) -> void:
	if mode == Mode.CLIENT and _sync.is_empty():
		_offset_us = int(sent * 1000000.0) - Time.get_ticks_usec()


func is_host() -> bool:
	return mode == Mode.HOST


func local_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


## Host: a Steam lobby when Steam is running, else on the local network.
func host() -> void:
	SteamService.start()
	if SteamService.available:
		host_steam()
	else:
		host_lan()


func host_steam() -> void:
	_pending_steam = true
	SteamService.host_lobby()   # -> _on_steam_lobby_ready


func _on_steam_lobby_ready(_lobby: int) -> void:
	_pending_steam = false
	var peer := SteamService.make_peer(true)
	if peer == null:
		SteamService.leave_lobby()
		failed.emit("Steam networking didn't start")
		return
	_use_peer(peer, true, "Steam")


func join_steam(lobby: int) -> void:
	_pending_steam = true
	SteamService.join_lobby(lobby)   # -> _on_steam_lobby_entered


func _on_steam_lobby_entered(_lobby: int) -> void:
	_pending_steam = false
	var peer := SteamService.make_peer(false)
	if peer == null:
		SteamService.leave_lobby()
		failed.emit("Steam networking didn't start")
		return
	_use_peer(peer, false, "Steam")


func host_lan() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
		failed.emit("Couldn't host (is another game using port %d?)" % PORT)
		return
	_use_peer(peer, true, "LAN")


func join_lan(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		failed.emit("Couldn't connect to %s" % address)
		return
	_use_peer(peer, false, "LAN")


## Still waiting on Steam to make or let us into a lobby.
func is_busy() -> bool:
	return _pending_steam or (mode == Mode.CLIENT and players.is_empty())


func _use_peer(peer: MultiplayerPeer, as_host: bool, how: String) -> void:
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST if as_host else Mode.CLIENT
	transport = how
	players.clear()
	if as_host:
		players[1] = _me()
		players_changed.emit()
		connected.emit()
		SteamService.set_status("Hosting an online race")
		if _autostart == 1:   # (a test run on its own)
			get_tree().create_timer(1.0).timeout.connect(start_vote.bind(_autostart_mode))


func leave() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	SteamService.leave_lobby()
	if GameSettings.mode == "online":
		GameSettings.mode = "vs"
	_reset()


func _reset() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	transport = ""
	players.clear()
	lineup.clear()
	racing = false
	_held.clear()
	voting = false
	votes.clear()
	vote_result.clear()
	rtt_ms = 0.0
	_sync.clear()
	_offset_us = 0
	_pending_steam = false
	SteamService.set_status("In the menus")
	players_changed.emit()


func _me() -> Dictionary:
	var d := GameSettings.driver if GameSettings.driver != "" else Roster.all()[0].id
	return {"name": my_name, "driver": d, "build": GameSettings.builds.get(d, {}), "cups": Unlocks.open_cups()}


func _on_connected_to_host() -> void:
	send(1, &"hello", _me())


func _on_peer_connected(id: int) -> void:
	if mode == Mode.HOST:
		send(id, &"players", players)
		send(id, &"track", GameSettings.track)


func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players.erase(id)
		if mode == Mode.HOST:
			send(0, &"players", players)
		players_changed.emit()
	peer_left.emit(id)
	if mode == Mode.HOST and voting and vote_result.is_empty() and not players.is_empty() and players.keys().all(func(p: int) -> bool: return votes.has(p)):
		_draw_vote()


## Host: a player said who they are (on joining, or after changing driver).
func _on_hello(from: int, data: Dictionary) -> void:
	if mode != Mode.HOST:
		return
	if not players.has(from) and players.size() >= MAX_PLAYERS:
		return
	var first := not players.has(from)
	players[from] = {"name": str(data.get("name", "Player")).substr(0, 20), "driver": str(data.get("driver", "")), "build": data.get("build", {}), "cups": data.get("cups", [])}
	send(0, &"players", players)
	players_changed.emit()
	if first:
		send(from, &"welcome", true)
	if _autostart > 0 and players.size() >= _autostart and not racing:
		start_vote.call_deferred(_autostart_mode)


## Tell the others about a new driver / kart build (back from driver select).
func update_me() -> void:
	if mode == Mode.HOST:
		players[1] = _me()
		send(0, &"players", players)
		players_changed.emit()
	elif mode == Mode.CLIENT:
		send(1, &"hello", _me())


# --- The race ---------------------------------------------------------------------------

## Host: everyone into the race (the voted track and engine class).
func start_race(track := "", cc := 150) -> void:
	if mode != Mode.HOST:
		return
	var data := {"track": track if track != "" else GameSettings.track, "cc": cc, "difficulty": GameSettings.difficulty,
		"mode": vote_mode, "game": lobby_game, "teams": lobby_teams, "lineup": _make_lineup()}
	send(0, &"start", data)
	_on_start(1, data)


func _on_start(_from: int, data: Dictionary) -> void:
	race_track = str(data.track)
	race_cc = int(data.get("cc", 150))
	race_difficulty = str(data.difficulty)
	race_mode = str(data.get("mode", "race"))
	race_game = str(data.get("game", "hockey"))
	race_teams = int(data.get("teams", 4))
	lineup = data.lineup
	_held.clear()
	racing = true
	races_run += 1
	voting = false
	# (the vote is over: back in the lobby nothing should still look drawn)
	votes.clear()
	vote_result.clear()
	GameSettings.mode = "online"
	SteamService.set_status("Racing online")
	get_tree().paused = false
	get_tree().change_scene_to_file(RACE_SCENE)


# --- Track vote ---------------------------------------------------------------------
# Everyone votes for a track (or Random); every vote goes into a pool, and one
# is drawn at random (so a track two people picked is twice as likely). Not
# voting in time counts as Random. Online races are 150cc, except, very
# rarely, 100cc - and nobody sees which until the track is drawn.

## Host: open the vote: for a track ("race"), or for an arena ("battle":
## the game and teams set in the lobby).
func start_vote(what := "race") -> void:
	if mode != Mode.HOST or voting or racing:
		return
	lobby_teams = BattleRules.fix_teams(lobby_game, lobby_teams)
	var t := 4.0 if _autostart > 0 else VOTE_TIME   # (test runs don't wait around)
	var data := {"time": t, "mode": what, "game": lobby_game, "teams": lobby_teams}
	send(0, &"vote_start", data)
	_on_vote_start(1, data)


func _on_vote_start(_from: int, data: Dictionary) -> void:
	voting = true
	votes.clear()
	vote_result.clear()
	vote_left = float(data.time)
	vote_mode = str(data.mode)
	lobby_game = str(data.game)
	lobby_teams = int(data.teams)
	SteamService.set_status("Voting for an arena" if vote_mode == "battle" else "Voting for a track")
	if _auto_vote != "":
		cast_vote.call_deferred(_auto_vote)
	if get_tree().current_scene == null or get_tree().current_scene.scene_file_path != LOBBY_SCENE:
		get_tree().paused = false
		get_tree().change_scene_to_file(LOBBY_SCENE)
	vote_changed.emit()


## Your vote: a track id, or RANDOM. (You can change it until the draw.)
func cast_vote(track: String) -> void:
	if not voting or not vote_result.is_empty():
		return
	votes[local_id()] = track
	vote_changed.emit()
	if mode == Mode.HOST:
		_on_vote(1, track)
	else:
		send(1, &"vote", track)


func _on_vote(from: int, track: String) -> void:
	if mode != Mode.HOST or not voting or not vote_result.is_empty():
		return
	if track != RANDOM and not vote_ids().has(track):
		track = RANDOM
	votes[from] = track
	send(0, &"votes", votes)
	vote_changed.emit()
	for pid: int in players:
		if not votes.has(pid):
			return
	_draw_vote()   # (everyone's voted: no need to wait)


## Host: draw one vote from the pool.
func _draw_vote() -> void:
	var ids: Array = players.keys()
	ids.sort()
	if ids.is_empty():
		return
	var all := {}
	for pid: int in ids:
		all[pid] = votes.get(pid, RANDOM)
	var pick: int = ids[randi() % ids.size()]
	var track: String = all[pick]
	if track == RANDOM:
		var t := vote_ids()
		track = t[randi() % t.size()]
	# (Battles are always 150cc: the surprise is for races.)
	var cc := 100 if vote_mode == "race" and randf() < RARE_100CC else 150
	var result := {"pick": pick, "track": track, "cc": cc, "votes": all}
	send(0, &"vote_result", result)
	_on_vote_result(1, result)
	# The roulette plays, the track and class are shown, then: race.
	get_tree().create_timer(ROULETTE_TIME + 2.5).timeout.connect(func() -> void:
		if mode == Mode.HOST and voting:
			start_race(track, cc))


## (Races: only tracks in cups everyone in the lobby has opened.)
## What can be voted for: the tracks, or (a battle) the arenas.
func vote_ids() -> Array[String]:
	if vote_mode != "battle":
		return Array(TrackList.ids().filter(func(t: String) -> bool: return _all_have(t)), TYPE_STRING, "", null)
	var out: Array[String] = []
	for a: Dictionary in TrackList.ARENAS:
		out.append(str(a.id))
	return out


func _on_vote_result(_from: int, result: Dictionary) -> void:
	vote_result = result
	votes = result.votes
	vote_changed.emit()


func _process(delta: float) -> void:
	# Never wait forever on Steam or a silent host.
	if is_busy():
		_busy_t += delta
		if _busy_t >= CONNECT_LIMIT:
			_busy_t = 0.0
			leave()
			GameSettings.mode = "online"
			failed.emit("Couldn't connect (timed out). Try again.")
	else:
		_busy_t = 0.0
	if mode == Mode.CLIENT:
		_ping_t -= delta
		if _ping_t <= 0.0:
			_ping_t = 1.0 if _sync.size() >= 8 else 0.25   # (a quick few on joining)
			send(1, &"ping", Time.get_ticks_usec(), false)
	if voting and vote_result.is_empty():
		vote_left = maxf(vote_left - delta, 0.0)
		if vote_left <= 0.0 and mode == Mode.HOST:
			_draw_vote()


## Host: everyone back to the lobby (after a race).
func back_to_lobby() -> void:
	if mode != Mode.HOST:
		return
	send(0, &"lobby", true)
	racing = false
	get_tree().change_scene_to_file(LOBBY_SCENE)


## Humans in join order (host first) in the middle of the grid, each with a
## driver of their own (two picking the same one: the later gets the next
## free driver), CPUs filling the other places with whoever's left.
func _make_lineup() -> Array:
	var roster := Roster.open()   # (the host's: CPUs and stand-ins come from these)
	roster.shuffle()
	var ids: Array = players.keys()
	ids.sort()
	var taken := {}
	var humans: Array = []
	for pid: int in ids:
		var p: Dictionary = players[pid]
		var d := Roster.find(str(p.driver)).id
		var build: Dictionary = p.build
		if taken.has(d):
			for c in roster:
				if not taken.has(c.id):
					d = c.id
					build = {}
					break
		taken[d] = true
		humans.append({"driver": d, "build": build, "peer": pid})
	var cpus: Array = []
	for c in roster:
		if not taken.has(c.id):
			cpus.append({"driver": c.id, "build": KartParts.cpu_build(c.id), "peer": 0})
	var grid: Array = []
	grid.resize(Roster.GRID)
	for i in humans.size():
		grid[HUMAN_SLOTS[i]] = humans[i]
	for i in grid.size():
		if grid[i] == null:
			grid[i] = cpus.pop_front()
	if vote_mode == "battle":
		_make_teams(grid, humans.size())
	return grid


## Battle: everyone's side ("team" in each grid entry), decided here so it's
## the same on every machine. Free-for-all: everyone their own. Teams: the
## people spread across the teams in join order (host red, next blue...),
## then the CPUs evening them up.
func _make_teams(grid: Array, humans: int) -> void:
	var teams := BattleRules.fix_teams(lobby_game, lobby_teams)
	if teams <= 0:
		for i in grid.size():
			grid[i].team = i
		return
	var counts: Array[int] = []
	counts.resize(teams)
	for i in humans:
		grid[HUMAN_SLOTS[i]].team = i % teams
		counts[i % teams] += 1
	for e: Dictionary in grid:
		if e.has("team"):
			continue
		var best := 0
		for t in teams:
			if counts[t] < counts[best]:
				best = t
		e.team = best
		counts[best] += 1


# --- Messages --------------------------------------------------------------------------

func on(channel: StringName, handler: Callable) -> void:
	_handlers[channel] = handler
	var keep: Array = []
	var ready_now: Array = []
	for m: Array in _held:
		(ready_now if m[1] == channel else keep).append(m)
	_held = keep
	for m: Array in ready_now:
		handler.call(m[0], m[2])


func off(channel: StringName) -> void:
	_handlers.erase(channel)


## Send `data` (plain values only: no Objects) to a peer, the host (1) or
## everyone else (0). Unreliable messages may be dropped.
func send(to: int, channel: StringName, data: Variant, reliable := true) -> void:
	if not is_online() or to == local_id():
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var payload := var_to_bytes([channel, data])
	if reliable:
		_rx_reliable.rpc_id(to, payload)
	else:
		_rx_unreliable.rpc_id(to, payload)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rx_reliable(payload: PackedByteArray) -> void:
	_receive(payload, true)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rx_unreliable(payload: PackedByteArray) -> void:
	_receive(payload, false)


func _receive(payload: PackedByteArray, reliable: bool) -> void:
	var from := multiplayer.get_remote_sender_id()
	if _lag > 0.0:
		await get_tree().create_timer(_lag, true, false, true).timeout
		if not is_online():
			return
	var msg: Variant = bytes_to_var(payload)   # (never decodes Objects)
	if not (msg is Array) or (msg as Array).size() != 2:
		return
	var channel := StringName(str(msg[0]))
	var h: Callable = _handlers.get(channel, Callable())
	if h.is_valid():
		h.call(from, msg[1])
	elif reliable and _held.size() < 2000:
		_held.append([from, channel, msg[1]])   # (the race scene is still loading)


## Host: the lobby's track (everyone's lobby screen shows it).
func set_track(id: String) -> void:
	GameSettings.track = id
	if mode == Mode.HOST:
		send(0, &"track", id)
		players_changed.emit()


func _use_steam_name() -> void:
	if SteamService.available and SteamService.persona != "" and not _name_from_args:
		my_name = SteamService.persona.substr(0, 20)


## Leave and go back to offline play (see SteamService.stop: Steam stays up).
func exit_online() -> void:
	leave()
	SteamService.stop()


## Quitting: close the connection before the engine tears down (a peer
## still open at exit can crash it on the way out).
func _exit_tree() -> void:
	if is_online():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


# --- Your name (for when Steam doesn't give one: local network) ------------------------

const NAME_FILE := "user://online.cfg"


## The name you typed last time (if any).
func _load_name() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(NAME_FILE) == OK:
		var n := str(cfg.get_value("online", "name", "")).strip_edges()
		if n != "":
			my_name = n.substr(0, 20)


## Change (and remember) your name; the lobby hears about it.
func set_my_name(n: String) -> void:
	n = n.strip_edges().substr(0, 20)
	if n == "":
		return
	my_name = n
	var cfg := ConfigFile.new()
	cfg.set_value("online", "name", n)
	cfg.save(NAME_FILE)
	if is_online():
		update_me()


## Has everyone in the lobby opened the cup this track is in?
func _all_have(track: String) -> bool:
	var cup := ""
	for c: Dictionary in GrandPrix.CUPS:
		if track in (c.tracks as Array):
			cup = str(c.id)
	if cup == "":
		return true
	for pid: int in players:
		if not (players[pid].get("cups", []) as Array).has(cup):
			return false
	return true
