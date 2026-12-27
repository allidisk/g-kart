class_name Kart
extends CharacterBody3D
## Arcade kart physics. Something else (KartPlayerInput, KartAutopilot)
## sets throttle / steer / drift_held every frame; the kart does the rest.
##
## Drifting: press drift to hop. Hold it with a direction held to start a
## drift that way. Steer into the drift to tighten it, away to widen it. The
## longer you drift (and the tighter), the higher the mini-turbo tier; let go
## to cash it in as a boost. Forward is -Z; the origin sits on the ground.

signal boosted(tier: int)
## Something happened that makes a noise (KartAudio): "hop", "land",
## "tier_up", "spin", "boost", "bump", "wall", "kart_hit".
signal sound_event(name: String)

const GRAVITY := 34.0
const HOP_SPEED := 4.6
## Air drafting (slipstream): tucked in behind another kart - DRAFT_MIN..DRAFT_MAX m
## back, within DRAFT_WIDTH m of its line (a little wider further back),
## both going the same way at racing speed - its wake pulls you along (top
## speed up to DRAFT_PULL more) and, after DRAFT_TIME s in it, slings you out
## with a DRAFT_BOOST s boost. Out of the wake, the charge drains (twice as fast).
const DRAFT_MIN := 4.0
const DRAFT_MAX := 18.0
const DRAFT_WIDTH := 1.6
const DRAFT_TIME := 1.8
const DRAFT_BOOST := 0.9
const DRAFT_PULL := 0.05
## Bumps (walls, other karts): share of speed lost, from a graze (25% into it)
## to head-on; kart into kart costs KART_BUMP_SHARE of that. After a bump,
## BUMP_COOLDOWN s of scraping only drags (SCRAPE_DRAG per second, head-on).
const BUMP_LOSS_GRAZE := 0.1
const BUMP_LOSS_HEAD_ON := 0.4
const KART_BUMP_SHARE := 0.55
const BUMP_COOLDOWN := 0.35
const SCRAPE_DRAG := 1.2
## Drifting into a wall: the drift survives a brush and is lost (turbo and
## all) in a real hit. How hard = how fast you're going straight at it, m/s.
const DRIFT_WALL_HIT := 12.0
## Rubbing along a wall costs more the longer it goes on: nothing for the
## first RUB_GRACE s (a bump is just a bump), then down to RUB_SLOWEST of top
## speed by RUB_FULL s. It wears off RUB_HEAL times as fast once you're clear.
## (Holding forward and letting the walls do the steering doesn't pay.)
## Not while drifting toward that wall (hugging the inside of a bend): free.
const RUB_GRACE := 0.35
const RUB_FULL := 1.8
const RUB_SLOWEST := 0.25
const RUB_HEAL := 0.7
const DRIFT_MIN_SPEED := 8.0
## Just into a drift, flicking the stick the other way still turns it round
## (chaining a drift into one the other way).
const DRIFT_FLIP_TIME := 0.2
const DRIFT_START_WINDOW := 0.35
## Seconds a drift survives in the rough before it's lost.
const ROUGH_GRACE := 0.12
## Tricks: press drift just after leaving a ramp or launch pad (within
## TRICK_WINDOW s) and your driver shows off; land it for a TRICK_BOOST s boost.
## (A hop doesn't count: you need real air, at least TRICK_MIN_UP m/s upward.)
const TRICK_WINDOW := 0.4
const TRICK_MIN_UP := 3.0
## A press this long before leaving the ramp still counts (not just after).
const TRICK_EARLY := 0.15
## Shortest air that pays a trick boost.
const TRICK_MIN_AIR := 0.3
const TRICK_BOOST := 0.7
## Seconds of drifting to reach tier 1, 2, 3.
const TIER_CHARGE := [0.0, 0.85, 1.8, 2.9]
## Boost seconds each tier gives.
const TIER_BOOST := [0.0, 0.55, 1.0, 1.6]
const BOOST_SPEED := 1.32
const OFFROAD_SPEED := 0.5
## Deep ground (Main Street's back alleys: trash, puddles, potholes): this
## much of the off-road speed again, unless boosting.
const DEEP_SPEED := 0.3     # (on top of offroad: a crawl, and it grabs: see DEEP_DRAG)
const DEEP_DRAG := 45.0
## Drift turn rate, as a share of full steering: steering out (widest),
## and steering in (tightest). Hands off sits halfway.
const DRIFT_TURN_WIDE := 0.25
const DRIFT_TURN_TIGHT := 0.85
## How fast a drift eases into its turn (share of full steering per second),
## so it doesn't snap round the moment it starts.
const DRIFT_TURN_RAMP := 1.8
## Steering boost at low speed (x handling, fading out by 70% of top speed).
const LOW_SPEED_TURN := 1.4
## Visual nose-in angle while drifting (radians).
const DRIFT_ANGLE := 0.3
## Bikes (a bike body: KartParts.BODIES "bike"). Inside drifters lean in and
## carve: a tighter, snappier drift with the nose barely kicked in. Outside
## drifters slide out like karts. Either way a bike's drift charges to tier
## BIKE_MAX_TIER at most; wheelies make up for it on the straights.
const BIKE_MAX_TIER := 2
const INSIDE_TURN_WIDE := 0.45
const INSIDE_TURN_TIGHT := 1.0
const INSIDE_TURN_RAMP := 3.2
const INSIDE_ANGLE := 0.1
## How far a bike leans over: turning flat out, and on top of that drifting.
const BIKE_LEAN := 0.26
const BIKE_DRIFT_LEAN := [0.0, 0.42, 0.18]   # (by drift kind: -, inside, outside)
## Wheelies (bikes only): pop one on the ground, going straight-ish, not
## drifting. For WHEELIE_TIME s the top speed is WHEELIE_SPEED times higher
## (it eases in over WHEELIE_RAMP s) but steering is WHEELIE_TURN of normal.
## Down again early on a hop or drift, the brakes, a bump or any hit.
const WHEELIE_TIME := 1.6
const WHEELIE_SPEED := 1.06
const WHEELIE_RAMP := 0.4
const WHEELIE_TURN := 0.55
const WHEELIE_MIN_SPEED := 10.0
const WHEELIE_PITCH := 0.32

@export var max_speed := 24.0
@export var acceleration := 13.0
## Turn rate in radians per second at full steer.
@export var handling := 2.0
@export var weight := 3.0
## Grip in corners (from handling): how little speed a hard turn or a drift
## costs. 0..1.
var grip_stat := 0.5
## Mini-turbo (from the turbo stat): how fast drifts charge and how long
## their boosts last. 0..1.
var turbo_stat := 0.5
## How far bumps, shocks and blasts throw you (light karts fly, heavy ones shrug).
var knock := 1.0
## Top-speed multiplier on grass and dirt (heavy karts plough through).
var offroad_mult := OFFROAD_SPEED
## Engine class (50, 100 or 150cc): set before setup(). 100cc is the game's
## original tuning; the others scale top speed, acceleration and handling.
var engine_cc := 100
const CLASSES := {50: [0.84, 0.9, 0.97], 100: [1.0, 1.0, 1.0], 150: [1.15, 1.1, 1.06]}

