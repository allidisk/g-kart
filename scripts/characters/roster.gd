class_name Roster
extends RefCounted
## Every playable character. Stats are 1-5 (speed, acceleration, handling,
## weight, mini-turbo) and still to be balanced.

## Karts in a race.
const GRID := 12


static func all() -> Array[CharacterDef]:
	var out: Array[CharacterDef] = []
	out.append(_def("share_dude", "Share Dude", "Share Simulator",
		"res://characters/share_dude/share_dude_driver.gd", Color("3a8dff"), Color("2b1d55"), 3, 3, 3, 3, 3))
	out.append(_def("aero_guard", "Aero Guard", "Project Echo",
		"res://characters/aero_guard/aero_guard_driver.gd", Color("1d4fae"), Color("f2c230"), 3, 2, 4, 3, 4))
	out.append(_def("orange_guy", "Orange Guy", "Bingit Hockey",
		"res://characters/orange_guy/orange_guy_driver.gd", Color("ff8c12"), Color("2b2f3a"), 3, 4, 3, 2, 3))
	out.append(_def("blue_guy", "Blue Guy", "Bingit Hockey",
		"res://characters/blue_guy/blue_guy_driver.gd", Color("3356e0"), Color("1b1f3a"), 4, 2, 3, 3, 2))
	out.append(_def("gobby", "Gobby", "Bingit Hockey",
		"res://characters/gobby/gobby_driver.gd", Color("6cc43a"), Color("7a3d12"), 2, 5, 4, 1, 4))
	out.append(_def("drakos", "Drakos", "Bingit Hockey",
		"res://characters/drakos/drakos_driver.gd", Color("6f7178"), Color("e0281e"), 4, 2, 2, 5, 1))
	out.append(_def("hop", "Hop", "Project Hop",
		"res://characters/hop/hop_driver.gd", Color("2dd99b"), Color("2a78d8"), 3, 4, 4, 2, 3))
	out.append(_def("binn", "Binn", "Project Hop",
		"res://characters/binn/binn_driver.gd", Color("4a4a4a"), Color("dcd65a"), 3, 3, 2, 4, 3))
	out.append(_def("captain", "Captain", "Project Seedling",
		"res://characters/captain/captain_driver.gd", Color("7cc45a"), Color("e8833a"), 2, 4, 4, 3, 2))
	out.append(_def("tingot", "Tingot", "Tingot Clicker",
		"res://characters/tingot/tingot_driver.gd", Color("c87eb0"), Color("4b66a0"), 4, 3, 3, 2, 3))
	out.append(_def("contestant", "Contestant", "Tingot Clicker",
		"res://characters/contestant/contestant_driver.gd", Color("1aa3b8"), Color("5a3a22"), 3, 3, 3, 3, 3))
	out.append(_def("helbob", "Helbob", "Tingot Clicker",
		"res://characters/helbob/helbob_driver.gd", Color("5ad19c"), Color("2b2f3a"), 2, 3, 3, 4, 4))
	out.append(_def("arlo", "Arlo", "Arlo the Robot",
		"res://characters/arlo/arlo_driver.gd", Color("db2424"), Color("496dff"), 4, 3, 4, 2, 3))
	out.append(_def("zip", "Zip", "Arlo the Robot",
		"res://characters/arlo/zip_driver.gd", Color("49b624"), Color("ff6d00"), 2, 5, 4, 1, 4))
	out.append(_def("servo", "Dr. Servo", "Arlo the Robot",
		"res://characters/arlo/servo_driver.gd", Color("249292"), Color("ffb624"), 4, 2, 2, 4, 3))
	# The four you unlock by finishing races (see Unlocks).
	out.append(_def("kip", "Kip", "Small Round World",
		"res://characters/kip/kip_driver.gd", Color("e8694a"), Color("f2cf74"), 2, 4, 5, 1, 3))
	out.append(_def("construction", "Construction", "Arena Cards",
		"res://characters/construction/construction_driver.gd", Color("f2a81e"), Color("33343a"), 3, 2, 2, 5, 3))
	out.append(_def("swat", "Swat", "Arena Cards",
		"res://characters/swat/swat_driver.gd", Color("4d5f7a"), Color("1b1e26"), 4, 3, 3, 4, 1))
	out.append(_def("robin", "Robin", "Small Round World",
		"res://characters/robin/robin_driver.gd", Color("6d5bd6"), Color("35295e"), 4, 1, 3, 3, 5))
	# The people who make the games (characters/devs): unlocked last.
	out.append(_def("jojo", "Jojo", "G-Block Games",
		"res://characters/devs/jojo_driver.gd", Color("4a4fd0"), Color("2a2b33"), 4, 5, 1, 2, 5))
	out.append(_def("nai", "Nai", "G-Block Games",
		"res://characters/devs/nai_driver.gd", Color("ff6fb5"), Color("7a2355"), 5, 4, 2, 1, 2))
	out.append(_def("twan", "Twan", "G-Block Games",
		"res://characters/devs/twan_driver.gd", Color("2f8a55"), Color("c4571f"), 2, 2, 5, 4, 3))
	out.append(_def("hendrix", "Hendrix", "G-Block Games",
		"res://characters/devs/hendrix_driver.gd", Color("b5cc3a"), Color("3d4030"), 5, 3, 3, 3, 4))
	out.append(_def("elec", "Elec", "G-Block Games",
		"res://characters/devs/elec_driver.gd", Color("d8262c"), Color("22222a"), 3, 2, 4, 3, 2))
	return out


## The ones this player can pick (see Unlocks).
static func open() -> Array[CharacterDef]:
	return all().filter(func(d: CharacterDef) -> bool: return Unlocks.is_open("driver", d.id))


## Who races: `who` (the players, always in) plus CPU rivals picked at random
## from the open drivers, GRID in all. In roster order.
static func field(who: Array) -> Array[CharacterDef]:
	var rivals := open().map(func(d: CharacterDef) -> String: return d.id)
	rivals = rivals.filter(func(id: String) -> bool: return not id in who)
	rivals.shuffle()
	var ids: Array = who + rivals.slice(0, maxi(GRID - who.size(), 0))
	return all().filter(func(d: CharacterDef) -> bool: return d.id in ids)


static func find(id: String) -> CharacterDef:
	for d in all():
		if d.id == id:
			return d
	return all()[0]


static func _def(id: String, name: String, game: String, script_path: String, paint: Color, trim: Color,
		spd: int, acc: int, hnd: int, wgt: int, trb: int) -> CharacterDef:
	var d := CharacterDef.new()
	d.id = id
	d.display_name = name
	d.from_game = game
	d.driver_script = load(script_path)
	d.kart_paint = paint
	d.kart_trim = trim
	d.speed = spd
	d.acceleration = acc
	d.handling = hnd
	d.weight = wgt
	d.turbo = trb
	return d
