class_name Minimap
extends Control
## Top-down map of the track: the ice inside the walls, the start line, and
## every kart as a dot in its paint colour (yours bigger, with a gold ring).
## Rotated so the long side of the track runs across.

var race: Race
## Whose map (null = the one player). Split screen's shared map: `shared`,
## with every player marked in their colour.
var me: Kart
var shared := false

var _outer := PackedVector2Array()
var _inner := PackedVector2Array()
var _centre := PackedVector2Array()
## Open tracks: the visible pieces of the centre line (no closing stretch).
var _runs: Array[PackedVector2Array] = []
## Stacked tracks: the floor each run is on (only yours is drawn).
var _run_floor: Array[int] = []
var _scale := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (face icons drawn small)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	if race == null or race.track == null:
		return
	var t := race.track
	var walls := t.wall_outlines()
	var pts := PackedVector2Array()
	_runs.clear()
	_run_floor.clear()
	var run := PackedVector2Array()
	var run_floor := 0
	var step := t.length() / t.points.size()
	for i in t.points.size():
		var p := t.points[i]
		pts.append(Vector2(p.x, p.z))
		var f := t.map_floor(i * step)
		if t.on_map(i) and (run.is_empty() or f == run_floor):
			run.append(Vector2(p.x, p.z))
			run_floor = f
		elif run.size() > 1:
			_runs.append(run)
			_run_floor.append(run_floor)
			run = PackedVector2Array()
			if t.on_map(i):
				run.append(Vector2(p.x, p.z))
				run_floor = f
		else:
			run.clear()
	if run.size() > 1:
		_runs.append(run)
		_run_floor.append(run_floor)
	if t.is_open():   # (the grid and the run join up across the hidden stretch's ends)
		if _runs.size() > 1 and _run_floor[-1] == _run_floor[0]:
			var tail: PackedVector2Array = _runs.pop_back()
			_run_floor.pop_back()
			tail.append_array(_runs[0])
			_runs[0] = tail
		pts = PackedVector2Array()
		for r in _runs:
			pts.append_array(r)
	_centre = pts
	_outer = walls[0] if walls.size() > 0 else PackedVector2Array()
	_inner = walls[1] if walls.size() > 1 else PackedVector2Array()
	var all := _outer if not _outer.is_empty() else pts
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in all:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := hi - lo
	var avail := size - Vector2(16, 16)
	_scale = minf(avail.x / span.x, avail.y / span.y)
	_offset = size * 0.5 - (lo + span * 0.5) * _scale
	queue_redraw()


func _map(p: Vector2) -> Vector2:
	return p * _scale + _offset


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if race == null:
		return
	if not _outer.is_empty():
		draw_colored_polygon(_mapped(_outer), Color(0.85, 0.93, 1.0, 0.95))
		draw_polyline(_closed(_mapped(_outer)), UIStyle.NAVY, 3.0, true)
	if not _inner.is_empty():
		draw_colored_polygon(_mapped(_inner), Color(0.09, 0.1, 0.27, 0.9))
		draw_polyline(_closed(_mapped(_inner)), UIStyle.NAVY, 3.0, true)
	var t := race.track
	var you := me if me else race.player
	if shared:   # (the floor the leading player is on)
		for k in race.standings():
			if race.is_local(k):
				you = k
				break
	var mine := _floor_of(you)
	if _outer.is_empty() and t.is_open():
		for ri in _runs.size():
			if _run_floor[ri] == mine:
				draw_polyline(_mapped(_runs[ri]), Color(0.85, 0.93, 1.0), t.road_width * _scale, true)
	elif _outer.is_empty() and not _centre.is_empty():
		draw_polyline(_closed(_mapped(_centre)), Color(0.85, 0.93, 1.0), t.road_width * _scale, true)
	# Start line across the road at offset 0 (open tracks: and each lap gate
	# down the run, and the finish).
	var lines: Array[float] = [0.0]
	if t.is_open():
		for g in range(1, race.laps):
			lines.append(t.lap_gate(g, race.laps))
		lines.append(t.open_finish)
	for o in lines:
		if t.map_floor(o) != mine:
			continue
		var a := t.to_local(t.point_at(o, -t.road_width * 0.5))
		var b := t.to_local(t.point_at(o, t.road_width * 0.5))
		draw_line(_map(Vector2(a.x, a.z)), _map(Vector2(b.x, b.z)), Color.WHITE, 4.0)
		draw_line(_map(Vector2(a.x, a.z)), _map(Vector2(b.x, b.z)), UIStyle.NAVY, 1.5)
	# Karts: back of the pack first, you on top.
	var order := race.standings()
	for i in range(order.size() - 1, -1, -1):
		var k: Kart = order[i]
		if k == you or _floor_of(k) != mine:
			continue
		if race.split and race.is_local(k):
			_dot(k, 14.0, GameSettings.PARTY_COLORS[race.players.find(k)])
			continue
		_dot(k, 12.0, Color.WHITE if i > 0 else UIStyle.GOLD)
	_dot(you, 16.0, GameSettings.PARTY_COLORS[race.players.find(you)] if race.split else UIStyle.GOLD)


## The floor kart k is on (stacked tracks; 0 elsewhere).
func _floor_of(k: Kart) -> int:
	if not race.info.has(k):
		return 0
	return race.track.map_floor(float(race.info[k].offset))


## A racer: their face icon (one uniform clip-art style for everyone, made by
## tools/gen_map_icons.gd), `r` px across half. You and the leader get a gold
## ring behind it. (No icon yet: a dot in their kart colour.)
func _dot(k: Kart, r: float, rim: Color) -> void:
	var l := race.track.to_local(k.global_position)
	var p := _map(Vector2(l.x, l.z))
	var def: CharacterDef = k.get_meta("def")
	var icon := _icon(def.id)
	if icon == null:
		draw_circle(p, r * 0.5 + 3.0, UIStyle.NAVY)
		draw_circle(p, r * 0.5 + 1.5, rim)
		draw_circle(p, r * 0.5 - 0.5, def.kart_paint)
		return
	if rim != Color.WHITE:
		draw_circle(p, r * 0.92, UIStyle.NAVY)
		draw_circle(p, r * 0.92 - 2.0, rim)
	draw_texture_rect(icon, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false)


var _icons := {}


func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://ui/map_icons/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


func _mapped(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_map(p))
	return out


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if not out.is_empty():
		out.append(out[0])
	return out
