class_name BattleRules
extends Node
## What every Battle game shares: the sides (2 teams, 4 teams, or everyone
## for themselves), the clock, the scores, overtime and the end. Kart Hockey,
## Hot Loot and Knockout each add their own scoring on top.
##
## A "side" is a team, or (free-for-all) a single kart. Scores are per side;
## `points` keeps each kart's own share (goals, seconds held, knockouts).

const TEAM_NAMES := ["Red", "Blue", "Orange", "Green"]
const TEAM_COLORS := [Color("e0281e"), Color("3356e0"), Color("ff8c12"), Color("6cc43a")]
## Free-for-all: one colour per kart.
const FFA_COLORS := [Color("e0281e"), Color("3356e0"), Color("ff8c12"), Color("6cc43a"), Color("a64ae0"), Color("19c2c2"),
	Color("ff5aa8"), Color("ffd23a"), Color("8a5a2b"), Color("f0f0f0"), Color("2a2a3a"), Color("9be05a")]
const MATCH_TIME := 180.0
## Longest overtime before it's called a draw.
const OT_MAX := 60.0

var race: Race
## Teams: 2 or 4; 0 = free-for-all.
var teams := 4
## How many sides are scoring (the team count, or every kart).
var sides := 4
var side_names: Array[String] = []
var side_colors: Array[Color] = []
var score: Array[float] = []
var points := {}          # Kart -> its own points
var time_left := MATCH_TIME
var overtime := false
var _ot_time := 0.0
var winner := -1
var _log := OS.get_cmdline_user_args().has("--racelog")
var _quit := "--quit-on-finish=all" in OS.get_cmdline_user_args() or "--quit-on-finish" in OS.get_cmdline_user_args()
var _ended_t := 0.0
var _last_ten := 11
var _markers: Array[MeshInstance3D] = []
## Online: the host keeps the clock, the scores and the end (and each game's
## shared things: the pucks, the loot); everyone else follows what it sends.
var auth := true
var _net_t := 0.0
var _channels: Array[StringName] = []
## How often the host sends the clock and scores (s).
const NET_EVERY := 0.25


## The team set-ups game `rules` can be played with (0 = free-for-all).
## Hockey needs nets to defend, so it's teams only.
static func team_options(rules: String) -> Array[int]:
	if rules == "hockey":
		return [4, 2]
	return [4, 2, 0]


## `teams` if game `rules` allows it, else its first set-up.
static func fix_teams(rules: String, teams: int) -> int:
	var opts := team_options(rules)
	return teams if teams in opts else opts[0]


## "4 teams of 3" / "2 teams of 6" / "Free-for-all".
static func teams_text(teams: int, karts := 12) -> String:
	if teams <= 0:
		return "Free-for-all"
	return "%d teams of %d" % [teams, ceili(karts / float(teams))]


## The game's name ("Kart Hockey").
func title() -> String:
	return "Battle"


## What the points are called ("goals").
func unit() -> String:
	return "points"


## A score as shown on the boards.
func fmt(v: float) -> String:
	return str(int(v))


## Called on overtime: the subtitle ("Next goal wins").
func overtime_text() -> String:
	return "Next point wins"


func _ready() -> void:
	teams = race.battle_teams
	sides = teams if teams > 0 else race.karts.size()
	for s in sides:
		if teams > 0:
			side_names.append(TEAM_NAMES[s])
			side_colors.append(TEAM_COLORS[s])
		else:
			var k := members(s)[0] if not members(s).is_empty() else null
			var who := race.player_name(k) if k else ""
			if who == "" and k:
				who = (k.get_meta("def") as CharacterDef).display_name
			side_names.append(who)
			side_colors.append(FFA_COLORS[s % FFA_COLORS.size()])
		score.append(0.0)
	time_left = MATCH_TIME
	if race.args_get("time") != "":
		time_left = float(race.args_get("time"))
	for k in race.karts:
		points[k] = 0.0
		if race.split or k != race.player:   # (yours would sit in your view; the HUD says your side)
			_add_marker(k)
	auth = not race.online or Online.is_host()
	_start()
	if race.online:
		_net_on(&"bstate", _net_state_rx)
		_net_on(&"bend", func(_from: int, d: Array) -> void:
			if race.state != "finished":
				_net_scores(d[1], d[2])
				_end(int(d[0])))
		_net_start()


