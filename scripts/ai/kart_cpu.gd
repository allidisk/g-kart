class_name KartCPU
extends Node
## A CPU racer. Drives the parent kart round the track's RacingLine:
## - steers by pure pursuit toward a point a little way up the line;
## - hops into a drift before big bends, steers the drift to hold the line,
##   and lets go once the mini-turbo has charged to the tier it wants;
## - steps out of line to get round karts in front;
## - catches up a bit when far behind the player, and eases off a bit when
##   far ahead (rubber-banding), so races stay close.
## Every driver has a personality (skill, aggression, love of drifting, line
## bias), and the difficulty scales all of it.

enum Difficulty { EASY, NORMAL, HARD }

## Per driver: skill (clean driving, 0-1), aggression (overtakes, inside
## lines), drift (how much they love mini-turbos), bias (metres off the
## racing line they like to sit; + = right), quirk.
const PERSONALITIES := {
	"orange_guy": {"skill": 0.62, "aggression": 0.7, "drift": 0.6, "bias": 0.0},
	"blue_guy": {"skill": 0.66, "aggression": 0.4, "drift": 0.6, "bias": 0.0},
	"gobby": {"skill": 0.5, "aggression": 0.95, "drift": 0.5, "bias": 0.0, "quirk": "inside"},
	"drakos": {"skill": 0.78, "aggression": 0.6, "drift": 0.7, "bias": 0.5},
	"aero_guard": {"skill": 0.82, "aggression": 0.15, "drift": 0.7, "bias": 0.0},
	"hop": {"skill": 0.7, "aggression": 0.5, "drift": 1.0, "bias": -0.5},
	"binn": {"skill": 0.42, "aggression": 0.2, "drift": 0.3, "bias": 1.0, "quirk": "lazy"},
	"captain": {"skill": 0.6, "aggression": 0.4, "drift": 0.6, "bias": -1.0},
	"share_dude": {"skill": 0.55, "aggression": 0.8, "drift": 0.5, "bias": 0.0},
	"tingot": {"skill": 0.76, "aggression": 0.6, "drift": 0.85, "bias": 0.5},
	"contestant": {"skill": 0.6, "aggression": 0.5, "drift": 0.55, "bias": 0.0},
	"helbob": {"skill": 0.5, "aggression": 0.3, "drift": 0.4, "bias": -0.5},
	"arlo": {"skill": 0.86, "aggression": 0.5, "drift": 0.9, "bias": 0.0},
	"zip": {"skill": 0.7, "aggression": 0.15, "drift": 0.75, "bias": -0.4},
	"servo": {"skill": 0.8, "aggression": 0.85, "drift": 0.6, "bias": 0.3},
	"kip": {"skill": 0.72, "aggression": 0.25, "drift": 0.9, "bias": -0.3},
	"construction": {"skill": 0.55, "aggression": 0.75, "drift": 0.4, "bias": 0.6},
	"swat": {"skill": 0.8, "aggression": 0.7, "drift": 0.5, "bias": 0.0, "quirk": "inside"},
	"robin": {"skill": 0.82, "aggression": 0.2, "drift": 0.95, "bias": 0.0},
	"jojo": {"skill": 0.7, "aggression": 0.5, "drift": 0.95, "bias": -0.4},
	"nai": {"skill": 0.66, "aggression": 0.25, "drift": 0.7, "bias": 0.4},
	# Never lets up, always going for the kart in front.
	"twan": {"skill": 0.9, "aggression": 0.9, "drift": 0.6, "bias": 0.0},
	# Gets in your way on purpose.
	"hendrix": {"skill": 0.7, "aggression": 0.35, "drift": 0.6, "bias": 0.0, "quirk": "block"},
	# Just out for a drive.
	"elec": {"skill": 0.5, "aggression": 0.1, "drift": 0.5, "bias": 0.3, "quirk": "lazy"},
}
## [top speed scale, skill scale, catch-up boost, ease-off when ahead, mistake rate]
const LEVELS := {
	Difficulty.EASY: [0.9, 0.6, 0.06, 0.08, 1.6],
	Difficulty.NORMAL: [0.96, 0.85, 0.08, 0.05, 1.0],
	Difficulty.HARD: [1.0, 1.1, 0.1, 0.02, 0.5],
}

