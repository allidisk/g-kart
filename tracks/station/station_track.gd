class_name StationTrack
extends Track
## Channel G Studios (designed by the player on a napkin): start inside the TV
## station, take a sharp left out of its doors, wind down to the ballpark and
## run the warning track round the outfield, cut through a locker room under
## the stands, come out live into the Field Report (where the weather changes
## every lap), then back inside the station through its sharp hallways and
## past the news studio to the line.
##
## The layout is traced from the napkin sketch: NAPKIN points are pixels on
## the photo (x right, y down), turned into metres by PX.

## Metres per napkin pixel.
const PX := 0.24
## Napkin pixel that becomes the world origin (the start line).
const ORIGIN := Vector2(700, 530)
## Outside the station: [napkin x, napkin y, walls (1 left, 2 right, 3 both),
## zone], in driving order from the station's exit doors to its back door.
const NAPKIN := [
	# Out of the doors, winding down to the ballpark.
	[524, 648, 3, "path"],
	[540, 702, 3, "path"],
	[515, 752, 3, "path"],
	[462, 788, 3, "path"],
	# Round the outfield on the warning track.
	[432, 835, 3, "park"],
	[425, 905, 3, "park"],
	[447, 972, 3, "park"],
	[512, 1012, 3, "park"],
	[602, 1012, 3, "park"],
	[682, 985, 3, "park"],
	# Under the stands through the locker room.
	[762, 962, 3, "locker"],
	[862, 948, 3, "locker"],
	# Live into the Field Report.
	[942, 955, 0, "report"],
	[978, 1005, 0, "report"],
	[935, 1072, 0, "report"],
	[852, 1130, 0, "report"],
	[815, 1200, 0, "report"],
	[860, 1266, 0, "report"],
	[960, 1292, 0, "report"],
	[1060, 1262, 0, "report"],
	[1128, 1287, 0, "report"],   # (the drawing's V corner at 1150,1290, split in two:
	[1172, 1273, 0, "report"],   #  at full width its inside edge pinched to a point)
	[1207, 1235, 0, "report"],
	[1212, 1130, 0, "report"],
	[1206, 1000, 0, "report"],
]
## Inside the station: the halls as the napkin draws them, straight corridors
## meeting at square corners. From the back door: up the east hall, round the
## U past the news studio, along the top hall, a jog down, through the start
## line and out of the exit doors. [napkin x, napkin y].
const HALL := [
	[1205, 880], [1205, 725], [1095, 725], [1095, 585], [1205, 585],
	[1205, 462], [858, 462], [858, 532], [700, 532], [510, 532], [510, 600],
]
## The hall corner the start line sits on (a straight bit, no turn).
const HALL_START := 8
## Hall segments (numbered by their first corner) that run past the news
## studio: the inside of the U, with glass on the right.
const STUDIO_SEGS := [1, 2, 3]
## Radius (m) of the centre line round each square corner (less where two
## corners come close together). The walls stay square: this is only the
## guide the CPUs, respawns and item rows measure from; the CPUs measure
## the real walls and use the whole corner.
const FILLET := 12.0

## Zone of each sample point (track.points), from the napkin's zone tags.
var zones: PackedStringArray = []
## Offsets (m) where each zone run starts: [[offset, zone], ...] in order.
var zone_starts: Array = []
## The hall corners in track-local metres (x, z), and the zone tag of every
## control point (napkin points and the generated hall points alike).
var hall: PackedVector2Array = []
var _cp_zones: PackedStringArray = []
## Guide-line radius at each hall corner (0 where the hall runs straight on).
var _radius: PackedFloat32Array = []
## Per sample: how far the halls' walls really are (left, right), measured
## against the square corners; ZERO outside the station.
var _extent: PackedVector2Array = []

var scenery: StationScenery
var weather: FieldWeather


func _init() -> void:
	road_width = 16.0
	# Tighter to the walls than usual, so the line can cut straight across
	# from one square corner to the next.
	line_margin = 3.5
	for h: Array in HALL:
		var p := (Vector2(h[0], h[1]) - ORIGIN) * PX
		hall.append(p)
	_radius.resize(hall.size())
	for k in hall.size():
		_radius[k] = 0.0
		if k > 0 and k < hall.size() - 1 and _turns(k):
			var room_in := hall[k].distance_to(hall[k - 1]) * (0.5 if k > 1 and _turns(k - 1) else 0.9)
			var room_out := hall[k].distance_to(hall[k + 1]) * (0.5 if k < hall.size() - 2 and _turns(k + 1) else 0.9)
			_radius[k] = minf(FILLET, minf(room_in, room_out))
	# The hall centre line: straights, with a FILLET arc round each corner.
	var inside: Array = []   # [Vector2, zone]
	var start_at := 0
	for k in hall.size():
		var p := hall[k]
		var zone := "studio" if k in STUDIO_SEGS else "station"
		if k == 0 or k == hall.size() - 1:
			inside.append([p, zone])
			if k == 0:
				_straight(inside, p, hall[1], zone)
			continue
		var d_in := (p - hall[k - 1]).normalized()
		var d_out := (hall[k + 1] - p).normalized()
		var r := _radius[k]
		if r == 0.0:
			# Straight through (the start line).
			if k == HALL_START:
				start_at = inside.size()
			inside.append([p, zone])
			_straight(inside, p, hall[k + 1], zone)
			continue
		var arc_zone := "studio" if k in STUDIO_SEGS and (k - 1) in STUDIO_SEGS else "station"
		var centre := p - d_in * r + d_out * r
		for s in 7:
			var a := s / 6.0 * PI * 0.5
			inside.append([centre - d_out * r * cos(a) + d_in * r * sin(a), arc_zone])
		_straight(inside, p + d_out * r, hall[k + 1], zone)
	# Lap order: from the start line out of the exit, round the outside, back
	# in through the back door and up to the line again.
	var order: Array = inside.slice(start_at)
	for n: Array in NAPKIN:
		order.append([(Vector2(n[0], n[1]) - ORIGIN) * PX, str(n[3])])
	order.append_array(inside.slice(0, start_at))
	var pts: Array = []
	for o: Array in order:
		var v: Vector2 = o[0]
		pts.append([v.x, 0, v.y, 3])
		_cp_zones.append(str(o[1]))
	control_points = pts


