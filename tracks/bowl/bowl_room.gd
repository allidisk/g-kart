extends Node3D
## The living room round Share Bowl, and the six giant Share Dudes sat in a
## circle passing the glass piece round. Share Dude has no hands: whoever holds
## it presses the ends of both arms against either side of the neck, the way
## they hold things in Share Simulator. Nobody ever puts their mouth to it:
## between passes the holder lifts it up to peek in at the race like a snow
## globe, then reacts (body language only, faces stay as modelled).
##
## The piece and the road never move: the whole room turns and bobs round them
## instead, which from inside looks exactly like being passed and lifted. It
## all runs on the race clock, so online everyone sees the same thing.

const LOOKS := preload("res://tracks/bowl/bowl_looks.gd")
const MODEL := preload("res://characters/share_dude/share_dude.glb")
const EYE_WHITE := preload("res://characters/share_dude/share_dude_eyes.tres")
## Real metres to track metres (the dudes and the furniture).
const S := 200.0
const TABLE_TOP := BowlTrack.FOOT_Y - 4.0
const FLOOR := TABLE_TOP - 0.45 * S
const SEAT_R := 1.25 * S
const SEAT_H := 0.45 * S
## Where the holder sits (degrees round, as BowlTrack.round_at): the side away
## from the bowl, so the arms are never in the way of the jump.
const HOLD_A := 90.0
## A pass every PERIOD seconds, taking PASS of them.
const PERIOD := 20.0
const PASS := 3.4
## The snow-globe peek: lifted this far (m), between these seconds of a period.
const LIFT := 70.0
const PEEK := Vector2(6.0, 12.0)
const REACT := Vector2(12.4, 15.6)
## Held this far over the table normally.
const HOVER := 12.0
## Where the arm ends press on the neck: height, and how far out from its middle.
const GRIP_Y := 135.0
const GRIP_OUT := BowlTrack.NECK_GLASS + 24.0
## Each dude: outfit, skin, eyes, hat, extra, seat.
const DUDES := [
	[1, 0, 0, "BEANIE", "NONE", "armchair"],
	[2, 4, 2, "TRAFFIC CONE", "SUNGLASSES", "beanbag"],
	[4, 2, 1, "PARTY HAT", "NONE", "crate"],
	[3, 5, 3, "BACKWARDS CAP", "SUNGLASSES", "armchair"],
	[7, 1, 0, "BUCKET HAT", "MOUSTACHE", "beanbag"],
	[6, 3, 4, "HEADBAND", "GLASSES", "crate"],
]
const WALL := Color(0.96, 0.86, 0.72)
const WALL_SHADE := Color(0.82, 0.6, 0.62)

var race: Node
var track: BowlTrack
var spin: Node3D
var _dudes: Array[GiantDude] = []
var _t := 0.0
var _last_drawing := -1


func build(t: BowlTrack) -> void:
	track = t
	_environment()
	spin = Node3D.new()
	spin.name = "Spin"
	add_child(spin)
	_room()
	for k in DUDES.size():
		var d := GiantDude.new()
		d.look = DUDES[k]
		d.base_a = HOLD_A + 60.0 * k
		spin.add_child(d)
		d.setup(self)
		_seat(d)
		_dudes.append(d)
	_update(0.0)
	for d in _dudes:
		d.pose()   # (never seen in a T-pose)


func _physics_process(delta: float) -> void:
	_t += delta
	var now := _t
	if race and float(race.get("race_time")) > 0.0:
		now = race.get("race_time")
	_update(now)