# Controls (set by an input node every frame).
var throttle := 0.0
var steer := 0.0
## Where the player's stick actually points (steer is eased toward it), for
## picking a drift's direction. NAN = not set (CPUs): use steer.
var steer_want := NAN
var drift_held := false
## Pop a wheelie (bikes): held this frame (the press is what counts).
var wheelie_held := false
## Held in place (race countdown): engine revs but the kart doesn't move.
var frozen := false
var _parked_on_pad := false   # started the race on a boost pad: it does nothing till you've left it
## Being rescued after falling off the track (seconds left): the kart is
## gone in a puff, then drops back onto the road at its spawn point.
var rescue_time := 0.0
var _rescue_layers := Vector2i(1, 1)

var speed := 0.0
var heading := 0.0
var drifting := false
var drift_dir := 0
var drift_charge := 0.0
var drift_tier := 0
var boost_time := 0.0
## Bikes: "" (a kart), "inside" or "outside" (how it drifts). From the body.
var bike := ""
## Seconds of wheelie left (0 = both wheels down).
var wheelie_time := 0.0
var _was_wheelie_held := false
var _wheelie_pitch := 0.0
## Air drafting: how long you've been in someone's wake (0..DRAFT_TIME).
var draft := 0.0
var spin_time := 0.0
## Held in place (e.g. chomped by Plant Bait): no steering, no throttle.
var hold_time := 0.0
## Skidding (e.g. over chips): wobbly steering and less top speed.
var skid_time := 0.0
## Slowed down (e.g. sprouts clinging on): top speed times slow_mult.
var slow_time := 0.0
var slow_mult := 1.0
## In slow motion (Slow-Mo Replay): this kart's whole world runs at SLOWMO speed.
var slowmo_time := 0.0
## Blinded (Sonar Pulse): the player sees sonar vision; CPUs drive sloppily.
var blind_time := 0.0
const SLOWMO := 0.4
## Launched (a launch pad): gravity is this share of normal until it lands.
var float_time := 0.0
const FLOAT_GRAVITY := 0.35
## Seconds a rescued kart is gone before it drops back onto the road.
const RESCUE_TIME := 0.9
## Crossed the line.
var finished := false
## Placed well enough to celebrate (top three, or any time-trial finish):
## only then does the driver strike their victory pose on finishing.
var won := true
var airborne := false
var offroad := false
var surface := "road"
var ground_normal := Vector3.UP

var body: KartBody
var driver: Driver
## The driver's sounds from their home game (VoiceBank).
var voice: CharacterVoice
## Who's driving and what they built (KartParts ids).
var character: CharacterDef
var parts := {}
var visual: Node3D
var spawn_transform := Transform3D.IDENTITY

var _vertical := 0.0
var _was_drift_held := false
var _drift_turn := 0.0
var _drift_age := 0.0
var _hop_window := 0.0
var _rough_time := 0.0
## Seconds left to start a trick (just left a ramp), and whether one is under way.
var trick_window := 0.0
var tricked := false
var _air_t := 0.0     # seconds since it left the ground
var _press_t := 9.0   # seconds since drift was last pressed
var _racelog := OS.get_cmdline_user_args().has("--racelog")
var _was_on_floor := true
var _steer_smooth := 0.0
var _events: Array[String] = []
var _anim_dt := 0.0     # time since the driver was last posed (see _update_visual)
var _anim_frame := -1
## Squashed flat for this much longer (see flatten).
var flat_time := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _flat := 0.0
var _bump := 0.0
## Seconds left in which another bump costs no more speed (see _hit_walls).
var _bump_cool := 0.0
## Seconds of rubbing along a wall (see RUB_GRACE), and since last touching it.
var wall_rub := 0.0
var _wall_clear := 99.0
## Bump counts (for tuning logs).
## Items: what this kart holds ("" = nothing), seconds of roulette left
## before it can be used, and the use button (set by the player's input or
## the CPU; ItemSystem reads it).
var item := ""
var item_roll := 0.0
## A second item, held in reserve: picked up while you already have one, it
## moves up once the first is used (its roulette carries on if still going).
var item2 := ""
var item2_roll := 0.0
## An item held out behind the kart (button held): it blocks one hit from
## behind, and goes off (thrown / dropped) when the button's let go.
var item_trail := ""


## Room for another item from a box? (A second only once the first has landed.)
func has_item_room() -> bool:
	return item == "" or (item2 == "" and item_roll <= 0.0)
var use_item := false
## Held as the item's used: throw it backwards (Spikeball, Paper Plane,
## Sprout Swarm). Player: Look Behind, brake, or the stick pulled down.
var aim_back := false
## An item still running after use that wants the button (Captain's Whistle,
## Beat Boost): its id while it lasts, "" otherwise.
var item_active := ""
## A shove from outside (e.g. a Shockwave), on top of driving; fades out.
var push := Vector3.ZERO
var bumps_wall := 0
## Leap Star: carried along by the star (LeapRide moves the kart and puts it
## down); nothing can touch it meanwhile. `carried_off`: how far round the
## track it is, so progress keeps counting (-1 = not carried).
var carried := false
var carried_off := -1.0
## Grappling Hook: extra top speed while being reeled in (0.2 = +20%).
var tow := 0.0
## Below this height (world y) you are back on the track (Track.kill_y).
static var kill_y := -30.0
## A track that knows its own road better (spirals, where a look straight
## ahead runs off the side of the bend) can answer "is this real air?" for
## a point in the world (see _real_air). Unset: look for ground under it.
static var air_test := Callable()
var bumps_kart := 0
var wall_frames := 0
var _visual_up := Vector3.UP   # (world space: see _update_visual)
var _visual_rest := Quaternion.IDENTITY
var _sparks: Array[CPUParticles3D] = []
## Inside-drift bikes: thin bright streaks scraping off the inside of the
## lean ([left, right]), instead of the usual drift sparks.
var _scrape: Array[CPUParticles3D] = []
var _flames: Array[CPUParticles3D] = []
## Air drafting's wind streaks (shown once the charge passes DRAFT_SHOW s).
var _wind: CPUParticles3D
var _wind_mat: StandardMaterial3D
const DRAFT_SHOW := 0.15
## Revving on the spot (0..1): holding the throttle while frozen on the grid,
## or held in place (a stalled start). Spins the rear wheels, smokes the tyres,
## shakes and squats the kart.
var _rev := 0.0
var _smoke: Array[CPUParticles3D] = []

