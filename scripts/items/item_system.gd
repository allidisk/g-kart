class_name ItemSystem
extends Node3D
## Items in a race: rows of item boxes across the track, picking them up (a
## short roulette, then you hold one item), and what each item does when
## used. Items are listed in ItemInfo (see docs/ITEMS.md).
##
## All 18 are built. Homing ones (Paper Plane, Homing Bomb, Sprout Swarm)
## follow the track via Homer. Captain's Whistle and Beat Boost keep running
## after use and read the button (kart.item_active). Player-side screen
## effects (sonar vision, slow-mo replay, beat pips) are in ItemFx. The Arena
## Cards and Small Round World ones have their own files: GrappleHook,
## ChainLightning, StarPieces, LeapRide.
##
## Debug: --giveitem=<id> keeps handing the player that item;
## --afflict=blind|slowmo keeps doing that to the player.
##
## Anything that hurts a kart goes through strike(), so an Aero Bubble can
## soak it up. Each item's look follows its own game (docs/ITEMS.md).

const ROULETTE := 1.6
const PICKUP_RADIUS := 1.7
## Touch checks ignore anything more than this far above or below (m):
## different levels of a multi-level track.
const LEVEL_GAP := 4.0

## Spikeball: speed (m/s), wall bounces it lasts, how long a hit spins you.
const SPIKE_SPEED := 42.0
## Items that can be thrown backwards (use them while holding back).
const THROW_BACK := ["spikeball", "paper_plane", "sprout_swarm"]
## Items you can hold out behind you (keep the button held): each blocks
## one hit from behind (Spikeball, Paper Plane, Sprouts), then it's gone.
## Let go to throw / drop it as usual.
const TRAILABLE := ["spikeball", "plant_bait"]
## Incoming-item warning: how far out a Spikeball heading your way is shown.
const WARN_SPIKE := 45.0
## ... and how far out something homing on you is.
const WARN_HOMER := 110.0
const SPIKE_BOUNCES := 3
const SPIKE_SPIN := 1.5
## Shockwave: reach (m), how hard it shoves, how much speed it knocks off.
const SHOCK_RADIUS := 10.0
const SHOCK_PUSH := 16.0
const SHOCK_SLOW := 0.45
## Emergency Beverage: boost length (s).
const BEVERAGE_BOOST := 2.6
## Aero Bubble: how long it lasts if nothing pops it (s).
const BUBBLE_TIME := 18.0
## Bag of Chips: chips in the trail, gap between them (s), skid length (s).
const CHIPS := 7
const CHIP_GAP := 0.12
const CHIP_SKID := 0.9
## Plant Bait: how long the snapper holds you (s).
const BAIT_HOLD := 1.3
## Double or Nothing: chance of the good side, boost / spin lengths (s).
const COIN_WIN := 0.5
const COIN_BOOST := 3.6
const COIN_SPIN := 1.3
## Paper Plane: speed (m/s), spin length (s).
const PLANE_SPEED := 37.0
const PLANE_SPIN := 1.3
## Homing Bomb: speed (m/s), cruising height (m), blast reach (m), spin (s), shove.
const BOMB_SPEED := 52.0
const BOMB_HEIGHT := 7.0
const BOMB_RADIUS := 6.5
const BOMB_SPIN := 1.8
const BOMB_PUSH := 12.0
## Sprout Swarm: sprouts, their speed, how long one clings (s), top speed while clung on.
const SPROUTS := 3
const SPROUT_SPEED := 33.0
const SPROUT_CLING := 3.0
const SPROUT_SLOW := 0.72
## Captain's Whistle: ring size at the tap / fully grown (m), time to grow (s),
## longest hold (s), pull strength, speed kept.
const WHISTLE_MIN := 4.0
const WHISTLE_MAX := 14.0
const WHISTLE_GROW := 1.4
const WHISTLE_HOLD := 3.0
const WHISTLE_PULL := 15.0
const WHISTLE_SLOW := 0.6
## Slow-Mo Replay: how long everyone else is slowed (s).
const SLOWMO_TIME := 3.5
## Beat Boost: time between beats (s), how close to the beat counts (s), boost per streak.
const BEAT_GAP := 0.55
const BEAT_WINDOW := 0.14
const BEAT_BOOSTS := [0.7, 1.1, 1.8]
## Sonar Pulse: how long karts ahead are blinded (s), how far ahead it reaches (m of track).
const SONAR_TIME := 4.0
const SONAR_REACH := 400.0
## Battle: the Sonar Pulse blinds every rival this close (no "ahead" there).
const BATTLE_SONAR_REACH := 70.0

signal item_used(kart: Kart, id: String)

var race: Race
var boxes: Array[ItemBox] = []

var _rng := RandomNumberGenerator.new()
## When the last Slow-Mo went off (race time); none from a box for SLOWMO_GAP s after.
var _slowmo_at := -999.0
const SLOWMO_GAP := 20.0
var _was_pressed := {}
var _bubbles := {}      # Kart -> AeroBubble
var _chip_trails := {}  # Kart -> [chips left, time to next]
var _log := "--racelog" in OS.get_cmdline_user_args() or "racelog" in OS.get_cmdline_user_args()
## Test (--throwback): every item that can go backwards does.
var _all_back := OS.get_cmdline_user_args().has("--throwback")
## Test (--testwarn): a Paper Plane at the player from behind every 6 s.
var _test_warn := OS.get_cmdline_user_args().has("--testwarn")
var _warn_t := 0.0
var _test_trail := OS.get_cmdline_user_args().has("--testtrail")
var _give := ""
var _give_t := 1.0
var _tick := {}     # player Kart -> time to the next roulette tick
var _afflict := ""  # debug: --afflict=blind|slowmo keeps doing that to the player


func _ready() -> void:
	add_to_group("item_system")
	if not race.split:   # (split screen: one per view, see SplitScreen)
		var fx := ItemFx.new()
		fx.items = self
		add_child(fx)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--giveitem="):
			_give = a.trim_prefix("--giveitem=")
		if a.begins_with("--afflict="):
			_afflict = a.trim_prefix("--afflict=")
	_rng.randomize()
	var t := race.track
	if race.time_trial:
		return   # Time Trial: no item boxes, just driving
	var n := 0
	if t.has_method("item_spots"):   # (a battle arena: boxes on its own spots)
		for p: Vector3 in t.call("item_spots"):
			var b := ItemBox.new()
			b.palette = n
			n += 1
			add_child(b)
			b.global_position = t.to_global(p)
			boxes.append(b)
		return
	for row: Array in t.item_rows():
		var f: float = row[0]
		for lane: float in row[1]:
			var b := ItemBox.new()
			b.palette = n
			n += 1
			add_child(b)
			b.global_position = t.to_global(t.point_at(t.length() * f, lane))
			boxes.append(b)


