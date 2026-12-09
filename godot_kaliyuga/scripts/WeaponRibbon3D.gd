extends Node3D
class_name WeaponRibbon3D

## Dual-Socket 60 Hz Catmull-Rom Spline Weapon Trail Generator (Blueprint Section 8)
## - Samples physical Socket_BladeRoot & Socket_BladeTip transforms at fixed 60 Hz
## - Subdivides raw samples 4x via Catmull-Rom splines (max 57 cross-sections / 114 verts / 112 tris)
## - Freezes sample age & fade during hitstop so blade, enemy, and trail lock cleanly
## - Renders paired Sumi-e black brush ink under-layer + elemental Demon Slayer shader ribbon

const MAX_RAW_SAMPLES := 15
const SUBDIV_PER_SEG := 4
const TRAIL_LIFETIME_SEC := 0.25

var _mesh_instance: MeshInstance3D
var _imm_mesh: ImmediateMesh
var _mat: ShaderMaterial
var _ink_mesh: MeshInstance3D
var _ink_imm: ImmediateMesh
var _ink_mat: StandardMaterial3D

var _root_socket: Node3D = null
var _tip_socket: Node3D = null

var _swing_active: bool = false
var _swing_elapsed: float = 0.0
var _swing_duration: float = 0.22
var _fade_timer: float = 0.0
var _fade_duration: float = 0.16
var _hitstop_frozen: bool = false

var _origin: Vector3 = Vector3.ZERO
var _forward: Vector3 = Vector3.FORWARD
var _inner_r: float = 0.95
var _outer_r: float = 3.25
var _start_angle: float = -1.35
var _end_angle: float = 1.35
var _tilt_rad: float = 0.32
var _height_y: float = 1.15

var _weapon_id: String = "parashu"
var _vfx_shape: String = "socket_spline" # "socket_spline" | "dual_wave" | "thunder_lance" | "thunder_fan" | "tornado"

# Pre-allocated circular sample ring buffer (zero per-tick heap allocations)
var _sample_roots: PackedVector3Array = PackedVector3Array()
var _sample_tips: PackedVector3Array = PackedVector3Array()
var _sample_ages: PackedFloat32Array = PackedFloat32Array()
var _sample_count: int = 0

# Pre-allocated Catmull-Rom output buffers (up to (15-1)*4 + 1 = 57 cross-sections = 114 verts)
var _sub_roots: PackedVector3Array = PackedVector3Array()
var _sub_tips: PackedVector3Array = PackedVector3Array()

const ELEMENT_PALETTES := {
	"agni": { "core": Color(1.0, 0.98, 0.78), "mid": Color(1.0, 0.34, 0.05), "mode": 0.0 },
	"varuna": { "core": Color(0.94, 0.99, 1.0), "mid": Color(0.06, 0.58, 0.99), "mode": 1.0 },
	"vayu": { "core": Color(0.92, 1.0, 0.94), "mid": Color(0.10, 0.88, 0.54), "mode": 2.0 },
	"vajra": { "core": Color(1.0, 0.98, 0.82), "mid": Color(0.68, 0.32, 1.0), "mode": 3.0 },
}


func _ready() -> void:
	top_level = true
	_sample_roots.resize(MAX_RAW_SAMPLES)
	_sample_tips.resize(MAX_RAW_SAMPLES)
	_sample_ages.resize(MAX_RAW_SAMPLES)
	var max_sub := (MAX_RAW_SAMPLES - 1) * SUBDIV_PER_SEG + 1
	_sub_roots.resize(max_sub)
	_sub_tips.resize(max_sub)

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
	_ink_mat.albedo_color = Color(0.04, 0.02, 0.08, 0.90)
	_ink_mesh.material_override = _ink_mat
	add_child(_ink_mesh)
	set_element("agni")


func bind_blade_sockets(root_sock: Node3D, tip_sock: Node3D) -> void:
	_root_socket = root_sock
	_tip_socket = tip_sock