var line: RacingLine
var difficulty := Difficulty.NORMAL
var id := ""
## Metres this kart is ahead of the player (negative = behind); set by the race.
var gap_to_player := 0.0
## Karts to steer round (set by the race).
var others: Array = []

var _skill := 0.6
## Throttle while frozen on the grid: the race sets it so this driver revs up
## at the moment that matches how their start will go.
var grid_throttle := 0.0
var _aggr := 0.5
var _drift_love := 0.5
var _bias := 0.0
var _quirk := ""
var _level: Array = []
var _base_speed := 0.0
var _i := -1
var _shift := 0.0
var _hop_t := 0.0
var _drift_goal := 1
var _wobble_t := 0.0
var _wobble := 0.0
var _lazy_t := 0.0
var _stuck_t := 0.0
var _reverse_t := 0.0
var _cant_t := 0.0
## After giving up on a drift, a moment before trying another.
var _drift_cool := 0.0
## Off a ramp: decided once per jump whether to trick (better drivers mostly do).
var _trick_decided := false
var _lane_base := 0.0
var _lane_phase := 0.0
var _lane_freq := 0.2
var _lane_t := 0.0
var _stuck_total := 0.0
var _offroad_t := 0.0
## Progress watchdog: where along the line we last made real headway, and
## how long ago (bouncing about somewhere off the racing line - a dead end,
## a corridor - without ever getting anywhere).
var _prog_i := -1
var _prog_t := 0.0
var _last_wall := 0
var _rng := RandomNumberGenerator.new()
var _items: ItemSystem
## How long the current item has been ready, and when this CPU will next
## think about using it (a small reaction delay).
var _item_held_t := 0.0
var _beat_idx := -1
var _beat_aim := 0.0
var _item_think_t := 0.0
## Mini-turbos fired, by tier (for tuning logs).
var turbos := [0, 0, 0, 0]
var _log := "cpulog" in OS.get_cmdline_user_args() or "--cpulog" in OS.get_cmdline_user_args()

@onready var kart: Kart = get_parent()


func _ready() -> void:
	var p: Dictionary = PERSONALITIES.get(id, {"skill": 0.6, "aggression": 0.5, "drift": 0.5, "bias": 0.0})
	_level = LEVELS[difficulty]
	_skill = clampf(float(p.skill) * float(_level[1]), 0.1, 1.0)
	_aggr = p.aggression
	_drift_love = p.drift
	_bias = p.bias
	_quirk = p.get("quirk", "")
	_base_speed = kart.max_speed
	_rng.randomize()
	_lane_base = _rng.randf_range(-0.6, 0.6)
	_lane_phase = _rng.randf() * TAU
	_lane_freq = _rng.randf_range(0.12, 0.3)
	kart.boosted.connect(func(tier: int) -> void: turbos[tier] += 1)