func _physics_process(delta: float) -> void:
	if race.state == "countdown":
		return
	_show_trails(delta)
	# Tracks with something items can break (the cave's crystal wall).
	if race.track.has_method("item_touch"):
		for c in get_children():
			if (c is Spikeball or c is Homer or c is StarPieces.Shot) and bool(race.track.call("item_touch", (c as Node3D).global_position)) and not c is Homer:
				c.queue_free()   # (it shatters on it; homers fly on)
	var order := race.standings()
	for k in race.karts:
		if k.remote:
			continue   # (online: its own machine picks up and uses its items, and tells us)
		if k.item_roll > 0.0 or k.item2_roll > 0.0:
			k.item_roll = maxf(k.item_roll - delta, 0.0)
			k.item2_roll = maxf(k.item2_roll - delta, 0.0)
			if race.is_local(k):
				_roulette_sound(k, delta)
		# Drive through a box: take an item, if there's room (two at most).
		if k.has_item_room():
			for b in boxes:
				if not b.taken and _flat_dist(b.global_position, k.global_position) < PICKUP_RADIUS:
					b.take()
					Online.send(0, &"box", boxes.find(b))
					Sfx.at(b, "item_box", 3.0 if race.is_local(k) else 0.0)
					var got := ItemInfo.roll(order.find(k), order.size(), _rng, _not_now())
					if k.item == "":
						k.item = got
						k.item_roll = ROULETTE
					else:
						k.item2 = got
						k.item2_roll = ROULETTE
					if _log:
						print("GOT   %6.2f %s %s%s" % [race.race_time, _id(k), got, " (second)" if k.item2 != "" else ""])
					break
		# Use it (on the press, once the roulette has stopped). A Spikeball or
		# Plant Bait is held out behind you instead, until the button's let go.
		var pressed := k.use_item
		if k.item_trail != "" and (k.spin_time > 0.0 or k.rescue_time > 0.0 or k.finished):
			_lose_trail(k)   # (spun out / gone / done: it's knocked away)
		if pressed and not _was_pressed.get(k, false) and k.item_trail == "" and k.item != "" and k.item_roll <= 0.0 and k.spin_time <= 0.0 and k.hold_time <= 0.0 and k.item_active == "":
			var id := k.item
			# The reserve moves up (its roulette, if still spinning, carries on).
			k.item = k.item2
			k.item_roll = k.item2_roll
			k.item2 = ""
			k.item2_roll = 0.0
			if id in TRAILABLE:
				k.item_trail = id
				Sfx.at(k, "item_box", -4.0 if race.is_local(k) else -8.0, 0.8, true)
				if _log:
					print("TRAIL %6.2f %s %s" % [race.race_time, _id(k), id])
			else:
				_fire(k, id)
		elif not pressed and k.item_trail != "" and not (_test_trail and k == race.player):
			var id := k.item_trail
			k.item_trail = ""
			_fire(k, id)
		_was_pressed[k] = pressed
	# Debug (--giveitem=<id>): keep handing the player that item, for testing.
	if _give != "" and race.player.item == "" and race.player.item_roll <= 0.0:
		_give_t -= delta
		if _give_t <= 0.0:
			_give_t = 2.5
			race.player.item = _give.get_slice(",", 0)
			race.player.item_roll = ROULETTE
	# (and a second: --giveitem=<first>,<second>)
	if _give.contains(",") and race.player.item != "" and race.player.item_roll <= 0.0 and race.player.item2 == "":
		race.player.item2 = _give.get_slice(",", 1)
		race.player.item2_roll = ROULETTE
	# (--testtrail: the player always has a Spikeball held out behind)
	if _test_trail and race.player.item_trail == "" and race.player.spin_time <= 0.0:
		race.player.item_trail = "spikeball"
	if _test_warn and race.race_time > 4.0:
		_warn_t -= delta
		if _warn_t <= 0.0:
			_warn_t = 6.0
			var pl := PaperPlane.new()
			pl.system = self
			pl.owner_kart = kart_behind(race.player) if kart_behind(race.player) else race.player
			pl.target = race.player
			pl.speed = PLANE_SPEED
			pl.height = 1.4
			add_child(pl)
			pl.launch(race.player, -60.0)
	if _afflict == "blind" and race.player.blind_time <= 0.0:
		race.player.blind_time = SONAR_TIME
	elif _afflict == "slowmo" and race.player.slowmo_time <= 0.0:
		race.player.slowmo_time = SLOWMO_TIME
	# Chip trails drop one chip at a time behind the kart.
	for k: Kart in _chip_trails.keys():
		var tr: Array = _chip_trails[k]
		tr[1] -= delta
		if tr[1] <= 0.0:
			tr[1] = CHIP_GAP
			tr[0] -= 1
			var c := Chip.new()
			c.system = self
			c.owner_kart = k
			add_child(c)
			var side := _flat_forward(k).cross(Vector3.UP)
			c.global_position = ground_below(k.global_position - _flat_forward(k) * 1.8 + side * _rng.randf_range(-0.7, 0.7)) + Vector3.UP * 0.06
			if tr[0] <= 0:
				_chip_trails.erase(k)


## Use an item for real (and tell the other machines).
func _fire(k: Kart, id: String) -> void:
	var extra := {"win": _rng.randf() < COIN_WIN}   # (Double or Nothing: decided here, the same everywhere)
	if (k.aim_back or _all_back) and id in THROW_BACK:
		extra["back"] = true
		if _log:
			print("THROWBACK %6.2f %s %s" % [race.race_time, _id(k), id])
	# Who it's going for / how far it goes: also worked out here, once.
	match id:
		"grappling_hook":
			var to := kart_ahead(k)
			if to and (to.carried or to.rescue_time > 0.0 or to.global_position.distance_to(k.global_position) > GrappleHook.REACH):
				to = null
			extra["to"] = race.karts.find(to)
		"chain_lightning":
			extra["to"] = ChainLightning.pick(self, k).map(func(o: Kart) -> int: return race.karts.find(o))
		"leap_star":
			if not race.battle:
				extra.merge(LeapRide.plan(self, k))
	_use(k, id, extra)
	Online.send(0, &"use", [race.karts.find(k), id, extra])


## Star Pieces: throw the next of the handful (and tell the other machines).
func throw_star(k: Kart) -> void:
	var extra := {"back": k.aim_back or _all_back}
	_use(k, "star_shot", extra)
	Online.send(0, &"use", [race.karts.find(k), "star_shot", extra])


func stars_of(k: Kart) -> StarPieces:
	for c in get_children():
		if c is StarPieces and (c as StarPieces).kart == k and not c.is_queued_for_deletion():
			return c
	return null


## A held-out item knocked away (spun out, fell off...): it's just gone.
func _lose_trail(k: Kart) -> void:
	k.item_trail = ""
	var at := (_trails[k] as Node3D).global_position if _trails.has(k) else k.global_position
	_poof(at)


## Something coming at `k` from `from`: if it's from behind and `k` is
## holding an item out back, the two knock each other out. True: blocked.
func guard(k: Kart, from: Vector3) -> bool:
	if k.item_trail == "":
		return false
	var to := from - k.global_position
	to.y = 0.0
	if to.length() > 0.01 and to.normalized().dot(_flat_forward(k)) > 0.3:
		return false   # (from the front: it's not in the way)
	if _log:
		print("GUARD %6.2f %s %s" % [race.race_time, _id(k), k.item_trail])
	if not k.remote:
		k.item_trail = ""   # (a remote kart's own machine clears it)
	var at := (_trails[k] as Node3D).global_position if _trails.has(k) else from
	_poof(at)
	Sfx.at(k, "bubble_pop", 0.0, 0.8, true)
	return true


func _poof(at: Vector3) -> void:
	var f := Flash.new()
	add_child(f)
	f.global_position = at
	f.scale = Vector3.ONE * 0.45


## Held-out items: a model behind each kart that has one.
var _trails := {}
func _show_trails(delta: float) -> void:
	for k in race.karts:
		var want := k.item_trail
		var have: Node3D = _trails.get(k)
		if have and (want == "" or str(have.get_meta("id")) != want or not is_instance_valid(have)):
			if is_instance_valid(have):
				have.queue_free()
			_trails.erase(k)
			have = null
		if want != "" and have == null and k.visual:
			have = ItemModels.spikeball() if want == "spikeball" else ItemModels.lure()
			have.set_meta("id", want)
			k.visual.add_child(have)
			# Small and tucked in close (the chase camera sits just behind).
			have.position = Vector3(0, 0.32 if want == "spikeball" else 0.08, 1.45)   # (the kart faces -z)
			have.scale = Vector3.ONE * (0.5 if want == "spikeball" else 0.75)
			_trails[k] = have
		if have:
			have.rotate_y(delta * 3.0)


## What's coming for `k`: [item id, metres away] of the nearest thing
## homing on it or rolling its way, or [] if nothing. (Incoming warning.)
func incoming(k: Kart) -> Array:
	var best := []
	var bd := INF
	for c in get_children():
		var id := ""
		var d := INF
		if c is Homer and (c as Homer).target == k:
			id = "homing_bomb" if c is HomingBomb else ("paper_plane" if c is PaperPlane else "sprout_swarm")
			if c is Sprout and float(c.get("_cling")) >= 0.0:
				continue   # (already clinging on)
			d = (c as Node3D).global_position.distance_to(k.global_position)
			if d > WARN_HOMER:
				continue   # (a long way off yet)
		elif c is Spikeball:
			var s := c as Spikeball
			if s.owner_kart == k and s.bounces == 0:
				continue
			var to := k.global_position - s.global_position
			d = to.length()
			var v := Vector3(s.velocity.x, 0.0, s.velocity.z)
			if d > WARN_SPIKE or v.length() < 1.0 or absf(to.y) > 4.0:
				continue
			var flat := Vector3(to.x, 0.0, to.z)
			var along := flat.dot(v.normalized())
			if along <= 0.0 or (flat - v.normalized() * along).length() > 4.0:
				continue   # (not coming this way)
			id = "spikeball"
		if id != "" and d < bd:
			bd = d
			best = [id, d]
	return best


