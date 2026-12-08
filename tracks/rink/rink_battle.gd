class_name RinkBattleTrack
extends RinkTrack
## Battle arena (every battle game): Bingit Hockey's whole rink (no island),
## its original hand-drawn markings, and for Kart Hockey four nets in the
## corners on the diagonals (Bingit's corner-net layout); everyone starts
## in front of those corners in every game. Bingit's buildable
## pieces dress the ice: bumpers round centre ice, low walls for cover, a
## tunnel along each side board and a pair of teleporters linking the ends.
## Off the ice: the penalty box and the team benches.
##
## Layout approved by the user (overhead map, 2026-12-07). Positions are in
## metres, x across the rink, z down it (the map's y).

const FULL_ICE := preload("res://tracks/rink/ice_markings.png")
## Corners, in team order: red top-left, blue top-right, orange bottom-left, green bottom-right.
const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
## Goal line to the boards, along the diagonal (room to drive behind the net).
const NET_CLEAR := 13.0
const BUMPERS := [Vector2(0, -27), Vector2(0, 27), Vector2(-27, 0), Vector2(27, 0)]
const BUMPER_R := 3.2
const BUMP_PUSH := 16.0
## [centre, size] of each low wall (XZ).
const LOW_WALLS := [
	[Vector2(-15, -34.8), Vector2(14, 2.4)], [Vector2(15, -34.8), Vector2(14, 2.4)],
	[Vector2(-15, 34.8), Vector2(14, 2.4)], [Vector2(15, 34.8), Vector2(14, 2.4)],
	[Vector2(-44.8, 0), Vector2(2.4, 16)], [Vector2(44.8, 0), Vector2(2.4, 16)]]
const LOW_WALL_H := 1.1
## Tunnels: half length along the side boards, depth in from the boards, roof height.
const TUNNEL_HALF := 12.0
const TUNNEL_DEPTH := 10.0
const TUNNEL_H := 5.0
const TELEPORTERS := [Vector2(-86, 0), Vector2(86, 0)]
const TELE_R := 3.6
const TELE_COOL := 1.2
const ITEM_SPOTS := [Vector2(0, 0), Vector2(-61, -27), Vector2(-61, 30), Vector2(61, -28), Vector2(61, 29),
	Vector2(-23, -21), Vector2(-23, 22), Vector2(22, -21), Vector2(22, 22)]

## Each team's net, track-local: origin on the middle of the goal line, +Z
## straight out of the mouth (towards centre ice), +X across the mouth.
var nets: Array[Transform3D] = []
## Kart Hockey's nets (built only for hockey; null otherwise).
var arena_nets: ArenaNets
var _race: Node
var _tele_cool := {}    # Node3D -> seconds before it can teleport again
var _bump_cool := {}    # Kart -> seconds
var _bumpers: Array[Node3D] = []
var _tele_pads: Array[Node3D] = []
var _t := 0.0


func build() -> void:
	_sample()
	_place_nets()
	_build_full_ice()
	_build_outer_boards()
	_build_arena()
	if str(get_meta("battle_rules", "hockey")) == "hockey":
		arena_nets = ArenaNets.make(self, nets)
	_build_bumpers()
	_build_low_walls()
	_build_tunnels()
	_build_teleporters()
	_build_benches()


func attach(race: Node) -> void:
	_race = race


func wall_outlines() -> Array[PackedVector2Array]:
	return [outline(0.0)]


func item_spots() -> Array:
	var out: Array = []
	for s: Vector2 in ITEM_SPOTS:
		out.append(Vector3(s.x, 0.0, s.y))
	return out


## Where kart `idx` of side `team` starts: in front of a net of theirs,
## three side by side, facing centre ice. Four teams: a net each; two teams:
## the two nets at their end; free-for-all (teams 0): three at each net.
func battle_spawn(team: int, idx: int, teams := 4) -> Transform3D:
	return ArenaNets.spawn(nets, team, idx, teams)


func _place_nets() -> void:
	nets.clear()
	var inner := outline(-NET_CLEAR)
	for c: Vector2 in CORNERS:
		var dir := (c * half).normalized()
		# Furthest along the diagonal that still leaves NET_CLEAR to the boards (as Bingit does).
		var lo := 0.0
		var hi := half.length()
		for i in 24:
			var mid := (lo + hi) * 0.5
			if Geometry2D.is_point_in_polygon(dir * mid, inner):
				lo = mid
			else:
				hi = mid
		var o := dir * lo
		var z := Vector3(-dir.x, 0.0, -dir.y)
		var x := Vector3.UP.cross(z).normalized()
		nets.append(Transform3D(Basis(x, Vector3.UP, z), Vector3(o.x, 0.0, o.y)))


