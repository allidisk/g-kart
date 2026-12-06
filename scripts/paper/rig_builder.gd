class_name RigBuilder
extends RefCounted
## Builds a PaperRig from a sliced character's rig.json (copied from Project
## Hop, scripts/paper/rig_builder.gd; loads from any folder here).


static func build(rig_json_path: String, node_name := "") -> PaperRig:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(rig_json_path))
	if not d is Dictionary:
		push_error("Bad rig file: %s" % rig_json_path)
		return null
	var base := rig_json_path.get_base_dir()
	var ps := float(d.get("pixel_size", 0.0025))

	var rig := PaperRig.new()
	rig.name = node_name if not node_name.is_empty() else base.get_base_dir().get_file()
	var vis := Node3D.new()
	vis.name = "Visual"
	rig.add_child(vis)
	rig.visual = vis
	rig.front_facing = str(d.get("facing", "side")) == "front"

	# Create parts parents-first.
	var defs: Dictionary = d.get("parts", {})
	var nodes := {}
	var pending: Array = defs.keys()
	var guard := 0
	while not pending.is_empty() and guard < 100:
		guard += 1
		for pname: String in pending.duplicate():
			var pd: Dictionary = defs[pname]
			var parent_name := str(pd.get("parent", ""))
			if not parent_name.is_empty() and not nodes.has(parent_name):
				continue
			var p := PaperPart.new()
			p.name = pname
			p.pixel_size = ps
			p.layer = float(pd.get("layer", 0))
			p.pivot_px = Vector2(pd.pivot[0], pd.pivot[1])
			p.texture = load(base.path_join(str(pd.texture)))
			if pd.has("back"):
				p.back_texture = load(base.path_join(str(pd.back)))
			p.position = Vector3(float(pd.pos[0]) * ps, -float(pd.pos[1]) * ps, 0.0)
			PaperRig.apply_rest(p, pd.get("rest", 0.0))
			var parent: Node3D = vis if parent_name.is_empty() else nodes[parent_name]
			parent.add_child(p)
			nodes[pname] = p
			pending.erase(pname)

	rig.poses = d.get("poses", {})
	var faces: Dictionary = d.get("faces", {})
	for fname: String in faces:
		var t: Texture2D = load(base.path_join(str(faces[fname])))
		if t:
			rig.faces[fname] = t
	var fp := str(d.get("face_part", ""))
	if nodes.has(fp):
		rig.face_part = nodes[fp]
	rig.set_mood(str(d.get("default_face", "neutral")))
	return rig