## Your item roulette: ticks while it spins, a ding when it lands.
func _roulette_sound(k: Kart, delta: float) -> void:
	var tick := float(_tick.get(k, 0.0)) - delta
	_tick[k] = tick
	if k.item_roll <= 0.0 and k.item2_roll <= 0.0:
		Sfx.ui("roulette_done")
		_tick[k] = 0.0
	elif tick <= 0.0:
		_tick[k] = 0.085
		Sfx.ui("roulette")


func _use(k: Kart, id: String, extra := {}) -> void:
	Sfx.at(k, "item_" + id, 3.0 if race.is_local(k) else 0.0, 1.0, true)
	var back: bool = extra.get("back", false)   # (thrown backwards: see THROW_BACK)
	match id:
		"spikeball":
			var s := Spikeball.new()
			s.system = self
			s.owner_kart = k
			add_child(s)
			var fwd := _flat_forward(k) * (-1.0 if back else 1.0)
			s.global_position = k.global_position + fwd * (2.6 if back else 2.2) + Vector3.UP * 0.6
			s.velocity = fwd * SPIKE_SPEED
		"shockwave":
			_shockwave(k)
		"emergency_beverage":
			k.give_boost(BEVERAGE_BOOST)
			if k.driver:
				k.driver.express("happy", 1.5)
		"aero_bubble":
			if _bubbles.has(k):
				(_bubbles[k] as AeroBubble).life = BUBBLE_TIME   # topped up
			else:
				var b := AeroBubble.new()
				b.kart = k
				b.system = self
				add_child(b)
				_bubbles[k] = b
		"bag_of_chips":
			_chip_trails[k] = [CHIPS, 0.0]
		"plant_bait":
			var p := PlantBait.new()
			p.system = self
			p.owner_kart = k
			add_child(p)
			p.global_position = ground_below(k.global_position - _flat_forward(k) * 2.4) + Vector3.UP * 0.02
		"paper_plane":
			var pl := PaperPlane.new()
			pl.system = self
			pl.owner_kart = k
			pl.target = kart_behind(k) if back else kart_ahead(k)
			pl.speed = PLANE_SPEED
			pl.height = 1.4
			pl.dir = -1.0 if back else 1.0
			add_child(pl)
			pl.launch(k, -2.5 if back else 2.5)
		"homing_bomb":
			var hb := HomingBomb.new()
			hb.system = self
			hb.owner_kart = k
			hb.target = leader(k)
			hb.speed = BOMB_SPEED
			hb.height = BOMB_HEIGHT
			hb.life = 20.0
			add_child(hb)
			hb.launch(k, 0.0)
		"sprout_swarm":
			var tgt := kart_behind(k) if back else kart_ahead(k)
			for i in SPROUTS:
				var sp := Sprout.new()
				sp.system = self
				sp.owner_kart = k
				sp.target = tgt
				sp.slot = i
				sp.speed = SPROUT_SPEED * (1.0 - 0.06 * i)
				sp.height = 0.0
				sp.dir = -1.0 if back else 1.0
				add_child(sp)
				sp.launch(k, -2.6 if back else 2.0)
				sp.lane += (i - 1) * 1.4
		"captains_whistle":
			var w := Whistle.new()
			w.system = self
			w.kart = k
			add_child(w)
		"slow_mo":
			_slowmo_at = race.race_time
			for o in race.karts:
				if o != k and not o.finished and strike(o, k, false):
					o.slowmo_time = SLOWMO_TIME
					if _log:
						print("SLOWMO %6.2f %s" % [race.race_time, _id(o)])
					if not race.is_local(o):   # a player gets the replay look on screen instead
						var sw := Stopwatch.new()
						sw.kart = o
						add_child(sw)
		"beat_boost":
			var bb := BeatBoost.new()
			bb.system = self
			bb.kart = k
			add_child(bb)
		"sonar_pulse":
			_sonar(k)
		"double_or_nothing":
			var c := Coin.new()
			c.system = self
			c.kart = k
			c.win = bool(extra.get("win", _rng.randf() < COIN_WIN))
			add_child(c)
		"grappling_hook":
			var gh := GrappleHook.new()
			gh.system = self
			gh.kart = k
			gh.target = _kart_at(int(extra.get("to", -1)))
			add_child(gh)
		"chain_lightning":
			var cl := ChainLightning.new()
			cl.system = self
			cl.kart = k
			for i: int in extra.get("to", []):
				if _kart_at(i):
					cl.victims.append(_kart_at(i))
			add_child(cl)
		"star_pieces":
			var sp := StarPieces.new()
			sp.system = self
			sp.kart = k
			add_child(sp)
		"star_shot":   # (one thrown: see throw_star)
			var shot := StarPieces.Shot.new()
			shot.system = self
			shot.owner_kart = k
			var hand := stars_of(k)
			if hand:
				hand.took_one()
				shot.hits = hand.hits
			add_child(shot)
			var way := _flat_forward(k) * (-1.0 if back else 1.0)
			shot.global_position = k.global_position + way * (2.2 if back else 1.8) + Vector3.UP * 0.7
			# (a star thrown ahead from a fast kart still has to leave it behind)
			shot.velocity = way * (StarPieces.SPEED if not back else StarPieces.SPEED * 0.7)
			return
		"leap_star":
			if race.battle:   # (no road to fly along: never from a box there, just a big bounce)
				k.launch(16.0, 1.6)
			else:
				var lr := LeapRide.new()
				lr.system = self
				lr.kart = k
				lr.dist = float(extra.get("dist", LeapRide.NEAREST))
				lr.high = float(extra.get("high", LeapRide.HEIGHT))
				add_child(lr)
	item_used.emit(k, id)
	if _log:
		print("ITEM %6.2f %-12s %s" % [race.race_time, _id(k), id])


## The kart with index `i` (null for -1, or nobody).
func _kart_at(i: int) -> Kart:
	return race.karts[i] if i >= 0 and i < race.karts.size() else null


static func _id(k: Kart) -> String:
	return (k.get_meta("def") as CharacterDef).id if k.has_meta("def") else str(k.name)


## Something bad is about to happen to `k`. Returns false if an Aero Bubble
## took the hit instead (the bubble pops).
## Online, karts driven on another machine never take hits here: the same
## item is running over there too, and lands on that screen.
## `by`: whose item it is (Battle teams: teammates' items don't hurt).
func strike(k: Kart, by: Kart = null, harm := true) -> bool:
	if k.remote or k.rescue_time > 0.0 or k.carried:   # (being rescued, or up on a Leap Star: not there to hit)
		return false
	if by != null and by != k and race.same_team(by, k):
		return false
	if _bubbles.has(k):
		_pop_bubble(k)
		Online.send(0, &"pop", race.karts.find(k))
		if _log:
			print("BLOCK %6.2f %s" % [race.race_time, _id(k)])
		return false
	if race.rules and not race.rules.hit(k, by, harm):   # (Battle: knocked out already, just respawned...)
		return false
	return true


func _pop_bubble(k: Kart) -> void:
	if not _bubbles.has(k):
		return
	var b: AeroBubble = _bubbles[k]
	_bubbles.erase(k)
	b.pop()
	Sfx.at(k, "bubble_pop", 0.0, 1.0, true)


# --- Online: what other machines' karts did with items -------------------------------

func net_box(i: int) -> void:
	if i >= 0 and i < boxes.size() and not boxes[i].taken:
		boxes[i].take()
		Sfx.at(boxes[i], "item_box")


func net_use(data: Array) -> void:
	var i: int = data[0]
	if i < 0 or i >= race.karts.size() or not race.karts[i].remote:
		return
	_use(race.karts[i], str(data[1]), data[2])


func net_pop(i: int) -> void:
	if i >= 0 and i < race.karts.size():
		_pop_bubble(race.karts[i])