func _physics_process(delta: float) -> void:
	kart.wheelie_held = false   # (a press is one frame: see _drive_drift)
	if line == null or kart.frozen:
		kart.throttle = grid_throttle  # revving on the grid (the race times it)
		kart.steer = 0.0
		kart.drift_held = false
		return
	_i = line.nearest(kart.global_position, _i)
	_rubber_band()
	if kart.trick_window > 0.0 and kart.airborne:
		if not _trick_decided:
			_trick_decided = true
			if _rng.randf() < lerpf(0.35, 0.95, _skill):
				kart.do_trick()
	else:
		_trick_decided = false
	_avoid_traffic(delta)

	# Pure pursuit: aim at the line a bit ahead (further when faster).
	var look := 6.0 + kart.speed * 0.32
	# Shorter in tight bends, so we follow the line round them instead of
	# cutting across the inside wall.
	look /= 1.0 + absf(line.bend(_i, 0.0, 20.0)) * 0.9
	# Each CPU keeps to its own lane, drifting slowly across the road, so the
	# pack spreads out instead of following one line nose to tail. Skilled
	# drivers stick closer to the racing line.
	_lane_t += delta
	var lane := clampf(_lane_base + sin(_lane_t * _lane_freq + _lane_phase) * 0.45, -1.0, 1.0)
	var pull := lerpf(0.55, 0.25, _skill)
	var target := line.point_ahead(_i, look, _bias + _shift, lane, pull)
	_think_items(delta)
	# Hands empty? Swing a little toward an item box coming up.
	if _items and kart.has_item_room():
		var box := _items.box_ahead(kart, 26.0)
		if box:
			target = target.lerp(box.global_position, lerpf(0.25, 0.6, _skill))
	var fwd := -kart.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var to := target - kart.global_position
	to.y = 0.0
	var dist := maxf(to.length(), 1.0)
	var alpha := fwd.signed_angle_to(to / dist, Vector3.UP)   # + = target to the left
	var v := maxf(kart.speed, 6.0)
	var yaw_rate := 2.0 * v * sin(alpha) / dist                 # + = turn left
	var want_turn := -yaw_rate / maxf(kart.handling, 0.1)      # kart turn_input: + = right

	# Sloppier drivers weave a little; everyone has the odd wobble.
	_wobble_t -= delta
	if _wobble_t <= 0.0:
		_wobble_t = _rng.randf_range(0.4, 1.2)
		var mistakes: float = _level[4]
		_wobble = _rng.randf_range(-1.0, 1.0) * (1.0 - _skill) * 0.35 * mistakes
		if _rng.randf() < (1.0 - _skill) * 0.04 * mistakes:
			_wobble *= 4.0   # a proper mistake
	want_turn += _wobble
	if kart.blind_time > 0.0:
		# Blinded by a Sonar Pulse: feeling for the road.
		want_turn += sin(kart.blind_time * 3.1) * 0.3 * (1.2 - _skill)

	# Wall guard: the closer to the boards (either side), the harder we steer off them.
	# Checked here and a little ahead, since walls bulge in at corners.
	var lat := line.lateral(_i, kart.global_position)
	for j: int in [_i, line.idx(_i + int((3.0 + kart.speed * 0.25) / line.spacing))]:
		var l := line.lateral(j, kart.global_position)
		var to_right := line.wall_hi[j] - l
		var to_left := l - line.wall_lo[j]
		# (Capped, so a CPU that has run right off the road eases back on
		# instead of spinning in circles out there.)
		var near := minf(4.2 - minf(to_right, to_left), 3.0)
		if near > 0.0:
			want_turn += (-1.0 if to_right < to_left else 1.0) * near * 0.35

	# Being rescued (fell off / wandered off): that's not being stuck.
	if kart.rescue_time > 0.0:
		_stuck_t = 0.0
		_stuck_total = 0.0
		_reverse_t = 0.0
		_offroad_t = 0.0
		_prog_i = -1
	# Moving, but not getting anywhere (120 m on in 15 s is a crawl)? Put it
	# back on the track.
	if _prog_i < 0:
		_prog_i = _i
		_prog_t = 0.0
	var gained := posmod(_i - _prog_i, line.count)
	if gained * 2 < line.count and gained * line.spacing > 120.0:
		_prog_i = _i
		_prog_t = 0.0
	else:
		if kart.slowmo_time <= 0.0 and kart.slow_time <= 0.0 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0:
			_prog_t += delta   # (slowed down by an item: not stuck)
	if _prog_t > 15.0 and kart.rescue_time <= 0.0 and not kart.finished:
		_prog_i = -1
		if _log or OS.get_cmdline_user_args().has("--racelog"):
			print("NOPROGRESS %s at %s" % [id, kart.global_position.round()])
		kart.respawn()
		return
	# Stuck on the boards or another kart? Back off and swing the nose round.
	if kart.speed < 3.0 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0:
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	# Still not going anywhere after a few tries? Put it back on the track.
	if absf(kart.speed) < 6.0 and kart.spin_time <= 0.0 and kart.hold_time <= 0.0:
		_stuck_total += delta
	elif kart.speed > 10.0:
		_stuck_total = 0.0
	# Lost out on the grass for a while (an open part of the track)? Same.
	if kart.offroad and kart.boost_time <= 0.0:
		_offroad_t += delta
	else:
		_offroad_t = 0.0
	if _offroad_t > 5.0:
		_offroad_t = 0.0
		_stuck_total = 5.0
	if _stuck_total > 4.0:
		_stuck_total = 0.0
		_reverse_t = 0.0
		kart.respawn()
		return
	if _stuck_t > 1.0:
		_stuck_t = 0.0
		_reverse_t = 0.8
	if _reverse_t > 0.0:
		_reverse_t -= delta
		kart.throttle = -1.0
		kart.steer = clampf(-want_turn * 2.0, -1.0, 1.0)   # steering flips in reverse
		kart.drift_held = false
		return

	_drive_drift(delta, want_turn)
	if _log and kart.bumps_wall != _last_wall:
		_last_wall = kart.bumps_wall
		print("WALL %-11s i=%d lat=%5.1f line=%5.1f shift=%4.1f bias=%4.1f v=%4.1f drift=%s rev=%.1f bend=%.2f" % [id, _i, lat, line.offsets[_i], _shift, _bias, kart.speed, kart.drifting, _reverse_t, line.bend(_i, 0.0, 34.0)])
	if _log and Engine.get_physics_frames() % 60 == 0:
		print("CPU %-11s v=%5.1f/%5.1f lat=%5.1f line=%5.1f shift=%4.1f turn=%5.2f bend=%5.2f drift=%s spin=%.1f" % [id, kart.speed, kart.max_speed, line.lateral(_i, kart.global_position), line.offsets[_i], _shift, want_turn, line.bend(_i, 2.0, 26.0), kart.drifting, kart.spin_time])

	# Throttle: flat out (Binn sometimes can't be bothered).
	kart.throttle = 1.0 if kart.blind_time <= 0.0 else 0.82
	# A corner coming that's too tight to take at this speed (the sharp
	# hallways)? Brake for it in time.
	# Corners back to back (the station's square U) leave no room to settle
	# between them: take them a little slower.
	# (Close to the kart's real limit, yaw = handling: skilled drivers cut it finer.)
	var turn_max := kart.handling * lerpf(0.84, 0.92, _skill) * (1.0 if absf(line.bend(_i, 0.0, 30.0)) < 1.4 else 0.88)
	var ahead := 0.0
	var step := 0
	while ahead < 42.0:
		# (Averaged over ~10 m: a kink or a wiggle in the line is not a real corner.)
		var c := line.curv_avg(_i + step)
		if c > 0.001:
			var v_ok := turn_max / c
			if kart.speed > v_ok and kart.speed * kart.speed - v_ok * v_ok > 2.0 * 24.0 * ahead:
				kart.throttle = -1.0 if kart.speed > v_ok + 1.5 else 0.3
				break
		ahead += line.spacing
		step += 1
	if _quirk == "lazy":
		_lazy_t -= delta
		if _lazy_t <= -3.0 and _rng.randf() < 0.01:
			_lazy_t = _rng.randf_range(0.3, 0.8)
		if _lazy_t > 0.0:
			kart.throttle = 0.55