## Turns and lifts the room for this moment, and tells each dude what to do.
func _update(now: float) -> void:
	var h := floori(now / PERIOD)
	var u := now - h * PERIOD
	var p := clampf((u - (PERIOD - PASS)) / PASS, 0.0, 1.0)
	var turn := smoothstep(0.25, 0.85, p)
	spin.rotation.y = -deg_to_rad((h + turn) * 60.0)
	var lift := smoothstep(PEEK.x, PEEK.x + 2.0, u) * (1.0 - smoothstep(PEEK.y - 2.0, PEEK.y, u))
	# (A little bob as it's handed over, too.)
	spin.position.y = -HOVER - lift * LIFT - sin(p * PI) * 16.0
	var holder := posmod(-h, 6)
	var next := posmod(-h - 1, 6)
	var react := ""
	if u > REACT.x and u < REACT.y:
		react = ["cheer", "wince", "nod"][posmod(h * 7 + 3, 3)]
	for k in _dudes.size():
		var d := _dudes[k]
		var hold := 0.0
		# (Let go before it swings round; the next one takes it once it's in front of them.)
		if k == holder:
			hold = 1.0 - smoothstep(0.08, 0.36, p)
		elif k == next:
			hold = smoothstep(0.74, 1.0, p)
		d.hold = hold
		d.peek = lift if k == holder else 0.0
		d.react = react if k == holder else ""
		d.idle = ["watch", "laugh", "chat", "watch", "lean", "chat"][posmod(k + h, 6)]
		d.clock = now
	if SketchClock.drawing != _last_drawing:
		_last_drawing = SketchClock.drawing
		for d in _dudes:
			d.pose()


## Where the holder's arm ends press, either side of the neck (global).
func grip(d: GiantDude, side: float) -> Vector3:
	var to := -d.position
	to.y = 0.0
	var right := to.normalized().cross(Vector3.UP)
	# (Both on the side of the neck facing them, so their arms never reach across the track.)
	var out := (right * side * 0.7 - to.normalized() * 0.71)
	out = spin.global_basis.orthonormalized() * out
	var mid := track.to_global(Vector3(0, GRIP_Y, 0))
	return mid + out * GRIP_OUT


func piece_point(y: float) -> Vector3:
	return track.to_global(Vector3(0, y, 0))


# --- The room --------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.16, 0.12, 0.22)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.86, 0.72, 0.7)
			env.ambient_light_energy = 0.7
			env.fog_enabled = false
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_energy = 0.9
			sun.light_color = Color(1.0, 0.88, 0.72)
			sun.rotation_degrees = Vector3(-58, 40, 0)