## Your item got someone: you get to crow about it.
func _gloat(by: Kart, victim: Kart) -> void:
	if by and by != victim and by.voice:
		by.voice.say("attack")
		if by.driver:
			by.driver.gloat()


func _bubble_gone(k: Kart) -> void:
	_bubbles.erase(k)


func has_bubble(k: Kart) -> bool:
	return _bubbles.has(k)


func _shockwave(user: Kart) -> void:
	_blast(user.global_position, SHOCK_RADIUS)
	for k in race.karts:
		if k == user:
			continue
		var away := k.global_position - user.global_position
		away.y = 0.0
		var d := away.length()
		if d < SHOCK_RADIUS and strike(k, user):
			var strength := 1.0 - d / SHOCK_RADIUS * 0.5
			k.push += away.normalized() * SHOCK_PUSH * strength * k.knock
			k.speed *= 1.0 - SHOCK_SLOW * strength
			if k.driver:
				k.driver.express("shocked", 1.2)
	var ring := ShockRing.new()
	ring.radius = SHOCK_RADIUS
	add_child(ring)
	ring.global_position = user.global_position + Vector3.UP * 0.4


## Distance along the track's centre line of the point nearest `p`.
func track_offset(p: Vector3) -> float:
	return race.track.nearest_offset(race.track.to_local(p))


## How far right of the centre line `p` is, at track offset `off`.
func lane_of(p: Vector3, off: float) -> float:
	var t := race.track
	var c := t.point_at(off)
	return (t.to_local(p) - c).dot(t.point_at(off, 1.0) - c)


## World position at track offset `off`, `lane` metres right of centre.
func track_point(off: float, lane: float) -> Vector3:
	return race.track.to_global(race.track.point_at(off, lane))


## The kart one place ahead of `k` that's still racing (null if `k` leads).
## The kart one place behind still racing (null if none): for items thrown back.
func kart_behind(k: Kart) -> Kart:
	if race.battle:
		return _nearest_rival(k, false, true)
	var order := race.standings()
	var i := order.find(k) + 1
	while i > 0 and i < order.size():
		if not order[i].finished:
			return order[i]
		i += 1
	return null


func kart_ahead(k: Kart) -> Kart:
	if race.battle:
		return _nearest_rival(k, true)
	var order := race.standings()
	var i := order.find(k) - 1
	while i >= 0:
		if not order[i].finished:
			return order[i]
		i -= 1
	return null


## Items not to hand out right now: Slow-Mo while someone's holding one or
## just after one; a Leap Star in a Battle (there's no road to fly along).
func _not_now() -> Array:
	var out := ["leap_star"] if race.battle else []
	if race.race_time - _slowmo_at < SLOWMO_GAP or race.karts.any(func(k: Kart) -> bool: return k.item == "slow_mo" or k.item2 == "slow_mo"):
		out.append("slow_mo")
	return out


## The leading kart still racing; if that's `k`, the one behind it.
func leader(k: Kart) -> Kart:
	if race.battle:
		# The nearest kart of the best team that isn't yours.
		var order := race.standings()
		for o in order:
			if not race.same_team(o, k):
				var best: Kart = null
				for c in order:
					if race.same_team(c, o) and (best == null or c.global_position.distance_to(k.global_position) < best.global_position.distance_to(k.global_position)):
						best = c
				return best
		return null
	for o in race.standings():
		if not o.finished and o != k:
			return o
	return null


## Battle: the nearest rival (not a teammate); `in_front` prefers one in
## front of `k` (any rival if nobody is).
func _nearest_rival(k: Kart, in_front: bool, behind := false) -> Kart:
	var fwd := _flat_forward(k) * (-1.0 if behind else 1.0)
	in_front = in_front or behind   # ("in front" of the way it's thrown)
	var best: Kart = null
	var best_front: Kart = null
	var bd := INF
	var bfd := INF
	for o in race.karts:
		if o == k or race.same_team(o, k):
			continue
		var to := o.global_position - k.global_position
		to.y = 0.0
		var d := to.length()
		if d < bd:
			bd = d
			best = o
		if in_front and d > 0.1 and to.normalized().dot(fwd) > 0.5 and d < bfd:
			bfd = d
			best_front = o
	return best_front if best_front != null else best


## The Homing Bomb goes off: spins out and shoves everyone in reach.
func _explode(bomb: Node3D) -> void:
	var at := bomb.global_position
	_blast(at, BOMB_RADIUS)
	Sfx.at(bomb, "explosion")
	for k in race.karts:
		var away := k.global_position - at
		away.y = 0.0
		if away.length() < BOMB_RADIUS and strike(k, bomb.get("owner_kart") as Kart):
			k.spin_out(BOMB_SPIN)
			_gloat(bomb.get("owner_kart") as Kart, k)
			k.push += away.normalized() * BOMB_PUSH * k.knock
			if k.driver:
				k.driver.express("dizzy", BOMB_SPIN + 0.5)
			if _log:
				print("BOOM %6.2f %s" % [race.race_time, _id(k)])
	var ring := ShockRing.new()
	ring.radius = BOMB_RADIUS
	ring.color = Color(1.0, 0.55, 0.1, 0.95)
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.3
	var flash := Flash.new()
	add_child(flash)
	flash.global_position = at + Vector3.UP * 0.8


## Sonar Pulse: a ping races up the track; everyone ahead (within reach) is
## blinded for a while.
func _sonar(user: Kart) -> void:
	var mine: float = race.info[user].progress
	for k in race.karts:
		if k == user or k.finished:
			continue
		var ahead: float = race.info[k].progress - mine
		if race.battle:   # (no "ahead" in an arena: every rival within reach)
			ahead = 1.0 if user.global_position.distance_to(k.global_position) < BATTLE_SONAR_REACH else -1.0
		if ahead > 0.0 and ahead < SONAR_REACH and strike(k, user, false):
			k.blind_time = SONAR_TIME
			Sfx.at(k, "blind", 0.0, 1.0, true)
			if k.driver:
				k.driver.express("shocked", 1.0)
			var ring := ShockRing.new()
			ring.radius = 5.0
			ring.color = Color(0.35, 0.95, 1.0, 0.9)
			add_child(ring)
			ring.global_position = k.global_position + Vector3.UP * 0.5
			if _log:
				print("BLIND %6.2f %s" % [race.race_time, _id(k)])
	var ping := ShockRing.new()
	ping.radius = 16.0
	ping.color = Color(0.35, 0.95, 1.0, 0.9)
	add_child(ping)
	ping.global_position = user.global_position + Vector3.UP * 0.5


## Captain's Whistle let go: pull every rival inside `radius` toward `user`.
func _whistle_pull(user: Kart, radius: float) -> void:
	for k in race.karts:
		if k == user:
			continue
		var to := user.global_position - k.global_position
		to.y = 0.0
		var d := to.length()
		if d < radius and d > 0.5 and strike(k, user, false):
			k.push += to.normalized() * WHISTLE_PULL * clampf(d / 6.0, 0.5, 1.2)
			k.speed *= WHISTLE_SLOW
			if k.driver:
				k.driver.express("shocked", 1.0)
			if _log:
				print("PULL %6.2f %s" % [race.race_time, _id(k)])


## A kart is hit by something that spins it out (`by`: whose item it was).
func hit(k: Kart, seconds: float, by: Kart = null) -> void:
	if not strike(k, by):
		return
	k.spin_out(seconds)
	Sfx.at(k, "hit", 0.0, 1.0, true)
	_gloat(by, k)
	if _log:
		print("HIT  %6.2f %s by %s" % [race.race_time, _id(k), _id(by) if by else "-"])
	if k.driver:
		k.driver.express("dizzy", seconds + 0.5)


## The nearest box still out, ahead of `k` within `reach` metres (for CPUs).
func box_ahead(k: Kart, reach: float) -> ItemBox:
	var fwd := _flat_forward(k)
	var best: ItemBox = null
	var bd := reach
	for b in boxes:
		if b.taken:
			continue
		var to := b.global_position - k.global_position
		to.y = 0.0
		var along := to.dot(fwd)
		if along < 3.0 or along > reach:
			continue
		if absf(to.dot(fwd.cross(Vector3.UP))) > along * 0.6:
			continue  # too far off to the side to swing for
		if along < bd:
			bd = along
			best = b
	return best