## Set up the game's own things (pucks, the loot...).
func _start() -> void:
	pass


## Each physics step while the clock runs.
func _tick(_delta: float) -> void:
	pass


## An item is about to hit `k` (thrown by `by`, maybe null; `harm`: a real
## hit, not just blinding or slowing). False = it doesn't
## (already knocked out, just respawned...).
func hit(_k: Kart, _by: Kart, _harm: bool) -> bool:
	return true


func team(k: Kart) -> int:
	return int(race.team_of.get(k, -1))


## Every kart on side `t`.
func members(t: int) -> Array[Kart]:
	var out: Array[Kart] = []
	for k in race.karts:
		if team(k) == t:
			out.append(k)
	return out


## Side indices, best score first.
func team_order() -> Array[int]:
	var out: Array[int] = []
	for s in sides:
		out.append(s)
	out.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b] if score[a] != score[b] else a < b)
	return out


func score_text() -> String:
	var parts: Array[String] = []
	var order := team_order()
	for i in mini(order.size(), 4):
		parts.append("%s %s" % [side_names[order[i]].to_upper(), fmt(score[order[i]])])
	return "  ".join(parts)


## The side's name for call-outs: "Red" or a driver's name.
func name_of(k: Kart) -> String:
	if k == null:
		return ""
	var who := race.player_name(k)
	return who if who != "" else (k.get_meta("def") as CharacterDef).display_name


## Adds to `k`'s points and its side's score.
func award(k: Kart, v: float) -> void:
	if k == null or team(k) < 0:
		return
	points[k] = float(points.get(k, 0.0)) + v
	score[team(k)] += v


## A little arrow in the side's colour floating over each kart.
func _add_marker(k: Kart) -> void:
	var m := MeshInstance3D.new()
	m.name = "TeamMarker"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 0.0
	cone.height = 0.8
	cone.radial_segments = 4
	m.mesh = cone
	var mat := StandardMaterial3D.new()
	mat.albedo_color = side_colors[team(k)] if team(k) >= 0 else Color.WHITE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if race.split:
		SplitScreen.fade_near(mat, 9.0)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(0, 3.4, 0)
	k.add_child(m)
	_markers.append(m)


## Markers right by the camera (under a table, in a tunnel) fill the view: hide those.
func _process(_delta: float) -> void:
	if race.split:
		return   # (the material does it, for every view)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for m in _markers:
		if is_instance_valid(m):
			m.transparency = 1.0 if m.global_position.distance_to(cam.global_position) < 9.0 else 0.0


func _physics_process(delta: float) -> void:
	if race.state == "countdown" or race.waiting:
		return
	if race.state == "finished":
		_ended_t += delta
		if _quit and _ended_t > 1.0:
			get_tree().quit()
		return
	if not overtime:
		time_left -= delta
		var s := ceili(time_left)
		if s < _last_ten and s >= 1 and s <= 10:
			_last_ten = s
			Sfx.ui("count")
		if time_left <= 0.0:
			time_left = 0.0
			if auth:   # (online, the host's buzzer; everyone else waits for it)
				_buzzer()
			if race.state == "finished":
				return
	_tick(delta)
	if overtime and auth:
		_check_overtime()
		# Nobody breaks the tie: a draw, rather than overtime for ever.
		_ot_time += delta
		if _ot_time > OT_MAX and race.state != "finished":
			_end(-1)
	if auth and race.online and race.state != "finished":
		_net_t -= delta
		if _net_t <= 0.0:
			_net_t = NET_EVERY
			Online.send(0, &"bstate", [time_left, overtime, _score_list(), _point_list_net(), _net_extra()], false)


