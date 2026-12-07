class_name Roster
extends RefCounted
## Every playable character. Stats are 1-5 (speed, acceleration, handling,
## weight, mini-turbo) and still to be balanced.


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
	return out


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
