extends Node3D
## Character lineup: every roster character parked in their kart, for
## looking at models. Drivers act out steering, drifts and boosts on a loop.
## Command-line options (after --): --view=<3q|front|back|side|top|face>  --only=<id>  --act=<idle|steer|drift|boost|spin|air|win|show>
## --expr=<expression> holds a facial expression (see Driver.EXPRESSIONS).

var _karts: Array[Kart] = []
var _t := 0.0
var _act := "steer"
var _expr := ""


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		args[s.substr(0, i) if i >= 0 else s] = s.substr(i + 1) if i >= 0 else true
	_act = str(args.get("act", "steer"))
	_expr = str(args.get("expr", ""))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("bfe6ff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfeeff")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("8fd16f")
	fm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	Toon.add(self, floor_mesh, fm)

	var roster := Roster.all()
	if args.has("only"):
		roster = [Roster.find(str(args["only"]))]
	var spacing := 2.6
	for i in roster.size():
		var k := Kart.new()
		k.setup(roster[i])
		add_child(k)
		k.set_physics_process(false)  # (after add_child: entering the tree turns it back on)
		k.position = Vector3((i - (roster.size() - 1) * 0.5) * spacing, 0, 0)
		var label := Label3D.new()
		label.text = "%s\n%s" % [roster[i].display_name, roster[i].from_game]
		label.font_size = 48
		label.outline_size = 12
		label.pixel_size = 0.005
		label.position = Vector3(0, 2.3, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		k.add_child(label)
		_karts.append(k)

	var cam := Camera3D.new()
	add_child(cam)
	var w := roster.size() * spacing
	var d := maxf(4.5, w * 0.9)
	match str(args.get("view", "3q")):
		"front":
			cam.position = Vector3(0, 1.4, -d)
		"back":
			cam.position = Vector3(0, 1.8, d)
		"side":
			cam.position = Vector3(d, 1.2, 0)
		"face":
			var fy := float(args.get("face_y", "1.0"))
			cam.position = Vector3(0.35, fy + 0.35 + (1.0 - fy) * 1.2, -2.3)
		"top":
			cam.position = Vector3(0, d, 0.01)
		_:
			cam.position = Vector3(d * 0.55, 1.8, -d * 0.8)
	cam.look_at(Vector3(0, float(args.get("face_y", "1.0")) if str(args.get("view", "")) == "face" else 0.8, 0), Vector3.UP)
	cam.fov = 30.0 if str(args.get("view", "")) == "face" else 40.0
	cam.current = true


func _process(delta: float) -> void:
	_t += delta
	for k in _karts:
		var steer := sin(_t * 1.6)
		var state := {
			"steer": 0.0, "throttle": 1.0, "speed_ratio": 0.8, "drifting": false, "drift_dir": 0,
			"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": [],
		}
		var events: Array[String] = []
		if fmod(_t, 2.0) < delta and _act != "show":
			events.append("land")
		match _act:
			"show":
				# A 9-second routine: steer, hop, air, land, drift (tiers), release boost, bump, spin.
				var s := fmod(_t, 9.0)
				var hit := func(at: float) -> bool: return s >= at and s - delta < at
				if s < 1.6:
					state.steer = sin(s * 4.0)
				elif s < 2.4:
					state.airborne = true
				elif s < 2.6:
					pass
				elif s < 4.8:
					state.drifting = true
					state.drift_dir = 1
					state.steer = 0.5 + 0.5 * sin(s * 3.0)
				elif s < 6.4:
					state.boosting = true
				elif s < 7.4:
					state.steer = -0.3
				else:
					state.spinning = s < 8.4
				if hit.call(1.6):
					events.append("hop")
				if hit.call(2.4):
					events.append("land")
				for at: float in [3.2, 3.8, 4.4]:
					if hit.call(at):
						events.append("tier_up")
					if state.drifting:
						state.drift_tier = 3 if s >= 4.4 else (2 if s >= 3.8 else (1 if s >= 3.2 else 0))
				if hit.call(4.8):
					events.append("boost")
				if hit.call(6.8):
					events.append("bump")
				if hit.call(7.4):
					events.append("spin")
			"steer":
				state.steer = steer
			"drift":
				state.drifting = true
				state.drift_dir = 1
				state.steer = 0.6 + 0.4 * steer
			"boost":
				state.boosting = true
			"spin":
				state.spinning = true
			"win":
				state.finished = true
			"air":
				state.airborne = true
		state.events = events
		k.body.animate(state.steer, 6.0, delta)
		if k.driver:
			k.driver.forced_expression = _expr
			k.driver.drive(state, delta)