## Items: use what we're holding when it's worth it, or after a while anyway.
var _trail_t := 0.0


## Let go of the item held out behind? (Sets aim_back for a throw back.)
func _trail_go() -> bool:
	var fwd := ItemSystem._flat_forward(kart)
	for o: Kart in others:
		if o == kart:
			continue
		var to := o.global_position - kart.global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.1:
			continue
		match kart.item_trail:
			"spikeball":
				if d > 4.0 and d < 32.0 and fwd.angle_to(to / d) < 0.2:
					return true
				if d > 3.0 and d < 12.0 and (-fwd).angle_to(to / d) < 0.25 and _aggr > 0.5 and _trail_t > 2.0:
					kart.aim_back = true
					return true
			"plant_bait":
				if d > 2.5 and d < 14.0 and (-fwd).angle_to(to / d) < 0.5 and _trail_t > 1.0:
					return true
	return _trail_t > 25.0


func _think_items(delta: float) -> void:
	kart.use_item = false
	kart.aim_back = false
	if _items == null:
		_items = get_tree().get_first_node_in_group("item_system") as ItemSystem
		if _items == null:
			return
	# An item still running that wants the button.
	if kart.item_active == "captains_whistle":
		var w := _items.whistle_of(kart)
		var hold := true
		if w:
			var inside := 0
			for o: Kart in others:
				if o != kart and ItemSystem._flat_dist(o.global_position, kart.global_position) < w.radius * 0.85:
					inside += 1
			hold = not (inside >= 2 or (inside >= 1 and w.radius > ItemSystem.WHISTLE_MAX * 0.7))
		kart.use_item = hold
		return
	if kart.item_active == "beat_boost":
		var bb := _items.beat_of(kart)
		if bb:
			var n := bb.nearest()
			if n[0] != _beat_idx:
				_beat_idx = n[0]
				_beat_aim = _rng.randf_range(-1.0, 1.0) * lerpf(0.24, 0.06, _skill)
			kart.use_item = bb.results[n[0]] == 0 and float(n[1]) >= _beat_aim
		return
	_beat_idx = -1
	if kart.item_active == "star_pieces":
		kart.use_item = _star_throw(delta)
		return
	if kart.item_active != "":
		return   # (up on a Leap Star: just hold on)
	# Holding one out behind (a guard): keep the button down until there's
	# someone to throw it at / drop it on.
	if kart.item_trail != "":
		_trail_t += delta
		kart.use_item = not _trail_go()
		return
	_trail_t = 0.0
	if kart.item == "" or kart.item_roll > 0.0:
		_item_held_t = 0.0
		_item_think_t = _rng.randf_range(0.4, 1.2) * (1.6 - _skill)
		return
	_item_held_t += delta
	_item_think_t -= delta
	if _item_think_t > 0.0 or kart.spin_time > 0.0:
		return
	_item_think_t = 0.2
	var fwd := ItemSystem._flat_forward(kart)
	var go := false
	match kart.item:
		"spikeball":
			# Someone ahead, roughly where we're pointing? Or, failing that,
			# someone right on our tail: fire it back at them.
			var back := false
			for o: Kart in others:
				if o == kart:
					continue
				var to := o.global_position - kart.global_position
				to.y = 0.0
				var d := to.length()
				if d > 4.0 and d < 32.0 and fwd.angle_to(to / d) < 0.2:
					go = true
				elif d > 3.0 and d < 18.0 and (-fwd).angle_to(to / d) < 0.25:
					back = true
			if not go and back and _item_held_t > lerpf(3.0, 1.0, _aggr):
				go = true
				kart.aim_back = true
			go = go or _item_held_t > 9.0
		"shockwave":
			var near := 0
			for o: Kart in others:
				if o != kart and ItemSystem._flat_dist(o.global_position, kart.global_position) < 7.0:
					near += 1
			go = near >= 2 or (near >= 1 and _aggr > 0.5) or _item_held_t > 10.0
		"emergency_beverage":
			# Save it for a straight.
			go = not kart.drifting and absf(line.bend(_i, 0.0, 40.0)) < 0.35
			go = go or _item_held_t > 8.0
		"aero_bubble":
			# Put it up straight away (cautious drivers sooner).
			go = _item_held_t > lerpf(0.4, 1.6, _aggr)
		"bag_of_chips", "plant_bait":
			# Drop it on someone right behind.
			for o: Kart in others:
				if o == kart:
					continue
				var to := o.global_position - kart.global_position
				to.y = 0.0
				var d := to.length()
				if d > 2.5 and d < 16.0 and (-fwd).angle_to(to / d) < 0.5:
					go = true
			go = go or _item_held_t > 7.0
		"double_or_nothing":
			# Flip it on a straight (a spin-out there costs least); bold drivers flip sooner.
			go = not kart.drifting and absf(line.bend(_i, 0.0, 40.0)) < 0.35 and _item_held_t > lerpf(3.0, 1.0, _aggr)
			go = go or _item_held_t > 9.0
		"paper_plane", "sprout_swarm":
			# Homes on the kart ahead: worth it once there is one. In front
			# with nobody to chase, send it back at whoever's behind.
			go = _items.kart_ahead(kart) != null and _item_held_t > lerpf(2.5, 0.8, _aggr)
			if not go and _items.kart_ahead(kart) == null and _items.kart_behind(kart) != null and _item_held_t > lerpf(4.0, 1.5, _aggr):
				go = true
				kart.aim_back = true
			go = go or _item_held_t > 8.0
		"star_pieces":
			go = _star_aim() != 0 or _item_held_t > 8.0
			kart.aim_back = _star_aim() < 0
		"chain_lightning":
			# Best with a bunch to jump through; one will do after a while.
			var n := ChainLightning.pick(_items, kart).size()
			go = n >= 2 or (n == 1 and _item_held_t > lerpf(4.0, 1.5, _aggr)) or _item_held_t > 10.0
		"grappling_hook":
			# With someone to hook, and not into a hairpin.
			var to := _items.kart_ahead(kart)
			var gap := ItemSystem._flat_dist(to.global_position, kart.global_position) if to else INF
			go = gap > 8.0 and gap < GrappleHook.REACH * 0.8 \
				and _item_held_t > lerpf(1.5, 0.4, _aggr) and absf(line.bend(_i, 0.0, 40.0)) < 0.6
			go = go or (_item_held_t > 8.0 and absf(line.bend(_i, 0.0, 40.0)) < 0.35)
		"leap_star":
			go = _item_held_t > 0.6 and not kart.airborne
		"homing_bomb", "sonar_pulse", "slow_mo":
			# Only any use when someone's in front.
			go = _items.kart_ahead(kart) != null and _item_held_t > lerpf(2.0, 0.6, _aggr)
			go = go or _item_held_t > 12.0
		"captains_whistle":
			# Start it with rivals close, so they're inside once it's grown.
			for o: Kart in others:
				if o != kart and ItemSystem._flat_dist(o.global_position, kart.global_position) < 10.0:
					go = true
			go = go or _item_held_t > 9.0
		"beat_boost":
			go = not kart.drifting and absf(line.bend(_i, 0.0, 40.0)) < 0.35
			go = go or _item_held_t > 8.0
		_:
			go = _item_held_t > 3.0
	# A Spikeball or Plant Bait with nobody to use it on yet: hold it out
	# behind as a guard (sharper drivers sooner).
	if not go and kart.item in ItemSystem.TRAILABLE and _item_held_t > lerpf(2.0, 0.5, _skill):
		go = true
	# A box just ahead and room for a second item: hang on to this one
	# through it (unless it's been held a long while).
	if go and kart.item2 == "" and _item_held_t < 10.0 and _items.box_ahead(kart, 24.0) != null:
		go = false
		kart.aim_back = false
	kart.use_item = go


