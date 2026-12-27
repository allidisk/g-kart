class_name KartParts
extends RefCounted
## Kart parts: every kart is a Body + Wheels + Exhaust. Each part has a look
## (built in code here) and stat changes added to the driver's own stats.
## Trade-offs are big on purpose: the build matters about as much as the driver.
##
## Some parts are plain or made up; the rest are themed on the home games
## (names and looks only: the menus never say which game a part is from).
##
## Bodies: tail = how much further back than the classic body the exhaust
## has to sit to clear the bodywork.
## Every body keeps the seat and steering wheel in the same place (KartBody
## adds them), so every driver fits every body. Wheels set the tyre size
## (big wheels lift the kart). Exhausts set the back end and the boost flame colours.

## Stat order everywhere: speed, acceleration, handling, weight, mini-turbo.
const STAT_KEYS := ["speed", "acceleration", "handling", "weight", "turbo"]
## Final stats are clamped to this range (drivers alone are 1-5).
const STAT_MIN := 1
const STAT_MAX := 7

const BODIES := {
	"classic": {"name": "Classic", "desc": "The all-rounder. No surprises.", "stats": [0, 0, 0, 0, 0]},
	"hot_rod": {"name": "Hot Rod", "desc": "Long nose, big engine, flat out. Slow to get going.", "stats": [2, -1, -1, 0, 0], "tail": 0.06},
	"bumper": {"name": "Bumper Car", "desc": "Round, rubbery and hard to shove.", "stats": [-1, -1, 0, 2, 0], "tail": 0.16},
	# Original bodies (OriginalKarts draws them).
	"roadster": {"name": "Roadster", "desc": "Swooping mudguards and a long bonnet. Quick, and nice about it.", "stats": [1, 0, 0, 0, -1], "tail": 0.16},
	"buggy": {"name": "Dune Buggy", "desc": "Springs like a mattress: grass and dirt barely slow it down.", "stats": [-1, 1, 0, 1, -1], "tail": 0.16, "offroad": 0.12},
	"wedge": {"name": "Wedge", "desc": "Straight off a bedroom poster. Very fast, not keen on corners.", "stats": [2, -1, -1, -1, 1], "tail": 0.26},
	"open_wheeler": {"name": "Open Wheeler", "desc": "All nose and wings. Flat out it flies; one good shove and so does it.", "stats": [2, 0, 0, -2, 0], "tail": 0.16},
	"pickup": {"name": "Pickup", "desc": "Small truck, big shoulders. Holds its line when it's leaned on.", "stats": [0, -1, 0, 2, -1], "tail": 0.28},
	"bubble_car": {"name": "Bubble Car", "desc": "Tiny, round and off like a shot. Tops out early.", "stats": [-2, 2, 1, -1, 0], "tail": 0.08},
	"bare_bones": {"name": "Bare Bones", "desc": "Tubes, a seat and a motor. Nothing to weigh it down, or hold it down.", "stats": [0, 1, 1, -2, 0], "tail": 0.06},
	"soapbox": {"name": "Soapbox", "desc": "Planks, nails and a rope. Rolls fast and true once it's rolling.", "stats": [1, -1, 1, -1, 0], "tail": 0.1},
	"bathtub": {"name": "Bathtub", "desc": "Full to the brim. Slides about beautifully: big mini-turbos.", "stats": [-1, 0, -1, 1, 1], "tail": 0.14},
	"toaster": {"name": "Toaster", "desc": "Pops off the line and out of a drift. Corners like a toaster.", "stats": [-1, 1, -1, 0, 1], "tail": 0.24},
	"resurfacer": {"name": "Ice Resurfacer", "desc": "The rink's ice machine, snow tank and all. Heavy, with a surprising top speed.", "stats": [1, -2, -1, 2, 0], "tail": 0.22},
	"patrol": {"name": "Patrol Cart", "desc": "A glossy museum security cart with a light bar. Turns on a dime, gets knocked about.", "stats": [-1, 1, 2, -2, 0], "tail": 0.06},
	"book_cart": {"name": "Book Cart", "desc": "The library's book trolley, cat included. Feather-light, quick off the line.", "stats": [0, 2, 0, -2, 0], "tail": 0.06},
	"seed_rocket": {"name": "Seed Rocket", "desc": "The crew's little seed-pod rocket, laid on its side. Fast, a bit floaty.", "stats": [1, 0, -1, -1, 1], "tail": 0.2},
	"clicker": {"name": "Big Button", "desc": "The giant red clicker on wheels. Snappy and light.", "stats": [0, 1, 0, -2, 1]},
	"sofa": {"name": "Sofa", "desc": "Comfy and heavy. Corners like furniture.", "stats": [0, 0, -2, 2, 0], "tail": 0.12},
	# Unlocked by finishing races (see Unlocks).
	"lantern_cart": {"name": "Lantern Cart", "desc": "A shepherd's hay cart, lantern lit. Steers sweetly, never in a rush.", "stats": [-1, 1, 1, -1, 0], "tail": 0.2},
	"school_bus": {"name": "School Bus", "desc": "Once it's rolling, nobody's late. Getting it rolling is the trouble.", "stats": [2, -2, -1, 1, 0], "tail": 0.3},
	"bulldozer": {"name": "Bulldozer", "desc": "Blade down, everyone else out of the way. The heaviest of the lot.", "stats": [-1, 0, -2, 3, 0], "tail": 0.16},
	"dump_truck": {"name": "Dump Truck", "desc": "A bed full of dirt swings the back out: huge mini-turbos.", "stats": [0, -1, -1, 1, 1], "tail": 0.52},
	"armoured": {"name": "Armoured Truck", "desc": "Plated all round. Quick on the straights, slow out of the gate.", "stats": [1, -2, 0, 2, -1], "tail": 0.26},
	"leap_star": {"name": "Leap Star", "desc": "Ride a star. Fast, floaty, and its mini-turbos are out of this world.", "stats": [1, 0, -1, -2, 2], "tail": 0.04},
	# Bikes (BikeParts draws them): "bike" = how they drift, "inside" (lean in
	# and carve) or "outside" (slide out like a kart). "front": the front axle's z.
	"scooter": {"name": "Scooter", "desc": "Step-through and zippy: quick off the line, not much top end.", "stats": [-1, 2, 1, -2, 0], "bike": "outside", "tail": -0.1},
	"sport": {"name": "Sport Bike", "desc": "Low, sharp and fast. Leans right into the corners, but it gets knocked about.", "stats": [1, 0, 1, -2, 0], "bike": "inside", "tail": 0.0},
	"chopper": {"name": "Chopper", "desc": "Long, low and heavy. Flat out once it's rolling; getting it rolling is the trouble.", "stats": [2, -2, -1, 1, 0], "bike": "outside", "tail": 0.06, "front": -1.02},
	"dirt": {"name": "Dirt Bike", "desc": "Tall and springy: the grass and dirt barely slow it down.", "stats": [0, 1, 1, -1, -1], "bike": "inside", "tail": 0.0, "offroad": 0.15},
	# Original bikes (OriginalBikes draws them).
	"cafe": {"name": "Cafe Racer", "desc": "Slim, light and always early. Small mini-turbos.", "stats": [1, 1, 0, -1, -1], "bike": "inside", "tail": 0.04},
	"bobber": {"name": "Bobber", "desc": "Fat, low and loud. Good legs, slow to wake up.", "stats": [1, -1, -1, 1, 0], "bike": "outside", "tail": 0.1},
	"cruiser": {"name": "Beach Cruiser", "desc": "Pedals, flowers, no hurry. Steers itself, more or less.", "stats": [-1, 0, 1, 0, 0], "bike": "outside", "tail": 0.08},
	"bmx": {"name": "Stunt Bike", "desc": "Tiny and fearless. All corners and mini-turbos, no top end.", "stats": [-2, 1, 2, -2, 1], "bike": "inside", "tail": 0.0},
	"mini_bike": {"name": "Mini Bike", "desc": "Pull the cord and hang on. Leaps off the line, weighs nothing.", "stats": [-1, 2, 0, -2, 1], "bike": "outside", "tail": 0.0},
	"drag": {"name": "Drag Bike", "desc": "Made for straight lines. Corners come as a surprise to it.", "stats": [2, 0, -2, -1, 1], "bike": "outside", "tail": 0.12, "front": -1.02},
	"tourer": {"name": "Tourer", "desc": "Packed for a fortnight: big, heavy and steady at speed.", "stats": [1, -1, -1, 2, -1], "bike": "outside", "tail": 0.24},
	"scrambler": {"name": "Scrambler", "desc": "Happy on the road, happier off it. Grass doesn't bother it much.", "stats": [0, 0, 1, 0, -1], "bike": "inside", "tail": 0.12, "offroad": 0.12},
	"torpedo": {"name": "Torpedo", "desc": "Slips through the air like it isn't there. Takes a while to wind up.", "stats": [2, -1, 0, -1, 0], "bike": "inside", "tail": 0.26},
	"volt": {"name": "Volt", "desc": "Silent, smooth and glowing. Drifts charge it right up.", "stats": [1, -1, 0, -1, 1], "bike": "inside", "tail": 0.12},
	"stick_bike": {"name": "Stick Bike", "desc": "One giant hockey stick, a puck to sit on and a net on the back. Quick and sharp.", "stats": [1, 0, 0, -1, 0], "bike": "inside", "tail": 0.12, "fork": false},
	"patrol_moped": {"name": "Patrol Moped", "desc": "Museum security's glossy moped. Turns on a dime, gets knocked about.", "stats": [-1, 1, 2, -2, 0], "bike": "inside", "tail": 0.0},
	"broom": {"name": "Broom Rider", "desc": "The janitor's broom, on wheels. Light and twitchy, with sweeping mini-turbos.", "stats": [0, 1, -1, -1, 1], "bike": "outside", "tail": 0.3},
	"jet_skiff": {"name": "Jet Skiff", "desc": "The crew's jet ski, sail and all, up on wheels. Fast and steady.", "stats": [1, -1, 0, 0, 0], "bike": "outside", "tail": 0.08},
	"pizza_scooter": {"name": "Pizza Scooter", "desc": "Cold pizza, delivered fast. Zippy, with a warmer box on the back.", "stats": [-1, 2, 0, -1, 0], "bike": "outside", "tail": 0.2},
	"boom_mic": {"name": "Boom Mic", "desc": "The studio's boom pole, fluffy mic out front. Fast and sharp, small mini-turbos.", "stats": [1, 0, 1, -1, -1], "bike": "inside", "tail": 0.16},
	"swat_moto": {"name": "Swat Moto", "desc": "An armoured police bike. Heavy and hard to shove, slow off the line.", "stats": [1, -2, 0, 2, -1], "bike": "outside", "tail": 0.12},
	"crook": {"name": "Crook", "desc": "A shepherd's crook with a woolly saddle. Steers sweetly, never in a rush.", "stats": [-1, 1, 1, -1, 0], "bike": "inside", "tail": 0.06},
}

