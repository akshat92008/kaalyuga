extends Node3D
class_name WeaponRibbon3D

## Weapon-Specific Ufotable / Demon Slayer Breathing VFX Geometry Generator
## - "parashu": Massive Hinokami Sun great-axe arcs & solar halo cleaves (style_mode = 0)
## - "khadga": Dual-layered Hokusai curling-wave & spiral X-slash katana ribbons (style_mode = 1/2)
## - "vajra_shula": Piercing Z-bolt lightning chains & fanning triple trident spears (style_mode = 3)

var _mesh_instance: MeshInstance3D
var _imm_mesh: ImmediateMesh
var _mat: ShaderMaterial
var _ink_mesh: MeshInstance3D
var _ink_imm: ImmediateMesh
var _ink_mat: StandardMaterial3D

var _swing_active: bool = false
var _swing_elapsed: float = 0.0
var _swing_duration: float = 0.22
var _fade_timer: float = 0.0
var _fade_duration: float = 0.16

var _origin: Vector3 = Vector3.ZERO
var _forward: Vector3 = Vector3.FORWARD
var _inner_r: float = 0.95
var _outer_r: float = 3.25
var _start_angle: float = -1.35
var _end_angle: float = 1.35
var _tilt_rad: float = 0.32
var _height_y: float = 1.15

var _weapon_id: String = "parashu"
var _vfx_shape: String = "crescent" # "crescent" | "dual_wave" | "thunder_lance" | "thunder_fan" | "tornado"

const ELEMENT_PALETTES := {
	"agni": { "core": Color(1.0, 0.98, 0.78), "mid": Color(1.0, 0.34, 0.05), "mode": 0.0 },
	"varuna": { "core": Color(0.94, 0.99, 1.0), "mid": Color(0.06, 0.58, 0.99), "mode": 1.0 },
	"vayu": { "core": Color(0.92, 1.0, 0.94), "mid": Color(0.10, 0.88, 0.54), "mode": 2.0 },
	"vajra": { "core": Color(1.0, 0.98, 0.82), "mid": Color(0.68, 0.32, 1.0), "mode": 3.0 },
}


func _ready() -> void:
	top_level = true
	_imm_mesh = ImmediateMesh.new()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _imm_mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/demon_slayer_vfx.gdshader")
	_mesh_instance.material_override = _mat
	add_child(_mesh_instance)

	_ink_imm = ImmediateMesh.new()
	_ink_mesh = MeshInstance3D.new()
	_ink_mesh.mesh = _ink_imm
	_ink_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink_mat = StandardMaterial3D.new()
	_ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink_mat.albedo_color = Color(0.04, 0.02, 0.08, 0.92)
	_ink_mesh.material_override = _ink_mat
	add_child(_ink_mesh)
	set_element("agni")


func bind_blade_sockets(_root_sock: Node3D, _tip_sock: Node3D) -> void:
	pass


func set_element(element_id: String, force_mode: float = -1.0) -> void:
	var pal: Dictionary = ELEMENT_PALETTES.get(element_id, ELEMENT_PALETTES["agni"])
	_mat.set_shader_parameter("core_color", pal["core"])
	_mat.set_shader_parameter("mid_color", pal["mid"])
	_mat.set_shader_parameter("style_mode", force_mode if force_mode >= 0.0 else float(pal["mode"]))


