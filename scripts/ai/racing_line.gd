class_name RacingLine
extends RefCounted
## The fastest way round a track for the CPUs: a smooth racing line
## (wide on entry, clipping the apex, wide on exit), found by equalising the
## curvature while keeping it inside the walls. Also knows how hard the line
## bends ahead of any point, which the CPUs use to decide when to drift.
##
## Everything is indexed by the track's sample points (track.points), which
## are evenly spaced `spacing` metres apart.

var track: Track
## Per sample: metres right of the centre line, the line's world point, and
## its signed curvature (+ = bending left, 1/m).
var offsets: PackedFloat32Array = []
var line: PackedVector3Array = []
var curvature: PackedFloat32Array = []
var spacing := 1.5
var count := 0
## Per sample: metres from the centre line to the wall on the left (negative)
## and right, and the same pulled in by the safety margin (where the line may go).
var wall_lo: PackedFloat32Array = []
var wall_hi: PackedFloat32Array = []
var lo: PackedFloat32Array = []
var hi: PackedFloat32Array = []
## How far either side of the racing line the CPUs' own lanes may spread: the
## ordinary road width, even where a square corner gives more room.
var lane_room := 3.0


func _init(t: Track, margin := 5.0) -> void:
	track = t
	count = t.points.size()
	lane_room = maxf(t.road_width * 0.5 - margin, 0.0)
	spacing = t.length() / count
	offsets.resize(count)
	offsets.fill(0.0)
	_measure_road(margin)
	_optimise()
	_finish()


## How much road there really is either side of each sample: cast sideways
## against the track's wall outlines (the road can be narrower than
## road_width where a wall bulges in, e.g. the rink island's corners).
func _measure_road(margin: float) -> void:
	var polys := track.wall_outlines()
	var half := track.road_width * 0.5
	for arr: PackedFloat32Array in [wall_lo, wall_hi, lo, hi]:
		arr.resize(count)
	for i in count:
		var c := Vector2(track.points[i].x, track.points[i].z)
		var r := Vector2(track.rights[i].x, track.rights[i].z)
		var ext := track.road_extent(i)
		var right := half if ext == Vector2.ZERO else ext.y
		var left := half if ext == Vector2.ZERO else ext.x
		for poly in polys:
			for k in poly.size():
				var a := poly[k]
				var b := poly[(k + 1) % poly.size()]
				var hr: Variant = Geometry2D.segment_intersects_segment(c, c + r * 40.0, a, b)
				if hr != null:
					right = minf(right, c.distance_to(hr))
				var hl: Variant = Geometry2D.segment_intersects_segment(c, c - r * 40.0, a, b)
				if hl != null:
					left = minf(left, c.distance_to(hl))
		wall_lo[i] = -left
		wall_hi[i] = right
		lo[i] = minf(-left + margin, 0.0)
		hi[i] = maxf(right - margin, 0.0)
	# On the inside of a tight bend, stay well inside its radius: an offset
	# line past the centre of the turn folds back on itself (a loop the CPUs
	# would brake to walking pace for).
	var bendk: PackedFloat32Array = []
	bendk.resize(count)
	for i in count:
		var a := track.points[(i - 2 + count) % count]
		var b := track.points[i]
		var c := track.points[(i + 2) % count]
		var d1 := Vector3(b.x - a.x, 0, b.z - a.z)
		var d2 := Vector3(c.x - b.x, 0, c.z - b.z)
		bendk[i] = d1.signed_angle_to(d2, Vector3.UP) / maxf((d1.length() + d2.length()) * 0.5, 0.01)   # + = left
	for i in count:
		var k := 0.0
		for j in range(-4, 5):
			var kj := bendk[(i + j + count) % count]
			if absf(kj) > absf(k):
				k = kj
		if absf(k) < 1e-4:
			continue
		var room := 0.7 / absf(k)
		if k > 0.0:
			lo[i] = minf(maxf(lo[i], -room), 0.0)   # left turn: inside is left
		else:
			hi[i] = maxf(minf(hi[i], room), 0.0)


## How far the point at lateral `lat` is from the nearer wall at sample i.
func wall_gap(i: int, lat: float) -> float:
	return minf(lat - wall_lo[i], wall_hi[i] - lat)