const TIER_COLORS := [Color.WHITE, Color("5ff3ff"), Color("ffb02e"), Color("ff5fd2")]


func _ready() -> void:
	add_to_group("karts")
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.02
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.7
	shape.shape = capsule
	shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.44, 0))
	add_child(shape)
	if body == null:
		_install_body(Color("ff7a1a"), Color("2b2f3a"))
	heading = rotation.y
	spawn_transform = global_transform


## Seats a character in a kart built from `kart_parts` (KartParts; empty =
## their signature build), in their colours, with driver + parts stats.
## Call before or after adding the kart to the tree.
func setup(def: CharacterDef, kart_parts := {}) -> void:
	character = def
	parts = KartParts.clean(kart_parts if not kart_parts.is_empty() else KartParts.signature(def.id))
	_apply_stats()
	_install_body(def.kart_paint, def.kart_trim)
	set_driver(def.make_driver())
	if voice == null:
		voice = CharacterVoice.new()
		voice.name = "Voice"
		add_child(voice)
	voice.id = def.id


## Swap parts (the build screen): rebuilds the kart's look and stats, keeps the driver.
func set_parts(kart_parts: Dictionary) -> void:
	parts = KartParts.clean(kart_parts)
	_apply_stats()
	if character:
		_install_body(character.kart_paint, character.kart_trim)


## Driver + parts stats (1-7) turned into handling numbers.
func _apply_stats() -> void:
	var s := KartParts.stats(character, parts)
	# Speed spreads less than it used to, so the other stats can keep up.
	max_speed = 24.9 + s.speed * 0.45
	acceleration = 7.0 + s.acceleration * 2.6
	handling = 1.25 + s.handling * 0.11   # (softer, and closer together: the best handling is about the old worst)
	grip_stat = (s.handling - 1.0) / 6.0
	turbo_stat = (s.turbo - 1.0) / 6.0
	weight = s.weight
	knock = 1.45 - s.weight * 0.11
	offroad_mult = 0.4 + s.weight * 0.03
	bike = str(KartParts.BODIES.get(parts.get("body", ""), {}).get("bike", ""))
	offroad_mult += float(KartParts.BODIES.get(parts.get("body", ""), {}).get("offroad", 0.0))
	offroad_mult += float(KartParts.WHEELS.get(parts.get("wheels", ""), {}).get("offroad", 0.0))
	var c: Array = CLASSES.get(engine_cc, CLASSES[100])
	max_speed *= c[0]
	acceleration *= c[1]
	handling *= c[2]


func _install_body(paint: Color, trim: Color) -> void:
	if visual == null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
	if body:
		if driver and driver.get_parent():
			driver.get_parent().remove_child(driver)   # (keep the driver: they move to the new seat)
		visual.remove_child(body)
		body.queue_free()
	body = KartBody.new()
	body.paint = paint
	body.trim = trim
	body.parts = parts
	body.build()
	visual.add_child(body)
	if driver:
		driver.kart_body = body
		body.seat.add_child(driver)
	_sparks.clear()
	_flames.clear()
	_scrape.clear()
	_smoke.clear()
	if _wind:
		_wind.queue_free()
		_wind = null
	_make_particles()


func set_driver(d: Driver) -> void:
	if driver:
		driver.queue_free()
	driver = d
	driver.kart_body = body
	body.seat.add_child(driver)


## Note an event for the driver's animation and the kart's sounds.
func _event(e: String) -> void:
	_events.append(e)
	if not remote and Online.is_online() and _net_events.size() < 32:
		_net_events.append(e)
	sound_event.emit(e)


## Online: this kart is driven on another machine. It just follows the
## snapshots sent from there (net_apply), and things that would happen to it
## here (spin-outs, boosts, holds) are left to the machine driving it.
var remote := false
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_heading := 0.0
var _net_age := 0.0
var _net_fresh := false


## What a remote copy of this kart needs (see Race: sent ~30 times a second).
func net_snapshot() -> Array:
	var flags := (1 if drifting else 0) | (2 if boost_time > 0.0 else 0) | (4 if airborne else 0) \
		| (8 if tricked else 0) | (16 if use_item else 0) | (32 if offroad else 0) | (64 if rescue_time > 0.0 else 0) | (128 if draft > DRAFT_SHOW else 0) | (256 if wheelie_time > 0.0 else 0)
	var out := [global_position, heading, velocity, speed, _steer_smooth, throttle, flags,
		drift_dir, drift_tier, spin_time, _net_events.duplicate(), item_active, item_trail]
	_net_events.clear()
	return out


func net_apply(s: Array) -> void:
	_net_pos = s[0]
	_net_heading = s[1]
	_net_vel = s[2]
	speed = s[3]
	_steer_smooth = s[4]
	throttle = s[5]
	var flags: int = s[6]
	drifting = flags & 1 != 0
	boost_time = 0.2 if flags & 2 != 0 else 0.0
	airborne = flags & 4 != 0
	tricked = flags & 8 != 0
	use_item = flags & 16 != 0
	offroad = flags & 32 != 0
	if s.size() > 12:
		item_trail = s[12]   # (just for the look: its own machine decides blocks)
	draft = DRAFT_TIME * 0.6 if flags & 128 != 0 else 0.0   # (just for the wind streaks)
	wheelie_time = 0.5 if flags & 256 != 0 else 0.0   # (just for the look)
	# Gone (fell off, knocked out): hidden here too until it's back.
	var gone := flags & 64 != 0
	if gone != (rescue_time > 0.0):
		rescue_time = 1.0 if gone else 0.0
		visual.visible = not gone
		if gone:
			_puff()
	drift_dir = s[7]
	drift_tier = s[8]
	spin_time = s[9]
	for e: String in s[10]:
		if e.begins_with("say:"):   # (a voice line: see CharacterVoice.say)
			if voice:
				voice.say(e.trim_prefix("say:"))
			continue
		_event(e)
		if e == "flat":
			flat_time = 1.4
		if e == "trick":
			_trick_flash()
	_net_age = 0.0
	if not _net_fresh:   # (first one: no gliding in from the grid)
		_net_fresh = true
		global_position = _net_pos


## Events since the last snapshot (for the remote copies' animation and sound).
var _net_events: Array[String] = []


func _puppet(delta: float) -> void:
	_net_age += delta
	if _net_fresh:
		# Where it should be by now (a little ahead of the last snapshot), eased toward.
		var want := _net_pos + _net_vel * minf(_net_age, 0.25)
		if global_position.distance_to(want) > 8.0:
			global_position = want   # (respawned, or way off: snap)
		else:
			global_position = global_position.lerp(want, minf(delta * 14.0, 1.0))
		heading = lerp_angle(heading, _net_heading, minf(delta * 16.0, 1.0))
	rotation = Vector3(0.0, heading, 0.0)
	velocity = _net_vel
	spin_time = maxf(spin_time - delta, 0.0)
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	ground_normal = hit.normal if not hit.is_empty() else Vector3.UP
	if not airborne and not _was_on_floor:
		_squash_v -= 2.0   # (touched down)
	_was_on_floor = not airborne
	_update_visual(delta)