func _sketch(key: String, base: Color, shadow: Color) -> Material:
	return LOOKS.material("bowl_" + key, base, shadow)


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, turn := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _room() -> void:
	var half := 3.4 * S
	var high := 2.7 * S
	var wall := _sketch("wall", WALL, WALL_SHADE)
	var floor_mat := _sketch("floor", Color(0.7, 0.5, 0.36), Color(0.5, 0.3, 0.3))
	_box(spin, Vector3(half * 2.0, 10.0, half * 2.0), Vector3(0, FLOOR - 5.0, 0), floor_mat)
	_box(spin, Vector3(half * 2.0, 10.0, half * 2.0), Vector3(0, FLOOR + high + 5.0, 0), _sketch("ceiling", Color(0.92, 0.88, 0.84), Color(0.7, 0.62, 0.7)))
	for k in 4:
		var a := k * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a)) * (half + 5.0)
		_box(spin, Vector3(half * 2.0 + 20.0, high, 10.0), out + Vector3(0, FLOOR + high * 0.5, 0), wall, a)
	# A round rug, the coffee table, a lamp, the TV, a window, posters.
	var rug := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.5 * S
	disc.bottom_radius = 1.5 * S
	disc.height = 4.0
	disc.radial_segments = 48
	rug.mesh = disc
	rug.material_override = _sketch("rug", Color(0.36, 0.55, 0.8), Color(0.3, 0.3, 0.6))
	rug.position = Vector3(0, FLOOR + 2.0, 0)
	spin.add_child(rug)
	var table := MeshInstance3D.new()
	var top := CylinderMesh.new()
	top.top_radius = 0.55 * S
	top.bottom_radius = 0.55 * S
	top.height = 0.04 * S
	top.radial_segments = 40
	table.mesh = top
	table.material_override = _sketch("table", Color(0.62, 0.42, 0.28), Color(0.42, 0.24, 0.26))
	table.position = Vector3(0, TABLE_TOP - top.height * 0.5, 0)
	spin.add_child(table)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		_box(spin, Vector3(0.04, 0.41, 0.04) * S, Vector3(cos(a) * 0.42 * S, FLOOR + 0.205 * S, sin(a) * 0.42 * S), table.material_override)
	# Snacks on the table (well clear of the piece): chips and cans of soda.
	var bag := _box(spin, Vector3(0.16, 0.2, 0.06) * S, Vector3(0.34 * S, TABLE_TOP + 0.1 * S, -0.34 * S), _sketch("chips", Color(1.0, 0.82, 0.23), Color(1.0, 0.48, 0.17)), 0.6)
	bag.rotation.x = -0.3
	for c: Vector3 in [Vector3(-0.44, 0, 0.12), Vector3(-0.4, 0, 0.24), Vector3(0.2, 0, -0.45)]:
		var can := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.033 * S
		cyl.bottom_radius = 0.033 * S
		cyl.height = 0.12 * S
		cyl.radial_segments = 16
		can.mesh = cyl
		can.material_override = _sketch("can", Color(0.29, 0.88, 0.42), Color(0.12, 0.6, 0.54))
		can.position = c * S + Vector3(0, TABLE_TOP + 0.06 * S, 0)
		spin.add_child(can)
	# Floor lamp in a corner, glowing.
	var corner := Vector3(-half * 0.8, FLOOR, -half * 0.8)
	_box(spin, Vector3(0.04, 1.6, 0.04) * S, corner + Vector3(0, 0.8 * S, 0), _sketch("lamp_pole", Color(0.3, 0.25, 0.4), Color(0.15, 0.1, 0.25)))
	var shade := MeshInstance3D.new()
	var sh := CylinderMesh.new()
	sh.top_radius = 0.16 * S
	sh.bottom_radius = 0.26 * S
	sh.height = 0.3 * S
	shade.mesh = sh
	shade.material_override = SoftToon.glow(Color(1.0, 0.86, 0.55), 1.2)
	shade.position = corner + Vector3(0, 1.65 * S, 0)
	spin.add_child(shade)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color(1.0, 0.8, 0.55)
	bulb.light_energy = 1.2
	bulb.omni_range = 4.0 * S
	bulb.omni_attenuation = 0.6
	bulb.position = corner + Vector3(0, 1.5 * S, 0)
	spin.add_child(bulb)
	# The TV on its stand, against one wall, showing a race (just colours).
	var tv_at := Vector3(0, FLOOR, half - 0.3 * S)
	_box(spin, Vector3(1.2, 0.45, 0.4) * S, tv_at + Vector3(0, 0.225 * S, 0), _sketch("stand", Color(0.4, 0.3, 0.45), Color(0.2, 0.15, 0.3)))
	_box(spin, Vector3(1.3, 0.75, 0.06) * S, tv_at + Vector3(0, 0.85 * S, 0), _sketch("tv", Color(0.15, 0.13, 0.2), Color(0.08, 0.06, 0.14)))
	var screen := _box(spin, Vector3(1.2, 0.66, 0.01) * S, tv_at + Vector3(0, 0.85 * S, -0.035 * S), SoftToon.glow(Color(0.35, 0.75, 1.0), 0.9))
	screen.name = "Screen"
	# The window: night sky and a moon.
	var win_at := Vector3(-half + 2.0, FLOOR + 1.5 * S, 0.4 * S)
	_box(spin, Vector3(0.02, 1.0, 1.4) * S, win_at, _sketch("night", Color(0.12, 0.16, 0.4), Color(0.08, 0.08, 0.28)))
	_box(spin, Vector3(0.03, 1.08, 0.06) * S, win_at + Vector3(4, 0, 0), _sketch("frame", Color(0.95, 0.95, 1.0), Color(0.65, 0.6, 0.9)))
	_box(spin, Vector3(0.03, 0.06, 1.48) * S, win_at + Vector3(4, 0, 0), _sketch("frame", Color(0.95, 0.95, 1.0), Color(0.65, 0.6, 0.9)))
	var moon := MeshInstance3D.new()
	moon.mesh = Toon.ball(0.1 * S, 10, 16)
	moon.material_override = SoftToon.glow(Color(1.0, 0.97, 0.8), 1.0)
	moon.position = win_at + Vector3(3.0, 0.25 * S, -0.4 * S)
	moon.scale.x = 0.1
	spin.add_child(moon)
	# Posters: plain bright shapes.
	for pz: Array in [[Vector3(half - 2.0, FLOOR + 1.6 * S, -0.9 * S), Color(1.0, 0.47, 0.78)], [Vector3(half - 2.0, FLOOR + 1.5 * S, 0.9 * S), Color(1.0, 0.82, 0.23)]]:
		_box(spin, Vector3(0.02, 0.8, 0.55) * S, pz[0], _sketch("poster_%s" % (pz[1] as Color).to_html(), pz[1], (pz[1] as Color).darkened(0.35)))
		var dot := MeshInstance3D.new()
		dot.mesh = Toon.ball(0.15 * S, 8, 12)
		dot.material_override = _sketch("poster_dot", Color(0.227, 0.553, 1.0), Color(0.482, 0.247, 0.894))
		dot.position = (pz[0] as Vector3) + Vector3(-4.0, 0.08 * S, 0)
		dot.scale.x = 0.05
		spin.add_child(dot)