## Star Pieces: is anyone lined up to throw at? 1 = ahead, -1 = behind, 0 = no.
func _star_aim() -> int:
	var fwd := ItemSystem._flat_forward(kart)
	var back := 0
	for o: Kart in others:
		if o == kart or o.finished or o.carried or o.spin_time > 0.0 or absf(o.global_position.y - kart.global_position.y) > 4.0:
			continue
		var to := o.global_position - kart.global_position
		to.y = 0.0
		var d := to.length()
		# (Needs to be pointing near enough at them to hit: tighter further off.)
		var off := clampf(1.6 / maxf(d, 0.1), 0.05, 0.4)
		if d > 3.0 and d < 34.0 and fwd.angle_to(to / d) < off:
			return 1
		if d > 3.0 and d < 18.0 and (-fwd).angle_to(to / d) < off:
			back = -1
	return back


## ... and tap the button: a throw each time someone's lined up, at a human
## sort of pace (or whatever's left, rather than waste it).
var _tap_t := 0.0
var _star_wait := 0.0
func _star_throw(delta: float) -> bool:
	_tap_t -= delta
	_star_wait += delta
	if _tap_t > 0.0:
		return false
	var aim := _star_aim()
	if aim == 0 and _star_wait < 4.0:
		return false
	kart.aim_back = aim < 0
	_star_wait = 0.0
	_tap_t = _rng.randf_range(0.2, 0.4) + (1.0 - _skill) * 0.35
	return true