func set_hitstop_frozen(frozen: bool) -> void:
	_hitstop_frozen = frozen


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
	_sample_count = 0

	if weapon_id == "vajra_shula":
		set_element("vajra", 3.0)
		if swing_kind in ["attack3", "heavy_thrust", "heavy_smash", "heavy_pillar"]:
			_vfx_shape = "thunder_fan"
			_swing_duration = 0.22
			_fade_duration = 0.16
			_outer_r = 4.6 + reach_bonus
			_height_y = 1.12
		else:
			_vfx_shape = "thunder_lance"
			_swing_duration = 0.16
			_fade_duration = 0.13
			_outer_r = 3.9 + reach_bonus
			_start_angle = 0.16 if swing_kind == "attack1" else -0.16
			_height_y = 1.10
	elif weapon_id == "khadga":
		var mode := 2.0 if element_id == "vayu" else 1.0
		var el := element_id if element_id in ["varuna", "vayu"] else "varuna"
		set_element(el, mode)
		if swing_kind == "heavy_pillar":
			_vfx_shape = "tornado"
			_swing_duration = 0.26
			_fade_duration = 0.20
			_inner_r = 1.05
			_outer_r = 3.6 + reach_bonus
			_start_angle = -3.14
			_end_angle = 3.14
			_tilt_rad = 0.12
			_height_y = 1.05
		else:
			_vfx_shape = "socket_spline"
			_swing_duration = 0.20 if swing_kind.begins_with("attack") else 0.25
			_fade_duration = 0.16
			_inner_r = 1.00
			_outer_r = (3.15 if swing_kind != "attack3" else 3.75) + reach_bonus
			_start_angle = 1.45 if swing_kind == "attack2" else (-1.85 if swing_kind in ["attack3", "heavy_smash"] else -1.45)
			_end_angle = -1.45 if swing_kind == "attack2" else (1.85 if swing_kind in ["attack3", "heavy_smash"] else 1.45)
			_tilt_rad = -0.34 if swing_kind == "attack2" else 0.36
			_height_y = 1.12
	else:
		# PARASHU (Bloodforged Great-Axe)
		set_element(element_id, 0.0 if element_id == "agni" else -1.0)
		_vfx_shape = "tornado" if swing_kind == "heavy_pillar" else "socket_spline"
		match swing_kind:
			"attack1":
				_swing_duration = 0.22
				_fade_duration = 0.16
				_inner_r = 1.05
				_outer_r = 3.25 + reach_bonus
				_start_angle = -1.45
				_end_angle = 1.45
				_tilt_rad = 0.38
				_height_y = 1.14
			"attack2":
				_swing_duration = 0.22
				_fade_duration = 0.16
				_inner_r = 1.05
				_outer_r = 3.35 + reach_bonus
				_start_angle = 1.50
				_end_angle = -1.50
				_tilt_rad = -0.36
				_height_y = 1.16
			"attack3":
				_swing_duration = 0.25
				_fade_duration = 0.18
				_inner_r = 1.00
				_outer_r = 3.75 + reach_bonus
				_start_angle = -2.10
				_end_angle = 2.10
				_tilt_rad = 0.18
				_height_y = 1.10
			_:
				_swing_duration = 0.26
				_fade_duration = 0.20
				_inner_r = 0.95
				_outer_r = 3.95 + reach_bonus
				_start_angle = -2.00
				_end_angle = 2.00
				_tilt_rad = 0.48
				_height_y = 1.12

	_seed_initial_socket_sample()
	_mat.set_shader_parameter("ribbon_alpha", 0.96)
	_ink_mat.albedo_color.a = 0.88
	_rebuild_geometry(0.28)


func _seed_initial_socket_sample() -> void:
	if is_instance_valid(_root_socket) and is_instance_valid(_tip_socket):
		var r0 := _root_socket.global_position
		var t0 := _tip_socket.global_position
		_push_raw_sample(r0, t0)


func _push_raw_sample(r_pos: Vector3, t_pos: Vector3) -> void:
	# Ensure readable blade width along blade direction while remaining anchored on physical steel edge
	var span_vec := t_pos - r_pos
	var span_len := span_vec.length()
	if span_len < 0.72 and span_len > 0.001:
		var dir_b := span_vec / span_len
		r_pos = t_pos - dir_b * 0.72
	elif span_len <= 0.001:
		r_pos = t_pos - _forward * 0.72

	if _sample_count < MAX_RAW_SAMPLES:
		_sample_roots[_sample_count] = r_pos
		_sample_tips[_sample_count] = t_pos
		_sample_ages[_sample_count] = 0.0
		_sample_count += 1
	else:
		for i in range(MAX_RAW_SAMPLES - 1):
			_sample_roots[i] = _sample_roots[i + 1]
			_sample_tips[i] = _sample_tips[i + 1]
			_sample_ages[i] = _sample_ages[i + 1]
		_sample_roots[MAX_RAW_SAMPLES - 1] = r_pos
		_sample_tips[MAX_RAW_SAMPLES - 1] = t_pos
		_sample_ages[MAX_RAW_SAMPLES - 1] = 0.0


func trigger_arc_sweep(origin: Vector3, dir: Vector3, swing_kind: String, element_id: String, reach_bonus: float = 0.0) -> void:
	trigger_weapon_sweep(_weapon_id, origin, dir, swing_kind, element_id, reach_bonus)