## A seat under a dude.
func _seat(d: GiantDude) -> void:
	var a := deg_to_rad(d.base_a)
	var out := Vector3(cos(a), 0, sin(a))
	var at := out * (SEAT_R + 0.08 * S)
	var turn := atan2(out.x, out.z)
	match str(d.look[5]):
		"armchair":
			var cloth := _sketch("chair", Color(0.8, 0.36, 0.3), Color(0.56, 0.2, 0.32))
			var root := Node3D.new()
			root.position = at + Vector3(0, FLOOR, 0)
			root.rotation.y = turn
			spin.add_child(root)
			_box(root, Vector3(0.8, 0.42, 0.75) * S, Vector3(0, 0.21 * S, 0), cloth)
			_box(root, Vector3(0.8, 0.9, 0.18) * S, Vector3(0, 0.45 * S, 0.36 * S), cloth)
			for s: float in [-1.0, 1.0]:
				_box(root, Vector3(0.14, 0.62, 0.75) * S, Vector3(s * 0.4 * S, 0.31 * S, 0), cloth)
		"beanbag":
			var bean := MeshInstance3D.new()
			bean.mesh = Toon.ball(0.45 * S, 10, 18)
			bean.material_override = _sketch("bean", Color(0.18, 0.82, 0.8), Color(0.12, 0.45, 0.7))
			bean.position = at + Vector3(0, FLOOR + 0.2 * S, 0)
			bean.scale = Vector3(1.0, 0.55, 1.0)
			spin.add_child(bean)
		_:
			_box(spin, Vector3(0.55, 0.42, 0.5) * S, at + Vector3(0, FLOOR + 0.21 * S, 0), _sketch("crate", Color(0.86, 0.66, 0.4), Color(0.62, 0.4, 0.3)), turn)


# --- A giant Share Dude ----------------------------------------------------------------