# --- Ice and boards ----------------------------------------------------------------

func _build_full_ice() -> void:
	var o := outline(0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(o)
	for i in tris.size():
		var p := o[tris[i]]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2((p.x + half.x) / (half.x * 2.0), (p.y + half.y) / (half.y * 2.0)))
		st.add_vertex(Vector3(p.x, 0.02, p.y))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = FULL_ICE
	mat.albedo_color = Color(0.93, 0.97, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.roughness = 0.25
	mat.metallic_specular = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(self, st.commit(), mat, Transform3D.IDENTITY, "Ice")
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func _build_outer_boards() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wall_ring(st, outline(0.0), outline(board_thick))
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Boards")
	var body := _static_body(mi, mesh, "wall")
	body.physics_material_override = _bouncy(0.5)


func _bouncy(b: float) -> PhysicsMaterial:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = b
	return pm


## A solid box (track-local transform), drawn with `mat`.
func _solid(size: Vector3, xf: Transform3D, mat: Material, bounce := 0.5, node_name := "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	body.physics_material_override = _bouncy(bounce)
	body.transform = xf
	if node_name != "":
		body.name = node_name
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	if mat:
		Toon.add(body, Toon.box(size), mat)
	return body


# --- Nets --------------------------------------------------------------------------

# --- Bingit's build pieces ---------------------------------------------------------

func _build_bumpers() -> void:
	var pink := Toon.mat(Color("ff4fb3"), 3.0, 0.6, 0.15)
	var white := Toon.mat(Color(1, 1, 1), 3.0, 0.4)
	for b: Vector2 in BUMPERS:
		var body := StaticBody3D.new()
		body.name = "Bumper"
		body.set_meta("surface", "wall")
		body.physics_material_override = _bouncy(1.0)
		body.position = Vector3(b.x, 0, b.y)
		add_child(body)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = BUMPER_R
		cyl.height = 2.0
		cs.shape = cyl
		cs.position.y = 1.0
		body.add_child(cs)
		var look := Node3D.new()
		look.name = "Look"
		body.add_child(look)
		Toon.add(look, Toon.tube(BUMPER_R, BUMPER_R, 1.6, 28), pink, Transform3D(Basis(), Vector3(0, 0.8, 0)))
		Toon.add(look, Toon.tube(BUMPER_R * 0.6, BUMPER_R * 0.85, 0.35, 28), white, Transform3D(Basis(), Vector3(0, 1.8, 0)))
		_bumpers.append(body)


func _build_low_walls() -> void:
	var grey := Toon.mat(Color("6f7178"), 3.0, 0.2)
	for w: Array in LOW_WALLS:
		var c: Vector2 = w[0]
		var s: Vector2 = w[1]
		_solid(Vector3(s.x, LOW_WALL_H, s.y), Transform3D(Basis(), Vector3(c.x, LOW_WALL_H * 0.5, c.y)), grey, 0.5, "LowWall")


## Along the middle of each side board: an inner wall and a roof, open at both
## ends, so you can duck through out of sight.
func _build_tunnels() -> void:
	var wood := Toon.mat(Color("8a4a1c"), 3.0, 0.2)
	var dark := Toon.mat(Color("5a2e10"), 3.0, 0.1)
	for s: float in [-1.0, 1.0]:
		var inner_z := s * (half.y - TUNNEL_DEPTH)
		# Inner wall (the side facing the ice).
		_solid(Vector3(TUNNEL_HALF * 2.0, TUNNEL_H, 0.6), Transform3D(Basis(), Vector3(0, TUNNEL_H * 0.5, inner_z + s * 0.3)), wood, 0.5, "TunnelWall")
		# Roof, from the inner wall out over the boards.
		var roof_d := TUNNEL_DEPTH + board_thick + 0.6
		_solid(Vector3(TUNNEL_HALF * 2.0 + 0.8, 0.5, roof_d), Transform3D(Basis(), Vector3(0, TUNNEL_H + 0.25, inner_z + s * roof_d * 0.5)), dark, 0.5, "TunnelRoof")
		# Arch posts at the open ends.
		for e: float in [-1.0, 1.0]:
			Toon.add(self, Toon.box(Vector3(0.8, TUNNEL_H, 0.8)), dark, Transform3D(Basis(), Vector3(e * (TUNNEL_HALF + 0.4), TUNNEL_H * 0.5, inner_z + s * 0.3)), "TunnelPost")
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.85, 0.6)
		lamp.light_energy = 1.2
		lamp.omni_range = 14.0
		lamp.position = Vector3(0, TUNNEL_H - 1.0, s * (half.y - TUNNEL_DEPTH * 0.5))
		add_child(lamp)


func _build_teleporters() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.15, 0.77, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.15, 0.77, 1.0)
	glow.emission_energy_multiplier = 1.6
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var core := StandardMaterial3D.new()
	core.albedo_color = Color(0.7, 0.95, 1.0, 0.55)
	core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.cull_mode = BaseMaterial3D.CULL_DISABLED
	for p: Vector2 in TELEPORTERS:
		var pad := Node3D.new()
		pad.name = "Teleporter"
		pad.position = Vector3(p.x, 0, p.y)
		add_child(pad)
		var ring := TorusMesh.new()
		ring.inner_radius = TELE_R - 0.45
		ring.outer_radius = TELE_R
		ring.rings = 48
		var rmi := MeshInstance3D.new()
		rmi.mesh = ring
		rmi.material_override = glow
		rmi.position.y = 0.12
		rmi.scale = Vector3(1, 0.4, 1)
		pad.add_child(rmi)
		var disc := CylinderMesh.new()
		disc.top_radius = TELE_R - 0.4
		disc.bottom_radius = TELE_R - 0.4
		disc.height = 0.02
		var dmi := MeshInstance3D.new()
		dmi.mesh = disc
		dmi.material_override = core
		dmi.position.y = 0.11
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(dmi)
		var sparks := CPUParticles3D.new()
		sparks.amount = 40
		sparks.lifetime = 1.2
		sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		sparks.emission_ring_axis = Vector3.UP
		sparks.emission_ring_radius = TELE_R - 0.3
		sparks.emission_ring_inner_radius = TELE_R - 0.6
		sparks.emission_ring_height = 0.1
		sparks.direction = Vector3.UP
		sparks.spread = 5.0
		sparks.gravity = Vector3.ZERO
		sparks.initial_velocity_min = 2.0
		sparks.initial_velocity_max = 3.5
		var dot := SphereMesh.new()
		dot.radius = 0.09
		dot.height = 0.18
		dot.material = glow
		sparks.mesh = dot
		pad.add_child(sparks)
		var light := OmniLight3D.new()
		light.light_color = Color(0.3, 0.85, 1.0)
		light.light_energy = 1.5
		light.omni_range = 10.0
		light.position.y = 1.5
		pad.add_child(light)
		_tele_pads.append(pad)