## Turns `n` about the vertical so its -Z (front) faces the camera.
static func face_camera(n: Node3D) -> void:
	var cam := SplitScreen.camera_for(n)
	if cam == null:
		return
	var d := cam.global_position - n.global_position
	if Vector2(d.x, d.z).length() > 0.01:
		n.global_rotation.y = atan2(-d.x, -d.z)


static func _flat_forward(k: Kart) -> Vector3:
	var f := -k.global_basis.z
	f.y = 0.0
	return f.normalized()


## Flat distance between two points, for "did it touch" checks; INF when
## they're on different levels (more than LEVEL_GAP apart in height: a kart
## under the bed doesn't run over a chip lying on top of it).
static func _flat_dist(a: Vector3, b: Vector3) -> float:
	if absf(a.y - b.y) > LEVEL_GAP:
		return INF
	return Vector2(a.x - b.x, a.z - b.z).length()


## Where something dropped at `p` comes to rest: the first solid surface
## below it (a kart dropping things in mid-air, or over an edge). Karts
## don't count.
func ground_below(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 60.0)
	var ex: Array[RID] = []
	for k in race.karts:
		ex.append(k.get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p


# --- Spikeball ---------------------------------------------------------------------

## Bingit's spikeball: rolls along at full speed, ricochets off the boards,
## and spins out the first kart it touches. Can't hit whoever threw it until
## it has bounced (or after a moment).
class Spikeball extends Node3D:
	var system: ItemSystem
	var owner_kart: Kart
	var velocity := Vector3.ZERO
	var bounces := 0
	var _age := 0.0
	var _model: Node3D
	var _fall := 0.0   # downward speed while airborne (m/s)

	func _ready() -> void:
		_model = ItemModels.spikeball()
		_model.scale = Vector3.ONE * 1.25
		add_child(_model)

	func _physics_process(delta: float) -> void:
		_age += delta
		# Roll the way it's going.
		var axis := velocity.cross(Vector3.DOWN)
		if axis.length() > 0.01:
			_model.global_rotate(axis.normalized(), -velocity.length() * delta / 0.6)
		var step := velocity * delta
		# Bounce off walls (anything solid that isn't a kart).
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.5)
		var ex: Array[RID] = []
		for k in system.race.karts:
			ex.append(k.get_rid())
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.6:
			var n: Vector3 = hit.normal
			n.y = 0.0
			velocity = velocity.bounce(n.normalized())
			bounces += 1
			if bounces > SPIKE_BOUNCES:
				queue_free()
				return
		else:
			global_position += step
		# Stay on the ground: follow it up and down slopes, and fall (with
		# gravity) when it rolls off an edge or over a jump.
		var down := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 2.0)
		down.exclude = ex
		var g := space.intersect_ray(down)
		var floor_y: float = (g.position as Vector3).y + 0.6 if not g.is_empty() and (g.normal as Vector3).y >= 0.6 else -INF
		if floor_y > global_position.y - 0.3 and _fall <= 0.0 or floor_y >= global_position.y:
			global_position.y = floor_y
			_fall = 0.0
		else:
			_fall += 34.0 * delta
			global_position.y = maxf(global_position.y - _fall * delta, floor_y)
			if global_position.y == floor_y:
				_fall = 0.0
			if global_position.y < Kart.kill_y:
				queue_free()
				return
		for k in system.race.karts:
			if k == owner_kart and bounces == 0 and _age < 1.0:
				continue
			if k.spin_time > 0.0:
				continue
			if ItemSystem._flat_dist(k.global_position, global_position) < 1.5:
				if not system.guard(k, global_position - velocity * 0.05):
					system.hit(k, SPIKE_SPIN, owner_kart)
				queue_free()
				return
		if _age > 10.0:
			queue_free()


# --- Shockwave ring ----------------------------------------------------------------

## The expanding ring a Shockwave leaves (just for show).
class ShockRing extends Node3D:
	var radius := 10.0
	var color := Color(0.15, 0.5, 1.0, 0.95)
	var _t := 0.0
	var _mesh: MeshInstance3D
	var _mat: StandardMaterial3D

	func _ready() -> void:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72
		torus.outer_radius = 1.0
		torus.rings = 48
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = color
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh = MeshInstance3D.new()
		_mesh.mesh = torus
		_mesh.material_override = _mat
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)

	func _process(delta: float) -> void:
		_t += delta / 0.6
		var r := lerpf(0.5, radius, ease(_t, 0.4))
		_mesh.scale = Vector3(r, 2.5, r)
		_mat.albedo_color.a = color.a * (1.0 - _t * _t)
		if _t >= 1.0:
			queue_free()


# --- Aero Bubble (Project Echo) ---------------------------------------------------