func spin_out(seconds := 1.2) -> void:
	if remote:
		return
	tricked = false
	spin_time = seconds
	drifting = false
	drift_tier = 0
	_event("spin")
	if voice:
		voice.say("hit")


func hold(seconds: float) -> void:
	if remote:
		return
	hold_time = maxf(hold_time, seconds)
	speed = 0.0
	drifting = false
	drift_tier = 0
	_event("bump")


func skid(seconds: float) -> void:
	if remote:
		return
	skid_time = maxf(skid_time, seconds)
	drifting = false
	drift_tier = 0
	_event("bump")


## Squashed flat (a giant knife at the Cooking Show): skids, and stays
## pancake-thin for `seconds`, then springs back.
func flatten(seconds: float) -> void:
	if remote:
		return
	skid(0.6)
	flat_time = seconds
	_event("flat")
	if voice:
		voice.say("hit")


## Air drafting: in another kart's wake? Charge up, then the slingshot.
func _update_draft(delta: float, on_floor: bool) -> void:
	var can := on_floor and not frozen and spin_time <= 0.0 and boost_time <= 0.0 		and hold_time <= 0.0 and speed > max_speed * 0.6
	if can and _in_wake():
		draft += delta
		if draft >= DRAFT_TIME:
			draft = 0.0
			give_boost(DRAFT_BOOST)
			_event("slingshot")
			if _racelog:
				print("SLINGSHOT %s" % name)
	else:
		draft = maxf(draft - 2.0 * delta, 0.0)


## Is there a kart just ahead whose wake we're in?
func _in_wake() -> bool:
	var fwd := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	for n in get_tree().get_nodes_in_group("karts"):
		var o := n as Kart
		if o == null or o == self or o.rescue_time > 0.0 or o.speed < 8.0:
			continue
		var rel := o.global_position - global_position
		if absf(rel.y) > 3.0:
			continue   # (another level)
		var along := rel.dot(fwd)
		if along < DRAFT_MIN or along > DRAFT_MAX:
			continue
		if absf(rel.dot(right)) > DRAFT_WIDTH + along * 0.04:
			continue
		var ofwd := Vector3(-o.global_basis.z.x, 0.0, -o.global_basis.z.z).normalized()
		if ofwd.dot(fwd) > 0.8:
			return true
	return false


func give_boost(seconds: float) -> void:
	if remote or frozen:   # (nothing sets you off before GO)
		return
	boost_time = maxf(boost_time, seconds)
	_event("boost")


## Fling the kart up (a launch pad): `up` m/s upward, boosted, and floaty
## (FLOAT_GRAVITY) for up to `seconds` or until it lands.
func launch(up: float, seconds: float) -> void:
	if remote or frozen:
		return
	_vertical = up
	trick_window = TRICK_WINDOW
	tricked = false
	float_time = seconds
	boost_time = maxf(boost_time, seconds)
	_hop_window = 0.0
	_event("boost")


## Start a trick, if one's allowed right now (in the air just off a ramp).
## The player does it by pressing drift; CPUs call this.
func do_trick() -> void:
	if remote or trick_window <= 0.0 or tricked or spin_time > 0.0 or is_on_floor():
		return
	tricked = true
	trick_window = 0.0
	_vertical += 1.5   # (a little pop)
	_event("trick")
	_trick_flash()
	if OS.get_cmdline_user_args().has("--racelog"):
		print("TRICK ", name)


## Will the kart really be in the air for a bit after leaving the ground
## going up at `up` m/s? Checks the ground under where it'll be in a
## quarter second: off a ramp or over a crest it falls away; going up a
## hill it's still right there.
func _real_air(up: float) -> bool:
	const AHEAD := 0.25
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var rise := up * AHEAD - 0.5 * GRAVITY * AHEAD * AHEAD
	var p := global_position + flat * AHEAD + Vector3.UP * rise
	if air_test.is_valid():
		return air_test.call(p)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 4.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or p.y - (hit.position as Vector3).y > 0.7


## The flash, so everyone can see a trick happen.
func _trick_flash() -> void:
	var flash := TrickFlash.new()
	flash.tint = body.paint if body else Color.WHITE
	flash.position = Vector3(0, 0.7, 0)
	add_child(flash)


func respawn() -> void:
	global_transform = spawn_transform
	heading = rotation.y
	speed = 0.0
	hold_time = 0.0
	skid_time = 0.0
	slow_time = 0.0
	slowmo_time = 0.0
	blind_time = 0.0
	_vertical = 0.0
	velocity = Vector3.ZERO
	drifting = false
	boost_time = 0.0
	wall_rub = 0.0
	float_time = 0.0
	spin_time = 0.0
	wheelie_time = 0.0