# --- Online ----------------------------------------------------------------------------

func _net_on(ch: StringName, fn: Callable) -> void:
	Online.on(ch, fn)
	_channels.append(ch)


func _exit_tree() -> void:
	for ch in _channels:
		Online.off(ch)


## Online: the game's own messages (set up after _start()).
func _net_start() -> void:
	pass


## Host: the game's own state for the regular update (guests: _net_extra_rx).
func _net_extra() -> Variant:
	return null


func _net_extra_rx(_d: Variant) -> void:
	pass


## A kart's index in the race (the same on every machine), or -1.
func idx(k: Kart) -> int:
	return race.karts.find(k) if k else -1


func kart_at(i: int) -> Kart:
	return race.karts[i] if i >= 0 and i < race.karts.size() else null


func _score_list() -> Array:
	return Array(score)


func _point_list_net() -> Array:
	var out: Array = []
	for k in race.karts:
		out.append(float(points.get(k, 0.0)))
	return out


func _net_scores(s: Array, p: Array) -> void:
	for i in mini(s.size(), score.size()):
		score[i] = float(s[i])
	for i in mini(p.size(), race.karts.size()):
		points[race.karts[i]] = float(p[i])


## Guests: the host's clock, scores and game state.
func _net_state_rx(_from: int, d: Array) -> void:
	if race.state == "finished":
		return
	if not overtime:
		time_left = maxf(float(d[0]) - Online.rtt_ms * 0.0005, 0.0)
	if bool(d[1]) and not overtime:
		_start_overtime()
	_net_scores(d[2], d[3])
	_net_extra_rx(d[4])


## Overtime: over as soon as one side is out in front on its own.
func _check_overtime() -> void:
	if race.state == "finished":
		return
	var order := team_order()
	if order.size() < 2 or score[order[0]] > score[order[1]]:
		_end(order[0])


func _tied_top() -> bool:
	var order := team_order()
	return order.size() > 1 and score[order[0]] == score[order[1]]


func _buzzer() -> void:
	if _tied_top():
		_start_overtime()
		return
	_end(team_order()[0])


func _start_overtime() -> void:
	overtime = true
	time_left = 0.0
	Sfx.ui("final_lap")
	if race.hud:
		race.hud.call("_show_callout", "OVERTIME!", UIStyle.GOLD, 150, 2.5, overtime_text())
	if _log:
		print("OVERTIME %s" % score_text())


func _end(t: int) -> void:
	if auth and race.online:   # (everyone ends on the host's result)
		Online.send(0, &"bend", [t, _score_list(), _point_list_net()])
	winner = t
	race.state = "finished"
	race.count_race()
	Sfx.ui("finish")
	race.call("_cheer", 1.0)
	_on_end()
	for k in race.karts:
		k.finished = true
		k.won = t >= 0 and team(k) == t
		k.frozen = true
		if k.driver:
			k.driver.express("happy" if k.won or t < 0 else "sad", 4.0)
		if t >= 0:
			k.voice.say("win" if k.won else "lose")
	if race.hud:
		race.hud.call("_show_callout", win_text(), UIStyle.GOLD if t < 0 else side_colors[t], 160, 2.4, score_text())
	if _log:
		print("FINAL %s  winner %s  %s: %s%s" % [score_text(), side_names[t] if t >= 0 else "DRAW", unit(), _point_list(), _end_log()])


## The game's own tidy-up when the buzzer goes.
func _on_end() -> void:
	pass


## Extra test info for the FINAL log line.
func _end_log() -> String:
	return ""


func _point_list() -> String:
	var parts: Array[String] = []
	for k in race.karts:
		if float(points[k]) > 0.0:
			parts.append("%s %s" % [(k.get_meta("def") as CharacterDef).id, fmt(float(points[k]))])
	return ", ".join(parts)


## The headline at the end: "BLUE WINS!", or "DRAW!" when overtime ran out.
func win_text() -> String:
	return "DRAW!" if winner < 0 else "%s WINS!" % side_names[winner].to_upper()