## Off the ice, between the boards and the stands: the penalty box and the
## two team benches.
func _build_benches() -> void:
	var z0 := half.y + board_thick + 0.8
	var navy := Toon.mat(Color("3a3f55"), 3.0, 0.1)
	var seat := Toon.mat(Color("2b2f3a"), 3.0, 0.2)
	var gold := Toon.mat(Color("ffd23a"), 3.0, 0.3)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 1.0, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for x: float in [-35.0, 35.0, 0.0]:
		var w := 16.0 if x == 0.0 else 30.0
		var holder := Node3D.new()
		holder.name = "PenaltyBox" if x == 0.0 else "Bench"
		holder.position = Vector3(x, 0, z0)
		add_child(holder)
		# Floor, back wall, a long seat; the box gets a gold trim and glass sides.
		Toon.add(holder, Toon.box(Vector3(w, 0.2, 4.0)), navy, Transform3D(Basis(), Vector3(0, 0.1, 2.0)))
		Toon.add(holder, Toon.box(Vector3(w, 2.4, 0.4)), navy, Transform3D(Basis(), Vector3(0, 1.4, 4.2)))
		Toon.add(holder, Toon.box(Vector3(w - 1.0, 0.5, 1.0)), seat, Transform3D(Basis(), Vector3(0, 0.6, 3.3)))
		if x == 0.0:
			Toon.add(holder, Toon.box(Vector3(w, 0.3, 0.3)), gold, Transform3D(Basis(), Vector3(0, 2.75, 4.2)))
			for s: float in [-1.0, 1.0]:
				var g := MeshInstance3D.new()
				var gb := BoxMesh.new()
				gb.size = Vector3(0.1, 2.6, 3.6)
				g.mesh = gb
				g.material_override = glass
				g.position = Vector3(s * (w * 0.5 - 0.1), 1.5, 2.0)
				holder.add_child(g)