func _physics_process(delta: float) -> void:
	if remote:
		_puppet(delta)
		return
	if rescue_time > 0.0:
		rescue_time -= delta
		if rescue_time <= 0.0:
			respawn()
			global_position += Vector3.UP * 1.5
			visual.visible = true
			collision_layer = _rescue_layers.x
			_puff()
		return
	if carried:
		airborne = true
		ground_normal = Vector3.UP
		draft = 0.0
		offroad = false
		_was_on_floor = false
		_was_drift_held = drift_held
		_update_visual(delta)
		return
	# Slow-Mo Replay: this kart's clock runs slow (timers, steering, speed).
	var time_scale := 1.0
	if slowmo_time > 0.0:
		slowmo_time -= delta
		time_scale = SLOWMO
	delta *= time_scale
	if blind_time > 0.0:
		blind_time -= delta
	_probe_ground()
	var on_floor := is_on_floor()
	airborne = not on_floor
	if float_time > 0.0:
		float_time = 0.0 if on_floor and _vertical <= 0.0 else float_time - delta
	if on_floor and not _was_on_floor:
		# Landed while still going up (a hop up a hill: the slope rises to meet
		# the kart first): that lift is spent. Kept, it threw the kart straight
		# back off the slope, again and again, so drifts uphill were mostly in
		# the air and barely charged. (A launch pad's float keeps its lift.)
		if float_time <= 0.0:
			_vertical = minf(_vertical, 0.0)
		_event("land")
		trick_window = 0.0
		if tricked:
			tricked = false
			if _racelog:
				print("TRICKLAND %s air %.2f" % [name, _air_t])
			if spin_time <= 0.0 and _air_t >= TRICK_MIN_AIR:
				give_boost(TRICK_BOOST)
		# Holding drift as you land (off a jump): the drift catches on touchdown.
		if drift_held and not drifting:
			_hop_window = maxf(_hop_window, DRIFT_START_WINDOW)
		_squash_v -= clampf(-_vertical * 0.5, 1.0, 6.0)
	_air_t = 0.0 if on_floor else _air_t + delta
	if not on_floor and _was_on_floor:
		var up := maxf(maxf(velocity.y, 0.0), _vertical)
		# What the ground itself threw it up at (a hop of your own doesn't
		# count, so hopping down a slope isn't a trick jump).
		var ground_up := velocity.y - maxf(_vertical, 0.0)
		_vertical = up   # carry ramp launch into the air
		# Real air only: off a ramp or a crest, not a bump on the way up a
		# hill (going up a slope fast is "upward" too, but the ground stays
		# right under you).
		if ground_up > TRICK_MIN_UP and _real_air(up):
			if _racelog:
				print("TRICKWIN %s at (%d, %d, %d) up %.1f" % [name, global_position.x, global_position.y, global_position.z, up])
			trick_window = TRICK_WINDOW
			tricked = false
			# Pressed a moment before leaving the lip: that counts too.
			if _press_t < TRICK_EARLY:
				do_trick()

	# Hop and drift.
	var pressed := drift_held and not _was_drift_held
	_was_drift_held = drift_held
	_press_t = 0.0 if pressed else _press_t + delta
	if pressed and on_floor and spin_time <= 0.0 and not frozen:
		_vertical = HOP_SPEED
		_hop_window = DRIFT_START_WINDOW
		_event("hop")
		_squash_v += 3.0
	_hop_window = maxf(_hop_window - delta, 0.0)
	if pressed and not on_floor:
		do_trick()
	trick_window = maxf(trick_window - delta, 0.0)
	# Into the rough mid-drift (unless boosting through it): the drift is lost,
	# turbo and all (after a moment, so clipping the edge doesn't count).
	_rough_time = _rough_time + delta if drifting and offroad and on_floor and boost_time <= 0.0 else 0.0
	if _rough_time > ROUGH_GRACE:
		_rough_time = 0.0
		drifting = false
		drift_dir = 0
		drift_tier = 0
		drift_charge = 0.0
		_event("bump")
	var aim := steer if is_nan(steer_want) else steer_want
	if not drifting and drift_held and _hop_window > 0.0 and absf(aim) > 0.3 and speed > DRIFT_MIN_SPEED:
		drifting = true
		drift_dir = int(signf(aim))
		_drift_age = 0.0
		drift_charge = 0.0
		drift_tier = 0
		_drift_turn = absf(steer) * 0.5   # (carry on from the steering you had)
	if drifting:
		_drift_age += delta
		if _drift_age < DRIFT_FLIP_TIME and aim * drift_dir < -0.5:
			drift_dir = -drift_dir
			_drift_turn = absf(aim) * 0.5
			drift_charge = 0.0
			drift_tier = 0
	if drifting and (not drift_held or speed < DRIFT_MIN_SPEED * 0.6 or spin_time > 0.0):
		if drift_held == false and drift_tier > 0 and spin_time <= 0.0:
			give_boost(TIER_BOOST[drift_tier] * lerpf(0.8, 1.25, turbo_stat))
			if drift_tier >= 2 and voice:
				voice.say("boost")
			boosted.emit(drift_tier)
		drifting = false
		drift_dir = 0
		drift_tier = 0
		drift_charge = 0.0

	# Wheelies (bikes): pop one going straight; a hop, a drift, the brakes or
	# any knock puts the front wheel back down.
	var wpress := wheelie_held and not _was_wheelie_held
	_was_wheelie_held = wheelie_held
	if bike != "" and wpress and wheelie_time <= 0.0 and on_floor and not drifting and speed > WHEELIE_MIN_SPEED \
			and spin_time <= 0.0 and hold_time <= 0.0 and not frozen:
		wheelie_time = WHEELIE_TIME
		_event("wheelie")
		if _racelog:
			print("WHEELIE %s v=%.1f" % [name, speed])
	if wheelie_time > 0.0:
		wheelie_time -= delta
		if pressed or drifting or throttle < -0.05 or spin_time > 0.0 or skid_time > 0.0 or hold_time > 0.0 or bike == "":
			wheelie_time = 0.0

	# Steering.
	var turn_input := steer
	if spin_time > 0.0 or frozen or hold_time > 0.0:
		turn_input = 0.0
	elif drifting:
		var s := clampf(steer * drift_dir, -1.0, 1.0)  # -1 widen, +1 tighten
		var k := (s + 1.0) * 0.5
		var inside := bike == "inside"   # (carves: tighter, and snaps into it)
		_drift_turn = move_toward(_drift_turn, lerpf(INSIDE_TURN_WIDE if inside else DRIFT_TURN_WIDE, INSIDE_TURN_TIGHT if inside else DRIFT_TURN_TIGHT, k),
			(INSIDE_TURN_RAMP if inside else DRIFT_TURN_RAMP) * delta)
		turn_input = drift_dir * _drift_turn
		if on_floor:
			drift_charge += delta * lerpf(0.65, 1.35, k) * lerpf(0.7, 1.45, turbo_stat)
		var tier := 0
		for i in range(3 if bike == "" else BIKE_MAX_TIER, 0, -1):
			if drift_charge >= TIER_CHARGE[i]:
				tier = i
				break
		if tier > drift_tier:
			drift_tier = tier
			_event("tier_up")
	if wheelie_time > 0.0:
		turn_input *= WHEELIE_TURN
	if skid_time > 0.0:
		# Skidding: the wheel fights back and forth.
		turn_input = clampf(turn_input * 0.5 + sin(skid_time * 19.0) * 0.9, -1.4, 1.4)
	var grip := clampf(absf(speed) / 5.0, 0.0, 1.0)
	# Slow (hairpins, scraping a wall) turns tighter; flat out stays gentle.
	grip *= lerpf(LOW_SPEED_TURN, 1.0, clampf(absf(speed) / (max_speed * 0.7), 0.0, 1.0))
	var turn := -turn_input * handling * grip * (1.0 if speed >= 0.0 else -1.0)
	if airborne:
		turn *= 0.55
	heading += turn * delta
	rotation = Vector3(0.0, heading, 0.0)
	_steer_smooth = move_toward(_steer_smooth, turn_input if spin_time <= 0.0 else 0.0, delta * 6.0)

	_update_draft(delta, on_floor)

	# Speed.
	var top := max_speed
	if draft > 0.0:
		top *= 1.0 + DRAFT_PULL * draft / DRAFT_TIME   # (the wake pulls you along)
	if offroad and boost_time <= 0.0:
		top *= offroad_mult * (DEEP_SPEED if surface == "deep" else 1.0)
	if boost_time > 0.0:
		boost_time -= delta
		top *= BOOST_SPEED
	if wheelie_time > 0.0:
		top *= lerpf(1.0, WHEELIE_SPEED, clampf((WHEELIE_TIME - wheelie_time) / WHEELIE_RAMP, 0.0, 1.0))
	if tow > 0.0:
		top *= 1.0 + tow
	if skid_time > 0.0:
		skid_time -= delta
		top *= 0.7
	if slow_time > 0.0:
		slow_time -= delta
		top *= slow_mult
	if not drifting and boost_time <= 0.0 and on_floor:
		# Hard cornering scrubs speed; good handling keeps it.
		top *= 1.0 - absf(turn_input) * lerpf(0.2, 0.02, grip_stat)
	if wall_rub > RUB_GRACE:
		top *= lerpf(1.0, RUB_SLOWEST, (wall_rub - RUB_GRACE) / (RUB_FULL - RUB_GRACE))
	var thr := throttle if spin_time <= 0.0 and not frozen and hold_time <= 0.0 else 0.0
	if hold_time > 0.0:
		hold_time -= delta
		speed = 0.0
	elif spin_time > 0.0:
		spin_time -= delta
		speed = move_toward(speed, 0.0, 22.0 * delta)
	elif boost_time > 0.0:
		speed = move_toward(speed, top, acceleration * 3.0 * delta)
	elif thr > 0.05:
		var accel := acceleration * (1.0 - 0.5 * clampf(speed / top, 0.0, 1.0))  # punchy off the line
		speed = move_toward(speed, top * thr, accel * delta) if speed <= top else move_toward(speed, top, (DEEP_DRAG if surface == "deep" and offroad else 18.0) * delta)
	elif thr < -0.05:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, 30.0 * delta)
		else:
			speed = move_toward(speed, -top * 0.35, acceleration * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, (5.0 if on_floor else 1.0) * delta)
	if drifting:
		speed = move_toward(speed, top * lerpf(0.89, 0.96, grip_stat), 3.0 * delta)  # drifting scrubs a little speed

	# Move.
	var fwd := -global_basis.z
	if on_floor:
		fwd = (fwd - ground_normal * fwd.dot(ground_normal)).normalized()
		if _vertical <= 0.0:
			_vertical = 0.0
	if _vertical > 0.0 or not on_floor:
		_vertical -= GRAVITY * (FLOAT_GRAVITY if float_time > 0.0 else 1.0) * delta
	if frozen:
		push = Vector3.ZERO   # (nothing shoves you off the grid either)
	velocity = fwd * speed + Vector3.UP * _vertical + push
	push = push.move_toward(Vector3.ZERO, 16.0 * delta)
	_was_on_floor = on_floor
	var before := speed
	velocity *= time_scale
	move_and_slide()
	velocity /= time_scale
	_bump_cool = maxf(_bump_cool - delta, 0.0)
	if not (on_floor and _climb_lip(before)):
		_hit_walls(fwd, before)
	# (Sliding along a wall touches it on and off: a moment clear doesn't count.)
	_wall_clear += delta
	if _wall_clear < 0.12:
		wall_rub = minf(wall_rub + delta, RUB_FULL)
	else:
		wall_rub = maxf(wall_rub - delta * RUB_HEAL, 0.0)

	if global_position.y < kill_y:
		respawn()
	_update_visual(delta)