## Points every ~3 m from `a` (after it) toward `b`, stopping short of b by
## its corner radius (the arc takes over there).
func _straight(out: Array, a: Vector2, b: Vector2, zone: String) -> void:
	var k := hall.find(b)
	var end := b - (b - a).normalized() * _radius[k]
	var length := a.distance_to(end)
	var steps := maxi(int(length / 3.0), 1)
	for s in range(1, steps):
		out.append([a.lerp(end, float(s) / steps), zone])
	# (The far end, corner or arc start, is added by the caller.)


func build() -> void:
	_sample()
	_tag_zones()
	_measure_halls()
	scenery = StationScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.build(self)
	weather = FieldWeather.new()
	weather.name = "Weather"
	add_child(weather)
	weather.build(self)


func item_rows() -> Array:
	var lanes := [-5.0, -2.5, 0.0, 2.5, 5.0]
	return [[0.12, lanes], [0.47, lanes], [0.8, lanes]]


func attach(race: Node) -> void:
	weather.race = race


## A napkin pixel as a world-space (track-local) point on the ground.
static func napkin(px: float, py: float, y := 0.0) -> Vector3:
	var p := (Vector2(px, py) - ORIGIN) * PX
	return Vector3(p.x, y, p.y)


## Which zone the track is in at `offset` metres along it.
func zone_at(offset: float) -> String:
	var o := fposmod(offset, length())
	var z: String = zone_starts[-1][1]
	for s: Array in zone_starts:
		if o >= s[0]:
			z = s[1]
	return z


## Every sample index in a zone (or zones).
func samples_in(names: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in zones.size():
		if zones[i] in names:
			out.append(i)
	return out


func _tag_zones() -> void:
	# Each napkin point's offset along the finished curve; a sample takes the
	# zone of the last napkin point before it.
	var marks: Array = []
	for i in control_points.size():
		var c: Array = control_points[i]
		var off := curve.get_closest_offset(Vector3(c[0], c[1], c[2]))
		if i == 0:
			off = 0.0
		marks.append([off, _cp_zones[i]])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	zone_starts.clear()
	for m: Array in marks:
		if zone_starts.is_empty() or zone_starts[-1][1] != m[1]:
			zone_starts.append(m)
	zones.resize(points.size())
	var spacing := length() / points.size()
	for i in points.size():
		zones[i] = zone_at(i * spacing)


## A hall wall line: the hall corners offset `lat` metres to the right (as
## you drive), mitred so every corner stays square.
func hall_side(lat: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := hall.size()
	for k in n:
		var d_in := (hall[k] - hall[maxi(k - 1, 0)]).normalized() if k > 0 else (hall[1] - hall[0]).normalized()
		var d_out := (hall[mini(k + 1, n - 1)] - hall[k]).normalized() if k < n - 1 else d_in
		var r_in := Vector2(-d_in.y, d_in.x)
		var r_out := Vector2(-d_out.y, d_out.x)
		var mitre := (r_in + r_out) / (1.0 + r_in.dot(r_out))
		out.append(hall[k] + mitre * lat)
	return out


func road_extent(i: int) -> Vector2:
	return _extent[i] if i < _extent.size() else Vector2.ZERO


## How far the hall walls are either side of each hall sample. Round a square
## corner there's far more road than road_width: the CPUs can use it.
func _measure_halls() -> void:
	var half := road_width * 0.5
	var sides := [hall_side(-half), hall_side(half)]
	_extent.resize(points.size())
	for i in points.size():
		_extent[i] = Vector2.ZERO
		if zones[i] != "station" and zones[i] != "studio":
			continue
		var c := Vector2(points[i].x, points[i].z)
		var r := Vector2(rights[i].x, rights[i].z)
		var ext := Vector2(30.0, 30.0)
		for side: PackedVector2Array in sides:
			for k in side.size() - 1:
				var hr: Variant = Geometry2D.segment_intersects_segment(c, c + r * 30.0, side[k], side[k + 1])
				if hr != null:
					ext.y = minf(ext.y, c.distance_to(hr))
				var hl: Variant = Geometry2D.segment_intersects_segment(c, c - r * 30.0, side[k], side[k + 1])
				if hl != null:
					ext.x = minf(ext.x, c.distance_to(hl))
		# Past the hall's open ends a ray finds nothing: plain road width.
		_extent[i] = Vector2(ext.x if ext.x < 30.0 else half, ext.y if ext.y < 30.0 else half)


## Does the hall turn at corner k?
func _turns(k: int) -> bool:
	var d_in := (hall[k] - hall[k - 1]).normalized()
	var d_out := (hall[k + 1] - hall[k]).normalized()
	return absf(d_in.cross(d_out)) > 0.01
