extends Node
class_name VfxBurstFactory

## Lightweight Pooled/Self-Cleaning 3D Elemental Impact, Dash Afterimage & Astra Bursts
## Honors 3-tier brightness hierarchy (75-100% punchy VFX) and strict dark outlines.


static func spawn_ring_burst(parent: Node, pos: Vector3, color: Color, max_radius: float = 3.2, duration: float = 0.28) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	for ring_idx in range(2):
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.93 if ring_idx == 0 else 0.96
		torus.outer_radius = 1.0
		torus.rings = 32
		torus.ring_segments = 6
		mi.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.98, 0.88, 0.44) if ring_idx == 1 else Color(color.r, color.g, color.b, 0.34)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
		mi.position = pos + Vector3(0, 0.14 + float(ring_idx) * 0.04, 0)
		mi.scale = Vector3(0.35, 0.12, 0.35)
		parent.add_child(mi)

		var target_r := max_radius * (0.95 if ring_idx == 0 else 0.68)
		var dur := duration * 0.85
		var tw := mi.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(target_r, 0.05, target_r), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur)
		tw.chain().tween_callback(mi.queue_free)
	spawn_flipbook_burst(parent, Vector3(pos.x, 0.09, pos.z), "res://assets/vfx/clean_shockwave_4x2.png", 4, 2, max_radius * 1.45, color, duration * 0.9, true)


static func spawn_flipbook_burst(parent: Node, pos: Vector3, sheet_path: String, hframes: int, vframes: int, world_size: float, tint: Color = Color.WHITE, duration: float = 0.26, horizontal_decal: bool = false) -> void:
	if parent == null:
		return
	var tex := AssetCache.get_tex(sheet_path)
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.hframes = hframes
	sp.vframes = vframes
	sp.frame = 0
	sp.pixel_size = world_size / float(maxi(1, tex.get_width() / hframes))
	sp.modulate = Color(tint.r, tint.g, tint.b, 0.96)
	sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED if horizontal_decal else BaseMaterial3D.BILLBOARD_ENABLED
	if horizontal_decal:
		sp.rotation_degrees.x = -90.0
	sp.shaded = false
	sp.no_depth_test = false
	sp.position = pos
	parent.add_child(sp)
	var total_frames := hframes * vframes
	var tw := sp.create_tween()
	tw.tween_method(func(f: float):
		if is_instance_valid(sp):
			sp.frame = clampi(int(f), 0, total_frames - 1)
			sp.modulate.a = clampf(1.0 - (f / float(total_frames)) * 0.45, 0.0, 1.0)
	, 0.0, float(total_frames - 1) + 0.9, duration)
	tw.tween_callback(sp.queue_free)


static func spawn_element_sparks(parent: Node, pos: Vector3, color: Color, count: int = 16) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var particles := GPUParticles3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.045, 0.045, 0.38)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 1.35
	particles.draw_pass_1 = quad
	particles.material_override = mat

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.65, 0.0)
	pmat.spread = 85.0
	pmat.initial_velocity_min = 4.2
	pmat.initial_velocity_max = 9.8
	pmat.gravity = Vector3(0.0, -14.5, 0.0)
	pmat.scale_min = 0.75
	pmat.scale_max = 1.45
	pmat.color = color
	particles.process_material = pmat

	particles.position = pos
	particles.amount = clampi(count, 6, 36)
	particles.one_shot = true
	particles.explosiveness = 0.94
	particles.lifetime = 0.36
	parent.add_child(particles)
	particles.emitting = true

	var tw := particles.create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(particles.queue_free)

	if count >= 14:
		spawn_flipbook_burst(parent, Vector3(pos.x, maxf(pos.y, 1.15), pos.z), "res://assets/vfx/clean_damage_hit_8x1.png", 8, 1, 1.9, color, 0.24)
	else:
		spawn_flipbook_burst(parent, Vector3(pos.x, maxf(pos.y, 1.0), pos.z), "res://assets/vfx/clean_parry_sparks_4x2.png", 4, 2, 1.65, color, 0.22)


static func spawn_dash_afterimage(parent: Node, pos: Vector3, yaw: float, color: Color) -> void:
	if parent == null:
		return
	var ghost := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.36
	cap.height = 1.55
	ghost.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.58)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = mat
	ghost.position = pos + Vector3(0, 0.85, 0)
	ghost.rotation.y = yaw
	parent.add_child(ghost)

	var tw := ghost.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_property(ghost, "scale", Vector3(0.75, 1.08, 0.75), 0.24)
	tw.chain().tween_callback(ghost.queue_free)


static func spawn_pillar_spire(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	var spire := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.15
	cyl.bottom_radius = 1.35
	cyl.height = 3.2
	spire.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spire.material_override = mat
	spire.position = pos + Vector3(0, 0.9, 0)
	spire.scale = Vector3(0.4, 0.2, 0.4)
	parent.add_child(spire)

	var tw := spire.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spire, "scale", Vector3(1.15, 1.35, 1.15), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
	tw.chain().tween_callback(spire.queue_free)
	spawn_flipbook_burst(parent, pos + Vector3(0, 1.85, 0), "res://assets/vfx/clean_molten_burst_4x2.png", 4, 2, 3.4, color, 0.32)


static func spawn_sakuga_hit_clash(parent: Node, pos: Vector3, dir: Vector3, color: Color, is_heavy: bool = false) -> void:
	if parent == null:
		return
	# 1. Crisp 4-point HDR white-gold anime star flash
	var yaw := atan2(dir.x, dir.z)
	for i in range(2):
		var flare := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11 if is_heavy else 0.075, 0.11 if is_heavy else 0.075, 2.8 if is_heavy else 1.85)
		flare.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = (Color(1.0, 0.96, 0.82) * 2.15) if i == 0 else (color * 1.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flare.material_override = mat
		flare.position = pos + Vector3(0, 1.15, 0)
		flare.rotation = Vector3(0.45 if i == 0 else -0.45, yaw + (0.78 if i == 1 else 0.0), 0.25)
		parent.add_child(flare)
		var tw := flare.create_tween()
		tw.set_parallel(true)
		tw.tween_property(flare, "scale", Vector3(0.35, 0.35, 1.45), 0.15).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.15)
		tw.chain().tween_callback(flare.queue_free)

	# 2. Directional Blood/Ink Splatter Flipbook
	spawn_flipbook_burst(parent, pos + Vector3(0, 1.05, 0), "res://assets/vfx/clean_blood_splatter_4x2.png", 4, 2, 2.6 if is_heavy else 1.9, color, 0.24)
	spawn_element_sparks(parent, pos + Vector3(0, 1.1, 0), color * 1.35, 18 if is_heavy else 12)


static func spawn_ground_elemental_scar(parent: Node, pos: Vector3, elem: String) -> void:
	if parent == null:
		return
	var gpos := Vector3(pos.x, 0.10, pos.z)
	if elem == "agni":
		spawn_flipbook_burst(parent, gpos, "res://assets/vfx/clean_molten_slag_4x2.png", 4, 2, 3.6, Color("#ff6a18"), 0.36, true)
	elif elem == "varuna":
		spawn_ring_burst(parent, gpos, Color("#38bdf8"), 3.2, 0.28)
	elif elem == "vajra":
		spawn_ring_burst(parent, gpos, Color("#c084fc"), 3.5, 0.24)
	else:
		spawn_ring_burst(parent, gpos, Color("#34d399"), 3.0, 0.26)