func _probe_ground() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		surface = "air"
		ground_normal = Vector3.UP
		offroad = false
		return
	ground_normal = hit.normal
	var c: Object = hit.collider
	surface = str(c.get_meta("surface", "road")) if c else "road"
	offroad = surface == "offroad" or surface == "deep"
	var on_pad := c != null and c.has_meta("boost")
	_parked_on_pad = on_pad and (frozen or _parked_on_pad)
	if on_pad and not _parked_on_pad and is_on_floor():
		give_boost(float(c.get_meta("boost")))


## Up against a low lip (the edge of the cardboard, a rock shelf): over it,
## rather than stuck on it. The kart's rounded underside only rides up edges
## under about 15 cm by itself; anything taller used to stop it like a wall,
## and there was no driving back on from the wrong side of one. Walls and
## rails (surface "wall") still are.
const LIP := 0.45
func _climb_lip(before: float) -> bool:
	if absf(before) < 0.3 or spin_time > 0.0:
		return false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var what := c.get_collider()
		if absf(n.y) > 0.75 or what is Kart or (what and str(what.get_meta("surface", "")) == "wall"):
			continue
		var into := Vector3(-n.x, 0.0, -n.z).normalized()
		if into.dot(-global_basis.z * signf(before)) < 0.2:
			continue
		# The top of whatever it is, just past where we touched it.
		var at := c.get_position() + into * 0.14
		var top := Vector3(at.x, global_position.y + LIP + 0.1, at.z)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (LIP + 0.2))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7 or str((hit.collider as Object).get_meta("surface", "")) == "wall":
			continue
		var rise := (hit.position as Vector3).y - global_position.y
		if rise < 0.02 or rise > LIP:
			continue
		var up := Vector3.UP * (rise + 0.04)
		if test_move(global_transform, up) or test_move(global_transform.translated(up), into * 0.12):
			continue   # (no room up there)
		global_position += up + into * 0.06
		speed = before * 0.97
		_squash_v -= 1.5
		return true
	return false


## Drifting toward the side a wall (facing `n`) is on?
func _drifting_at(n: Vector3) -> bool:
	return drifting and n.dot(global_basis.x) * drift_dir < 0.0


func _hit_walls(fwd: Vector3, before: float) -> void:
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		if absf(sc.get_normal().y) <= 0.6 and not (sc.get_collider() is Kart):
			wall_frames += 1
			if before > 3.0 and not _drifting_at(sc.get_normal()):   # (not while backing off it)
				_wall_clear = 0.0
			break
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue
		var into := -fwd.dot(n)
		if drifting and (into > 0.6 and _bump_cool <= 0.0 if c.get_collider() is Kart else into * before > DRIFT_WALL_HIT):
			drifting = false
			drift_dir = 0
			drift_tier = 0
			drift_charge = 0.0
		# Still against it just after a bump (scraping along): a gentle drag,
		# not another bump every frame (that used to stack up and all but stop you).
		if _bump_cool > 0.0:
			if into > 0.25 and not (_drifting_at(n) and not (c.get_collider() is Kart)):
				speed = before * (1.0 - SCRAPE_DRAG * into * get_physics_process_delta_time())
				_bump_cool = BUMP_COOLDOWN   # (one long scrape is one bump)
			break
		if into > 0.25 and absf(before) > 4.0:
			# Square on costs the most; a graze only a little.
			var loss := lerpf(BUMP_LOSS_GRAZE, BUMP_LOSS_HEAD_ON, clampf((into - 0.25) / 0.75, 0.0, 1.0))
			if c.get_collider() is Kart:
				# Kart into kart: softer, and the lighter one comes off worse.
				loss *= KART_BUMP_SHARE * clampf(1.0 + ((c.get_collider() as Kart).weight - weight) * 0.12, 0.4, 1.6)
			speed = before * (1.0 - loss)
			_bump_cool = BUMP_COOLDOWN
			_bump = clampf(into, 0.3, 1.0)
			wheelie_time = 0.0   # (a knock drops the front wheel)
			_event("bump")
			if c.get_collider() is Kart:
				bumps_kart += 1
				sound_event.emit("kart_hit")
				if voice:
					voice.say("bump")
			else:
				bumps_wall += 1
				sound_event.emit("wall")
			break