## K1999-style racing line (after Remi Coulom): repeatedly set each point's
## curvature to the average of its neighbours' by sliding it sideways, then
## clamp it inside the road. Equalising curvature (rather than shortening the
## line, which just shrinks it onto the inside edge) spreads each corner as
## wide as the road allows: in wide, clip the apex, out wide. Coarse-to-fine,
## so whole corners settle before the detail.
func _optimise() -> void:
	for stride: int in [24, 16, 10, 6, 3, 2, 1]:
		for it in 60:
			for i in count:
				_adjust(i, stride)


func _p(i: int) -> Vector2:
	var j := posmod(i, count)
	var w := track.points[j] + track.rights[j] * offsets[j]
	return Vector2(w.x, w.z)


static func _curv(a: Vector2, b: Vector2, c: Vector2) -> float:
	var ab := b - a
	var bc := c - b
	var den := ab.length() * bc.length() * (c - a).length()
	if den < 1e-6:
		return 0.0
	return 2.0 * ab.cross(bc) / den


func _adjust(i: int, s: int) -> void:
	var target := (_curv(_p(i - 2 * s), _p(i - s), _p(i)) + _curv(_p(i), _p(i + s), _p(i + 2 * s))) * 0.5
	var a := _p(i - s)
	var c := _p(i + s)
	var base := Vector2(track.points[i].x, track.points[i].z)
	var r := Vector2(track.rights[i].x, track.rights[i].z)
	var o := offsets[i]
	var here := _curv(a, base + r * o, c)
	var d := 0.05
	var slope := (_curv(a, base + r * (o + d), c) - here) / d
	if absf(slope) < 1e-7:
		return
	offsets[i] = clampf(o + clampf((target - here) / slope, -1.0, 1.0) * 0.6, lo[i], hi[i])


func _finish() -> void:
	line.resize(count)
	for i in count:
		line[i] = track.to_global(track.points[i] + track.rights[i] * offsets[i])
	curvature.resize(count)
	for i in count:
		var a := line[(i - 2 + count) % count]
		var b := line[i]
		var c := line[(i + 2) % count]
		var d1 := Vector3(b.x - a.x, 0, b.z - a.z)
		var d2 := Vector3(c.x - b.x, 0, c.z - b.z)
		var ang := d1.signed_angle_to(d2, Vector3.UP)   # + = turning left
		curvature[i] = ang / maxf((d1.length() + d2.length()) * 0.5, 0.01)


func idx(i: int) -> int:
	return posmod(i, count)


## Nearest sample to a world position, searching around `hint` (a recent index).
func nearest(pos: Vector3, hint := -1) -> int:
	if hint < 0:
		var best := 0
		var bd := INF
		for i in count:
			var d := pos.distance_squared_to(line[i])
			if d < bd:
				bd = d
				best = i
		return best
	var best := hint
	var bd := INF
	for k in range(-25, 26):
		var i := idx(hint + k)
		var d := pos.distance_squared_to(track.to_global(track.points[i]))
		if d < bd:
			bd = d
			best = i
	return best


## The line `metres` ahead of sample i, nudged `shift` metres sideways (kept on the road).
## `lane` (-1 = far left .. +1 = far right of the usable road) pulls the point
## off the racing line by `lane_pull` (0 = pure racing line, 1 = pure lane).
func point_ahead(i: int, metres: float, shift := 0.0, lane := 0.0, lane_pull := 0.0) -> Vector3:
	var j := idx(i + int(metres / spacing))
	var lane_o := lane * minf(hi[j] if lane > 0.0 else -lo[j], lane_room)
	var o := clampf(lerpf(offsets[j], lane_o, lane_pull) + shift, lo[j], hi[j])
	return track.to_global(track.points[j] + track.rights[j] * o)


## Total turning (radians, + = left) of the line between `from` and `to` metres ahead.
func bend(i: int, from: float, to: float) -> float:
	var sum := 0.0
	for k in range(int(from / spacing), int(to / spacing)):
		sum += curvature[idx(i + k)] * spacing
	return sum


## Sideways position of a world point relative to the centre line at sample i (+ = right).
func lateral(i: int, pos: Vector3) -> float:
	return (track.to_local(pos) - track.points[i]).dot(track.rights[i])


## |Curvature| averaged over sample i and `half` samples either side (about
## 10 m): what a kart really has to turn through there. A line that wiggles
## from side to side between samples cancels out; a real corner doesn't.
func curv_avg(i: int, half := 3) -> float:
	var sum := 0.0
	for k in range(-half, half + 1):
		sum += curvature[idx(i + k)]
	return absf(sum) / (2 * half + 1)