func update_origin(new_origin: Vector3) -> void:
	_origin = new_origin


func end_swing() -> void:
	if _swing_active:
		_swing_active = false
		_fade_timer = _fade_duration


func sample_sockets_tick(delta: float) -> void:
	if _hitstop_frozen:
		return
	if _swing_active:
		for i in range(_sample_count):
			_sample_ages[i] += delta
		if _vfx_shape == "socket_spline" and is_instance_valid(_root_socket) and is_instance_valid(_tip_socket):
			_push_raw_sample(_root_socket.global_position, _tip_socket.global_position)


func _process(delta: float) -> void:
	if _hitstop_frozen:
		return

	if _swing_active:
		_swing_elapsed += delta
		var progress := clampf(_swing_elapsed / maxf(0.01, _swing_duration), 0.20, 1.0)
		_mat.set_shader_parameter("ribbon_alpha", 0.96)
		_ink_mat.albedo_color.a = 0.88
		_rebuild_geometry(progress)
		if _swing_elapsed >= _swing_duration:
			_swing_active = false
			_fade_timer = _fade_duration
	elif _fade_timer > 0.0:
		_fade_timer = maxf(0.0, _fade_timer - delta)
		var alpha := clampf(_fade_timer / maxf(0.01, _fade_duration), 0.0, 1.0)
		_mat.set_shader_parameter("ribbon_alpha", alpha * 0.96)
		_ink_mat.albedo_color.a = alpha * 0.86
		_rebuild_geometry(1.0)
		if _fade_timer <= 0.0:
			_imm_mesh.clear_surfaces()
			_ink_imm.clear_surfaces()
			_sample_count = 0


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _sockets_moved_meaningfully() -> bool:
	if _sample_count < 3:
		return false
	var travel := 0.0
	for i in range(1, _sample_count):
		travel += _sample_tips[i].distance_to(_sample_tips[i - 1])
	return travel >= 0.42


func _rebuild_geometry(progress: float) -> void:
	_imm_mesh.clear_surfaces()
	_ink_mesh.visible = true
	_ink_imm.clear_surfaces()

	var yaw_base := atan2(_forward.x, _forward.z)
	var basis_yaw := Basis(Vector3.UP, yaw_base)

	if _vfx_shape == "thunder_lance":
		var origin_pt := _tip_socket.global_position if is_instance_valid(_tip_socket) else (_origin + Vector3(0.0, _height_y, 0.0))
		_emit_thunder_bolt(origin_pt, basis_yaw, _start_angle, _outer_r * clampf(progress + 0.2, 0.35, 1.0), 0.56)
		_emit_thunder_bolt(origin_pt, basis_yaw, -_start_angle * 0.6, _outer_r * 0.80 * clampf(progress + 0.2, 0.35, 1.0), 0.34)
		return
	elif _vfx_shape == "thunder_fan":
		var origin_pt := _tip_socket.global_position if is_instance_valid(_tip_socket) else (_origin + Vector3(0.0, _height_y, 0.0))
		var len_f := _outer_r * clampf(progress + 0.25, 0.45, 1.0)
		for ang_off in [-0.38, 0.0, 0.38]:
			_emit_thunder_bolt(origin_pt, basis_yaw, ang_off, len_f, 0.62 if ang_off == 0.0 else 0.44)
		return
	elif _vfx_shape == "socket_spline":
		if _sockets_moved_meaningfully():
			_emit_socket_catmull_ribbon()
			return
		# Fallback smooth arc anchored outside torso while socket buffer builds during early frames
		_emit_crescent_strip(basis_yaw, progress, _inner_r, _outer_r, _start_angle, _end_angle, _tilt_rad, _height_y)
		return

	_emit_crescent_strip(basis_yaw, progress, _inner_r, _outer_r, _start_angle, _end_angle, _tilt_rad, _height_y)
	if _vfx_shape == "tornado":
		_emit_crescent_strip(basis_yaw, progress, _inner_r * 0.78, _outer_r * 0.78, -_start_angle, -_end_angle, -0.14, _height_y + 0.48)