const WHEELS := {
	"standard": {"name": "Standard", "desc": "Fat, grippy, dependable.", "r": 0.29, "wide": 0.3, "stats": [0, 0, 0, 0, 0]},
	"slicks": {"name": "Slicks", "desc": "Thin and smooth: fast, but slow to grip.", "r": 0.28, "wide": 0.22, "stats": [1, -1, 0, -1, 1]},
	"monster": {"name": "Monster", "desc": "Huge treads. Heavy, sluggish and slow to charge a drift.", "r": 0.39, "wide": 0.42, "stats": [1, -2, 0, 2, -1]},
	# Original wheels (OriginalWheels draws them): thin, small, then fat.
	"wire": {"name": "Wire Spokes", "desc": "Tall and thin. They roll fast and steer light, but take some turning.", "r": 0.33, "wide": 0.1, "stats": [1, -1, 1, -1, 0]},
	"razors": {"name": "Razors", "desc": "The thinnest wheels going. Blistering in a line, skittish out of it.", "r": 0.31, "wide": 0.08, "stats": [2, -1, -1, -1, 1]},
	"wagon": {"name": "Cartwheels", "desc": "Thin, wooden and heavier than they look. Slow to start, slow to stop.", "r": 0.34, "wide": 0.12, "stats": [1, -2, 0, 1, 0]},
	"buttons": {"name": "Coat Buttons", "desc": "Tiny, and sewn on tight. Nippy and slidey, easily shoved.", "r": 0.18, "wide": 0.14, "stats": [-1, 1, 1, -2, 1]},
	"mints": {"name": "Peppermints", "desc": "Small, round and gone in a flash.", "r": 0.18, "wide": 0.16, "stats": [-1, 2, 0, -1, 0]},
	"skate": {"name": "Skate Wheels", "desc": "The smallest of the lot. They turn on nothing and slide for ages.", "r": 0.16, "wide": 0.24, "stats": [-2, 1, 1, -1, 1]},
	"knobbly": {"name": "Knobblies", "desc": "Studs all over: they shrug off grass and dirt.", "r": 0.34, "wide": 0.34, "stats": [-1, 0, 0, 1, 0], "offroad": 0.1},
	"whitewall": {"name": "Whitewalls", "desc": "Smooth and well mannered. Easy to steer, slow to charge a drift.", "r": 0.3, "wide": 0.22, "stats": [0, 0, 1, 0, -1]},
	"turbofan": {"name": "Turbofans", "desc": "Racing dishes that pull the air through. A bit more top speed, a bit less turn.", "r": 0.3, "wide": 0.28, "stats": [1, 0, -1, 0, 0]},
	"donuts": {"name": "Donuts", "desc": "Fat, iced and sprinkled. Heavy going, with lovely long drifts.", "r": 0.31, "wide": 0.36, "stats": [0, -1, -1, 1, 1]},
	"pucks": {"name": "Pucks", "desc": "Flat little discs that slide where you point them: great for drifting.", "r": 0.23, "wide": 0.2, "stats": [-1, 0, 1, -1, 1]},
	"bubbles": {"name": "Bubbles", "desc": "Glossy and bouncy. Zippy, but light.", "r": 0.29, "wide": 0.3, "stats": [0, 2, 0, -2, 0]},
	"cardboard": {"name": "Cardboard Rolls", "desc": "Paper tubes with ink spokes. Quick and twitchy.", "r": 0.28, "wide": 0.28, "stats": [-1, 1, 1, -1, 0]},
	"seeds": {"name": "Seeds", "desc": "Round seeds with leafy hubs.", "r": 0.27, "wide": 0.3, "stats": [-1, 1, 1, -1, 0]},
	"tokens": {"name": "Prize Tokens", "desc": "Shiny gold coins: fast and slippy.", "r": 0.29, "wide": 0.16, "stats": [1, 1, -1, -1, 0]},
	"casters": {"name": "Casters", "desc": "Tiny furniture wheels. Corner beautifully, top out early.", "r": 0.2, "wide": 0.22, "stats": [-2, 0, 2, 0, 0]},
}

## flame: boost flame colours [hot core, outer].
const EXHAUSTS := {
	"twin": {"name": "Twin Pipes", "desc": "Classic twin exhausts.", "stats": [0, 0, 0, 0, 0], "flame": [Color("ffd23a"), Color("e8240f")]},
	"rocket": {"name": "Rocket", "desc": "One huge nozzle: more top end and bigger mini-turbos, less control.", "stats": [1, -1, -1, 0, 1], "flame": [Color("e8fbff"), Color("2f6bff")]},
	"muffler": {"name": "Muffler", "desc": "Quiet and smooth: easy to drive, but it muffles speed and mini-turbos.", "stats": [-1, 1, 1, 0, -1], "flame": [Color("ffe0a0"), Color("ff8a2a")]},
	"goal_horn": {"name": "Goal Horn", "desc": "A siren light and a big brass horn. Heavy hitter.", "stats": [1, -1, -1, 1, 0], "flame": [Color("ffffff"), Color("ff2a2a")]},
	"vents": {"name": "Aero Vents", "desc": "Glossy turbines with a cool glow. Light and agile.", "stats": [-1, 0, 1, -1, 1], "flame": [Color("e6fdff"), Color("27c4ff")]},
	"boombox": {"name": "Boombox", "desc": "Speaker cones on the back. Punchy acceleration.", "stats": [-1, 2, 0, -1, 0], "flame": [Color("ffe0ff"), Color("b23cff")]},
	"watering_can": {"name": "Watering Can", "desc": "A long spout and a sprinkler rose. Steady and nimble.", "stats": [-1, 0, 2, -1, 0], "flame": [Color("f0ffd0"), Color("3fbf3f")]},
	"confetti": {"name": "Confetti Cannon", "desc": "A striped party cannon. Quick, with flashy mini-turbos.", "stats": [0, 1, -1, -1, 1], "flame": [Color("fff27a"), Color("ff4fb3")]},
}

## Each driver's own build: their default, and what CPUs lean towards.
const SIGNATURE := {
	"orange_guy": {"body": "resurfacer", "wheels": "pucks", "exhaust": "goal_horn"},
	"blue_guy": {"body": "hot_rod", "wheels": "pucks", "exhaust": "goal_horn"},
	"gobby": {"body": "bumper", "wheels": "monster", "exhaust": "goal_horn"},
	"drakos": {"body": "stick_bike", "wheels": "slicks", "exhaust": "rocket"},
	"aero_guard": {"body": "patrol_moped", "wheels": "bubbles", "exhaust": "vents"},
	"hop": {"body": "broom", "wheels": "cardboard", "exhaust": "boombox"},
	"binn": {"body": "book_cart", "wheels": "standard", "exhaust": "boombox"},
	"captain": {"body": "jet_skiff", "wheels": "seeds", "exhaust": "watering_can"},
	"share_dude": {"body": "sofa", "wheels": "casters", "exhaust": "muffler"},
	"tingot": {"body": "clicker", "wheels": "tokens", "exhaust": "confetti"},
	"contestant": {"body": "boom_mic", "wheels": "tokens", "exhaust": "twin"},
	"helbob": {"body": "bumper", "wheels": "tokens", "exhaust": "confetti"},
	"arlo": {"body": "classic", "wheels": "slicks", "exhaust": "rocket"},
	"zip": {"body": "bumper", "wheels": "bubbles", "exhaust": "rocket"},
	"servo": {"body": "armoured", "wheels": "monster", "exhaust": "goal_horn"},
	"kip": {"body": "lantern_cart", "wheels": "seeds", "exhaust": "muffler"},
	"construction": {"body": "bulldozer", "wheels": "monster", "exhaust": "twin"},
	"swat": {"body": "swat_moto", "wheels": "standard", "exhaust": "goal_horn"},
	"robin": {"body": "leap_star", "wheels": "bubbles", "exhaust": "rocket"},
	"jojo": {"body": "hot_rod", "wheels": "slicks", "exhaust": "boombox"},
	"nai": {"body": "classic", "wheels": "bubbles", "exhaust": "confetti"},
	"twan": {"body": "clicker", "wheels": "standard", "exhaust": "rocket"},
	"hendrix": {"body": "bumper", "wheels": "casters", "exhaust": "goal_horn"},
	"elec": {"body": "sofa", "wheels": "tokens", "exhaust": "muffler"},
}
const DEFAULT := {"body": "classic", "wheels": "standard", "exhaust": "twin"}
const SLOTS := ["body", "wheels", "exhaust"]


## A part's description for the builder (bikes say how they drift first).
static func describe(slot: String, id: String) -> String:
	var part: Dictionary = table(slot)[id]
	if part.has("bike"):
		return "Bike, %s drift. %s" % [part.bike, part.desc]
	return str(part.desc)


## A part's name for small cards (bikes say which way they drift).
static func short_name(slot: String, id: String) -> String:
	var part: Dictionary = table(slot)[id]
	return "%s (%s)" % [part.name, part.bike] if part.has("bike") else str(part.name)


