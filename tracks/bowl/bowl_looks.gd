## (Copied from Share Simulator's scripts/cosmetics/cosmetics.gd for the giant dudes.)
extends RefCounted
## Character customisation: the catalogue and how to dress a character.
## Used here only to dress the giant dudes round Share Bowl.
##
## A "look" is a small Dictionary saved per player and sent to the lobby:
##   {"outfit": int, "skin": int, "eyes": int, "hat": String, "extra": String}
## Outfit colours are first come, first served in a lobby (the host checks).
##
## Every colour follows the art rule: base + shadow + outline per element.
## Hats and extras are built from simple shapes, placed on the head bone
## (head-bone space: +Y up, -Z is the face; the head's top is ~0.78 up).

const OUTLINE := Color(0.141, 0.071, 0.310)

## Outfit colours: [name, base, shadow].
const OUTFITS := [
	["BLUE", Color(0.227, 0.553, 1.0), Color(0.482, 0.247, 0.894)],
	["RED", Color(1.0, 0.290, 0.353), Color(0.690, 0.125, 0.478)],
	["GREEN", Color(0.290, 0.878, 0.416), Color(0.122, 0.604, 0.541)],
	["YELLOW", Color(1.0, 0.824, 0.227), Color(1.0, 0.478, 0.165)],
	["PURPLE", Color(0.706, 0.361, 1.0), Color(0.353, 0.165, 0.753)],
	["ORANGE", Color(1.0, 0.541, 0.165), Color(0.816, 0.188, 0.353)],
	["PINK", Color(1.0, 0.471, 0.780), Color(0.780, 0.220, 0.620)],
	["TEAL", Color(0.180, 0.820, 0.800), Color(0.120, 0.450, 0.700)],
	["LIME", Color(0.760, 1.0, 0.250), Color(0.300, 0.760, 0.300)],
	["SKY", Color(0.560, 0.860, 1.0), Color(0.380, 0.520, 0.950)],
	["WHITE", Color(0.950, 0.950, 1.0), Color(0.650, 0.600, 0.900)],
	["BLACK", Color(0.260, 0.220, 0.380), Color(0.150, 0.110, 0.260)],
]

## Skin tones: [name, base, shadow].
const SKINS := [
	["PEACH", Color(1.0, 0.761, 0.608), Color(1.0, 0.369, 0.541)],
	["PALE", Color(1.0, 0.880, 0.800), Color(0.950, 0.560, 0.640)],
	["TAN", Color(0.900, 0.620, 0.420), Color(0.820, 0.330, 0.400)],
	["OLIVE", Color(0.780, 0.640, 0.420), Color(0.560, 0.400, 0.330)],
	["BROWN", Color(0.620, 0.400, 0.260), Color(0.450, 0.220, 0.250)],
	["DEEP", Color(0.420, 0.260, 0.180), Color(0.300, 0.140, 0.200)],
	["LAVENDER", Color(0.780, 0.680, 1.0), Color(0.560, 0.400, 0.900)],
	["MINT", Color(0.620, 1.0, 0.780), Color(0.300, 0.780, 0.640)],
]

## Pupil colours: [name, base, shadow].
const EYES := [
	["PURPLE", Color(0.118, 0.043, 0.271), Color(0.353, 0.133, 0.710)],
	["BLUE", Color(0.100, 0.250, 0.700), Color(0.250, 0.500, 1.0)],
	["GREEN", Color(0.080, 0.400, 0.200), Color(0.200, 0.750, 0.400)],
	["BROWN", Color(0.300, 0.150, 0.060), Color(0.550, 0.300, 0.150)],
	["RED", Color(0.550, 0.050, 0.150), Color(0.950, 0.200, 0.350)],
	["BLACK", Color(0.050, 0.040, 0.080), Color(0.200, 0.180, 0.300)],
]

const HATS := ["NONE", "BEANIE", "BUCKET HAT", "BACKWARDS CAP", "HEADBAND", "PARTY HAT", "TRAFFIC CONE"]
const EXTRAS := ["NONE", "SUNGLASSES", "GLASSES", "MOUSTACHE"]

const DEFAULT_LOOK := {"outfit": 0, "skin": 0, "eyes": 0, "hat": "NONE", "extra": "NONE"}

static var _cache: Dictionary = {}


## A look with every field present and in range (bad or missing values fixed).
static func clean(look: Variant) -> Dictionary:
	var out := DEFAULT_LOOK.duplicate()
	if look is Dictionary:
		out["outfit"] = clampi(int(look.get("outfit", 0)), 0, OUTFITS.size() - 1)
		out["skin"] = clampi(int(look.get("skin", 0)), 0, SKINS.size() - 1)
		out["eyes"] = clampi(int(look.get("eyes", 0)), 0, EYES.size() - 1)
		out["hat"] = look.get("hat", "NONE") if look.get("hat", "NONE") in HATS else "NONE"
		out["extra"] = look.get("extra", "NONE") if look.get("extra", "NONE") in EXTRAS else "NONE"
	return out


## First outfit colour from `wanted` onwards that nobody in `taken` wears.
static func free_outfit(wanted: int, taken: Array) -> int:
	for i in OUTFITS.size():
		var k := (wanted + i) % OUTFITS.size()
		if not k in taken:
			return k
	return wanted  # more players than colours: share


## A random look (bots), with an outfit colour nobody has.
static func random_look(rng: RandomNumberGenerator, taken: Array) -> Dictionary:
	return {
		"outfit": free_outfit(rng.randi_range(0, OUTFITS.size() - 1), taken),
		"skin": rng.randi_range(0, SKINS.size() - 1),
		"eyes": rng.randi_range(0, EYES.size() - 1),
		"hat": HATS[rng.randi_range(0, HATS.size() - 1)],
		"extra": EXTRAS[rng.randi_range(0, EXTRAS.size() - 1)],
	}