func trigger_weapon_sweep(weapon_id: String, origin: Vector3, dir: Vector3, swing_kind: String, element_id: String, reach_bonus: float = 0.0) -> void:
	_weapon_id = weapon_id
	_origin = origin
	_forward = dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD
	_swing_active = true
	_swing_elapsed = 0.0
	_fade_timer = 0.0

	# Override style_mode & signature geometry shape per weapon family
	if weapon_id == "vajra_shula":
		set_element(element_id if element_id == "vajra" else "vajra", 3.0)
		if swing_kind in ["attack3", "heavy_thrust", "heavy_smash", "heavy_pillar"]:
			_vfx_shape = "thunder_fan"
			_swing_duration = 0.22
			_fade_duration = 0.18
			_outer_r = 5.2 + reach_bonus
			_height_y = 1.12
		else:
			_vfx_shape = "thunder_lance"
			_swing_duration = 0.16
			_fade_duration = 0.14
			_outer_r = 4.35 + reach_bonus
			_start_angle = 0.18 if swing_kind == "attack1" else -0.18
			_height_y = 1.10
	elif weapon_id == "khadga":
		var mode := 2.0 if element_id == "vayu" else 1.0
		var el := element_id if element_id in ["varuna", "vayu"] else "varuna"
		set_element(el, mode)
		if swing_kind == "heavy_pillar":
			_vfx_shape = "tornado"
			_swing_duration = 0.28
			_fade_duration = 0.22
			_inner_r = 1.05
			_outer_r = 4.1 + reach_bonus
			_start_angle = -3.14
			_end_angle = 3.14
			_tilt_rad = 0.12
			_height_y = 1.05
		else:
			_vfx_shape = "dual_wave"
			_swing_duration = 0.19 if swing_kind.begins_with("attack") else 0.25
			_fade_duration = 0.18
			_inner_r = 0.95
			_outer_r = (3.45 if swing_kind != "attack3" else 4.15) + reach_bonus
			_start_angle = 1.55 if swing_kind == "attack2" else (-2.15 if swing_kind in ["attack3", "heavy_smash"] else -1.55)
			_end_angle = -1.55 if swing_kind == "attack2" else (2.15 if swing_kind in ["attack3", "heavy_smash"] else 1.55)
			_tilt_rad = -0.34 if swing_kind == "attack2" else 0.36
			_height_y = 1.12
	else:
		# PARASHU (Bloodforged Great-Axe — Hinokami Kagura wide serrated solar arcs)
		set_element(element_id, 0.0 if element_id == "agni" else -1.0)
		_vfx_shape = "tornado" if swing_kind == "heavy_pillar" else "crescent"
		match swing_kind:
			"attack1":
				_swing_duration = 0.18
				_fade_duration = 0.15
				_inner_r = 1.05
				_outer_r = 3.55 + reach_bonus
				_start_angle = -1.55
				_end_angle = 1.55
				_tilt_rad = 0.42
				_height_y = 1.15
			"attack2":
				_swing_duration = 0.18
				_fade_duration = 0.15
				_inner_r = 1.05
				_outer_r = 3.65 + reach_bonus
				_start_angle = 1.60
				_end_angle = -1.60
				_tilt_rad = -0.38
				_height_y = 1.18
			"attack3":
				_swing_duration = 0.22
				_fade_duration = 0.19
				_inner_r = 1.00
				_outer_r = 4.20 + reach_bonus
				_start_angle = -2.35
				_end_angle = 2.35
				_tilt_rad = 0.18
				_height_y = 1.10
			"heavy_smash", "heavy_thrust":
				_swing_duration = 0.26
				_fade_duration = 0.22
				_inner_r = 0.90
				_outer_r = 4.55 + reach_bonus
				_start_angle = -2.25
				_end_angle = 2.25
				_tilt_rad = 0.56
				_height_y = 1.12
			_:
				_swing_duration = 0.28
				_fade_duration = 0.22
				_inner_r = 1.15
				_outer_r = 4.15 + reach_bonus
				_start_angle = -3.14
				_end_angle = 3.14
				_tilt_rad = 0.08
				_height_y = 1.05

	_mat.set_shader_parameter("ribbon_alpha", 1.0)
	_rebuild_geometry(0.84)


func trigger_arc_sweep(origin: Vector3, dir: Vector3, swing_kind: String, element_id: String, reach_bonus: float = 0.0) -> void:
	trigger_weapon_sweep(_weapon_id, origin, dir, swing_kind, element_id, reach_bonus)


func update_origin(new_origin: Vector3) -> void:
	_origin = new_origin


func end_swing() -> void:
	if _swing_active:
		_swing_active = false
		_fade_timer = _fade_duration


func _process(delta: float) -> void:
	if _swing_active:
		_swing_elapsed += delta
		var progress := clampf(_swing_elapsed / maxf(0.01, _swing_duration), 0.22, 1.0)
		_mat.set_shader_parameter("ribbon_alpha", 1.0)
		_rebuild_geometry(progress)
		if _swing_elapsed >= _swing_duration:
			_swing_active = false
			_fade_timer = _fade_duration
	elif _fade_timer > 0.0:
		_fade_timer = maxf(0.0, _fade_timer - delta)
		var alpha := clampf(_fade_timer / maxf(0.01, _fade_duration), 0.0, 1.0)
		_mat.set_shader_parameter("ribbon_alpha", alpha)
		_ink_mat.albedo_color.a = alpha * 0.88
		_rebuild_geometry(1.0)
		if _fade_timer <= 0.0:
			_imm_mesh.clear_surfaces()
			_ink_imm.clear_surfaces()