## A glossy Frutiger Aero glass bubble round the kart. Soaks up one hit, then
## pops. Wears off on its own after a while (blinks first).
class AeroBubble extends Node3D:
	const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform vec4 tint : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform float fade = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float shine = smoothstep(0.88, 0.96, dot(NORMAL, normalize(vec3(-0.35, 0.6, 0.72))));
	float glow = smoothstep(0.55, 1.0, dot(NORMAL, normalize(vec3(0.2, -0.75, 0.6))));
	vec3 edge = mix(tint.rgb, vec3(0.6, 0.95, 1.0), rim * 0.4);
	ALBEDO = mix(mix(edge, vec3(0.55, 1.0, 0.8), glow * 0.5), vec3(1.0), shine);
	ALPHA = clamp(0.12 + rim * 0.85 + shine * 0.9 + glow * 0.18, 0.0, 1.0) * fade;
}
"""
	var kart: Kart
	var system: ItemSystem
	var life := BUBBLE_TIME
	var _mat: ShaderMaterial
	var _mesh: MeshInstance3D
	var _t := 0.0
	var _popping := false

	func _ready() -> void:
		var s := SphereMesh.new()
		s.radius = 1.9
		s.height = 3.4
		s.radial_segments = 32
		s.rings = 16
		_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SHADER
		_mat.shader = sh
		_mesh = MeshInstance3D.new()
		_mesh.mesh = s
		_mesh.material_override = _mat
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)
		scale = Vector3.ONE * 0.2
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		_t += delta
		if not is_instance_valid(kart):
			queue_free()
			return
		global_position = kart.global_position + Vector3.UP * 0.9
		if _popping:
			return
		# A gentle wobble, like a real bubble.
		_mesh.scale = Vector3(1.0 + sin(_t * 5.0) * 0.025, 1.0 + sin(_t * 5.0 + 1.6) * 0.025, 1.0 + sin(_t * 4.3) * 0.02)
		life -= delta
		var blink := life < 2.0 and fmod(_t, 0.25) < 0.12
		_mat.set_shader_parameter("fade", 0.25 if blink else 1.0)
		if life <= 0.0:
			system._bubble_gone(kart)
			pop()

	func pop() -> void:
		if _popping:
			return
		_popping = true
		var tw := create_tween().set_parallel()
		tw.tween_property(_mesh, "scale", Vector3.ONE * 1.35, 0.14)
		tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.14)
		tw.chain().tween_callback(queue_free)


# --- Bag of Chips (Share Simulator) -----------------------------------------------

## One chip from the trail, lying on the ice.
## Drive over it and you skid. Crunches (gone) when it gets you.
class Chip extends Node3D:
	var system: ItemSystem
	var owner_kart: Kart
	var _age := 0.0

	func _ready() -> void:
		var c := ItemModels.chip()
		c.rotation.y = randf() * TAU
		c.scale = Vector3.ONE * 1.3
		add_child(c)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age > 15.0:
			queue_free()
			return
		for k in system.race.karts:
			if k == owner_kart and _age < 1.0:
				continue
			if k.skid_time > 0.0 or k.spin_time > 0.0:
				continue
			if ItemSystem._flat_dist(k.global_position, global_position) < 1.2:
				if system.strike(k, owner_kart):
					k.skid(CHIP_SKID)
					Sfx.at(k, "chips_slip", 0.0, 1.0, true)
					k.speed *= 0.85
					if k.driver:
						k.driver.express("shocked", 0.6)
					if system._log:
						print("SKID %6.2f %s" % [system.race.race_time, ItemSystem._id(k)])
				queue_free()
				return


# --- Plant Bait (Project Seedling) ------------------------------------------------

## it gets chomped by a snapping plant that bursts up out of the ice, and
## is held for a moment.
## pose: open, then shut) and held for a moment.
class PlantBait extends Node3D:
	var system: ItemSystem
	var owner_kart: Kart
	var _age := 0.0
	var _lure: Node3D
	var _snapper: Node3D
	var _upper: Node3D
	var _victim: Kart
	var _chomp_t := 0.0
	var _shut := false

	func _ready() -> void:
		_lure = ItemModels.lure()
		add_child(_lure)
		_lure.scale = Vector3.ONE * 0.1
		create_tween().tween_property(_lure, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _victim:
			_chomp(delta)
			return
		# The lure bobs and turns, catching the eye.
		var drop: Node3D = _lure.get_node("drop")
		drop.position.y = 0.72 + sin(_age * 3.0) * 0.05
		drop.rotation.y = _age * 1.5
		if _age > 25.0:
			queue_free()
			return
		if _age < 0.5:
			return
		for k in system.race.karts:
			if k == owner_kart and _age < 1.5:
				continue
			if ItemSystem._flat_dist(k.global_position, global_position) < 1.6:
				if system.strike(k, owner_kart):
					_victim = k
					k.hold(BAIT_HOLD)
					Sfx.at(k, "chomp", 0.0, 1.0, true)
					if k.driver:
						k.driver.express("shocked", BAIT_HOLD)
					if system._log:
						print("CHOMP %6.2f %s" % [system.race.race_time, ItemSystem._id(k)])
					# The snapper bursts up out of the ice round the kart, mouth wide...
					_lure.queue_free()
					global_position = k.global_position
					_snapper = ItemModels.snapper()
					_snapper.scale = Vector3(1.7, 0.05, 1.7)
					add_child(_snapper)
					_snapper.position.y = -0.4
					ItemSystem.face_camera(_snapper)
					_upper = _snapper.find_child("upper", true, false)
					_upper.rotation.x = 1.1   # wide open
					var tw := create_tween()
					tw.tween_property(_snapper, "scale", Vector3.ONE * 1.7, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				else:
					queue_free()
				return

	func _chomp(delta: float) -> void:
		_chomp_t += delta
		if _chomp_t > 0.18 and not _shut:
			_shut = true   # ...CHOMP.
			var tw := create_tween()
			tw.tween_property(_upper, "rotation:x", 0.0, 0.07).set_ease(Tween.EASE_IN)
			tw.tween_property(_snapper, "scale", Vector3(1.9, 1.5, 1.9), 0.06)
			tw.tween_property(_snapper, "scale", Vector3.ONE * 1.7, 0.1)
		# Chewing while it holds them, then it sinks back into the ice.
		if _shut:
			_upper.rotation.x = absf(sin(_chomp_t * 9.0)) * 0.15
			_snapper.rotation.z = sin(_chomp_t * 16.0) * 0.05
		if _chomp_t > BAIT_HOLD:
			var tw := create_tween()
			tw.tween_property(_snapper, "position:y", -3.0, 0.3).set_ease(Tween.EASE_IN)
			tw.tween_callback(queue_free)
			set_physics_process(false)


# --- Double or Nothing (Tingot Clicker) ------------------------------------------

## Tingot's coin, flipping over your head. Caught, it's
## a huge boost; fumbled, it bounces away and you spin out.
class Coin extends Node3D:
	var system: ItemSystem
	var kart: Kart
	var win := true
	var _t := 0.0
	var _done := false
	var _model: Node3D
	var _fall_v := Vector3.ZERO

	func _ready() -> void:
		_model = ItemModels.coin()
		_model.scale = Vector3.ONE * 0.75
		add_child(_model)

	func _process(delta: float) -> void:
		_t += delta
		if not is_instance_valid(kart):
			queue_free()
			return
		if _done and not win:
			# Dropped: it bounces off the kart and rolls away on the ice.
			_fall_v.y -= 20.0 * delta
			global_position += _fall_v * delta
			_model.rotation.z += delta * 9.0
			return
		# Tossed up, flipping end over end, and caught.
		var h := 1.9 + sin(clampf(_t / 0.8, 0.0, 1.0) * PI) * 0.7
		global_position = kart.global_position + Vector3.UP * h
		ItemSystem.face_camera(self)
		if _t < 0.8:
			_model.rotation.x = _t * 28.0
			return
		if not _done:
			_done = true
			_model.rotation = Vector3.ZERO
			Sfx.at(kart, "coin_win" if win else "coin_lose", 0.0, 1.0, true)
			if win:
				kart.give_boost(COIN_BOOST)
				if kart.driver:
					kart.driver.express("happy", 2.0)
				var tw := create_tween()
				tw.tween_property(_model, "scale", Vector3.ONE * 1.3, 0.15).set_trans(Tween.TRANS_BACK)
				tw.parallel().tween_property(_model, "rotation:y", TAU, 0.4)
				tw.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.2)
				tw.tween_callback(queue_free)
			else:
				kart.spin_out(COIN_SPIN)
				if kart.driver:
					kart.driver.express("dizzy", COIN_SPIN + 0.5)
				_fall_v = Vector3(randf_range(-3, 3), 4.0, randf_range(-3, 3))
				var tw := create_tween()
				tw.tween_interval(0.7)
				tw.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.25)
				tw.tween_callback(queue_free)
			if system._log:
				print("COIN %6.2f %s %s" % [system.race.race_time, ItemSystem._id(kart), "WIN" if win else "LOSE"])


# --- Homing (shared by Paper Plane, Homing Bomb, Sprout Swarm) -----------------------

## Something that chases a kart by following the track (so it goes round
## corners instead of into walls), drifting across to the target's lane, and
## only heads straight for it once it's close.
class Homer extends Node3D:
	const DIRECT_AT := 7.0
	var system: ItemSystem
	var owner_kart: Kart
	var target: Kart
	var off := 0.0
	var lane := 0.0
	var speed := 36.0
	var height := 1.2
	var life := 12.0
	var direct := false
	## 1 runs up the track, -1 back down it (thrown backwards).
	var dir := 1.0
	var _fwd := Vector3.FORWARD
	## Battle: flying free over the arena (no track), at height _y.
	const FREE_TURN := 2.6
	var _free := false
	var _y := 0.0

	## Start just ahead of (or behind, if `ahead` < 0) the kart `from`.
	func launch(from: Kart, ahead := 2.5) -> void:
		var p := from.global_position
		if system.race.battle:
			# An arena has no track to follow: fly free, from in front of the kart.
			_free = true
			_fwd = ItemSystem._flat_forward(from) * dir
			var side := _fwd.cross(Vector3.UP) * (float(int(get("slot")) - 1) * 1.4 if get("slot") != null else 0.0)
			_y = p.y + height
			global_position = p + _fwd * maxf(absf(ahead), 2.0) + side + Vector3.UP * height
			return
		off = system.track_offset(p)
		lane = clampf(system.lane_of(p, off), -6.0, 6.0)
		off += ahead
		global_position = system.track_point(off, lane) + Vector3.UP * height

	## Moves one step. Returns true when it reaches its target.
	func chase(delta: float) -> bool:
		life -= delta
		if target == null or not is_instance_valid(target) or target.finished:
			target = null
		var before := global_position
		if _free:
			# Battle: steer round toward the target (a turn limit, so it can be
			# dodged), at its flying height; straight on with no target.
			if target:
				var aim := target.global_position + Vector3.UP * minf(height, 0.7)
				var to := aim - global_position
				if to.length() < 1.3:
					return true
				var want := Vector3(to.x, 0.0, to.z).normalized()
				var ang := _fwd.signed_angle_to(want, Vector3.UP)
				_fwd = _fwd.rotated(Vector3.UP, clampf(ang, -FREE_TURN * delta, FREE_TURN * delta))
				if Vector2(to.x, to.z).length() < DIRECT_AT:
					_y = move_toward(_y, aim.y, 4.0 * delta)
			global_position += _fwd * speed * delta
			global_position.y = _y
			return false
		if target and not direct:
			var tp := target.global_position
			var gap := fposmod((system.track_offset(tp) - off) * dir, system.race.track.length())
			var d := ItemSystem._flat_dist(tp, global_position)
			var level := absf(tp.y - global_position.y) < 8.0   # (not a floor above or below)
			if level and (d < DIRECT_AT or (gap > system.race.track.length() * 0.5 and d < 20.0)):
				direct = true
		if direct and target:
			var aim := target.global_position + Vector3.UP * minf(height, 0.7)
			var to := aim - global_position
			if to.length() < 1.3:
				return true
			global_position += to.normalized() * minf(speed * 1.1 * delta, to.length())
		else:
			off += speed * delta * dir
			if target:
				var tl := clampf(system.lane_of(target.global_position, off), -6.0, 6.0)
				lane = move_toward(lane, tl, 9.0 * delta)
			global_position = system.track_point(off, lane) + Vector3.UP * height
		var mv := global_position - before
		if mv.length() > 0.001:
			_fwd = mv.normalized()
		return false


# --- Paper Plane (Project Hop) -----------------------------------------------------

## A folded paper plane, Hop's black-line-and-white-paper look. Flutters up
## the track to the kart one place ahead and spins it out.
class PaperPlane extends Homer:
	var _t := 0.0
	var _body: Node3D

	func _ready() -> void:
		_body = Node3D.new()
		_body.scale = Vector3.ONE * 1.5
		add_child(_body)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Wings tilted up (so the chase camera sees their tops) and a keel.
		var nose := Vector3(0, 0, -0.95)
		var tip_l := Vector3(-0.75, 0.22, 0.55)
		var tip_r := Vector3(0.75, 0.22, 0.55)
		var tail := Vector3(0, 0.0, 0.55)
		var keel := Vector3(0, -0.26, 0.5)
		for tri: Array in [[nose, tip_l, tail], [nose, tail, tip_r], [nose, keel, tail]]:
			st.add_vertex(tri[0]); st.add_vertex(tri[1]); st.add_vertex(tri[2])
		st.generate_normals()
		var paper := StandardMaterial3D.new()
		paper.albedo_color = Color("fbf8ef")
		paper.cull_mode = BaseMaterial3D.CULL_DISABLED
		paper.roughness = 1.0
		paper.emission_enabled = true
		paper.emission = Color("fbf8ef") * 0.35
		var mi := Toon.add(_body, st.commit(), paper)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Hop's black ink lines along every edge and the fold.
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color("161616")
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for e: Array in [[nose, tip_l], [tip_l, tail], [nose, tip_r], [tip_r, tail], [nose, tail], [nose, keel], [keel, tail]]:
			_line(e[0], e[1], ink)

	func _line(a: Vector3, b: Vector3, m: Material) -> void:
		var bx := BoxMesh.new()
		bx.size = Vector3(0.05, 0.05, a.distance_to(b) + 0.04)
		var mi := MeshInstance3D.new()
		mi.mesh = bx
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(mi)
		mi.transform = Transform3D.IDENTITY.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
		mi.position = (a + b) * 0.5

	func _physics_process(delta: float) -> void:
		_t += delta
		if chase(delta):
			if not system.guard(target, global_position - _fwd * 1.0):
				system.hit(target, PLANE_SPIN, owner_kart)
			queue_free()
			return
		if target == null and life < 9.0:
			life = minf(life, 1.0)
		if life <= 0.0:
			queue_free()
			return
		# Face where it's going, with a paper flutter.
		var look := Vector3(_fwd.x, _fwd.y * 0.5, _fwd.z)
		if look.length() > 0.01:
			look_at(global_position + look, Vector3.UP)
		_body.rotation = Vector3(sin(_t * 7.0) * 0.12, 0.0, sin(_t * 5.0) * 0.35)
		_body.position.y = sin(_t * 6.0) * 0.18


# --- Homing Bomb (Bingit Hockey) ---------------------------------------------------

## Bingit's homing bomb: flies high over everything to the
## leader, dives, and blows up, catching anyone near them.
class HomingBomb extends Homer:
	var _model: Node3D
	var _t := 0.0
	var _dive := -1.0
	var _drop_from := Vector3.ZERO

	func _ready() -> void:
		_model = ItemModels.homing_bomb()
		_model.scale = Vector3.ONE * 1.3
		add_child(_model)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _dive >= 0.0:
			_dive += delta / 0.45
			if target and is_instance_valid(target):
				var aim := target.global_position + Vector3.UP * 0.5
				global_position = _drop_from.lerp(aim, ease(minf(_dive, 1.0), 2.0))
			if _dive >= 1.0:
				if system._log:
					print("BOMBDIVE %6.2f on %s, %.1f m off" % [system.race.race_time, target.name if target and is_instance_valid(target) else "?", target.global_position.distance_to(global_position) if target and is_instance_valid(target) else -1.0])
				system._explode(self)
				queue_free()
			return
		chase(delta)
		# Over the target: drop on it. (Judged from the road under the bomb, not
		# its cruising height: _flat_dist ignores anything over LEVEL_GAP up,
		# which left it never diving at all. Just past the target counts too.)
		if target:
			var road := global_position - Vector3.UP * height
			var passed := not _free and fposmod(system.track_offset(target.global_position) - off, system.race.track.length()) > system.race.track.length() * 0.5
			var flat := ItemSystem._flat_dist(target.global_position, road)
			if flat < 9.0 or (passed and flat < 40.0):
				_dive = 0.0
				_drop_from = global_position
		if life <= 0.0 or target == null:
			if system._log:
				print("BOMBMISS %6.2f life %.1f target %s" % [system.race.race_time, life, "gone" if target == null else "%s %.0f m away" % [target.name, target.global_position.distance_to(global_position)]])
			system._explode(self)
			queue_free()
			return
		# Nose along its path, wobbling like it can barely hold its course.
		var look := Vector3(_fwd.x, 0.0, _fwd.z)
		if look.length() > 0.01:
			look_at(global_position + look, Vector3.UP)
		_model.position.y = sin(_t * 9.0) * 0.12
		_model.rotation = Vector3(sin(_t * 5.0) * 0.12, _t * 3.0, sin(_t * 7.0) * 0.1)


# --- Sprout Swarm (Project Seedling) -----------------------------------------------

## Seedling's sprouts, scurrying up the track on little feet. Each
## grabs on to the kart ahead and slows it until it lets go.
class Sprout extends Homer:
	var slot := 0
	var _model: Node3D
	var _body: Node3D
	var _feet: Array[Node3D] = []
	var _t := 0.0
	var _cling := -1.0

	func _ready() -> void:
		_model = ItemModels.sprout()
		add_child(_model)
		_body = _model.get_node("body")
		_feet = [_model.get_node("foot_l"), _model.get_node("foot_r")]

	## Little running steps (feet swap, body bobs).
	func _step(rate: float) -> void:
		for i in 2:
			_feet[i].position.z = -0.03 + sin(_t * rate + PI * i) * 0.1
			_feet[i].position.y = 0.05 + maxf(sin(_t * rate + PI * i), 0.0) * 0.06
		_body.position.y = absf(sin(_t * rate)) * 0.06

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cling >= 0.0:
			_cling += delta
			if not is_instance_valid(target):
				queue_free()
				return
			# Hanging on to the kart's side (or riding on the nose), kicking.
			var fwd := ItemSystem._flat_forward(target)
			var side := fwd.cross(Vector3.UP)
			var spots := [side * 0.8 + Vector3.UP * 0.35, -side * 0.8 + Vector3.UP * 0.35, Vector3.UP * 0.55 + fwd * 1.0]
			global_position = target.global_position + (spots[slot % 3] as Vector3)
			look_at(global_position - (side if slot % 3 == 0 else (-side if slot % 3 == 1 else -fwd)), Vector3.UP)
			_step(22.0)
			_body.rotation.z = sin(_t * 14.0) * 0.25
			if _cling > SPROUT_CLING or target.spin_time > 0.0 or target.hold_time > 0.0:
				_fall()
			return
		if chase(delta):
			if system.guard(target, global_position - _fwd * 1.0):
				_fall()
			elif system.strike(target, owner_kart):
				_cling = 0.0
				target.slow_time = maxf(target.slow_time, SPROUT_CLING)
				target.slow_mult = SPROUT_SLOW
				if target.driver:
					target.driver.express("shocked", 1.0)
				if system._log:
					print("CLING %6.2f %s by %s" % [system.race.race_time, ItemSystem._id(target), ItemSystem._id(owner_kart) if owner_kart else "-"])
			else:
				_fall()
			return
		if target == null and life < 9.0:
			life = minf(life, 1.0)
		if life <= 0.0:
			queue_free()
			return
		# Face where it's running, little hops.
		var look := Vector3(_fwd.x, 0.0, _fwd.z)
		if look.length() > 0.01:
			look_at(global_position + look, Vector3.UP)
		_step(18.0)
		_model.position.y = absf(sin(_t * 9.0)) * 0.2

	func _fall() -> void:
		set_physics_process(false)
		var tw := create_tween()
		tw.set_parallel()
		tw.tween_property(self, "global_position", global_position + Vector3.UP * 1.2 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), 0.25)
		tw.tween_property(_model, "rotation:z", PI * 2.0, 0.6)
		tw.chain().tween_property(_model, "scale", Vector3.ONE * 0.01, 0.25)
		tw.chain().tween_callback(queue_free)


## A quick orange-and-yellow fireball puff (Homing Bomb).
class Flash extends Node3D:
	var _t := 0.0
	var _balls: Array[MeshInstance3D] = []

	func _ready() -> void:
		for c: Color in [Color("ff8a1a"), Color("ffd23a"), Color("fff6d0")]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = c
			var mi := MeshInstance3D.new()
			mi.mesh = Toon.ball(1.0, 8, 16)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_balls.append(mi)

	func _process(delta: float) -> void:
		_t += delta / 0.5
		for i in _balls.size():
			var s := lerpf(0.5, 3.4 - i * 0.9, ease(minf(_t * (1.0 + i * 0.3), 1.0), 0.3))
			_balls[i].scale = Vector3.ONE * s
			(_balls[i].material_override as StandardMaterial3D).albedo_color.a = 1.0 - _t * _t
		if _t >= 1.0:
			queue_free()


# --- Captain's Whistle (Project Seedling) ------------------------------------------

## Hold the button: a ring grows round you (with the whistle over
## your head). Let go: every rival inside is pulled toward you and slowed.
class Whistle extends Node3D:
	var system: ItemSystem
	var kart: Kart
	var radius := WHISTLE_MIN
	var _t := 0.0
	var _ring: MeshInstance3D
	var _mat: StandardMaterial3D
	var _card: Node3D
	var _done := false

	func _ready() -> void:
		kart.item_active = "captains_whistle"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		torus.rings = 64
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.2, 0.6, 1.0, 0.85)
		_ring = MeshInstance3D.new()
		_ring.mesh = torus
		_ring.material_override = _mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
		_card = ItemModels.whistle()
		add_child(_card)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(kart):
			queue_free()
			return
		global_position = kart.global_position + Vector3.UP * 0.15
		if _done:
			return
		_t += delta
		radius = lerpf(WHISTLE_MIN, WHISTLE_MAX, ease(minf(_t / WHISTLE_GROW, 1.0), 0.6))
		var full := _t >= WHISTLE_GROW
		var pulse := 1.0 + sin(_t * (22.0 if full else 12.0)) * 0.025
		_ring.scale = Vector3(radius * pulse, 3.0, radius * pulse)
		_mat.albedo_color.a = 0.65 + 0.3 * absf(sin(_t * 6.0))
		_card.position = Vector3(0, 2.2 + sin(_t * 18.0) * 0.06, 0)
		_card.rotation.z = sin(_t * 30.0) * 0.12   # tooting
		ItemSystem.face_camera(_card)
		var let_go := not kart.use_item or _t >= WHISTLE_HOLD or kart.spin_time > 0.0 or kart.hold_time > 0.0
		if let_go:
			_blow()

	func _blow() -> void:
		_done = true
		kart.item_active = ""
		system._whistle_pull(kart, radius)
		if system._log:
			print("WHISTLE %6.2f %s r=%.1f" % [system.race.race_time, ItemSystem._id(kart), radius])
		# The ring snaps in toward you.
		_mat.albedo_color = Color(0.75, 0.95, 1.0, 0.95)
		var tw := create_tween()
		tw.set_parallel()
		tw.tween_property(_ring, "scale", Vector3(0.6, 3.0, 0.6), 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tw.tween_property(_card, "scale", Vector3.ONE * 1.5, 0.12)
		tw.chain().tween_property(_card, "scale", Vector3.ONE * 0.01, 0.2)
		tw.chain().tween_callback(queue_free)


# --- Slow-Mo Replay (Tingot Clicker) -----------------------------------------------

## Tingot's stopwatch, ticking over a kart caught in slow motion.
class Stopwatch extends Node3D:
	var kart: Kart
	var _model: Node3D
	var _hand: Node3D
	var _t := 0.0

	func _ready() -> void:
		_model = ItemModels.stopwatch()
		_model.scale = Vector3.ONE * 0.85
		add_child(_model)
		_hand = _model.get_node("hand")

	func _process(delta: float) -> void:
		if not is_instance_valid(kart) or kart.slowmo_time <= 0.0:
			queue_free()
			return
		_t += delta
		global_position = kart.global_position + Vector3.UP * 2.5
		ItemSystem.face_camera(self)
		# Ticks in steps, like a clock hand (and blinks when nearly done).
		_hand.rotation.z = -floorf(_t * 2.0) * 0.5
		_model.visible = kart.slowmo_time > 0.8 or fmod(_t, 0.2) < 0.12


# --- Beat Boost (Project Hop) ------------------------------------------------------

## Hop's paper metronome ticks three beats over your head. Press the button
## on a beat for a boost; keep the streak going and each one is bigger.
class BeatBoost extends Node3D:
	var system: ItemSystem
	var kart: Kart
	## Seconds since the first beat (beats land at 0, GAP, 2*GAP; starts negative).
	var t := -BEAT_GAP
	var streak := 0
	## Per beat: 0 = still to come, 1 = hit, -1 = missed.
	var results := [0, 0, 0]
	var _was := true
	var _card: Node3D

	func _ready() -> void:
		kart.item_active = "beat_boost"
		_card = ItemModels.metronome()
		add_child(_card)

	## The beat nearest now, and how far off it we are (s).
	func nearest() -> Array:
		var i := clampi(roundi(t / BEAT_GAP), 0, 2)
		return [i, t - i * BEAT_GAP]

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(kart):
			queue_free()
			return
		t += delta
		global_position = kart.global_position + Vector3.UP * 2.0
		ItemSystem.face_camera(_card)
		# The metronome arm swings like a pendulum, ticking at each beat.
		var swing := sin((t / BEAT_GAP) * PI + PI * 0.5)
		(_card.get_node("arm") as Node3D).rotation.z = swing * 0.5
		var pressed := kart.use_item and not _was
		_was = kart.use_item
		var n := nearest()
		var i: int = n[0]
		var off: float = n[1]
		if pressed and results[i] == 0:
			if absf(off) <= BEAT_WINDOW:
				results[i] = 1
				kart.give_boost(BEAT_BOOSTS[streak])
				streak += 1
				_card.scale = Vector3.ONE * 1.35
				if kart.driver:
					kart.driver.express("happy", 0.8)
			else:
				results[i] = -1
				streak = 0
			if system._log:
				print("BEAT %6.2f %s %d %s off=%.2f" % [system.race.race_time, ItemSystem._id(kart), i, "HIT" if results[i] == 1 else "MISS", off])
		# A beat that went by untouched is a miss.
		for b in 3:
			if results[b] == 0 and t > b * BEAT_GAP + BEAT_WINDOW:
				results[b] = -1
				streak = 0
		_card.scale = _card.scale.move_toward(Vector3.ONE, delta * 3.0)
		if t > 2.0 * BEAT_GAP + BEAT_WINDOW + 0.25:
			kart.item_active = ""
			queue_free()


func beat_of(k: Kart) -> BeatBoost:
	for c in get_children():
		if c is BeatBoost and (c as BeatBoost).kart == k:
			return c
	return null


func whistle_of(k: Kart) -> Whistle:
	for c in get_children():
		if c is Whistle and (c as Whistle).kart == k and not (c as Whistle)._done:
			return c
	return null


## A blast at `p` (shockwave, bomb): tracks with breakable things hear it.
func _blast(p: Vector3, radius: float) -> void:
	if race.track.has_method("item_blast"):
		race.track.call("item_blast", p, radius)
