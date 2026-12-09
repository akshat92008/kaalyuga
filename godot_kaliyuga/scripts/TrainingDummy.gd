extends StaticBody3D
class_name TrainingDummy

## Savitri's Boat Hub Practice Dummy beside Lohakara's Forge
## Lets Rudra test all 3 Weapons, 3 Vritti Forms, Astras & [Z] Kala-Bhairava Susanoo safely!

var dummy_mesh: MeshInstance3D
var cel_shader: Shader = preload("res://shaders/demon_slayer_cel.gdshader")


func _ready() -> void:
	add_to_group("enemies")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0, 0.95, 0)
	add_child(col)

	add_child(AssetCache.create_contact_shadow(1.5))

	var effigy := AssetCache.get_scene("res://assets/models/enemy_ironmaw_gladiator.glb")
	if effigy:
		var inst := effigy.instantiate() as Node3D
		inst.scale = Vector3.ONE * 1.12
		inst.rotation.y = -2.2
		add_child(inst)
		_apply_bronze_cel(inst)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.play("idle")

	var lbl := Label3D.new()
	lbl.text = "PRACTICE EFFIGY"
	lbl.position = Vector3(0, 2.35, 0)
	lbl.font_size = 24
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color("#ffb347")
	add_child(lbl)


func _apply_bronze_cel(node: Node) -> void:
	var out_sh: Shader = preload("res://shaders/sumi_ink_outline.gdshader")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var orig := mi.get_active_material(i)
			var cel := ShaderMaterial.new()
			cel.shader = cel_shader
			cel.set_shader_parameter("role_palette", 4.0)
			cel.set_shader_parameter("self_lit_strength", 0.24)
			cel.set_shader_parameter("tint_color", Color(1.0, 0.96, 0.90))
			cel.set_shader_parameter("shadow_tint", Color("#261844"))
			cel.set_shader_parameter("rim_color", Color("#ffd86b"))
			if orig is StandardMaterial3D and orig.albedo_texture:
				cel.set_shader_parameter("albedo_tex", orig.albedo_texture)
			var out := ShaderMaterial.new()
			out.shader = out_sh
			out.set_shader_parameter("outline_color", Color("#12081c"))
			out.set_shader_parameter("outline_width_px", 1.85)
			cel.next_pass = out
			mi.set_surface_override_material(i, cel)
	for c in node.get_children():
		_apply_bronze_cel(c)


func receive_player_hit(dmg: float, posture_dmg: float, _kb: Vector3, element_id: String, is_crit: bool) -> bool:
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ffd86b") if is_crit else Color("#ff7042"), 2.1, 0.22)
	var tw := create_tween()
	tw.tween_property(self, "rotation_degrees:z", 10.0, 0.06)
	tw.tween_property(self, "rotation_degrees:z", 0.0, 0.14)
	var p := get_tree().get_first_node_in_group("player")
	if p:
		p.emit_signal("combat_callout", "DUMMY HIT: %d %s (%s)" % [int(dmg), "CRIT!" if is_crit else "", element_id.to_upper()], Color("#ffd86b"))
	return false