static func signature(id: String) -> Dictionary:
	return (SIGNATURE.get(id, DEFAULT) as Dictionary).duplicate()


## How often a CPU sticks to its driver's own part, slot by slot.
const CPU_OWN := 0.5


## A CPU's build: each slot is the driver's own part half the time, otherwise
## any part the player has open (nothing they haven't unlocked yet).
static func cpu_build(id: String) -> Dictionary:
	var out := signature(id)
	for slot: String in SLOTS:
		if randf() >= CPU_OWN:
			out[slot] = Unlocks.parts(slot).pick_random()
	return out


static func table(slot: String) -> Dictionary:
	match slot:
		"body":
			return BODIES
		"wheels":
			return WHEELS
		_:
			return EXHAUSTS


## A full, valid build (missing or unknown parts fall back to the classic ones).
static func clean(parts: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in SLOTS:
		var id := str(parts.get(slot, DEFAULT[slot]))
		out[slot] = id if table(slot).has(id) else DEFAULT[slot]
	return out


## The parts' combined stat changes, in STAT_KEYS order.
static func deltas(parts: Dictionary) -> Array[int]:
	var p := clean(parts)
	var out: Array[int] = [0, 0, 0, 0, 0]
	for slot: String in SLOTS:
		var s: Array = table(slot)[p[slot]].stats
		for i in STAT_KEYS.size():
			out[i] += int(s[i])
	return out


## Driver + build, clamped: {"speed": n, ...}.
static func stats(def: CharacterDef, parts: Dictionary) -> Dictionary:
	var d := deltas(parts)
	var out := {}
	for i in STAT_KEYS.size():
		out[STAT_KEYS[i]] = clampi(int(def.get(STAT_KEYS[i])) + d[i], STAT_MIN, STAT_MAX)
	return out


# --- Materials ---------------------------------------------------------------------

## The kart's shared materials: paint, trim (dark), metal, tyre, hub.
static func mats(paint: Color, trim: Color) -> Dictionary:
	return {
		"paint": Toon.mat(paint, 3.0, 0.6), "dark": Toon.mat(trim, 3.0, 0.3),
		"metal": Toon.mat(Color("8a93a3"), 2.5, 0.9), "chrome": Toon.mat(Color("d6dde8"), 2.5, 1.0),
		"tyre": Toon.mat(Color("23232b"), 3.0), "hub": Toon.mat(paint.lightened(0.35), 2.0, 0.5),
		"paint_c": paint, "trim_c": trim,
	}


static func _c(color: Color, gloss := 0.3, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(color, 3.0, gloss, emission)


static func _xf(at: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), at)


## A see-through glossy material (canopies, bubbles).
static func _glass(color: Color) -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = color
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.metallic_specular = 1.0
	g.roughness = 0.05
	g.rim_enabled = true
	g.rim = 0.6
	return g


# --- Bodies ------------------------------------------------------------------------
# Built into `c` (the chassis node). Seat sits at (0, 0.58, 0.3), the steering
# wheel at (0, 0.8, -0.14): leave room for the driver there. Wheels are at
# x = +-0.58, z = -0.62 (front) and +0.58 (rear).

static func build_body(id: String, c: Node3D, m: Dictionary) -> void:
	if BODIES.has(id) and BODIES[id].has("bike"):
		BikeParts.build(id, c, m)
		return
	if OriginalKarts.build(id, c, m):
		return
	var p: Material = m.paint
	var d: Material = m.dark
	match id:
		"hot_rod":
			Toon.add(c, Toon.soft_box(Vector3(0.66, 0.3, 1.5), 5.0), p, _xf(Vector3(0, 0.36, 0.1)), "Tub")
			# Long tapering nose out past the front wheels.
			Toon.add(c, Toon.soft_box(Vector3(0.5, 0.24, 0.9), 4.0), p, _xf(Vector3(0, 0.4, -0.85), Vector3(-0.08, 0, 0)), "Nose")
			Toon.add(c, Toon.soft_box(Vector3(0.62, 0.1, 0.14), 6.0), d, _xf(Vector3(0, 0.26, -1.28)), "Grille")
			Toon.add(c, Toon.tube(0.04, 0.04, 1.3, 8), m.metal, _xf(Vector3(0, 0.27, -0.62), Vector3(0, 0, PI * 0.5)), "Axle")
			# Big exposed engine behind the seat with chrome stacks.
			Toon.add(c, Toon.soft_box(Vector3(0.56, 0.34, 0.42), 5.0), m.metal, _xf(Vector3(0, 0.6, 0.82)), "Engine")
			for i in 4:
				var x := -0.18 + i * 0.12
				Toon.add(c, Toon.tube(0.04, 0.05, 0.2, 10), m.chrome, _xf(Vector3(x, 0.86, 0.82)), "Stack")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.14, 0.04, 0.6), 4.0), _c(Color("ffb42a"), 0.3, 0.2), _xf(Vector3(side * 0.34, 0.44, -0.55), Vector3(0, side * 0.1, 0)), "Flame")
		"bumper":
			var tub := Toon.add(c, Toon.tube(0.78, 0.82, 0.34, 32), p, _xf(Vector3(0, 0.4, 0.04)), "Tub")
			tub.scale = Vector3(1.0, 1.0, 1.32)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.76
			ring.outer_radius = 0.92
			ring.rings = 32
			ring.ring_segments = 10
			var r := Toon.add(c, ring, d, _xf(Vector3(0, 0.27, 0.04)), "Bumper")
			r.scale = Vector3(1.0, 1.4, 1.3)
			# The pole on the back, with its spark tip.
			Toon.add(c, Toon.tube(0.025, 0.025, 1.1, 8), m.metal, _xf(Vector3(0, 1.05, 0.92)), "Pole")
			Toon.add(c, Toon.ball(0.07), _c(Color("fff27a"), 0.2, 0.8), _xf(Vector3(0, 1.62, 0.92)), "Spark")
			Toon.add(c, Toon.soft_box(Vector3(0.46, 0.22, 0.3), 4.0), m.metal, _xf(Vector3(0, 0.6, 0.82)), "Engine")
		"resurfacer":
			# Bingit Hockey's ice machine: a white rig with a low cab nose, a big
			# snow tank behind the driver (sloped lid, hinge, beacon), side
			# stripes in the driver's colour, and the conditioner dragging behind.
			var white := _c(Color("f4f7fb"), 0.5)
			var blue := _c(Color("2f6bd8"), 0.4)
			Toon.add(c, Toon.soft_box(Vector3(1.04, 0.3, 1.86), 6.0), white, _xf(Vector3(0, 0.36, 0.1)), "Frame")
			# Cab nose with headlights and a black grille.
			Toon.add(c, Toon.soft_box(Vector3(0.98, 0.3, 0.5), 6.0), white, _xf(Vector3(0, 0.56, -0.6), Vector3(-0.18, 0, 0)), "Nose")
			Toon.add(c, Toon.soft_box(Vector3(0.6, 0.12, 0.05), 6.0), d, _xf(Vector3(0, 0.4, -1.03)), "Grille")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.07, 0.07, 0.05, 14), _c(Color("fff4c0"), 0.4, 0.9), _xf(Vector3(side * 0.36, 0.5, -0.86), Vector3(PI * 0.5, 0, 0)), "Headlight")
				# Driver-colour stripe down each flank, with a thin blue pinstripe.
				Toon.add(c, Toon.box(Vector3(0.03, 0.1, 1.7)), p, _xf(Vector3(side * 0.53, 0.42, 0.1)), "Stripe")
				Toon.add(c, Toon.box(Vector3(0.03, 0.03, 1.7)), blue, _xf(Vector3(side * 0.535, 0.33, 0.1)), "Pinstripe")
			# The snow tank: tall box with a sloped lid and a hinge seam.
			Toon.add(c, Toon.soft_box(Vector3(1.04, 0.46, 0.66), 7.0), white, _xf(Vector3(0, 0.68, 0.78)), "Tank")
			Toon.add(c, Toon.soft_box(Vector3(1.0, 0.1, 0.62), 7.0), blue, _xf(Vector3(0, 0.94, 0.8), Vector3(0.22, 0, 0)), "Lid")
			Toon.add(c, Toon.tube(0.025, 0.025, 1.0, 8), m.metal, _xf(Vector3(0, 0.93, 1.1), Vector3(0, 0, PI * 0.5)), "Hinge")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.box(Vector3(0.03, 0.1, 0.6)), p, _xf(Vector3(side * 0.53, 0.68, 0.78)), "TankStripe")
			# Amber beacon on the tank.
			Toon.add(c, Toon.tube(0.06, 0.07, 0.05, 12), d, _xf(Vector3(0.36, 1.0, 0.6)), "BeaconBase")
			Toon.add(c, Toon.tube(0.05, 0.06, 0.1, 12), _c(Color("ffae1a"), 0.6, 0.8), _xf(Vector3(0.36, 1.07, 0.6)), "Beacon")
			# The conditioner: housing, white roller and a squeegee lip.
			Toon.add(c, Toon.soft_box(Vector3(1.12, 0.26, 0.3), 6.0), blue, _xf(Vector3(0, 0.36, 1.2)), "Conditioner")
			Toon.add(c, Toon.tube(0.1, 0.1, 1.02, 16), _c(Color("eef6ff")), _xf(Vector3(0, 0.17, 1.2), Vector3(0, 0, PI * 0.5)), "Roller")
			Toon.add(c, Toon.box(Vector3(1.1, 0.03, 0.06)), d, _xf(Vector3(0, 0.07, 1.33)), "Squeegee")
			Toon.add(c, Toon.soft_box(Vector3(1.12, 0.1, 0.12), 6.0), d, _xf(Vector3(0, 0.22, -0.88)), "FrontBumper")
		"patrol":
			# Project Echo's look, as a museum security cart: a glossy white
			# tub with an aqua skirt, a clear windscreen, a gold guard badge on
			# the nose and a light bar on a roll hoop behind the driver.
			var gloss_white := Toon.mat(Color("f4fbff"), 3.0, 1.0, 0.0, 0.6)
			var aqua := Toon.mat(Color("40d8f2"), 3.0, 1.0, 0.1, 0.6)
			var navy := Toon.mat(Color("082a4d"), 3.0, 0.8, 0.0, 0.4)
			Toon.add(c, Toon.soft_box(Vector3(0.98, 0.34, 1.8), 5.0), gloss_white, _xf(Vector3(0, 0.4, 0.04)), "Tub")
			Toon.add(c, Toon.soft_box(Vector3(1.02, 0.12, 1.84), 5.0), Toon.mat(m.paint_c, 3.0, 1.0, 0.0, 0.6), _xf(Vector3(0, 0.26, 0.04)), "Skirt")
			Toon.add(c, Toon.soft_box(Vector3(1.04, 0.05, 1.86), 6.0), aqua, _xf(Vector3(0, 0.34, 0.04)), "Trim")
			# Rounded hood, windscreen.
			var hood := Toon.add(c, Toon.ball(0.45, 12, 24), gloss_white, _xf(Vector3(0, 0.5, -0.58)), "Hood")
			hood.scale = Vector3(1.05, 0.5, 0.9)
			var screen := Toon.add(c, Toon.soft_box(Vector3(0.82, 0.32, 0.04), 6.0), _glass(Color(0.75, 0.95, 1.0, 0.35)), _xf(Vector3(0, 0.82, -0.48), Vector3(-0.35, 0, 0)), "Windscreen")
			screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Gold shield badge with a navy star stud.
			var badge := Toon.add(c, Toon.ball(0.14, 8, 16), Toon.mat(Color("ffc233"), 3.0, 1.0, 0.15, 0.6), _xf(Vector3(0, 0.5, -0.98), Vector3(0.2, 0, 0)), "Badge")
			badge.scale = Vector3(1.0, 1.15, 0.3)
			Toon.add(c, Toon.ball(0.05, 6, 10), navy, _xf(Vector3(0, 0.51, -1.02)), "BadgeStud")
			# Roll hoop + light bar (aqua and amber).
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.03, 0.03, 0.62, 8), m.chrome, _xf(Vector3(side * 0.4, 0.86, 0.74)), "Post")
			Toon.add(c, Toon.soft_box(Vector3(0.9, 0.08, 0.14), 6.0), navy, _xf(Vector3(0, 1.18, 0.74)), "Bar")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.34, 0.1, 0.12), 6.0), Toon.mat(Color("7fe9ff") if side < 0 else Color("ffb21f"), 3.0, 1.0, 0.9, 0.6), _xf(Vector3(side * 0.22, 1.26, 0.74)), "Light")
			Toon.add(c, Toon.soft_box(Vector3(1.06, 0.12, 0.14), 6.0), navy, _xf(Vector3(0, 0.26, 0.96)), "RearBumper")
		"book_cart":
			# Project Hop's library book trolley, in paper cut-out colours: a
			# wooden frame with shelves of books down each side and on the
			# front, a push handle at the back, and the library cat asleep on
			# the front shelf.
			var wood := _c(Color("b07a48"), 0.0)
			var dark_wood := _c(Color("7a4f2c"), 0.0)
			Toon.add(c, Toon.box(Vector3(0.9, 0.06, 1.86)), wood, _xf(Vector3(0, 0.24, 0.02)), "Deck")
			for x: float in [-0.43, 0.43]:
				for z: float in [-0.9, 0.9]:
					Toon.add(c, Toon.box(Vector3(0.06, 0.56, 0.06)), dark_wood, _xf(Vector3(x, 0.5, z)), "Post")
			var book_cols := [Color("e8524a"), Color("3d7be0"), Color("f2c230"), Color("4fae5a"), Color("8a5cc8"), Color("f08a3a"), Color("2bb3b0")]
			var n := 0
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.box(Vector3(0.18, 0.04, 1.74)), wood, _xf(Vector3(side * 0.38, 0.4, 0.02)), "SideShelf")
				Toon.add(c, Toon.box(Vector3(0.03, 0.1, 1.8)), p, _xf(Vector3(side * 0.47, 0.32, 0.02)), "Rail")
				# A row of books, a little uneven like a real shelf.
				var z := -0.78
				while z < 0.8:
					var h := 0.2 + float((n * 37) % 7) * 0.016
					var thick := 0.07 + float((n * 13) % 3) * 0.02
					Toon.add(c, Toon.box(Vector3(0.15, h, thick)), _c(book_cols[n % book_cols.size()], 0.0), _xf(Vector3(side * 0.38, 0.42 + h * 0.5, z + thick * 0.5), Vector3((float(n % 3) - 1.0) * 0.06, 0, 0)), "Book")
					z += thick + 0.012
					n += 1
			# Front shelf, books lying flat in a stack, and the cat on top.
			Toon.add(c, Toon.box(Vector3(0.9, 0.04, 0.3)), wood, _xf(Vector3(0, 0.46, -0.8)), "FrontShelf")
			for i in 3:
				Toon.add(c, Toon.box(Vector3(0.5 - i * 0.06, 0.06, 0.24)), _c(book_cols[(i + 2) % book_cols.size()], 0.0), _xf(Vector3(0.0, 0.51 + i * 0.06, -0.8), Vector3(0, (float(i) - 1.0) * 0.12, 0)), "Stack")
			var fur := _c(Color("f0a35a"), 0.0)
			var cat := Node3D.new()
			cat.name = "Cat"
			cat.position = Vector3(0.0, 0.75, -0.8)
			cat.rotation.y = 0.3
			c.add_child(cat)
			var loaf := Toon.add(cat, Toon.ball(0.13, 10, 16), fur, _xf(Vector3(0.04, 0.0, 0)), "Loaf")
			loaf.scale = Vector3(1.4, 0.75, 1.0)
			Toon.add(cat, Toon.ball(0.085, 10, 16), fur, _xf(Vector3(-0.14, 0.04, 0.02)), "Head")
			for s: float in [-1.0, 1.0]:
				Toon.add(cat, Toon.tube(0.0, 0.035, 0.06, 6), fur, _xf(Vector3(-0.15, 0.12, 0.02 + s * 0.045), Vector3(s * 0.25, 0, 0)), "Ear")
				# Closed, sleepy eyes.
				Toon.add(cat, Toon.box(Vector3(0.006, 0.006, 0.03)), _c(Color("2a1e18"), 0.0), _xf(Vector3(-0.22, 0.05, 0.02 + s * 0.03)), "Eye")
			var tail := Toon.add(cat, Toon.capsule(0.025, 0.24), fur, _xf(Vector3(0.12, -0.05, 0.12), Vector3(PI * 0.5, 0.5, 0)), "Tail")
			tail.scale = Vector3(1.0, 1.0, 1.0)
			# Push handle at the back.
			for x: float in [-0.43, 0.43]:
				Toon.add(c, Toon.tube(0.025, 0.025, 0.36, 8), m.metal, _xf(Vector3(x, 0.92, 0.9)), "HandlePost")
			Toon.add(c, Toon.tube(0.03, 0.03, 0.92, 10), _c(Color("2a2a32"), 0.2), _xf(Vector3(0, 1.1, 0.9), Vector3(0, 0, PI * 0.5)), "Handle")
		"seed_rocket":
			# Project Seedling's seed-pod rocket, on its side: a fat cream hull
			# with a coral band, a teal porthole each side, a pointed nose, a
			# sprout antenna, three grey fins (its landing legs) and a nozzle.
			var cream := _c(Color(1, 0.95, 0.84), 0.4)
			var coral := _c(Color(1, 0.5, 0.42), 0.4)
			var grey := _c(Color(0.5, 0.52, 0.6), 0.5)
			var hull := Toon.add(c, Toon.ball(0.5, 16, 28), cream, _xf(Vector3(0, 0.42, 0.06)), "Hull")
			hull.scale = Vector3(1.0, 0.64, 2.0)
			Toon.add(c, Toon.tube(0.0, 0.3, 0.4, 20), cream, _xf(Vector3(0, 0.44, -0.98), Vector3(-PI * 0.5, 0, 0)), "Nose")
			Toon.add(c, Toon.ball(0.055, 8, 12), coral, _xf(Vector3(0, 0.44, -1.17)), "Tip")
			var band := Toon.add(c, Toon.ball(0.51, 16, 28), coral, _xf(Vector3(0, 0.42, 0.06)), "Band")
			band.scale = Vector3(1.02, 0.66, 0.3)
			var stripe := Toon.add(c, Toon.ball(0.51, 16, 28), p, _xf(Vector3(0, 0.3, 0.06)), "Stripe")
			stripe.scale = Vector3(1.02, 0.2, 2.02)
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.1, 0.1, 0.04, 16), grey, _xf(Vector3(side * 0.43, 0.46, -0.5), Vector3(0, 0, PI * 0.5)), "PortRim")
				Toon.add(c, Toon.ball(0.08, 8, 14), _c(Color(0.35, 0.75, 0.9).lightened(0.25), 0.9, 0.2), _xf(Vector3(side * 0.45, 0.46, -0.5)), "Porthole")
			# Fins, left, right and up.
			for a: float in [-PI * 0.5, PI * 0.5, 0.0]:
				var fin := Node3D.new()
				fin.position = Vector3(0, 0.44, 0.86)
				fin.rotation.z = a
				c.add_child(fin)
				Toon.add(fin, Toon.soft_box(Vector3(0.05, 0.34, 0.36), 4.0), coral if a == 0.0 else grey, _xf(Vector3(0, 0.36, 0.06), Vector3(0.45, 0, 0)), "Fin")
			Toon.add(c, Toon.tube(0.16, 0.22, 0.18, 16), grey, _xf(Vector3(0, 0.42, 1.1), Vector3(PI * 0.5, 0, 0)), "Nozzle")
			Toon.add(c, Toon.tube(0.14, 0.14, 0.02, 16), _c(Color(0.35, 0.85, 0.85), 0.2, 0.7), _xf(Vector3(0, 0.42, 1.2), Vector3(PI * 0.5, 0, 0)), "NozzleGlow")
			# Sprout antenna on the nose.
			var leaf := _c(Color(0.42, 0.72, 0.29), 0.3)
			Toon.add(c, Toon.tube(0.018, 0.024, 0.3, 8), _c(Color(0.33, 0.64, 0.25), 0.3), _xf(Vector3(0, 0.84, -0.62), Vector3(-0.2, 0, 0)), "Stem")
			for side: float in [-1.0, 1.0]:
				var sl := Toon.add(c, Toon.ball(0.09, 8, 12), leaf, _xf(Vector3(side * 0.08, 1.0, -0.66), Vector3(0, 0, side * 0.5)), "SproutLeaf")
				sl.scale = Vector3(1.0, 0.3, 0.6)
		"clicker":
			# Tingot Clicker's big red button on wheels: a chunky stepped grey
			# base (a nod to the pixel art), black rim, and the huge glossy red
			# dome right in front of the driver, with a square pixel shine.
			var grey := _c(Color("8d93a0"), 0.3)
			var black := _c(Color("26262e"), 0.3)
			var red := _c(Color("e8282e"), 0.9, 0.05)
			Toon.add(c, Toon.box(Vector3(1.04, 0.22, 1.8)), grey, _xf(Vector3(0, 0.32, 0.02)), "Base")
			Toon.add(c, Toon.box(Vector3(0.92, 0.1, 1.68)), grey.duplicate(), _xf(Vector3(0, 0.47, 0.02)), "Step")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.box(Vector3(0.03, 0.08, 1.7)), p, _xf(Vector3(side * 0.525, 0.32, 0.02)), "Stripe")
			Toon.add(c, Toon.tube(0.36, 0.4, 0.1, 24), black, _xf(Vector3(0, 0.56, -0.56)), "Rim")
			var dome := Toon.add(c, Toon.ball(0.33, 14, 24), red, _xf(Vector3(0, 0.6, -0.56)), "Dome")
			dome.scale = Vector3(1.0, 0.62, 1.0)
			Toon.add(c, Toon.box(Vector3(0.1, 0.03, 0.1)), _c(Color("ffd9d9"), 0.2, 0.6), _xf(Vector3(-0.12, 0.79, -0.66), Vector3(0.3, 0, -0.3)), "Shine")
			Toon.add(c, Toon.box(Vector3(0.05, 0.03, 0.05)), _c(Color("ffd9d9"), 0.2, 0.6), _xf(Vector3(-0.02, 0.8, -0.72), Vector3(0.3, 0, -0.2)), "Shine2")
			Toon.add(c, Toon.box(Vector3(0.5, 0.3, 0.32)), m.metal, _xf(Vector3(0, 0.6, 0.8)), "Engine")
			# A coin slot on the engine cover.
			Toon.add(c, Toon.box(Vector3(0.16, 0.02, 0.04)), black, _xf(Vector3(0, 0.76, 0.76)), "CoinSlot")
			Toon.add(c, Toon.box(Vector3(1.16, 0.12, 0.14)), black, _xf(Vector3(0, 0.26, 0.94)), "RearBumper")
			Toon.add(c, Toon.box(Vector3(1.12, 0.1, 0.14)), black, _xf(Vector3(0, 0.24, -0.94)), "FrontBumper")
		"sofa":
			var cushion := _c(m.paint_c, 0.1)
			var fabric := _c(m.paint_c.darkened(0.25), 0.05)
			Toon.add(c, Toon.soft_box(Vector3(1.12, 0.26, 1.3), 4.0), fabric, _xf(Vector3(0, 0.34, 0.05)), "Base")
			Toon.add(c, Toon.soft_box(Vector3(1.0, 0.12, 0.9), 3.0), cushion, _xf(Vector3(0, 0.52, -0.05)), "Cushion")
			Toon.add(c, Toon.soft_box(Vector3(1.12, 0.46, 0.26), 4.0), fabric, _xf(Vector3(0, 0.68, 0.66), Vector3(-0.12, 0, 0)), "Back")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.2, 0.3, 1.2), 3.0), cushion, _xf(Vector3(side * 0.56, 0.6, 0.08)), "Arm")
				Toon.add(c, Toon.tube(0.04, 0.03, 0.12, 8), _c(Color("8a5a32")), _xf(Vector3(side * 0.44, 0.18, -0.55)), "Foot")
			# A throw pillow, slightly squashed.
			var pillow := Toon.add(c, Toon.soft_box(Vector3(0.3, 0.3, 0.1), 3.0), _c(Color("ffd23f"), 0.1), _xf(Vector3(0.32, 0.66, 0.5), Vector3(-0.3, 0.2, 0.15)), "Pillow")
			pillow.scale = Vector3(1.0, 0.9, 1.0)
		"lantern_cart":
			# Kip's and Robin's shepherding: a little wooden hay cart with round
			# wooden sides, straw and a rolled fleece aboard, a brass bell on the
			# nose, and a warm lantern swinging from a crook at the back.
			var wood := _c(Color("a8713f"), 0.0)
			var dark_wood := _c(Color("74492a"), 0.0)
			var straw := _c(Color("eec75a"), 0.0)
			var brass := Toon.mat(Color("f0b93a"), 3.0, 1.0, 0.1)
			Toon.add(c, Toon.box(Vector3(0.96, 0.08, 1.9)), dark_wood, _xf(Vector3(0, 0.26, 0.02)), "Deck")
			for side: float in [-1.0, 1.0]:
				# Two planks a side with a painted top rail, on stubby posts.
				for i in 2:
					Toon.add(c, Toon.soft_box(Vector3(0.06, 0.12, 1.9), 8.0), wood, _xf(Vector3(side * (0.47 + i * 0.025), 0.36 + i * 0.14, 0.02), Vector3(0, 0, -side * 0.16)), "Plank")
				Toon.add(c, Toon.soft_box(Vector3(0.09, 0.07, 1.98), 6.0), p, _xf(Vector3(side * 0.53, 0.6, 0.02)), "Rail")
				for z: float in [-0.84, -0.2, 0.9]:
					Toon.add(c, Toon.box(Vector3(0.08, 0.42, 0.08)), dark_wood, _xf(Vector3(side * 0.53, 0.42, z), Vector3(0, 0, -side * 0.12)), "Post")
			# Front board: three planks, the bell on a peg.
			for i in 3:
				Toon.add(c, Toon.soft_box(Vector3(1.0, 0.13, 0.07), 8.0), wood, _xf(Vector3(0, 0.33 + i * 0.145, -0.97 - i * 0.025), Vector3(0.14, 0, 0)), "Front")
			Toon.add(c, Toon.tube(0.1, 0.17, 0.2, 16), brass, _xf(Vector3(0, 0.42, -1.13)), "Bell")
			Toon.add(c, Toon.ball(0.1, 8, 14), brass, _xf(Vector3(0, 0.52, -1.13)), "BellTop")
			Toon.add(c, Toon.ball(0.045, 8, 10), dark_wood, _xf(Vector3(0, 0.31, -1.13)), "Clapper")
			# Straw heaped in the nose and behind the seat.
			for at: Array in [[Vector3(0, 0.44, -0.68), Vector3(1.55, 0.62, 0.95)], [Vector3(0, 0.46, 0.84), Vector3(1.5, 0.75, 0.6)]]:
				var heap := Toon.add(c, Toon.ball(0.28, 10, 18), straw, _xf(at[0]), "Straw")
				heap.scale = at[1]
			for i in 14:
				var front := i < 8
				Toon.add(c, Toon.box(Vector3(0.016, 0.2, 0.016)), straw, _xf(
					Vector3(-0.36 + fmod(i * 0.31, 0.74), 0.6, (-0.78 + fmod(i * 0.17, 0.26)) if front else (0.78 + fmod(i * 0.13, 0.16))),
					Vector3(sin(i * 2.1) * 0.8, 0, cos(i * 1.7) * 0.9)), "Stalk")
			# A rolled fleece tied on behind.
			for i in 5:
				Toon.add(c, Toon.ball(0.13, 8, 12), _c(Color("fbf6ea"), 0.0), _xf(Vector3(-0.3 + i * 0.12, 0.7 + 0.025 * (i % 2), 0.9)), "Fleece")
			# The crook and its lantern.
			var crook := PackedVector3Array([Vector3(0.44, 0.25, 0.9), Vector3(0.45, 0.9, 0.93), Vector3(0.45, 1.5, 0.95)])
			for i in 9:
				var a := PI * (i + 1) / 9.0
				crook.append(Vector3(0.45, 1.5 + sin(a) * 0.17, 0.95 + (1.0 - cos(a)) * 0.17))
			var radii: Array = []
			for q in crook:
				radii.append(0.032)
			Toon.add(c, Toon.sweep(crook, radii, 10), dark_wood, Transform3D.IDENTITY, "Crook")
			var hang: Vector3 = crook[-1]
			Toon.add(c, Toon.tube(0.01, 0.01, 0.12, 6), d, _xf(hang + Vector3(0, -0.06, 0)), "Link")
			for y: float in [-0.12, -0.36]:
				Toon.add(c, Toon.box(Vector3(0.19, 0.035, 0.19)), d, _xf(hang + Vector3(0, y, 0)), "Frame")
			Toon.add(c, Toon.ball(0.1, 10, 16), Toon.mat(Color("ffd27a"), 2.0, 0.2, 1.0), _xf(hang + Vector3(0, -0.24, 0)), "Glow")
		"leap_star":
			# The Leap Star: a huge plump golden star, glowing, lying flat so you
			# ride it point first. A painted star cradles underneath.
			var gold := Toon.mat(Color("ffc933"), 3.0, 0.25, 0.2, 0.4)
			var flat := Basis(Vector3.RIGHT, -PI * 0.5)   # (its top point leads the way)
			Toon.add(c, SoftToon.star(1.32, 0.68, 0.22), gold, Transform3D(flat, Vector3(0, 0.42, 0.08)), "Star")
			var cream := Toon.mat(Color("ffe27a"), 2.0, 0.3, 0.3, 0.4)
			Toon.add(c, SoftToon.star(0.98, 0.5, 0.24), cream, Transform3D(flat, Vector3(0, 0.45, 0.08)), "Inner")
			Toon.add(c, Toon.soft_box(Vector3(0.6, 0.22, 0.4), 5.0), gold, _xf(Vector3(0, 0.54, 0.76)), "Tail")
			Toon.add(c, SoftToon.star(1.18, 0.6, 0.2), p, Transform3D(flat, Vector3(0, 0.29, 0.08)), "Under")
			# Twinkles on the points.
			var shine := Toon.mat(Color("fff6cf"), 0.0, 0.2, 1.0)
			for i in 5:
				var a := PI / 2.0 + TAU * i / 5.0
				var at := Vector3(cos(a) * 1.1, 0.5, 0.08 - sin(a) * 1.1)
				for r: float in [0.0, PI * 0.5]:
					var tw := Toon.add(c, Toon.ball(0.075, 6, 8), shine, _xf(at, Vector3(0, a, r)), "Twinkle")
					tw.scale = Vector3(0.22, 1.5, 0.22)
			# Two starry eyes of light up front, for headlights.
			for side: float in [-1.0, 1.0]:
				Toon.add(c, SoftToon.star(0.1, 0.045, 0.03), shine, _xf(Vector3(side * 0.15, 0.555, -0.78), Vector3(-0.9, 0, 0)), "Light")
		"bulldozer":
			# A building-site bulldozer: big scooped blade on two rams, louvred
			# engine box, stack, warning stripes and a ripper claw behind.
			var yellow := _c(Color("f7b718"), 0.4)
			var black := _c(Color("24252b"), 0.3)
			var steel := _c(Color("c3cad6"), 0.8)
			Toon.add(c, Toon.soft_box(Vector3(0.94, 0.34, 1.7), 8.0), yellow, _xf(Vector3(0, 0.4, 0.1)), "Frame")
			Toon.add(c, Toon.soft_box(Vector3(0.64, 0.32, 0.6), 8.0), yellow, _xf(Vector3(0, 0.56, -0.56)), "Hood")
			for i in 3:
				Toon.add(c, Toon.box(Vector3(0.48, 0.03, 0.03)), black, _xf(Vector3(0, 0.5 + i * 0.07, -0.87)), "Louvre")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.box(Vector3(0.03, 0.12, 1.5)), p, _xf(Vector3(side * 0.48, 0.42, 0.12)), "Stripe")
				# Push arms and hydraulic rams to the blade.
				Toon.add(c, Toon.box(Vector3(0.08, 0.1, 0.5)), black, _xf(Vector3(side * 0.34, 0.3, -0.98)), "Arm")
				Toon.add(c, Toon.tube(0.028, 0.028, 0.5, 8), steel, _xf(Vector3(side * 0.24, 0.56, -1.0), Vector3(PI * 0.5 - 0.3, 0, 0)), "Ram")
				Toon.add(c, Toon.tube(0.07, 0.07, 0.04, 14), _c(Color("fff4c0"), 0.4, 0.9), _xf(Vector3(side * 0.22, 0.74, -0.83), Vector3(PI * 0.5, 0, 0)), "Lamp")
			# The blade: four angled strips make the scoop, steel lip below.
			for s: Array in [[0.2, -1.36, 0.45], [0.35, -1.3, 0.12], [0.5, -1.29, -0.12], [0.64, -1.33, -0.42]]:
				Toon.add(c, Toon.box(Vector3(1.5, 0.17, 0.06)), yellow, _xf(Vector3(0, s[0], s[1]), Vector3(s[2], 0, 0)), "Blade")
			Toon.add(c, Toon.box(Vector3(1.54, 0.07, 0.1)), steel, _xf(Vector3(0, 0.12, -1.4), Vector3(0.5, 0, 0)), "Lip")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.06, 0.6, 0.2), 8.0), black, _xf(Vector3(side * 0.76, 0.42, -1.34)), "BladeEnd")
			for i in 5:   # hazard stripes along the top of the blade
				Toon.add(c, Toon.box(Vector3(0.12, 0.17, 0.02)), black, _xf(Vector3(-0.56 + i * 0.28, 0.64, -1.375), Vector3(-0.42, 0, 0.45)), "Hazard")
			Toon.add(c, Toon.tube(0.035, 0.035, 0.42, 10), black, _xf(Vector3(0.23, 0.88, -0.5)), "Stack")
			Toon.add(c, Toon.soft_box(Vector3(0.84, 0.34, 0.34), 8.0), yellow, _xf(Vector3(0, 0.62, 0.82)), "Tank")
			Toon.add(c, Toon.ball(0.07, 8, 12), _c(Color("ff9a1a"), 0.6, 0.8), _xf(Vector3(-0.28, 0.84, 0.82)), "Beacon")
			for x: float in [-0.3, 0.3]:   # ripper claws (either side of the exhaust)
				Toon.add(c, Toon.box(Vector3(0.07, 0.34, 0.08)), black, _xf(Vector3(x, 0.26, 1.06), Vector3(0.35, 0, 0)), "Claw")
		"armoured":
			# A tactical van cut down to kart size: slab sides, sloped bonnet,
			# barred headlights, ram bar, light bar and a spare wheel.
			var plate := _c(Color("3d4653"), 0.25)
			var deep := _c(Color("262c36"), 0.25)
			var black := _c(Color("15171c"), 0.3)
			Toon.add(c, Toon.soft_box(Vector3(1.06, 0.4, 1.86), 12.0), plate, _xf(Vector3(0, 0.42, 0.06)), "Hull")
			Toon.add(c, Toon.soft_box(Vector3(0.92, 0.2, 0.62), 12.0), plate, _xf(Vector3(0, 0.6, -0.56), Vector3(-0.16, 0, 0)), "Bonnet")
			for side: float in [-1.0, 1.0]:
				# High sides beside the driver, with bolts and a vision slit.
				Toon.add(c, Toon.soft_box(Vector3(0.08, 0.3, 1.02), 12.0), deep, _xf(Vector3(side * 0.5, 0.68, 0.46), Vector3(0, 0, side * 0.12)), "Side")
				Toon.add(c, Toon.box(Vector3(0.03, 0.06, 0.5)), black, _xf(Vector3(side * 0.55, 0.73, 0.4), Vector3(0, 0, side * 0.12)), "Slit")
				Toon.add(c, Toon.box(Vector3(0.03, 0.1, 1.6)), p, _xf(Vector3(side * 0.54, 0.4, 0.06)), "Stripe")
				for i in 4:
					Toon.add(c, Toon.ball(0.025, 6, 8), m.metal, _xf(Vector3(side * 0.545, 0.54, -0.1 + i * 0.3)), "Bolt")
				Toon.add(c, Toon.tube(0.09, 0.09, 0.05, 16), _c(Color("fff4c0"), 0.4, 0.9), _xf(Vector3(side * 0.34, 0.5, -0.9), Vector3(PI * 0.5, 0, 0)), "Headlight")
				for dx: float in [-0.04, 0.04]:
					Toon.add(c, Toon.box(Vector3(0.02, 0.2, 0.02)), black, _xf(Vector3(side * 0.34 + dx, 0.5, -0.95)), "Guard")
				# Ram bar uprights.
				Toon.add(c, Toon.box(Vector3(0.07, 0.4, 0.08)), black, _xf(Vector3(side * 0.16, 0.38, -1.06)), "RamPost")
				Toon.add(c, Toon.tube(0.03, 0.03, 0.46, 8), black, _xf(Vector3(side * 0.42, 0.92, 0.86)), "BarPost")
			for y: float in [0.24, 0.54]:
				Toon.add(c, Toon.tube(0.045, 0.045, 1.06 if y < 0.4 else 0.56, 10), black, _xf(Vector3(0, y, -1.1), Vector3(0, 0, PI * 0.5)), "RamBar")
			Toon.add(c, Toon.soft_box(Vector3(0.96, 0.4, 0.3), 12.0), plate, _xf(Vector3(0, 0.62, 0.88)), "Rear")
			Toon.add(c, Toon.soft_box(Vector3(0.94, 0.07, 0.16), 8.0), black, _xf(Vector3(0, 1.15, 0.86)), "Bar")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.34, 0.1, 0.13), 8.0), _c(Color("ff4040") if side < 0 else Color("4da0ff"), 0.6, 0.9), _xf(Vector3(side * 0.25, 1.22, 0.86)), "Light")
			Toon.add(c, Toon.tube(0.17, 0.17, 0.12, 18), black, _xf(Vector3(-0.28, 0.66, 1.08), Vector3(PI * 0.5, 0, 0)), "Spare")
			Toon.add(c, Toon.tube(0.07, 0.07, 0.13, 12), m.metal, _xf(Vector3(-0.28, 0.66, 1.09), Vector3(PI * 0.5, 0, 0)), "SpareHub")
		"dump_truck":
			# A dump truck: square yellow cab nose and a tipped bed heaped with
			# dirt right behind the driver.
			var yellow := _c(Color("ffc21f"), 0.4)
			var black := _c(Color("24252b"), 0.3)
			var dirt := _c(Color("7d5433"), 0.0)
			Toon.add(c, Toon.soft_box(Vector3(0.92, 0.26, 1.9), 8.0), black, _xf(Vector3(0, 0.32, 0.06)), "Frame")
			Toon.add(c, Toon.soft_box(Vector3(1.0, 0.36, 0.56), 8.0), yellow, _xf(Vector3(0, 0.52, -0.66)), "Nose")
			Toon.add(c, Toon.box(Vector3(0.46, 0.2, 0.04)), black, _xf(Vector3(0, 0.52, -0.94)), "Grille")
			for i in 3:
				Toon.add(c, Toon.box(Vector3(0.42, 0.025, 0.05)), m.chrome, _xf(Vector3(0, 0.46 + i * 0.06, -0.95)), "Slat")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.08, 0.08, 0.05, 16), _c(Color("fff4c0"), 0.4, 0.9), _xf(Vector3(side * 0.36, 0.54, -0.94), Vector3(PI * 0.5, 0, 0)), "Headlight")
				Toon.add(c, Toon.soft_box(Vector3(0.14, 0.2, 0.9), 8.0), yellow, _xf(Vector3(side * 0.46, 0.46, 0.04)), "Sill")
				Toon.add(c, Toon.box(Vector3(0.03, 0.08, 0.86)), p, _xf(Vector3(side * 0.54, 0.47, 0.04)), "Stripe")
			Toon.add(c, Toon.soft_box(Vector3(1.14, 0.14, 0.16), 6.0), black, _xf(Vector3(0, 0.25, -0.98)), "Bumper")
			# The bed, tipped back a little on its ram.
			var bed := Node3D.new()
			bed.name = "Bed"
			bed.position = Vector3(0, 0.62, 1.0)
			bed.rotation.x = 0.2
			c.add_child(bed)
			Toon.add(bed, Toon.box(Vector3(1.12, 0.06, 0.72)), yellow, _xf(Vector3(0, 0, 0)), "Floor")
			Toon.add(bed, Toon.box(Vector3(1.12, 0.4, 0.06)), yellow, _xf(Vector3(0, 0.2, -0.36), Vector3(-0.15, 0, 0)), "Headboard")
			Toon.add(bed, Toon.box(Vector3(1.12, 0.26, 0.05)), yellow, _xf(Vector3(0, 0.13, 0.36), Vector3(0.2, 0, 0)), "Tailgate")
			for side: float in [-1.0, 1.0]:
				Toon.add(bed, Toon.box(Vector3(0.05, 0.34, 0.74)), yellow, _xf(Vector3(side * 0.57, 0.16, 0), Vector3(0, 0, -side * 0.1)), "Side")
				for z: float in [-0.2, 0.1]:
					Toon.add(bed, Toon.box(Vector3(0.04, 0.3, 0.05)), black, _xf(Vector3(side * 0.6, 0.15, z), Vector3(0, 0, -side * 0.1)), "Rib")
			var heap := Toon.add(bed, Toon.ball(0.4, 10, 14), dirt, _xf(Vector3(0, 0.24, 0)), "Dirt")
			heap.scale = Vector3(1.32, 0.62, 0.84)
			for i in 7:
				Toon.add(bed, Toon.ball(0.07 + 0.02 * (i % 3), 5, 7), _c(Color("94683f") if i % 2 else Color("6b4629"), 0.0), _xf(Vector3(-0.4 + fmod(i * 0.29, 0.8), 0.4 - 0.1 * absf(sin(i * 1.3)), -0.16 + fmod(i * 0.19, 0.34))), "Clod")
			Toon.add(c, Toon.tube(0.05, 0.05, 0.34, 10), m.chrome, _xf(Vector3(0, 0.46, 0.78), Vector3(0.3, 0, 0)), "Ram")
		"school_bus":
			# The yellow school bus off the streets of Arena Cards: long bonnet,
			# black rub rails, a row of windows in the back half, stop sign out.
			var yellow := _c(Color("ffb910"), 0.5)
			var black := _c(Color("1d1e24"), 0.3)
			var glass := _c(Color("8fd0ee"), 0.9, 0.1)
			Toon.add(c, Toon.soft_box(Vector3(1.02, 0.36, 1.9), 10.0), yellow, _xf(Vector3(0, 0.42, 0.06)), "Body")
			Toon.add(c, Toon.soft_box(Vector3(0.76, 0.24, 0.56), 6.0), yellow, _xf(Vector3(0, 0.62, -0.68)), "Bonnet")
			Toon.add(c, Toon.box(Vector3(0.5, 0.22, 0.04)), black, _xf(Vector3(0, 0.56, -0.95)), "Grille")
			for i in 4:
				Toon.add(c, Toon.box(Vector3(0.03, 0.2, 0.05)), m.chrome, _xf(Vector3(-0.18 + i * 0.12, 0.56, -0.96)), "Bar")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.085, 0.085, 0.05, 16), _c(Color("fff4c0"), 0.4, 0.9), _xf(Vector3(side * 0.39, 0.52, -0.9), Vector3(PI * 0.5, 0, 0)), "Headlight")
				for y: float in [0.34, 0.5]:
					Toon.add(c, Toon.box(Vector3(0.03, 0.035, 1.7)), black, _xf(Vector3(side * 0.515, y, 0.08)), "RubRail")
				Toon.add(c, Toon.box(Vector3(0.03, 0.07, 1.6)), p, _xf(Vector3(side * 0.515, 0.42, 0.08)), "Stripe")
			Toon.add(c, Toon.soft_box(Vector3(1.14, 0.13, 0.14), 6.0), black, _xf(Vector3(0, 0.25, -0.98)), "Bumper")
			# The back half still has its roof and windows.
			Toon.add(c, Toon.soft_box(Vector3(1.0, 0.56, 0.56), 8.0), yellow, _xf(Vector3(0, 0.82, 0.92)), "Cabin")
			Toon.add(c, Toon.soft_box(Vector3(1.02, 0.1, 0.6), 4.0), _c(Color("fff6e0"), 0.3), _xf(Vector3(0, 1.1, 0.92)), "Roof")
			for side: float in [-1.0, 1.0]:
				for z: float in [0.79, 1.04]:
					Toon.add(c, Toon.soft_box(Vector3(0.03, 0.2, 0.19), 8.0), glass, _xf(Vector3(side * 0.5, 0.9, z)), "Window")
				Toon.add(c, Toon.soft_box(Vector3(0.28, 0.2, 0.03), 8.0), glass, _xf(Vector3(side * 0.22, 0.9, 1.2)), "RearWindow")
				Toon.add(c, Toon.ball(0.045, 8, 12), _c(Color("ff3b30"), 0.5, 0.9), _xf(Vector3(side * 0.38, 1.06, 1.18)), "Flasher")
			# STOP sign on its arm, kerb side.
			Toon.add(c, Toon.box(Vector3(0.2, 0.025, 0.025)), black, _xf(Vector3(-0.6, 0.72, 0.62)), "SignArm")
			Toon.add(c, Toon.tube(0.135, 0.135, 0.03, 8), _c(Color("ffffff"), 0.1), _xf(Vector3(-0.78, 0.72, 0.62), Vector3(PI * 0.5, PI / 8.0, 0)), "SignRim")
			Toon.add(c, Toon.tube(0.115, 0.115, 0.036, 8), _c(Color("e0262c"), 0.2), _xf(Vector3(-0.78, 0.72, 0.62), Vector3(PI * 0.5, PI / 8.0, 0)), "Sign")
			Toon.add(c, Toon.box(Vector3(0.14, 0.035, 0.042)), _c(Color("ffffff"), 0.1), _xf(Vector3(-0.78, 0.72, 0.62)), "SignBar")
		_:  # classic
			Toon.add(c, Toon.soft_box(Vector3(0.92, 0.3, 1.7), 5.0), p, _xf(Vector3(0, 0.34, 0)), "Tub")
			Toon.add(c, Toon.soft_box(Vector3(0.7, 0.26, 0.62), 4.0), p, _xf(Vector3(0, 0.46, -0.56), Vector3(-0.22, 0, 0)), "Nose")
			for side: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.26, 0.22, 0.86), 4.0), p, _xf(Vector3(side * 0.5, 0.33, 0.06)), "Pod")
			Toon.add(c, Toon.soft_box(Vector3(1.18, 0.12, 0.16), 6.0), d, _xf(Vector3(0, 0.24, -0.96)), "FrontBumper")
			Toon.add(c, Toon.soft_box(Vector3(1.22, 0.14, 0.16), 6.0), d, _xf(Vector3(0, 0.28, 0.93)), "RearBumper")
			Toon.add(c, Toon.soft_box(Vector3(0.5, 0.3, 0.32), 5.0), m.metal, _xf(Vector3(0, 0.52, 0.8)), "Engine")