class GiantDude extends Node3D:
	const BONES := ["Root", "Spine", "Neck", "Head",
		"UpperArm.L", "Forearm.L", "UpperArm.R", "Forearm.R",
		"Thigh.L", "Shin.L", "Thigh.R", "Shin.R"]
	var look: Array
	var base_a := 0.0
	## 0..1: arms on the glass. peek: lifting it to look in. react, idle: what to do.
	var hold := 0.0
	var peek := 0.0
	var react := ""
	var idle := "watch"
	var clock := 0.0
	var room: Node3D
	var _model: Node3D
	var _skeleton: Skeleton3D
	var _bone: Dictionary = {}
	var _rest: Dictionary = {}
	var _arm_length := 0.45

	func setup(r: Node3D) -> void:
		room = r
		var a := deg_to_rad(base_a)
		position = Vector3(cos(a), 0, sin(a)) * SEAT_R + Vector3(0, FLOOR + 0.5 * S, 0)
		basis = Basis.looking_at(-Vector3(cos(a), 0, sin(a)))
		_model = MODEL.instantiate()
		_model.scale = Vector3.ONE * S
		_model.position.y = -1.0 * S
		add_child(_model)
		var outfit: Material = LOOKS.outfit_material(int(look[0]))
		var skin: Material = LOOKS.skin_material(int(look[1]))
		var eyes: Material = LOOKS.eyes_material(int(look[2]))
		for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m == null:
					continue
				match m.resource_name:
					"Mat_Skin":
						mi.set_surface_override_material(i, skin)
					"Mat_Outfit":
						mi.set_surface_override_material(i, outfit)
					"Mat_Pupils":
						mi.set_surface_override_material(i, eyes)
					"Mat_Eyes":
						mi.set_surface_override_material(i, EYE_WHITE)
		_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
		for bone_name: String in BONES:
			var idx := _skeleton.find_bone(bone_name)
			_bone[bone_name] = idx
			_rest[idx] = _skeleton.get_bone_rest(idx)
		_arm_length = (_rest[_bone["Forearm.L"]] as Transform3D).origin.length()
		var attach := BoneAttachment3D.new()
		attach.bone_name = "Head"
		_skeleton.add_child(attach)
		var wear: Node3D = LOOKS.build_headwear({"hat": look[3], "extra": look[4]})
		attach.add_child(wear)
		for mi: MeshInstance3D in wear.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func pose() -> void:
		var t := clock + base_a
		var g: Dictionary = {}
		var root := _bone["Root"] as int
		g[root] = _rest[root]
		# Lean: forward to hold it, further to peek in; back to laugh or cheer.
		var lean := deg_to_rad(6.0) + sin(t * 1.7) * deg_to_rad(1.5)
		var bounce := 0.0
		if hold > 0.0:
			lean = lerpf(lean, deg_to_rad(2.0), hold)
		match idle if hold < 0.5 else "":
			"laugh":
				lean = deg_to_rad(-22.0) + sin(t * 22.0) * deg_to_rad(4.0)
			"lean":
				lean = deg_to_rad(-12.0)
			"watch":
				lean = deg_to_rad(4.0)
		match react:
			"cheer":
				lean -= deg_to_rad(10.0) + absf(sin(t * 9.0)) * deg_to_rad(6.0)
				bounce = absf(sin(t * 9.0))
			"wince":
				lean -= deg_to_rad(8.0)
		_aim("Spine", g, Vector3(0.0, cos(lean), -sin(lean)))
		_follow("Neck", g)
		# Head: looks at the piece (holder: right in at it), or at a neighbour.
		var head := _bone["Head"] as int
		var head0: Transform3D = g[_skeleton.get_bone_parent(head)] * _rest[head]
		var to_skel := _skeleton.global_transform.affine_inverse()
		var target: Vector3 = room.call("piece_point", 110.0 if hold > 0.5 else 80.0)
		var d := to_skel.basis * (target - _skeleton.global_transform * head0.origin)
		var yaw := atan2(-d.x, -d.z)
		var pitch := atan2(-d.y, Vector2(d.x, d.z).length()) - lean * 0.6
		if hold < 0.5 and idle == "chat":
			yaw = 0.7 * sin(t * 0.4 + 1.0)
			pitch = 0.05 + 0.06 * sin(t * 6.0)
		elif hold < 0.5 and idle == "laugh":
			yaw = 0.0
			pitch = -0.35 + sin(t * 22.0 + 0.6) * 0.08
		match react:
			"cheer":
				pitch -= 0.3
				yaw += sin(t * 9.0) * 0.1
			"wince":
				yaw += 0.5
				pitch -= 0.15
			"nod":
				pitch += sin(t * 8.0) * 0.18
		var turn := Basis(Vector3.UP, clampf(yaw, -1.2, 1.2)) * Basis(Vector3.RIGHT, clampf(pitch, -0.8, 0.9))
		g[head] = Transform3D(turn * head0.basis, head0.origin)
		# Legs: sat down, feet on the floor.
		for side: float in [-1.0, 1.0]:
			var sfx := ".L" if side < 0 else ".R"
			_aim("Thigh" + sfx, g, Vector3(0.18 * side, -0.05 + 0.04 * bounce, -1.0))
			_aim("Shin" + sfx, g, Vector3(0.05 * side, -1.0, -0.12))
		# Arms: on the glass either side of the neck, or resting.
		for side: float in [-1.0, 1.0]:
			var sfx := ".L" if side < 0 else ".R"
			var rest := Vector3(0.3 * side, 0.82, -0.42)   # (on his knees)
			if hold < 0.5:
				match idle:
					"laugh":
						rest = Vector3(0.12 * side, 0.98, -0.22)   # (clutching his belly)
					"lean":
						rest = Vector3(0.1 * side, 1.74, 0.14)   # (behind his head)
			var on: Vector3 = to_skel * (room.call("grip", self, side) as Vector3)
			var hand := rest.lerp(on, hold)
			var pole := Vector3(side, 0.15, 0.3).normalized()   # (elbows out, clear of the arm below)
			_arm_ik(sfx, g, hand, pole)
		_apply(g)
		_model.position.y = -1.0 * S + bounce * 0.05 * S
		# (Scoots forward on his seat to hold it.)
		var a := deg_to_rad(base_a)
		position = Vector3(cos(a), 0, sin(a)) * (SEAT_R - 0.15 * S * hold) + Vector3(0, FLOOR + 0.5 * S, 0)

	func _aim(bone_name: String, g: Dictionary, direction: Vector3) -> void:
		var idx := _bone[bone_name] as int
		var g0: Transform3D = g[_skeleton.get_bone_parent(idx)] * _rest[idx]
		var rot := Quaternion(g0.basis.y.normalized(), direction.normalized())
		g[idx] = Transform3D(Basis(rot) * g0.basis, g0.origin)

	func _follow(bone_name: String, g: Dictionary) -> void:
		var idx := _bone[bone_name] as int
		g[idx] = g[_skeleton.get_bone_parent(idx)] * _rest[idx]

	func _arm_ik(sfx: String, g: Dictionary, target: Vector3, pole: Vector3) -> void:
		var upper := _bone["UpperArm" + sfx] as int
		var shoulder: Vector3 = (g[_skeleton.get_bone_parent(upper)] * _rest[upper]).origin
		var to_target := target - shoulder
		var reach := _arm_length * 2.0
		var dist := clampf(to_target.length(), 0.05, reach - 0.001)
		var dir := to_target.normalized()
		var cos_a := clampf((dist * dist) / (2.0 * _arm_length * dist), -1.0, 1.0)
		var perp := (pole - dir * pole.dot(dir)).normalized()
		var elbow := shoulder + (dir * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * _arm_length
		_aim("UpperArm" + sfx, g, elbow - shoulder)
		var fore := _bone["Forearm" + sfx] as int
		var fore_origin: Vector3 = (g[upper] * _rest[fore]).origin
		_aim("Forearm" + sfx, g, shoulder + dir * dist - fore_origin)

	func _apply(g: Dictionary) -> void:
		for idx: int in g:
			var parent := _skeleton.get_bone_parent(idx)
			var local: Transform3D = g[idx] if parent < 0 else (g[parent] as Transform3D).affine_inverse() * g[idx]
			_skeleton.set_bone_pose_position(idx, local.origin)
			_skeleton.set_bone_pose_rotation(idx, local.basis.get_rotation_quaternion())