func _drive_drift(delta: float, want_turn: float) -> void:
	var speed_ok := kart.speed > 15.0 and not kart.airborne and kart.spin_time <= 0.0
	# How hard does the line bend just ahead? (+ = left)
	var ahead := line.bend(_i, 0.0, 34.0)
	var after := line.bend(_i, 0.0, 12.0)
	var into := -signf(ahead)   # steer direction into the bend (+ = right)
	if _hop_t > 0.0:
		# Hop: press drift with a gentle steer into the bend so the drift
		# catches without swinging the nose past the line.
		_hop_t -= delta
		kart.drift_held = true
		kart.steer = (into if into != 0.0 else 1.0) * 0.45
		return
	if kart.drifting:
		var dir := float(kart.drift_dir)
		# Map the turn we need onto the drift's range (widen .. tighten).
		var wt := want_turn * dir
		var k := (wt - kart.drift_wide()) / (kart.drift_tight() - kart.drift_wide())
		kart.steer = clampf(2.0 * k - 1.0, -1.0, 1.0) * dir
		# Give up only if the line keeps wanting the other way (a moment's
		# overshoot is fine: widening the drift sorts it out).
		# How far inside the line we are (+ = cutting in toward the apex).
		var inside := (line.lateral(_i, kart.global_position) - (line.offsets[_i] + _bias + _shift)) * dir
		if wt < 0.05 and inside > 1.8:
			_cant_t += delta
		else:
			_cant_t = maxf(_cant_t - delta, 0.0)
		var charged := kart.drift_tier >= _drift_goal
		var bend_over := absf(after) < 0.12
		var cant_hold := _cant_t > 0.25 or k > 1.25 or inside > 4.0
		kart.drift_held = not ((charged and bend_over) or cant_hold or (bend_over and kart.drift_tier == 0 and absf(ahead) < 0.05))
		if cant_hold and not kart.drift_held:
			_drift_cool = 1.2
		if _log and not kart.drift_held:
			print("REL %-11s tier=%d goal=%d charged=%s over=%s cant=%s wt=%.2f k=%.2f after=%.2f" % [id, kart.drift_tier, _drift_goal, charged, bend_over, cant_hold, wt, k, after])
		return
	kart.steer = clampf(want_turn, -1.0, 1.0)
	kart.drift_held = false
	_cant_t = 0.0
	# On a bike, on a straight: pop a wheelie now and then (better riders more often).
	if kart.bike != "" and kart.wheelie_time <= 0.0 and speed_ok and absf(line.bend(_i, 0.0, 45.0)) < 0.1 and absf(want_turn) < 0.2 \
			and _rng.randf() < delta * lerpf(0.15, 1.2, _skill):
		kart.wheelie_held = true
	_drift_cool -= delta
	# A corner too tight to hold a drift round (the station's square ones)?
	# Just steer through it.
	var tightest := 0.0
	for s in int(18.0 / line.spacing):
		tightest = maxf(tightest, line.curv_avg(_i + s))
	var drift_fits := tightest * kart.speed / maxf(kart.handling, 0.1) < kart.drift_tight() * 0.85
	# Start a drift for a big enough bend, once already turning in, if this
	# driver fancies it.
	var threshold := lerpf(0.62, 0.36, _drift_love)
	if speed_ok and drift_fits and _drift_cool <= 0.0 and absf(ahead) > threshold and want_turn * into > 0.22 and _rng.randf() < lerpf(0.04, 0.25, _drift_love * _skill):
		_hop_t = 0.06
		if _log:
			print("HOP %-11s ahead=%.2f v=%.1f" % [id, ahead, kart.speed])
		var top := 1 + int(round(_drift_love * _skill * 2.2))
		_drift_goal = clampi(top - (1 if _rng.randf() < 0.3 else 0), 1, 3 if kart.bike == "" else Kart.BIKE_MAX_TIER)