func _rebuild_geometry(progress: float) -> void:
	_imm_mesh.clear_surfaces()
	_ink_imm.clear_surfaces()
	var yaw_base := atan2(_forward.x, _forward.z)
	var basis_yaw := Basis(Vector3.UP, yaw_base)

	if _vfx_shape == "thunder_lance":
		_emit_thunder_bolt(basis_yaw, _start_angle, _outer_r * clampf(progress + 0.2, 0.35, 1.0), 0.72)
		_emit_thunder_bolt(basis_yaw, -_start_angle * 0.6, _outer_r * 0.82 * clampf(progress + 0.2, 0.35, 1.0), 0.42)
		return
	elif _vfx_shape == "thunder_fan":
		var len_f := _outer_r * clampf(progress + 0.25, 0.45, 1.0)
		for ang_off in [-0.42, 0.0, 0.42]:
			_emit_thunder_bolt(basis_yaw, ang_off, len_f, 0.78 if ang_off == 0.0 else 0.56)
		return
	elif _vfx_shape == "dual_wave":
		# Primary Hokusai Outer Crest + Secondary Inner Spiral Swirl
		_emit_crescent_strip(basis_yaw, progress, _inner_r, _outer_r, _start_angle, _end_angle, _tilt_rad, _height_y)
		_emit_crescent_strip(basis_yaw, progress, _inner_r * 0.55, _outer_r * 0.64, -_start_angle * 0.85, -_end_angle * 0.85, -_tilt_rad * 0.85, _height_y + 0.32)
		return

	_emit_crescent_strip(basis_yaw, progress, _inner_r, _outer_r, _start_angle, _end_angle, _tilt_rad, _height_y)
	if _vfx_shape == "tornado":
		_emit_crescent_strip(basis_yaw, progress, _inner_r * 0.75, _outer_r * 0.76, -_start_angle, -_end_angle, -0.14, _height_y + 0.52)


func _emit_crescent_strip(basis_yaw: Basis, progress: float, r_in_base: float, r_out_base: float, s_ang: float, e_ang: float, tilt: float, h_y: float) -> void:
	var steps := 26
	var cur_end := lerpf(s_ang, e_ang, progress)
	var tail_start := lerpf(s_ang, e_ang, maxf(0.0, progress - 0.90))

	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(tail_start, cur_end, u)
		var envelope := sin(pow(u, 0.68) * PI * 0.90)
		var width_r := clampf(envelope, 0.05, 1.0)
		var r_in := lerpf(r_out_base, r_in_base, width_r)

		var local_dir := Vector3(sin(ang), 0.0, cos(ang))
		var tilt_y := sin(ang) * tilt
		var p_in := _origin + basis_yaw * (local_dir * r_in + Vector3(0.0, h_y + tilt_y * 0.45, 0.0))
		var p_out := _origin + basis_yaw * (local_dir * r_out_base + Vector3(0.0, h_y + tilt_y, 0.0))
		p_in.y = maxf(0.18, p_in.y)
		p_out.y = maxf(0.22, p_out.y)

		_imm_mesh.surface_set_uv(Vector2(0.0, u))
		_imm_mesh.surface_add_vertex(p_in)
		_imm_mesh.surface_set_uv(Vector2(1.0, u))
		_imm_mesh.surface_add_vertex(p_out)
	_imm_mesh.surface_end()

	# Paired outer Sumi-e black brush stroke backing ribbon
	_ink_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(tail_start, cur_end, u)
		var envelope := sin(pow(u, 0.68) * PI * 0.90)
		var local_dir := Vector3(sin(ang), 0.0, cos(ang))
		var tilt_y := sin(ang) * tilt
		var ink_w := 0.22 * clampf(envelope, 0.05, 1.0)
		var p_i1 := _origin + basis_yaw * (local_dir * (r_out_base - 0.06) + Vector3(0.0, h_y + tilt_y - 0.03, 0.0))
		var p_i2 := _origin + basis_yaw * (local_dir * (r_out_base + ink_w) + Vector3(0.0, h_y + tilt_y - 0.03, 0.0))
		_ink_imm.surface_add_vertex(p_i1)
		_ink_imm.surface_add_vertex(p_i2)
	_ink_imm.surface_end()


func _emit_thunder_bolt(basis_yaw: Basis, yaw_offset: float, bolt_len: float, width_max: float) -> void:
	# Multi-segment jagged Z-shaped Thunderclap lightning bolt along forward vector
	var segs := 14
	var b_rot := basis_yaw * Basis(Vector3.UP, yaw_offset)
	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var z := lerpf(0.35, bolt_len, u)
		# Crisp zig-zag horizontal/vertical kink (zero kink at origin & tip)
		var envelope := sin(u * PI)
		var kink_x := (1.0 if (i % 2 == 1) else -1.0) * 0.44 * envelope
		var kink_y := (0.20 if (i % 3 == 1) else -0.14) * envelope
		var half_w := lerpf(width_max, 0.05, pow(u, 0.65)) * (0.35 + 0.65 * envelope)
		var p_l := _origin + b_rot * Vector3(kink_x - half_w, _height_y + kink_y, z)
		var p_r := _origin + b_rot * Vector3(kink_x + half_w, _height_y + kink_y + 0.08, z)
		_imm_mesh.surface_set_uv(Vector2(0.0, u))
		_imm_mesh.surface_add_vertex(p_l)
		_imm_mesh.surface_set_uv(Vector2(1.0, u))
		_imm_mesh.surface_add_vertex(p_r)
	_imm_mesh.surface_end()