# --- Wheels ------------------------------------------------------------------------
# Built into `w` (the node that spins about X), radius r, width wide.

static func build_wheel(id: String, w: Node3D, r: float, wide: float, m: Dictionary) -> void:
	if OriginalWheels.build(id, w, r, wide, m):
		Toon.merge(w)   # (studs, sprinkles, spokes: dozens of little pieces)
		return
	var side := Basis(Vector3.BACK, PI * 0.5)   # cylinders lie along X
	match id:
		"slicks":
			Toon.add(w, Toon.tube(r, r, wide, 24), m.tyre, Transform3D(side, Vector3.ZERO), "Tyre")
			Toon.add(w, Toon.tube(r * 0.62, r * 0.62, wide + 0.02, 16), m.chrome, Transform3D(side, Vector3.ZERO), "Rim")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.9, 0.05)), m.dark, Transform3D.IDENTITY, "Spoke")
		"monster":
			Toon.add(w, Toon.tube(r * 0.9, r * 0.9, wide, 20), m.tyre, Transform3D(side, Vector3.ZERO), "Tyre")
			for i in 12:
				var a := TAU * i / 12.0
				Toon.add(w, Toon.box(Vector3(wide, r * 0.18, r * 0.22)), m.tyre, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, cos(a), sin(a)) * r * 0.9), "Tread")
			Toon.add(w, Toon.tube(r * 0.45, r * 0.45, wide + 0.02, 12), m.hub, Transform3D(side, Vector3.ZERO), "Hub")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.6, 0.07)), m.dark, Transform3D.IDENTITY, "Spoke")
		"pucks":
			Toon.add(w, Toon.tube(r, r, wide, 24), _c(Color("15151a"), 0.5), Transform3D(side, Vector3.ZERO), "Puck")
			Toon.add(w, Toon.tube(r * 1.01, r * 1.01, wide * 0.3, 24), _c(Color("2a2a33"), 0.2), Transform3D(side, Vector3.ZERO), "Ridge")
			Toon.add(w, Toon.tube(r * 0.35, r * 0.35, wide + 0.02, 12), m.hub, Transform3D(side, Vector3.ZERO), "Dot")
			Toon.add(w, Toon.box(Vector3(wide + 0.03, r * 0.5, 0.05)), m.hub, Transform3D.IDENTITY, "Spoke")
		"bubbles":
			var b := Toon.add(w, Toon.ball(r, 12, 20), _glass(Color(0.7, 0.95, 1.0, 0.45)), Transform3D.IDENTITY, "Bubble")
			b.scale = Vector3(wide / (r * 2.0) * 1.6, 1.0, 1.0)
			Toon.add(w, Toon.tube(r * 0.4, r * 0.4, wide * 0.8, 12), Toon.mat(Color("f4fbff"), 2.0, 1.0), Transform3D(side, Vector3.ZERO), "Core")
			Toon.add(w, Toon.box(Vector3(wide * 0.84, r * 1.5, 0.05)), Toon.mat(Color("7fe3ff"), 2.0, 1.0, 0.2), Transform3D.IDENTITY, "Spoke")
		"cardboard":
			Toon.add(w, Toon.tube(r, r, wide, 20), _c(Color("c9a27a"), 0.0), Transform3D(side, Vector3.ZERO), "Roll")
			Toon.add(w, Toon.tube(r * 0.82, r * 0.82, wide + 0.02, 20), _c(Color("f3ead2"), 0.0), Transform3D(side, Vector3.ZERO), "Plate")
			for a: float in [0.0, PI * 0.5]:
				Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 1.5, 0.035)), _c(Color("23232b"), 0.0), Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO), "Ink")
		"seeds":
			var s := Toon.add(w, Toon.ball(r, 12, 20), _c(Color("d9a05a"), 0.4), Transform3D.IDENTITY, "Seed")
			s.scale = Vector3(wide / (r * 2.0) * 1.5, 1.0, 1.0)
			Toon.add(w, Toon.tube(r * 0.42, r * 0.42, wide + 0.02, 12), _c(Color("5fc24a"), 0.3), Transform3D(side, Vector3.ZERO), "Leaf")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.7, 0.05)), _c(Color("3d8a2e")), Transform3D.IDENTITY, "Spoke")
		"tokens":
			var gold := Toon.mat(Color("ffcf3a"), 3.0, 1.0, 0.15)
			Toon.add(w, Toon.tube(r, r, wide, 28), gold, Transform3D(side, Vector3.ZERO), "Coin")
			Toon.add(w, Toon.tube(r * 0.8, r * 0.8, wide + 0.02, 28), Toon.mat(Color("f2b52a"), 3.0, 1.0, 0.1), Transform3D(side, Vector3.ZERO), "Face")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.9, r * 0.22)), Toon.mat(Color("fff2a8"), 2.0, 1.0, 0.3), Transform3D.IDENTITY, "Mark")
		"casters":
			Toon.add(w, Toon.tube(r, r, wide, 20), _c(Color("3a3a44"), 0.4), Transform3D(side, Vector3.ZERO), "Tyre")
			Toon.add(w, Toon.tube(r * 0.55, r * 0.55, wide + 0.02, 12), m.chrome, Transform3D(side, Vector3.ZERO), "Cap")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.6, 0.05)), m.dark, Transform3D.IDENTITY, "Spoke")
		_:  # standard
			Toon.add(w, Toon.tube(r, r, wide, 20), m.tyre, Transform3D(side, Vector3.ZERO), "Tyre")
			Toon.add(w, Toon.tube(r * 0.5, r * 0.5, wide + 0.02, 12), m.hub, Transform3D(side, Vector3.ZERO), "Hub")
			Toon.add(w, Toon.box(Vector3(wide + 0.04, r * 0.7, 0.06)), m.dark, Transform3D.IDENTITY, "Spoke")