func _update_visual(delta: float) -> void:
	# Tilt to the ground, yaw into drifts, lean into turns, squash on landing.
	# The slope tilt is smoothed in the world (which way is "up" here), then
	# turned into the kart's frame fresh each frame. Smoothed in the kart's own
	# frame, a quick turn on a hill carried the old nose-up tilt round with it:
	# facing across or down the slope, the kart reared up in a wheelie.
	var up_world := ground_normal if not airborne else Vector3.UP
	_visual_up = _visual_up.lerp(up_world.normalized(), minf(delta * 10.0, 1.0)).normalized()
	var local_up := (global_basis.inverse() * _visual_up).normalized()
	var tilt := Quaternion.IDENTITY
	var axis := Vector3.UP.cross(local_up)
	if axis.length() > 0.0001:
		tilt = Quaternion(axis.normalized(), Vector3.UP.angle_to(local_up))
	var yaw := 0.0
	if drifting:
		yaw = -drift_dir * (INSIDE_ANGLE if bike == "inside" else DRIFT_ANGLE)
	if spin_time > 0.0:
		yaw = spin_time * 14.0
	_bump = move_toward(_bump, 0.0, delta * 3.0)
	var want_rev := (frozen or hold_time > 0.0) and throttle > 0.5 and not finished
	_rev = move_toward(_rev, 1.0 if want_rev else 0.0, delta * (3.5 if want_rev else 2.5))
	var roll := _steer_smooth * clampf(speed / max_speed, 0.0, 1.0) * 0.07 + (drift_dir * 0.06 if drifting else 0.0)
	if bike != "":   # (bikes lean right over into the turn)
		roll = _steer_smooth * clampf(speed / max_speed, 0.0, 1.0) * BIKE_LEAN + (drift_dir * BIKE_DRIFT_LEAN[1 if bike == "inside" else 2] if drifting else 0.0)
		if airborne or spin_time > 0.0:
			roll *= 0.3
	_squash_v += (-260.0 * _squash - 14.0 * _squash_v) * delta
	_squash = clampf(_squash + _squash_v * delta, -0.25, 0.25)
	# Drift angle, lean, spin and revving ease in on their own; the tilt
	# (already smoothed above) goes on top as it is.
	var rest := (Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -roll) * Basis(Vector3.RIGHT, 0.05 * _rev)).get_rotation_quaternion()   # (revving: squats, nose up)
	_visual_rest = _visual_rest.slerp(rest, minf(delta * (30.0 if spin_time > 0.0 else 9.0), 1.0))
	# Wheelie: the front comes up round the back wheel.
	_wheelie_pitch = move_toward(_wheelie_pitch, WHEELIE_PITCH if wheelie_time > 0.0 else 0.0, delta * (2.2 if wheelie_time > 0.0 else 3.5))
	var q := tilt * _visual_rest * Quaternion(Vector3.RIGHT, _wheelie_pitch)
	if flat_time > 0.0:
		flat_time -= delta
		if flat_time <= 0.0:
			_squash_v += 5.0   # (pops back up)
	_flat = move_toward(_flat, 1.0 if flat_time > 0.0 else 0.0, delta * (14.0 if flat_time > 0.0 else 6.0))
	var sy := (1.0 + _squash) * (1.0 - 0.8 * _flat)
	var wide := minf(1.0 / sqrt(sy), 1.35)
	visual.basis = Basis(q).scaled(Vector3(wide, sy, wide))
	var ms := Time.get_ticks_msec()
	visual.position = Vector3(sin(ms * 0.06) * _bump * 0.04 + sin(ms * 0.11) * 0.014 * _rev, absf(sin(ms * 0.083)) * 0.012 * _rev, 0.0)
	if _wheelie_pitch > 0.001:
		var rear := Vector3(0, 0, body.rear_z)
		visual.position += Basis(tilt * _visual_rest) * (rear - Basis(Vector3.RIGHT, _wheelie_pitch) * rear)
	_anim_dt += delta
	# The moving parts and the driver only need posing for frames that get
	# drawn (physics runs 120 times a second), in steps no longer than 1/40 s.
	if Engine.get_process_frames() == _anim_frame and _anim_dt < 0.025:
		return
	_anim_frame = Engine.get_process_frames()
	delta = _anim_dt
	_anim_dt = 0.0
	body.animate(_steer_smooth, speed, delta, _rev)
	for s in _smoke:
		s.emitting = _rev > 0.3
		s.speed_scale = lerpf(0.7, 1.2, _rev)

	var tier_col: Color = TIER_COLORS[drift_tier]
	for s in _sparks:
		s.emitting = drifting and on_ground() and drift_tier > 0 and _scrape.is_empty()
		s.color = tier_col
	# Inside drifters: the inside of the lean scrapes the road. A thin gold
	# trickle at first, then a full spray in the tier's colour.
	for i in _scrape.size():
		var s := _scrape[i]
		s.emitting = drifting and on_ground() and drift_dir == (-1 if i == 0 else 1)
		s.color = Color(1.0, 0.72, 0.15) if drift_tier == 0 else tier_col
		s.scale_amount_min = 0.55 if drift_tier == 0 else 0.8
		s.scale_amount_max = 0.85 if drift_tier == 0 else 1.3
	for f in _flames:
		f.emitting = boost_time > 0.0
	# Air drafting: wind streaks round the kart, thicker as the charge builds.
	if _wind:
		_wind.emitting = draft > DRAFT_SHOW
		_wind_mat.albedo_color.a = lerpf(0.25, 0.8, clampf(draft / DRAFT_TIME, 0.0, 1.0))

	if driver:
		driver.drive({
			"steer": _steer_smooth,
			"throttle": throttle,
			"speed_ratio": speed / max_speed,
			"drifting": drifting,
			"drift_dir": drift_dir,
			"drift_tier": drift_tier,
			"boosting": boost_time > 0.0,
			"airborne": airborne,
			"spinning": spin_time > 0.0,
			"tricking": tricked,
			"events": _events.duplicate(),
			"finished": finished and won,   # (the driver's cue for a victory pose)
			"bike": bike,
			"wheelie": _wheelie_pitch / WHEELIE_PITCH,
			"lean": roll,
		}, delta)
	_events.clear()


