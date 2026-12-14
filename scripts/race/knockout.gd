class_name Knockout
extends BattleRules
## Knockout (Battle mode, Tingot's studio): everyone has three hearts (as in
## Tingot Clicker's fights). Every real item hit takes one; lose the last and
## you're knocked out: the kart whose item did it scores a KO for its side,
## and you're back a few seconds later with full hearts somewhere quiet.
## Most knockouts at the buzzer wins.

const HEARTS := 3
## Knocked out: gone this long, then back.
const KO_TIME := 3.0
## Back on: can't be hurt for this long (the kart blinks).
const SPAWN_GRACE := 2.0
## After losing a heart: no more hits for a moment (one item, one heart).
const HIT_GRACE := 1.0

var hearts := {}          # Kart -> hearts left
var kos := {}             # Kart -> times knocked out
var _grace := {}          # Kart -> seconds it can't be hurt
var _out := {}            # Kart -> true while knocked out
var _pips := {}           # Kart -> MeshInstance3D (its hearts)
var _spawn := {}          # Kart -> seconds of respawn grace left (it blinks)
var _blink := 0.0


func title() -> String:
	return "Knockout"


func unit() -> String:
	return "KOs"


func overtime_text() -> String:
	return "Next knockout wins"


func _start() -> void:
	for k in race.karts:
		hearts[k] = HEARTS
		kos[k] = 0
		_grace[k] = 0.0
		_add_pips(k)


## Three little hearts floating over each rival's kart (yours are on the HUD).
func _add_pips(k: Kart) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Hearts"
	mi.position = Vector3(0, 2.7, 0)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if race.split:   # (yours is in your own view: it fades out right by a camera)
		SplitScreen.fade_near(m, 5.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = race.split or k != race.player
	k.add_child(mi)
	_pips[k] = mi
	_show_pips(k)


## A row of `total` flat hearts facing +Z, the first `full` red, the rest
## grey; each `size` metres tall. (One mesh, so it billboards as a row.)
static func heart_row(full: int, total: int, size: float) -> ArrayMesh:
	var pts := heart_points(24)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h in total:
		var c := Color("ff3b5c") if h < full else Color(0.2, 0.2, 0.26, 0.55)
		var o := Vector3((float(h) - (total - 1) * 0.5) * size * 1.25, 0, 0)
		for i in pts.size():
			var a := pts[i] * size
			var b := pts[(i + 1) % pts.size()] * size
			st.set_color(c)
			st.add_vertex(o)
			st.set_color(c)
			st.add_vertex(o + Vector3(a.x, a.y, 0))
			st.set_color(c)
			st.add_vertex(o + Vector3(b.x, b.y, 0))
	return st.commit()


## A heart outline, about 1 unit tall, centred, y up.
static func heart_points(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var t := TAU * i / float(n)
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(Vector2(x, y + 2.5) / 30.0)
	return out


func hit(k: Kart, by: Kart, harm: bool) -> bool:
	if _out.has(k) or float(_grace.get(k, 0.0)) > 0.0:
		return false
	if not harm:
		return true
	hearts[k] = int(hearts[k]) - 1
	_grace[k] = HIT_GRACE
	_show_pips(k)
	var ko := int(hearts[k]) <= 0
	var who := by if by != k else null
	if ko:
		_knock_out(k, who)
	# Online: hits only land on the machine driving the kart (see
	# ItemSystem.strike), so that one tells everyone.
	if race.online:
		Online.send(0, &"heart", [idx(k), int(hearts[k]), idx(who), ko])
	return true


func _net_start() -> void:
	_net_on(&"heart", func(_from: int, d: Array) -> void:
		var k := kart_at(int(d[0]))
		if k == null or not k.remote or race.state == "finished":
			return
		hearts[k] = int(d[1])
		_show_pips(k)
		if bool(d[3]) and not _out.has(k):
			_knock_out(k, kart_at(int(d[2]))))


func _knock_out(k: Kart, by: Kart) -> void:
	_out[k] = true
	kos[k] = int(kos[k]) + 1
	if by:
		award(by, 1.0)
		by.voice.say("attack")
		if by.driver:
			by.driver.gloat()
		if by.driver:
			by.driver.express("happy", 2.0)
	# Back somewhere away from rivals.
	k.spawn_transform = _quiet_spawn(k)
	k.rescue()
	k.rescue_time = KO_TIME
	(_pips[k] as Node3D).visible = false
	Sfx.at(k, "hit", 3.0)
	race.call("_cheer", 0.6)
	if race.hud_of(k):
		race.hud_of(k).call("_show_callout", "KNOCKED OUT!", UIStyle.RED, 150, 1.8, "by %s" % name_of(by) if by else "")
	if by and race.hud_of(by):
		race.hud_of(by).call("_show_callout", "KO!", side_colors[team(by)], 200, 1.4, name_of(k))
	if _log:
		print("KO   %6.2f %-11s by %-11s %s" % [race.race_time, (k.get_meta("def") as CharacterDef).id, (by.get_meta("def") as CharacterDef).id if by else "-", score_text()])


## Of the arena's spawn spots, the one furthest from any rival of `k`.
func _quiet_spawn(k: Kart) -> Transform3D:
	var spots: Array[Transform3D] = []
	if race.track.has_method("respawn_spots"):
		for t: Transform3D in race.track.call("respawn_spots"):
			spots.append(race.track.global_transform * t)
	else:
		for s in race.karts.size():
			spots.append(race.track.global_transform * (race.track.call("battle_spawn", s % maxi(sides, 1), floori(s / float(maxi(sides, 1))), teams) as Transform3D))
	var best := k.spawn_transform
	var bd := -1.0
	for t in spots:
		var near := INF
		for o in race.karts:
			if o != k and not race.same_team(o, k) and not _out.has(o):
				near = minf(near, t.origin.distance_to(o.global_position))
		if near > bd:
			bd = near
			best = t
	return best


func _tick(delta: float) -> void:
	_blink += delta
	for k in race.karts:
		if _out.has(k):
			if k.rescue_time <= 0.0:   # (back on)
				_out.erase(k)
				hearts[k] = HEARTS
				_spawn[k] = SPAWN_GRACE
				_grace[k] = SPAWN_GRACE
				_show_pips(k)
				(_pips[k] as Node3D).visible = race.split or k != race.player
			continue
		_grace[k] = maxf(float(_grace[k]) - delta, 0.0)
		if _spawn.has(k):
			var g := float(_spawn[k]) - delta
			if g <= 0.0:
				_spawn.erase(k)
				k.visual.visible = true
			else:
				_spawn[k] = g
				k.visual.visible = fmod(_blink, 0.2) < 0.12


func _show_pips(k: Kart) -> void:
	var mi: MeshInstance3D = _pips.get(k)
	if mi:
		mi.mesh = heart_row(int(hearts[k]), HEARTS, 0.42)


func _on_end() -> void:
	for k in race.karts:
		k.visual.visible = true


func _end_log() -> String:
	var parts: Array[String] = []
	for k in race.karts:
		parts.append("%s %d" % [(k.get_meta("def") as CharacterDef).id, int(kos[k])])
	return "  (knocked out: %s)" % ", ".join(parts)
