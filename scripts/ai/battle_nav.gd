class_name BattleNav
extends RefCounted
## A walkable grid of a battle arena, for the Battle CPUs to find their way
## round furniture, walls, nets and boards instead of driving into them.
## Built once per match from the arena's own solid shapes: every cell where a
## kart-sized box at kart height touches something solid (karts and pucks
## don't count) is blocked. Paths come from Godot's AStarGrid2D.
##
## The grid is in track-local XZ; everything in and out is world space.

const CELL := 2.0
## How much room a cell needs round it to count as free (kart half-width + a bit).
const CLEAR := 1.3
## The box that checks a cell: from just over floor bumps (the Basement's
## TV cable) to above a kart's head; anything higher (table tops, the couch
## seat, tunnel roofs) is driven under.
const CHECK_LOW := 0.65
const CHECK_HIGH := 2.2

var track: Node3D
var astar := AStarGrid2D.new()
var origin := Vector2.ZERO     # track-local XZ of cell (0, 0)'s corner
var _size := Vector2i.ZERO


static func for_race(race: Node) -> BattleNav:
	if race.has_meta("battle_nav"):
		return race.get_meta("battle_nav")
	var nav := BattleNav.new()
	nav._build(race.get("track"))
	race.set_meta("battle_nav", nav)
	return nav


func _build(t: Node3D) -> void:
	track = t
	var outline := PackedVector2Array()
	if t.has_method("wall_outlines"):
		var all: Array = t.call("wall_outlines")
		if not all.is_empty():
			outline = all[0]
	var lo := Vector2(-100, -100)
	var hi := Vector2(100, 100)
	if not outline.is_empty():
		lo = Vector2(INF, INF)
		hi = Vector2(-INF, -INF)
		for p in outline:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	origin = lo
	_size = Vector2i(ceili((hi.x - lo.x) / CELL), ceili((hi.y - lo.y) / CELL))
	astar.region = Rect2i(Vector2i.ZERO, _size)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	var space := t.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CELL + CLEAR * 2.0, CHECK_HIGH - CHECK_LOW, CELL + CLEAR * 2.0)
	q.shape = box
	q.collision_mask = 1
	var basis := t.global_transform.basis
	for x in _size.x:
		for z in _size.y:
			var c := lo + Vector2((x + 0.5) * CELL, (z + 0.5) * CELL)
			var solid := not outline.is_empty() and not Geometry2D.is_point_in_polygon(c, outline)
			if not solid:
				q.transform = Transform3D(basis, t.to_global(Vector3(c.x, (CHECK_LOW + CHECK_HIGH) * 0.5, c.y)))
				for hit: Dictionary in space.intersect_shape(q, 8):
					if not (hit.collider is Kart) and not (hit.collider is RigidBody3D) and not (hit.collider as Node).has_meta("nav_open"):
						solid = true
						break
			if not solid and t.has_method("nav_blocked"):   # (arenas with ramps and drops say where)
				solid = bool(t.call("nav_blocked", c, CELL * 0.5 + CLEAR))
			astar.set_point_solid(Vector2i(x, z), solid)


func cell_of(world: Vector3) -> Vector2i:
	var lp := track.to_local(world)
	return Vector2i(clampi(floori((lp.x - origin.x) / CELL), 0, _size.x - 1), clampi(floori((lp.z - origin.y) / CELL), 0, _size.y - 1))


func world_of(c: Vector2i, y := 0.0) -> Vector3:
	return track.to_global(Vector3(origin.x + (c.x + 0.5) * CELL, y, origin.y + (c.y + 0.5) * CELL))


func solid(world: Vector3) -> bool:
	return astar.is_point_solid(cell_of(world))


## The nearest free cell to `c` (itself if free).
func free_near(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var n := c + Vector2i(dx, dz)
				if astar.region.has_point(n) and not astar.is_point_solid(n):
					return n
	return c


## World points from `from` to `to` round anything solid (empty: no way).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := free_near(cell_of(from))
	var b := free_near(cell_of(to))
	var cells := astar.get_id_path(a, b, true)
	var out := PackedVector3Array()
	for c in cells:
		out.append(world_of(c, from.y))
	return out