## This kart's drift range (share of full steering): widest and tightest.
func drift_wide() -> float:
	return INSIDE_TURN_WIDE if bike == "inside" else DRIFT_TURN_WIDE


func drift_tight() -> float:
	return INSIDE_TURN_TIGHT if bike == "inside" else DRIFT_TURN_TIGHT


func on_ground() -> bool:
	return not airborne


## Air drafting's wind: thin white streaks rushing back past the kart.
func _make_wind() -> void:
	_wind = CPUParticles3D.new()
	_wind.name = "DraftWind"
	_wind.emitting = false
	_wind.amount = 18
	_wind.lifetime = 0.28
	_wind.local_coords = true
	# In a ring round the kart (around it, not through the driver).
	_wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_wind.emission_ring_axis = Vector3(0, 0, 1)
	_wind.emission_ring_radius = 1.45
	_wind.emission_ring_inner_radius = 1.05
	_wind.emission_ring_height = 1.2
	_wind.direction = Vector3(0, 0, 1)   # (backward: the kart faces -z)
	_wind.spread = 2.0
	_wind.gravity = Vector3.ZERO
	_wind.initial_velocity_min = 16.0
	_wind.initial_velocity_max = 24.0
	_wind.scale_amount_min = 0.6
	_wind.scale_amount_max = 1.0
	var streak := BoxMesh.new()
	streak.size = Vector3(0.022, 0.022, 0.95)
	_wind_mat = StandardMaterial3D.new()
	_wind_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wind_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wind_mat.albedo_color = Color(1, 1, 1, 0.5)
	streak.material = _wind_mat
	_wind.mesh = streak
	_wind.position = Vector3(0, 0.8, -0.6)
	_wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(_wind)


func _make_particles() -> void:
	for m: Marker3D in [body.rear_wheel_l, body.rear_wheel_r]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 24
		p.lifetime = 0.35
		p.local_coords = false
		p.direction = Vector3(0, 1, 1)
		p.spread = 50.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, -12, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.0
		var mesh := Toon.box(Vector3(0.07, 0.07, 0.07))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		p.mesh = mesh
		m.add_child(p)
		_sparks.append(p)
	if bike == "inside":
		_make_scrape()
	# Tyre smoke: pale puffs that billow up behind the rear wheels and fade.
	for m: Marker3D in [body.rear_wheel_l, body.rear_wheel_r]:
		var sm := CPUParticles3D.new()
		sm.emitting = false
		sm.amount = 22
		sm.lifetime = 0.9
		sm.local_coords = false
		sm.direction = Vector3(0, 0.5, 1)
		sm.spread = 35.0
		sm.initial_velocity_min = 1.2
		sm.initial_velocity_max = 2.8
		sm.gravity = Vector3(0, 1.4, 0)
		sm.damping_min = 1.5
		sm.damping_max = 2.5
		sm.scale_amount_min = 0.7
		sm.scale_amount_max = 1.1
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		sm.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.85))
		fade.set_color(1, Color(0.82, 0.84, 0.9, 0.0))
		sm.color_ramp = fade
		var puff := Toon.ball(0.2, 6, 8)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.vertex_color_use_as_albedo = true
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material = pm
		sm.mesh = puff
		m.add_child(sm)
		_smoke.append(sm)
	for m: Marker3D in [body.exhaust_l, body.exhaust_r]:
		var f := CPUParticles3D.new()
		f.emitting = false
		f.amount = 32
		f.lifetime = 0.22
		f.local_coords = false
		f.direction = Vector3(0, 0.3, 1)
		f.spread = 12.0
		f.initial_velocity_min = 3.0
		f.initial_velocity_max = 5.0
		f.gravity = Vector3.ZERO
		f.scale_amount_min = 0.5
		f.scale_amount_max = 0.9
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		f.scale_amount_curve = curve
		var grad := Gradient.new()
		grad.set_color(0, body.flame_colors[0])
		grad.set_color(1, body.flame_colors[1])
		f.color_ramp = grad
		var mesh := Toon.ball(0.12, 6, 8)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		f.mesh = mesh
		m.add_child(f)
		_flames.append(f)
	_make_wind()



## Inside-drift bikes' scraping sparks: one emitter under each side of the
## bike (low, by the footpeg), so they lean with it and the inside one sits
## right on the road. Thin streaks, stretched along their flight, glowing.
func _make_scrape() -> void:
	for side: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.name = "Scrape"
		p.emitting = false
		p.amount = 90
		p.lifetime = 0.36
		p.local_coords = false
		# Back and out from the inside, a little up, then they drop.
		p.direction = Vector3(side * 0.6, 0.35, 1.0).normalized()
		p.spread = 22.0
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 12.0
		p.gravity = Vector3(0, -22, 0)
		p.particle_flag_align_y = true   # (each streak points the way it flies)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.2
		var shrink := Curve.new()
		shrink.add_point(Vector2(0, 1))
		shrink.add_point(Vector2(1, 0.2))
		p.scale_amount_curve = shrink
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 0.6, 0.2, 0))
		p.color_ramp = fade
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.06, 0.45, 0.06)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material = mat
		p.mesh = mesh
		p.position = Vector3(side * 0.2, 0.06, 0.15)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(p)
		_scrape.append(p)

## Off the track for good (fell off, or strayed far): vanish in a puff,
## then drop back onto the road a moment later (see rescue_time).
func rescue() -> void:
	if remote or rescue_time > 0.0:
		return
	_puff()
	visual.visible = false
	rescue_time = RESCUE_TIME
	_rescue_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0   # (gone: nothing bumps into it meanwhile)
	speed = 0.0
	velocity = Vector3.ZERO
	drifting = false
	_event("spin")


func _puff() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 24
	p.lifetime = 0.7
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.damping_min = 4.0
	p.damping_max = 6.0
	p.gravity = Vector3(0, 1.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad
	var q := SphereMesh.new()
	q.radius = 0.35
	q.height = 0.7
	q.radial_segments = 8
	q.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.top_level = true
	add_child(p)
	p.global_position = global_position + Vector3.UP * 0.6
	p.emitting = true
	p.finished.connect(p.queue_free)


## Leap Star: picked up (LeapRide takes over) ...
func pick_up() -> void:
	if not carried:
		_rescue_layers = Vector2i(collision_layer, collision_mask)
	carried = true
	collision_layer = 0   # (up out of everyone's way)
	if remote:
		return
	drifting = false
	drift_dir = 0
	drift_tier = 0
	drift_charge = 0.0
	push = Vector3.ZERO
	skid_time = 0.0
	slow_time = 0.0
	tricked = false
	trick_window = 0.0
	_vertical = 0.0


## ... and put down again, heading the way it's facing.
func put_down() -> void:
	carried = false
	carried_off = -1.0
	collision_layer = _rescue_layers.x
	_vertical = 0.0
	_air_t = 0.0
	_squash_v -= 3.0