func _rubber_band() -> void:
	var f := 1.0
	if gap_to_player < -30.0:
		f += clampf((-gap_to_player - 30.0) / 150.0, 0.0, 1.0) * float(_level[2])
	elif gap_to_player > 40.0:
		f -= clampf((gap_to_player - 40.0) / 200.0, 0.0, 1.0) * float(_level[3])
	kart.max_speed = _base_speed * float(_level[0]) * f


## Step out of line to pass whoever's just ahead; aggressive drivers go for
## the inside of the next bend, careful ones take whichever side is open.
func _avoid_traffic(delta: float) -> void:
	var want := 0.0
	var fwd := -kart.global_basis.z
	var me := line.lateral(_i, kart.global_position)
	for o: Kart in others:
		if o == kart:
			continue
		var d := o.global_position - kart.global_position
		var ahead := d.dot(fwd)
		if ahead < 0.5 or ahead > 13.0:
			continue
		var them := line.lateral(_i, o.global_position)
		if absf(them - me) > 2.6:
			continue
		var side := -1.0 if them > me else 1.0   # go to the side away from them
		if _aggr > 0.6 or _quirk == "inside":
			var bend := line.bend(_i, 0.0, 40.0)
			if absf(bend) > 0.3:
				side = -signf(bend)              # inside of a left bend is left (-)
		want = side * lerpf(3.2, 4.2, _aggr)
		break
	# Road traffic (Main Street's cars): judged by how soon we'll meet it (an
	# oncoming car closes fast). Steer to whichever side of it is nearer: the
	# gap between the lanes, or along the kerb. Better drivers spot it sooner.
	var dodging := false
	if true:   # (traffic first: it hurts more than bumping a kart)
		var warn := lerpf(1.1, 1.9, _skill)
		var my_v := fwd * kart.speed
		for n in get_tree().get_nodes_in_group("cpu_avoid"):
			var ob := n as Node3D
			var d := ob.global_position - kart.global_position
			var half: Vector2 = ob.get_meta("half", Vector2(1.0, 2.0))
			var ahead := d.dot(fwd) - half.y
			if ahead < -half.y * 2.0 or absf(d.y) > float(ob.get_meta("tall", 3.0)):
				continue
			var closing := (my_v - (ob.get_meta("vel", Vector3.ZERO) as Vector3)).dot(fwd)
			if ahead > 4.0 and (closing < 1.0 or ahead / closing > warn):
				continue
			# (Things fixed to the road on a bend say which lane they're in: "lat".)
			var them := float(ob.get_meta("lat", line.lateral(_i, ob.global_position)))
			var clear := half.x + 2.0
			if absf(them - me) > clear + 0.5:
				continue
			var sg := 1.0 if them >= 0.0 else -1.0
			var inner := them - sg * clear
			var outer := them + sg * clear
			var room := line.hi[_i] if sg > 0.0 else -line.lo[_i]   # (the line keeps this far in)
			var goal := inner
			if absf(outer - me) < absf(inner - me) and absf(outer) < room:
				goal = outer
			want = clampf(goal - me + _shift, -8.0, 8.0)
			dodging = true
			break
	if _quirk == "block" and is_zero_approx(want):   # nobody to pass: sit in front of whoever is right behind
		var near := 14.0
		for o: Kart in others:
			var back := -(o.global_position - kart.global_position).dot(fwd)
			if o != kart and back > 2.0 and back < near:
				near = back
				want = clampf(_shift + line.lateral(_i, o.global_position) - me, -3.0, 3.0)
	if _quirk == "inside":
		var b := line.bend(_i, 0.0, 30.0)
		if absf(b) > 0.4:
			want += -signf(b) * 1.5
	_shift = move_toward(_shift, want, delta * (11.0 if dodging else 6.0))