static func outfit_material(index: int) -> Material:
	var o: Array = OUTFITS[index]
	return material("outfit_%d" % index, o[1], o[2])


static func skin_material(index: int) -> Material:
	var s: Array = SKINS[index]
	return material("skin_%d" % index, s[1], s[2])


static func eyes_material(index: int) -> Material:
	var e: Array = EYES[index]
	return material("eyes_%d" % index, e[1], e[2], e[1])


## A three-colour sketch material (cached, so everyone shares one per colour).
static func material(key: String, base: Color, shadow: Color, outline: Color = OUTLINE) -> Material:
	if _cache.has(key):
		return _cache[key]
	var line := ShaderMaterial.new()
	line.shader = preload("res://shaders/sketch_outline.gdshader")
	line.set_shader_parameter("outline_color", outline)
	line.set_shader_parameter("outline_width", 1.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sketch_toon.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("shadow_color", shadow)
	m.set_shader_parameter("use_hatching", true)
	m.next_pass = line
	_cache[key] = m
	return m


## Builds the hat and extra as a node to put on the head bone.
static func build_headwear(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Headwear"
	match look.get("hat", "NONE"):
		"BEANIE":
			var knit := material("beanie", Color(1.0, 0.33, 0.42), Color(0.69, 0.13, 0.48))
			var cuff := material("beanie_cuff", Color(1.0, 0.82, 0.23), Color(1.0, 0.48, 0.17))
			_add(root, _cyl(0.22, 0.38, 0.26), knit, Vector3(0, 0.68, 0.02))
			_add(root, _cyl(0.4, 0.4, 0.09), cuff, Vector3(0, 0.55, 0.02))
			_add(root, _ball(0.08), cuff, Vector3(0, 0.84, 0.02))
		"BUCKET HAT":
			var cloth := material("bucket", Color(0.56, 0.86, 1.0), Color(0.38, 0.52, 0.95))
			_add(root, _cyl(0.3, 0.37, 0.24), cloth, Vector3(0, 0.68, 0.0))
			_add(root, _cyl(0.56, 0.56, 0.03), cloth, Vector3(0, 0.57, 0.0))
		"BACKWARDS CAP":
			var cap := material("cap", Color(0.29, 0.88, 0.42), Color(0.12, 0.6, 0.54))
			_add(root, _cyl(0.28, 0.39, 0.2), cap, Vector3(0, 0.66, 0.0))
			_add(root, _box(Vector3(0.34, 0.03, 0.3)), cap, Vector3(0, 0.58, 0.46))  # brim at the back
		"HEADBAND":
			var band := material("headband", Color(1.0, 0.47, 0.78), Color(0.78, 0.22, 0.62))
			_add(root, _cyl(0.4, 0.4, 0.08), band, Vector3(0, 0.52, 0.0))
		"PARTY HAT":
			var paper := material("party", Color(0.76, 1.0, 0.25), Color(0.71, 0.36, 1.0))
			var tip := material("party_tip", Color(1.0, 0.82, 0.23), Color(1.0, 0.48, 0.17))
			var hat := _add(root, _cyl(0.0, 0.22, 0.5), paper, Vector3(0.08, 0.95, 0.0))
			hat.rotation.z = -0.25
			_add(root, _ball(0.06), tip, Vector3(0.14, 1.2, 0.0))
		"TRAFFIC CONE":
			var cone := material("cone", Color(1.0, 0.54, 0.17), Color(0.82, 0.19, 0.35))
			var stripe := material("cone_stripe", Color(0.95, 0.95, 1.0), Color(0.65, 0.6, 0.9))
			_add(root, _box(Vector3(0.62, 0.05, 0.62)), cone, Vector3(0, 0.6, 0.0))
			_add(root, _cyl(0.05, 0.27, 0.62), cone, Vector3(0, 0.93, 0.0))
			_add(root, _cyl(0.17, 0.2, 0.1), stripe, Vector3(0, 0.98, 0.0))
	match look.get("extra", "NONE"):
		"SUNGLASSES":
			var dark := material("shades", Color(0.12, 0.08, 0.25), Color(0.35, 0.2, 0.7))
			for side: float in [-1.0, 1.0]:
				_add(root, _box(Vector3(0.24, 0.15, 0.03)), dark, Vector3(0.15 * side, 0.45, -0.48))
			_add(root, _box(Vector3(0.1, 0.03, 0.03)), dark, Vector3(0, 0.49, -0.48))
		"GLASSES":
			var frame := material("glasses", Color(1.0, 0.82, 0.23), Color(1.0, 0.48, 0.17))
			for side: float in [-1.0, 1.0]:
				var x := 0.15 * side
				_add(root, _box(Vector3(0.24, 0.025, 0.03)), frame, Vector3(x, 0.53, -0.48))
				_add(root, _box(Vector3(0.24, 0.025, 0.03)), frame, Vector3(x, 0.35, -0.48))
				_add(root, _box(Vector3(0.025, 0.2, 0.03)), frame, Vector3(x - 0.12, 0.44, -0.48))
				_add(root, _box(Vector3(0.025, 0.2, 0.03)), frame, Vector3(x + 0.12, 0.44, -0.48))
		"MOUSTACHE":
			var hair := material("moustache", Color(0.3, 0.15, 0.06), Color(0.15, 0.07, 0.12))
			for side: float in [-1.0, 1.0]:
				var half := _add(root, _box(Vector3(0.17, 0.06, 0.05)), hair, Vector3(0.08 * side, 0.25, -0.42))
				half.rotation.z = 0.25 * side
	return root


static func _add(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


static func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 8
	c.rings = 1
	return c


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _ball(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 6
	s.rings = 3
	return s
