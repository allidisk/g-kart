extends RefCounted
## What Swat and Construction share: the rig of Arena Cards' people
## (Quaternius, CC0; see characters/swat/SOURCES.md).

static func setup(d: RigDriver) -> void:
	d.model_scale = 0.86
	d.root_bone = "Root"
	d.seat_bone = "Body"
	d.spine_bones = ["Hips", "Abdomen", "Torso", "Chest"]
	d.upper_bones = ["UpperArm.L", "UpperArm.R"]
	d.fore_bones = ["LowerArm.L", "LowerArm.R"]
	d.hand_bones = ["Wrist.L", "Wrist.R"]
	d.thigh_bones = ["UpperLeg.L", "UpperLeg.R"]
	d.shin_bones = ["LowerLeg.L", "LowerLeg.R"]
	d.foot_bones = ["Foot.L", "Foot.R"]
	d.seat_offset = Vector3(0, 0.06, -0.05)
	d.max_stretch = 1.22


## Flat matte colours, lifted a little (`bright`) so the dark outfits still
## read at a distance on track.
static func recolour(model: Node3D, bright: float) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null:
				continue
			var c := m.albedo_color
			var dull := m.resource_name in ["Visor", "Eye", "Eyebrows"]
			var n := StandardMaterial3D.new()
			n.resource_name = m.resource_name
			n.albedo_color = c if dull else Color.from_hsv(c.h, c.s, minf(c.v * (minf(bright, 1.15) if m.resource_name == "Skin" else bright), 1.0))
			n.roughness = 0.2 if m.resource_name == "Visor" else 0.85
			n.metallic_specular = 0.6 if m.resource_name == "Visor" else 0.2
			mi.set_surface_override_material(i, n)