# --- Live: bumpers and teleporters -------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	for p in _tele_pads:
		p.get_child(0).rotation.y = _t * 1.5
	for b in _bumpers:
		var look := b.get_node("Look") as Node3D
		look.scale = look.scale.move_toward(Vector3.ONE, delta * 3.0)
	if _race == null:
		return
	for k: Kart in _race.get("karts"):
		_bump_cool[k] = maxf(float(_bump_cool.get(k, 0.0)) - delta, 0.0)
		_tele_cool[k] = maxf(float(_tele_cool.get(k, 0.0)) - delta, 0.0)
		var lp := to_local(k.global_position)
		var flat := Vector2(lp.x, lp.z)
		# Bumpers throw you off (pucks bounce off them on their own: bounce 1).
		for b in _bumpers:
			var away := flat - Vector2(b.position.x, b.position.z)
			if away.length() < BUMPER_R + 1.6 and _bump_cool[k] <= 0.0:
				_bump_cool[k] = 0.4
				var a3 := global_transform.basis * Vector3(away.x, 0, away.y).normalized()
				k.push += a3 * BUMP_PUSH * k.knock
				(b.get_node("Look") as Node3D).scale = Vector3(1.18, 0.8, 1.18)
				Sfx.at(b, "bumper")
		_teleport_kart(k, flat)
	var hockey: Node = _race.get("hockey")
	if hockey:
		for pk: HockeyPuck in hockey.get("pucks"):
			_tele_cool[pk] = maxf(float(_tele_cool.get(pk, 0.0)) - delta, 0.0)
			if pk.visible:
				_teleport_puck(pk)


## Which pad `flat` (track-local XZ) is standing on (-1: none).
func _pad_at(flat: Vector2) -> int:
	for i in TELEPORTERS.size():
		if flat.distance_to(TELEPORTERS[i]) < TELE_R - 0.4:
			return i
	return -1


## Out of the other pad, heading for centre ice.
func _exit(i: int) -> Array:
	var o: Vector2 = TELEPORTERS[1 - i]
	var dir := Vector3(-signf(o.x), 0, 0)
	return [Vector3(o.x, 0, o.y) + dir * (TELE_R + 2.5), dir]


func _teleport_kart(k: Kart, flat: Vector2) -> void:
	var i := _pad_at(flat)
	if i < 0 or _tele_cool[k] > 0.0 or k.rescue_time > 0.0:
		return
	_tele_cool[k] = TELE_COOL
	var ex := _exit(i)
	var dir: Vector3 = global_transform.basis * (ex[1] as Vector3)
	k.global_position = to_global(ex[0] as Vector3) + Vector3.UP * 0.3
	k.heading = atan2(-dir.x, -dir.z)
	k.rotation = Vector3(0, k.heading, 0)
	k.velocity = dir * absf(k.speed)
	Sfx.at(_tele_pads[i], "teleport")
	Sfx.at(_tele_pads[1 - i], "teleport")


func _teleport_puck(pk: HockeyPuck) -> void:
	var lp := to_local(pk.global_position)
	var i := _pad_at(Vector2(lp.x, lp.z))
	if i < 0 or float(_tele_cool[pk]) > 0.0:
		return
	_tele_cool[pk] = TELE_COOL
	var ex := _exit(i)
	var dir: Vector3 = global_transform.basis * (ex[1] as Vector3)
	pk.teleport(to_global(ex[0] as Vector3), dir * maxf(pk.linear_velocity.length(), 10.0))
	Sfx.at(_tele_pads[1 - i], "teleport")


# --- Items vs pucks ----------------------------------------------------------------

## A thrown item passing a puck knocks it along (it carries on).
func item_touch(p: Vector3) -> bool:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, 2.4, 22.0)
	return false


## A blast (Shockwave, Homing Bomb) sends every puck in reach flying.
func item_blast(p: Vector3, radius: float) -> void:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, radius, 34.0)


# --- Hot Loot ------------------------------------------------------------------------

func loot_model() -> Node3D:
	return LootModel.golden_puck()


func loot_name() -> String:
	return "the golden puck"