# --- Exhausts ----------------------------------------------------------------------
# Built into `c` behind the seat. Returns where the boost flames come out
# (one or two points, chassis space).

static func build_exhaust(id: String, c: Node3D, m: Dictionary) -> Array[Vector3]:
	match id:
		"rocket":
			Toon.add(c, Toon.tube(0.15, 0.22, 0.34, 20), m.metal, _xf(Vector3(0, 0.66, 1.06), Vector3(PI * 0.5 - 0.2, 0, 0)), "Nozzle")
			var ring := TorusMesh.new()
			ring.inner_radius = 0.2
			ring.outer_radius = 0.25
			Toon.add(c, ring, _c(Color("e8343a"), 0.6), _xf(Vector3(0, 0.7, 1.2), Vector3(PI * 0.5 - 0.2, 0, 0)), "Ring")
			return [Vector3(0, 0.72, 1.26)]
		"muffler":
			Toon.add(c, Toon.capsule(0.12, 0.52), m.metal, _xf(Vector3(0.36, 0.4, 0.95), Vector3(PI * 0.5, 0, 0)), "Muffler")
			Toon.add(c, Toon.tube(0.05, 0.05, 0.14, 10), m.chrome, _xf(Vector3(0.36, 0.4, 1.24), Vector3(PI * 0.5, 0, 0)), "Tip")
			return [Vector3(0.36, 0.4, 1.32)]
		"goal_horn":
			Toon.add(c, Toon.tube(0.03, 0.03, 0.36, 8), m.metal, _xf(Vector3(-0.22, 0.86, 0.9)), "Post")
			Toon.add(c, Toon.ball(0.1, 10, 14), _c(Color("ff3a3a"), 0.6, 0.7), _xf(Vector3(-0.22, 1.08, 0.9)), "GoalLight")
			var brass := Toon.mat(Color("e0a83a"), 3.0, 1.0)
			Toon.add(c, Toon.tube(0.05, 0.05, 0.4, 10), brass, _xf(Vector3(0.2, 0.62, 0.98), Vector3(PI * 0.5 - 0.25, 0, 0)), "HornPipe")
			Toon.add(c, Toon.tube(0.06, 0.18, 0.18, 16), brass, _xf(Vector3(0.2, 0.68, 1.22), Vector3(PI * 0.5 - 0.25, 0, 0)), "Bell")
			return [Vector3(0.2, 0.7, 1.32)]
		"vents":
			var white := Toon.mat(Color("f4fbff"), 3.0, 1.0, 0.0, 0.6)
			var glow := Toon.mat(Color("7fe3ff"), 2.0, 1.0, 0.8)
			var pts: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.11, 0.11, 0.3, 18), white, _xf(Vector3(s * 0.24, 0.62, 1.0), Vector3(PI * 0.5, 0, 0)), "Turbine")
				Toon.add(c, Toon.tube(0.08, 0.08, 0.31, 18), glow, _xf(Vector3(s * 0.24, 0.62, 1.0), Vector3(PI * 0.5, 0, 0)), "Glow")
				pts.append(Vector3(s * 0.24, 0.62, 1.18))
			return pts
		"boombox":
			Toon.add(c, Toon.soft_box(Vector3(0.7, 0.34, 0.24), 6.0), m.dark, _xf(Vector3(0, 0.66, 1.0)), "Box")
			Toon.add(c, Toon.tube(0.02, 0.02, 0.5, 6), m.metal, _xf(Vector3(0, 0.88, 1.0), Vector3(0, 0, PI * 0.5)), "Handle")
			var pts: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.12, 0.12, 0.04, 18), _c(Color("3a3a48"), 0.3), _xf(Vector3(s * 0.18, 0.66, 1.12), Vector3(PI * 0.5, 0, 0)), "Cone")
				Toon.add(c, Toon.tube(0.05, 0.05, 0.05, 12), m.paint, _xf(Vector3(s * 0.18, 0.66, 1.13), Vector3(PI * 0.5, 0, 0)), "Centre")
				pts.append(Vector3(s * 0.18, 0.66, 1.18))
			return pts
		"watering_can":
			var green := _c(Color("4fae4a"), 0.5)
			var can := Toon.add(c, Toon.tube(0.16, 0.17, 0.3, 18), green, _xf(Vector3(-0.15, 0.62, 0.92)), "Can")
			can.name = "Can"
			Toon.add(c, Toon.tube(0.03, 0.04, 0.55, 8), green, _xf(Vector3(0.05, 0.72, 1.12), Vector3(PI * 0.5 - 0.6, 0, 0)), "Spout")
			Toon.add(c, Toon.tube(0.09, 0.04, 0.08, 14), _c(Color("3d8a2e"), 0.4), _xf(Vector3(0.05, 0.88, 1.34), Vector3(PI * 0.5 - 0.6, 0, 0)), "Rose")
			return [Vector3(0.05, 0.92, 1.4)]
		"confetti":
			Toon.add(c, Toon.tube(0.13, 0.15, 0.5, 18), _c(Color("ff4fb3"), 0.6), _xf(Vector3(0, 0.74, 1.0), Vector3(PI * 0.5 - 0.55, 0, 0)), "Barrel")
			for i in 3:
				Toon.add(c, Toon.tube(0.155, 0.155, 0.05, 18), _c(Color("fff27a"), 0.6), _xf(Vector3(0, 0.66 + i * 0.07, 0.9 + i * 0.1), Vector3(PI * 0.5 - 0.55, 0, 0)), "Stripe")
			Toon.add(c, Toon.soft_box(Vector3(0.32, 0.16, 0.3), 4.0), m.dark, _xf(Vector3(0, 0.5, 0.86)), "Mount")
			return [Vector3(0, 0.92, 1.24)]
		_:  # twin
			var pts: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.06, 0.07, 0.34, 12), m.metal, _xf(Vector3(s * 0.2, 0.62, 1.0), Vector3(PI * 0.5 - 0.35, 0, 0)), "Exhaust")
				pts.append(Vector3(s * 0.2, 0.68, 1.16))
			return pts
