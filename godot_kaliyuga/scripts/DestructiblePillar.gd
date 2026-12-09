extends StaticBody3D
class_name DestructiblePillar

## Destructible Charnel Stone Pillar
## Dundubhi's horn rush into this pillar shatters it, breaks 45% Posture, and stuns him.

signal pillar_shattered(pos: Vector3)

var is_intact: bool = true
var visual_mesh: Node3D
var col_shape: CollisionShape3D
var cel_shader: Shader = preload("res://shaders/demon_slayer_cel.gdshader")
var outline_shader: Shader = preload("res://shaders/sumi_ink_outline.gdshader")


func _ready() -> void:
	add_to_group("destructible_pillars")
	col_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.05
	cyl.height = 5.2
	col_shape.shape = cyl
	col_shape.position = Vector3(0, 2.5, 0)
	add_child(col_shape)

	add_child(AssetCache.create_contact_shadow(1.8))

	var pillar_scene := AssetCache.get_scene("res://assets/env3d/brass_brazier.glb")
	if pillar_scene:
		visual_mesh = pillar_scene.instantiate()
		visual_mesh.scale = Vector3(1.15, 1.25, 1.15)
		add_child(visual_mesh)
		_tint_pillar(visual_mesh)

	var flame_tex := AssetCache.get_tex("res://assets/vfx/painted_flame_4x1.png")
	if flame_tex and visual_mesh:
		var fl := Sprite3D.new()
		fl.texture = flame_tex
		fl.hframes = 4
		fl.vframes = 1
		fl.frame = 0
		fl.pixel_size = 1.45 / float(maxi(1, flame_tex.get_width() / 4))
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fl.shaded = false
		fl.position = Vector3(0, 1.45, 0)
		visual_mesh.add_child(fl)


func _tint_pillar(node: Node) -> void:
	var brass_tex := AssetCache.get_tex("res://assets/env3d/brass_patina_albedo.png")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var orig := mi.get_active_material(i)
			var cel := ShaderMaterial.new()
			cel.shader = cel_shader
			cel.set_shader_parameter("role_palette", 4.0)
			cel.set_shader_parameter("self_lit_strength", 0.24)
			cel.set_shader_parameter("tint_color", Color("#ffb86c"))
			cel.set_shader_parameter("shadow_tint", Color("#2a1644"))
			cel.set_shader_parameter("rim_color", Color("#ff9842"))
			if orig is StandardMaterial3D and orig.albedo_texture:
				cel.set_shader_parameter("albedo_tex", orig.albedo_texture)
			elif brass_tex:
				cel.set_shader_parameter("albedo_tex", brass_tex)
			var out := ShaderMaterial.new()
			out.shader = outline_shader
			out.set_shader_parameter("outline_color", Color(0.05, 0.03, 0.03, 1.0))
			out.set_shader_parameter("outline_width_px", 1.65)
			cel.next_pass = out
			mi.set_surface_override_material(i, cel)
	for c in node.get_children():
		_tint_pillar(c)


func shatter() -> void:
	if not is_intact:
		return
	is_intact = false
	if col_shape:
		col_shape.set_deferred("disabled", true)
	if visual_mesh:
		# Collapse top downward into rubble base
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(visual_mesh, "scale", Vector3(1.25, 0.22, 1.25), 0.22).set_ease(Tween.EASE_IN)
		tw.tween_property(visual_mesh, "rotation_degrees:z", 14.0, 0.22)
	VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.5, 0), Color("#d9c29c"), 26)
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ffb866"), 4.0, 0.32)
	emit_signal("pillar_shattered", global_position)