func _emit_socket_catmull_ribbon() -> void:
	# 4x Catmull-Rom subdivision across live blade socket ring buffer (<= 57 cross-sections / 114 verts)
	var sub_count := 0
	var max_sub := _sub_roots.size()
	for i in range(_sample_count - 1):
		var i0 := maxi(0, i - 1)
		var i1 := i
		var i2 := i + 1
		var i3 := mini(_sample_count - 1, i + 2)
		var steps_here := SUBDIV_PER_SEG if i < _sample_count - 2 else SUBDIV_PER_SEG + 1
		for s in range(steps_here):
			if sub_count >= max_sub:
				break
			var t := float(s) / float(SUBDIV_PER_SEG)
			_sub_roots[sub_count] = _catmull_rom(_sample_roots[i0], _sample_roots[i1], _sample_roots[i2], _sample_roots[i3], t)
			_sub_tips[sub_count] = _catmull_rom(_sample_tips[i0], _sample_tips[i1], _sample_tips[i2], _sample_tips[i3], t)
			sub_count += 1

	if sub_count < 2:
		return

	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(sub_count):
		var u := float(i) / float(sub_count - 1)
		var taper := sin(pow(u, 0.72) * PI * 0.92)
		var r_p := _sub_roots[i]
		var t_p := _sub_tips[i]
		var blade_dir := (t_p - r_p).normalized()
		var inner_pt := t_p.lerp(r_p, clampf(0.35 + 0.65 * taper, 0.25, 1.0))
		inner_pt.y = maxf(0.16, inner_pt.y)
		var outer_pt := t_p + blade_dir * (0.28 * taper)
		outer_pt.y = maxf(0.20, outer_pt.y)
		_imm_mesh.surface_set_uv(Vector2(0.0, u))
		_imm_mesh.surface_add_vertex(inner_pt)
		_imm_mesh.surface_set_uv(Vector2(1.0, u))
		_imm_mesh.surface_add_vertex(outer_pt)
	_imm_mesh.surface_end()

	# Paired Sumi-e black brush outline along outer tip spline
	_ink_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(sub_count):
		var u := float(i) / float(sub_count - 1)
		var taper := sin(pow(u, 0.72) * PI * 0.92)
		var r_p := _sub_roots[i]
		var t_p := _sub_tips[i]
		var blade_dir := (t_p - r_p).normalized()
		var outer_pt := t_p + blade_dir * (0.24 * taper)
		var ink_pt := outer_pt + blade_dir * (0.18 * clampf(taper, 0.15, 1.0)) + Vector3(0.0, -0.02, 0.0)
		_ink_imm.surface_add_vertex(outer_pt)
		_ink_imm.surface_add_vertex(ink_pt)
	_ink_imm.surface_end()


func _emit_crescent_strip(basis_yaw: Basis, progress: float, r_in_base: float, r_out_base: float, s_ang: float, e_ang: float, tilt: float, h_y: float) -> void:
	var steps := 24
	var cur_end := lerpf(s_ang, e_ang, progress)
	var tail_start := lerpf(s_ang, e_ang, maxf(0.0, progress - 0.88))

	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(tail_start, cur_end, u)
		var envelope := sin(pow(u, 0.68) * PI * 0.90)
		var width_r := clampf(envelope, 0.08, 1.0)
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

	_ink_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(tail_start, cur_end, u)
		var envelope := sin(pow(u, 0.68) * PI * 0.90)
		var local_dir := Vector3(sin(ang), 0.0, cos(ang))
		var tilt_y := sin(ang) * tilt
		var ink_w := 0.20 * clampf(envelope, 0.05, 1.0)
		var p_i1 := _origin + basis_yaw * (local_dir * (r_out_base - 0.05) + Vector3(0.0, h_y + tilt_y - 0.03, 0.0))
		var p_i2 := _origin + basis_yaw * (local_dir * (r_out_base + ink_w) + Vector3(0.0, h_y + tilt_y - 0.03, 0.0))
		_ink_imm.surface_add_vertex(p_i1)
		_ink_imm.surface_add_vertex(p_i2)
	_ink_imm.surface_end()


func _emit_thunder_bolt(origin_pt: Vector3, basis_yaw: Basis, yaw_offset: float, bolt_len: float, width_max: float) -> void:
	var segs := 14
	var b_rot := basis_yaw * Basis(Vector3.UP, yaw_offset)
	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var z := lerpf(0.08, bolt_len, u)
		var envelope := sin(u * PI)
		var kink_x := (1.0 if (i % 2 == 1) else -1.0) * 0.40 * envelope
		var kink_y := (0.18 if (i % 3 == 1) else -0.14) * envelope
		var half_w := lerpf(width_max, 0.04, pow(u, 0.65)) * (0.35 + 0.65 * envelope)
		var p_l := origin_pt + b_rot * Vector3(kink_x - half_w, kink_y, z)
		var p_r := origin_pt + b_rot * Vector3(kink_x + half_w, kink_y + 0.07, z)
		_imm_mesh.surface_set_uv(Vector2(0.0, u))
		_imm_mesh.surface_add_vertex(p_l)
		_imm_mesh.surface_set_uv(Vector2(1.0, u))
		_imm_mesh.surface_add_vertex(p_r)
	_imm_mesh.surface_end()
