extends CharacterBody3D
class_name RudraPlayer

## 60 Hz Hades-Grade Player Controller for Rudra
## - Isometric camera-aligned 7.2 m/s movement + 150ms FIFO input buffer
## - 11-frame Dash (10f i-frames) + Perfect Dodge slow-mo
## - 15-frame Parry (9f / 150ms Perfect Parry) + 0.6s Narayanastra Restraint
## - 3-hit Parashu Light Combo + 3 Vritti Forms (Smash / Pillar / Thrust) + Astras & Upasamhara

signal hit_stop_requested(duration_sec: float, trauma: float)
signal directional_camera_impulse(dir: Vector3, strength: float, zoom_punch: float)
signal interact_requested(player_pos: Vector3)
signal combat_callout(text: String, color: Color)
signal player_damaged(amount: float)
signal astra_cast_triggered(element_id: String, is_upasamhara: bool)
signal slash_fx_triggered(world_pos: Vector3, color: Color, intensity: float, bw_impact: bool)

enum ActionState { IDLE, MOVE, ATTACK, HEAVY, DASH, PARRY, HURT, CAST }

var state: ActionState = ActionState.IDLE
var facing_dir: Vector3 = Vector3(0, 0, -1)
var combo_step: int = 0
var combo_reset_timer: float = 0.0
var state_timer: float = 0.0
var iframe_timer: float = 0.0
var parry_timer: float = 0.0
var perfect_parry_window: float = 0.0
var auto_parry_timer: float = 0.0
var restraint_hold_timer: float = 0.0
var guarantee_next_crit: bool = false

# Upasamhara (withdraw active Astra for +Prana & Samyama karma)
var active_astra_name: String = ""
var upasamhara_window: float = 0.0

# 150ms FIFO Input Buffer
var buffered_action: String = ""
var buffer_timer: float = 0.0

# Rig & Socket References
var visual_root: Node3D
var anim_player: AnimationPlayer
var hand_attach: BoneAttachment3D
var parashu_node: Node3D
var _loaded_weapon_id: String = ""
var weapon_ribbon: WeaponRibbon3D
var lantern_orb: MeshInstance3D
var susanoo_avatar: Node3D
var susanoo_anim: AnimationPlayer
var cel_shader: Shader = preload("res://shaders/demon_slayer_cel.gdshader")
var outline_shader: Shader = preload("res://shaders/sumi_ink_outline.gdshader")
var _rudra_cel_mats: Array[ShaderMaterial] = []

# Audio Players
var sfx_swing: AudioStreamPlayer
var sfx_heavy: AudioStreamPlayer
var sfx_hit: AudioStreamPlayer
var sfx_parry: AudioStreamPlayer
var sfx_dash: AudioStreamPlayer
var sfx_fire: AudioStreamPlayer
var sfx_lightning: AudioStreamPlayer
var sfx_water: AudioStreamPlayer
var sfx_wind: AudioStreamPlayer
var sfx_susanoo: AudioStreamPlayer
var voice_rudra: AudioStreamPlayer

var _hit_enemies_this_swing: Array[Node] = []
var _attack_window_active: bool = false
var _swing_elapsed: float = 0.0
var _active_start: float = 0.05
var _active_end: float = 0.16
var _swing_confirmed_hit: bool = false
var _attack_damage: float = 24.0
var _attack_posture_dmg: float = 26.0
var _attack_range: float = 3.1
var _attack_arc_dot: float = 0.1
var _dash_dir: Vector3 = Vector3.ZERO
var _dash_cooldown: float = 0.0
var _is_sprinting: bool = false
var _parry_spam_count: int = 0
var _parry_reset_timer: float = 0.0
var _afterimage_step: float = 0.0
var _mouse_aim_fresh: bool = false

const GRAVITY: float = 24.0


func _ready() -> void:
	add_to_group("player")
	_setup_collider()
	_setup_visual_rig()
	_setup_susanoo_avatar()
	_setup_audio()
	collision_mask = 1 | 2 # Layer 1 = Walls/Pillars, Layer 2 = Chasm Edge (vaulted on Dash)
	GameState.lantern_changed.connect(_on_lantern_changed)
	GameState.state_changed.connect(_sync_weapon_visual)
	_on_lantern_changed(GameState.get_lantern_state())
	_sync_weapon_visual()


func _setup_collider() -> void:
	# Hurtbox 12% narrower than model per Unified Bible
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)


func _setup_audio() -> void:
	sfx_swing = _make_sfx("res://assets/sfx/slash_fast.wav", -8.0)
	sfx_heavy = _make_sfx("res://assets/sfx/axe_heavy_swing.wav", -6.0)
	sfx_hit = _make_sfx("res://assets/sfx/heavy_iron_hit.wav", -5.0)
	sfx_parry = _make_sfx("res://assets/sfx/parry_perfect.wav", -3.0)
	sfx_dash = _make_sfx("res://assets/sfx/dash_fast.wav", -9.0)
	sfx_fire = _make_sfx("res://assets/sfx/fire_sun_breathing.wav", -6.0)
	sfx_lightning = _make_sfx("res://assets/sfx/lightning_strike.wav", -6.0)
	sfx_water = _make_sfx("res://assets/sfx/water_elemental.wav", -6.0)
	sfx_wind = _make_sfx("res://assets/sfx/wind_breathing.wav", -6.0)
	sfx_susanoo = _make_sfx("res://assets/sfx/sfx_susanoo_summon.mp3", -3.0)
	voice_rudra = _make_sfx("", -2.0, "Voice")


func _play_rudra_voice(cue: String) -> void:
	if voice_rudra == null or voice_rudra.playing:
		return
	var vpath := "res://assets/voice/rudra_%s.mp3" % cue
	if ResourceLoader.exists(vpath):
		voice_rudra.stream = load(vpath)
		voice_rudra.play()


func _make_sfx(res_path: String, db: float, bus_name: String = "SFX") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	if ResourceLoader.exists(res_path):
		p.stream = load(res_path)
	p.volume_db = db
	add_child(p)
	return p


func _setup_visual_rig() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)
	add_child(AssetCache.create_contact_shadow(1.55))

	var rudra_scene := AssetCache.get_scene("res://assets/models/rudra_hero.glb")
	if rudra_scene:
		var inst := rudra_scene.instantiate() as Node3D
		inst.scale = Vector3.ONE * 1.15
		visual_root.add_child(inst)
		_apply_cel_recursive(inst)
		anim_player = _find_anim(inst)
		var skel := _find_skeleton(inst)
		if skel:
			_mount_parashu_to_right_hand(skel)

	# Diegetic Hip-Lantern showing Karma / Savitri warmth (zero dynamic OmniLight3D overhead)
	lantern_orb = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	lantern_orb.mesh = sphere
	lantern_orb.position = Vector3(-0.32, 0.95, 0.18)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color("#f5b952")
	lantern_orb.material_override = lmat
	visual_root.add_child(lantern_orb)


func _mount_parashu_to_right_hand(skel: Skeleton3D) -> void:
	var bone_idx := -1
	for cand in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]:
		bone_idx = skel.find_bone(cand)
		if bone_idx >= 0:
			break
	if bone_idx < 0:
		return

	hand_attach = BoneAttachment3D.new()
	hand_attach.bone_name = skel.get_bone_name(bone_idx)
	skel.add_child(hand_attach)

	weapon_ribbon = WeaponRibbon3D.new()
	add_child(weapon_ribbon)
	_swap_active_weapon_mesh()


func _swap_active_weapon_mesh() -> void:
	if hand_attach == null:
		return
	var wid: String = GameState.active_weapon
	if _loaded_weapon_id == wid and is_instance_valid(parashu_node):
		return
	if is_instance_valid(parashu_node):
		parashu_node.queue_free()
		parashu_node = null

	var cfg := {
		"parashu": {"path": "res://assets/models/parashu_weapon.glb", "scale": Vector3.ONE * 0.92, "root": 0.55, "tip": 1.42, "rim": Color("#ff9838"), "glow": Color("#ff4c12")},
		"khadga": {"path": "res://assets/models/khadga_weapon.glb", "scale": Vector3.ONE * 1.12, "root": -0.30, "tip": 0.59, "rim": Color("#5ce6ff"), "glow": Color("#1aa6ff")},
		"vajra_shula": {"path": "res://assets/models/vajra_shula_weapon.glb", "scale": Vector3.ONE * 1.32, "root": -0.05, "tip": 0.60, "rim": Color("#e4b4ff"), "glow": Color("#a855f7")},
	}
	var spec: Dictionary = cfg.get(wid, cfg["parashu"])
	var w_scene := AssetCache.get_scene(str(spec["path"]))
	if w_scene:
		parashu_node = w_scene.instantiate()
		parashu_node.top_level = true # Keep exact world-space scale synced to hand bone
		_apply_cel_recursive(parashu_node)
		_apply_weapon_aura_params(parashu_node, spec["rim"], spec["glow"])
		add_child(parashu_node)
		_loaded_weapon_id = wid
		parashu_node.set_meta("weapon_scale", spec["scale"])

		var aura := GPUParticles3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.045 if wid != "vajra_shula" else 0.055
		pm.height = 0.09 if wid != "vajra_shula" else 0.16
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = spec["rim"]
		aura.draw_pass_1 = pm
		aura.material_override = pmat
		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.22
		proc.gravity = Vector3(0.0, 2.2 if wid == "parashu" else 0.8, 0.0)
		proc.initial_velocity_min = 0.4
		proc.initial_velocity_max = 1.4
		proc.color = spec["rim"]
		aura.process_material = proc
		aura.amount = 10
		aura.lifetime = 0.45

		var b_root := parashu_node.find_child("Socket_BladeRoot", true, false) as Node3D
		var b_tip := parashu_node.find_child("Socket_BladeTip", true, false) as Node3D
		if b_root == null:
			b_root = Node3D.new()
			b_root.name = "Socket_BladeRoot"
			b_root.position = Vector3(0, float(spec["root"]), 0)
			parashu_node.add_child(b_root)
		if b_tip == null:
			b_tip = Node3D.new()
			b_tip.name = "Socket_BladeTip"
			b_tip.position = Vector3(0, float(spec["tip"]), 0)
			parashu_node.add_child(b_tip)
		aura.position = b_tip.position * 0.85
		parashu_node.add_child(aura)
		if weapon_ribbon:
			weapon_ribbon.bind_blade_sockets(b_root, b_tip)


func _apply_weapon_aura_params(node: Node, rim_col: Color, glow_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(i) as ShaderMaterial
			if mat:
				mat.set_shader_parameter("role_palette", 3.0)
				mat.set_shader_parameter("self_lit_strength", 0.52)
				mat.set_shader_parameter("rim_color", rim_col)
				mat.set_shader_parameter("rim_strength", 1.25)
				mat.set_shader_parameter("specular_strength", 1.05)
				mat.set_shader_parameter("under_glow_color", glow_col)
				mat.set_shader_parameter("under_glow_strength", 0.68)
	for c in node.get_children():
		_apply_weapon_aura_params(c, rim_col, glow_col)


func _setup_susanoo_avatar() -> void:
	var s_scene := AssetCache.get_scene("res://assets/models/susanoo_kala_bhairava.glb")
	if s_scene == null:
		return
	susanoo_avatar = Node3D.new()
	var inst := s_scene.instantiate() as Node3D
	inst.scale = Vector3.ONE * 1.95
	# Shift upright Warlord of the Abyss above & behind Rudra
	inst.position = Vector3(0.0, 0.25, -0.75)
	susanoo_avatar.add_child(inst)
	_apply_susanoo_shader(inst)
	susanoo_anim = _find_anim(inst)
	if susanoo_anim and susanoo_anim.has_animation("idle"):
		susanoo_anim.play("idle")
	susanoo_avatar.visible = false
	visual_root.add_child(susanoo_avatar)


func _apply_susanoo_shader(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surf_idx in range(mi.get_surface_override_material_count()):
			var orig_mat := mi.get_active_material(surf_idx)
			var cel_mat := ShaderMaterial.new()
			cel_mat.shader = cel_shader
			cel_mat.set_shader_parameter("tint_color", Color(1.04, 0.44, 0.48))
			cel_mat.set_shader_parameter("rim_color", Color(1.0, 0.80, 0.42))
			cel_mat.set_shader_parameter("rim_strength", 1.25)
			cel_mat.set_shader_parameter("under_glow_color", Color(1.0, 0.24, 0.34))
			cel_mat.set_shader_parameter("under_glow_strength", 0.58)
			if orig_mat is StandardMaterial3D and orig_mat.albedo_texture:
				cel_mat.set_shader_parameter("albedo_tex", orig_mat.albedo_texture)
			var out_mat := ShaderMaterial.new()
			out_mat.shader = outline_shader
			out_mat.set_shader_parameter("outline_width_px", 2.25)
			cel_mat.next_pass = out_mat
			mi.set_surface_override_material(surf_idx, cel_mat)
	for c in node.get_children():
		_apply_susanoo_shader(c)


func _sync_weapon_visual() -> void:
	_swap_active_weapon_mesh()
	var ucol := _element_color(GameState.active_element)
	for cm in _rudra_cel_mats:
		if is_instance_valid(cm):
			cm.set_shader_parameter("under_glow_color", ucol)


func _on_lantern_changed(lantern: Dictionary) -> void:
	var col: Color = lantern.get("color", Color("#f5b952"))
	if lantern_orb and lantern_orb.material_override is StandardMaterial3D:
		(lantern_orb.material_override as StandardMaterial3D).albedo_color = col


func _physics_process(delta: float) -> void:
	# Timers
	if iframe_timer > 0.0:
		iframe_timer = maxf(0.0, iframe_timer - delta)
	if auto_parry_timer > 0.0:
		auto_parry_timer = maxf(0.0, auto_parry_timer - delta)
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if _parry_reset_timer > 0.0:
		_parry_reset_timer = maxf(0.0, _parry_reset_timer - delta)
		if _parry_reset_timer == 0.0:
			_parry_spam_count = 0
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if upasamhara_window > 0.0:
		upasamhara_window = maxf(0.0, upasamhara_window - delta)
		if upasamhara_window == 0.0:
			active_astra_name = ""
	if buffer_timer > 0.0:
		buffer_timer = maxf(0.0, buffer_timer - delta)
		if buffer_timer == 0.0:
			buffered_action = ""

	if GameState.susanoo_active_timer > 0.0:
		GameState.susanoo_active_timer = maxf(0.0, GameState.susanoo_active_timer - delta)
		if susanoo_avatar:
			susanoo_avatar.visible = GameState.susanoo_active_timer > 0.0
	elif susanoo_avatar and susanoo_avatar.visible:
		susanoo_avatar.visible = false

	# Toggle chasm lip collision off while Dashing so Rudra vaults cleanly across chasms
	collision_mask = 1 if state == ActionState.DASH else (1 | 2)

	# Passive Prana trickle in combat
	GameState.prana = minf(GameState.max_prana, GameState.prana + delta * 3.5)

	_poll_inputs(delta)
	_update_state(delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if weapon_ribbon:
		weapon_ribbon.update_origin(global_position)

	var w_scale: Vector3 = parashu_node.get_meta("weapon_scale", Vector3.ONE) if parashu_node else Vector3.ONE
	if parashu_node and hand_attach:
		var hb := hand_attach.global_transform.basis.orthonormalized()
		parashu_node.global_position = hand_attach.global_position
		var b := hb * Basis.from_euler(Vector3(deg_to_rad(85.0), 0.0, deg_to_rad(15.0)))
		parashu_node.global_basis = b.scaled(w_scale)

	if weapon_ribbon:
		weapon_ribbon.sample_sockets_tick(delta)

	if _attack_window_active:
		_swing_elapsed += delta
		if _swing_elapsed >= _active_start and _swing_elapsed <= _active_end:
			_evaluate_melee_hits()


func _poll_inputs(delta: float) -> void:
	if Input.is_action_just_pressed("look_interact"):
		if not _try_execute_staggered_enemy():
			emit_signal("interact_requested", global_position)

	if Input.is_action_just_pressed("susanoo_cast"):
		_try_summon_susanoo()

	if Input.is_action_just_pressed("flask_heal"):
		_try_drink_flask()

	if Input.is_action_just_pressed("form_cycle"):
		_cycle_vritti_form()

	# Astras + Upasamhara Withdrawal
	if Input.is_action_just_pressed("astra_agni"):
		_handle_astra_press("agni")
	elif Input.is_action_just_pressed("astra_vajra"):
		_handle_astra_press("vajra")
	elif Input.is_action_just_pressed("astra_varuna"):
		_handle_astra_press("varuna")

	# FIFO Buffered Combat Inputs (150ms)
	if Input.is_action_just_pressed("dash"):
		_queue_buffer("dash")
	elif Input.is_action_just_pressed("parry"):
		_queue_buffer("parry")
	elif Input.is_action_just_pressed("heavy_attack"):
		_queue_buffer("heavy")
	elif Input.is_action_just_pressed("light_attack"):
		_queue_buffer("light")

	# Narayanastra Restraint hold detection (0.6s hold while parrying)
	if state == ActionState.PARRY and Input.is_action_pressed("parry"):
		restraint_hold_timer += delta
		if restraint_hold_timer >= CombatConstants.RESTRAINT_SHEATHE_SEC:
			_trigger_narayanastra_restraint()
			restraint_hold_timer = -99.0 # One per parry hold

	# Consume buffer cleanly: Hades-grade cancel windows (zero dropped chains, instant defensive cancels)
	if buffered_action != "":
		var can_cancel := state in [ActionState.IDLE, ActionState.MOVE]
		var in_recovery := state in [ActionState.ATTACK, ActionState.HEAVY] and _swing_elapsed >= maxf(0.04, _active_end - 0.035)
		var in_hit_cancel := state in [ActionState.ATTACK, ActionState.HEAVY] and _swing_confirmed_hit and _swing_elapsed >= _active_start
		# Hades instant dash/parry cancel out of attacks (>= 25 ms) + snappy parry exit
		var can_defensive_cancel := (buffered_action in ["dash", "parry"]) and (state in [ActionState.ATTACK, ActionState.HEAVY] and _swing_elapsed >= 0.025)
		var can_chain_cancel := (buffered_action in ["light", "heavy"]) and (in_recovery or (in_hit_cancel and _swing_elapsed >= _active_start + 0.02))
		var can_parry_cancel := state == ActionState.PARRY and (buffered_action == "dash" or (state_timer <= 0.19 and buffered_action in ["light", "heavy"]))
		if buffered_action == "dash" and _dash_cooldown > 0.0:
			pass
		elif can_cancel or can_defensive_cancel or can_chain_cancel or can_parry_cancel:
			var act := buffered_action
			buffered_action = ""
			buffer_timer = 0.0
			_execute_action(act)


func _queue_buffer(action_name: String) -> void:
	if buffered_action in ["dash", "parry"] and action_name in ["light", "heavy"] and buffer_timer > 0.02:
		return
	buffered_action = action_name
	buffer_timer = CombatConstants.INPUT_BUFFER_SEC


func _execute_action(action_name: String) -> void:
	_end_swing_visuals()
	match action_name:
		"dash":
			_start_dash()
		"parry":
			_start_parry()
		"light":
			_start_light_combo()
		"heavy":
			_start_vritti_heavy()


func _get_move_vector() -> Vector3:
	# Align WASD to 45-deg rotated isometric camera (-X-Z is "up" on screen)
	var raw := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if raw.length_squared() < 0.01:
		return Vector3.ZERO
	raw = raw.normalized()
	var cam_fwd := Vector3(-0.7071, 0.0, -0.7071)
	var cam_right := Vector3(0.7071, 0.0, -0.7071)
	return (cam_right * raw.x - cam_fwd * raw.y).normalized()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		if event.relative.length() > 4.0 and mpos.x > 16.0 and mpos.y > 16.0:
			_mouse_aim_fresh = true
	elif event is InputEventMouseButton and event.pressed:
		_mouse_aim_fresh = true


func _aim_toward_cursor_or_input() -> void:
	var mv := _get_move_vector()
	if mv.length_squared() > 0.01:
		facing_dir = mv
		_mouse_aim_fresh = false
	elif _mouse_aim_fresh:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var mpos := get_viewport().get_mouse_position()
			var ray_o := cam.project_ray_origin(mpos)
			var ray_d := cam.project_ray_normal(mpos)
			if absf(ray_d.y) > 0.001:
				var t := (global_position.y - ray_o.y) / ray_d.y
				if t > 0.0:
					var hit_pt := ray_o + ray_d * t
					var dir := hit_pt - global_position
					dir.y = 0.0
					if dir.length_squared() > 0.05:
						facing_dir = dir.normalized()

	# Hades +/-35 deg soft melee target magnetism (widens to 6m nearest target if stationary without mouse aim)
	var max_mag_dist := 4.2 if (mv.length_squared() > 0.01 or _mouse_aim_fresh) else 6.0
	var min_dot := 0.819 if (mv.length_squared() > 0.01 or _mouse_aim_fresh) else -1.0
	var best_e: Node3D = null
	var best_score := 999.0
	for e_raw in get_tree().get_nodes_in_group("enemies"):
		var e := e_raw as Node3D
		if e == null or not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		var to_e := e.global_position - global_position
		to_e.y = 0.0
		var dist := to_e.length()
		if dist > max_mag_dist or dist < 0.05:
			continue
		if (to_e / dist).dot(facing_dir) >= min_dot and dist < best_score:
			best_score = dist
			best_e = e
	if best_e:
		var snap := best_e.global_position - global_position
		snap.y = 0.0
		if snap.length_squared() > 0.01:
			facing_dir = snap.normalized()
	_snap_visual_yaw()


func _snap_visual_yaw() -> void:
	if visual_root and facing_dir.length_squared() > 0.001:
		visual_root.rotation.y = atan2(facing_dir.x, facing_dir.z)


func _start_dash() -> void:
	if _dash_cooldown > 0.0:
		return
	state = ActionState.DASH
	state_timer = float(CombatConstants.DASH_DURATION_FRAMES) / 60.0
	iframe_timer = float(CombatConstants.DASH_IFRAMES) / 60.0
	_dash_cooldown = 0.20
	var mv := _get_move_vector()
	_dash_dir = mv if mv.length_squared() > 0.01 else facing_dir
	facing_dir = _dash_dir
	_snap_visual_yaw()
	var speed := CombatConstants.DASH_DISTANCE / state_timer
	velocity.x = _dash_dir.x * speed
	velocity.z = _dash_dir.z * speed
	_afterimage_step = 0.0
	_play_anim("dodge", 1.35)
	emit_signal("slash_fx_triggered", global_position, Color("#60efff"), 0.75, false)
	if sfx_dash:
		sfx_dash.play()

	# Check Perfect Dodge near winding enemy attacks
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("is_in_dangerous_strike") and enemy.is_in_dangerous_strike():
			if enemy.global_position.distance_to(global_position) < 4.5:
				GameState.prana = minf(GameState.max_prana, GameState.prana + 20.0)
				guarantee_next_crit = true
				GameState.shift_karma(-4, false)
				emit_signal("combat_callout", "PERFECT DODGE · +20 PRANA · CRIT READY", Color("#5ce6ff"))
				emit_signal("hit_stop_requested", 0.045, 0.25)
				break

	# Boon: Ash-Step Dash Nova
	var nova_dmg: float = float(GameState.modifiers.get("dash_nova_dmg", 0.0))
	if nova_dmg > 0.0:
		VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ff6836"), 2.8, 0.26)
		_damage_radius(global_position, 2.8, nova_dmg, 12.0, "agni")


func _start_parry() -> void:
	state = ActionState.PARRY
	state_timer = float(CombatConstants.PARRY_GUARD_FRAMES) / 60.0
	var parry_frames := clampi(CombatConstants.PERFECT_PARRY_FRAMES - _parry_spam_count * 2, CombatConstants.PARRY_MIN_FRAMES, CombatConstants.PERFECT_PARRY_FRAMES)
	perfect_parry_window = float(parry_frames) / 60.0
	_parry_spam_count = mini(4, _parry_spam_count + 1)
	_parry_reset_timer = 0.85
	_is_sprinting = false
	restraint_hold_timer = 0.0
	_aim_toward_cursor_or_input()
	velocity.x = 0.0
	velocity.z = 0.0
	_play_anim("block", 1.15)


func _start_light_combo() -> void:
	# Hades skill-ceiling rule: Dash-Attacking immediately cancels remaining dash i-frames
	iframe_timer = 0.0
	_is_sprinting = false
	_aim_toward_cursor_or_input()
	state = ActionState.ATTACK
	combo_step = (combo_step % 3) + 1
	combo_reset_timer = 0.95
	var spd: float = float(GameState.modifiers.get("attack_speed_mult", 1.0))
	var wid := GameState.active_weapon
	var start_f := 4.0 if wid == "khadga" else (6.0 if wid == "vajra_shula" else (9.0 if combo_step < 3 else 11.0))
	var active_f := 3.0 if wid == "khadga" else (4.0 if wid == "vajra_shula" else 5.0)
	var total_f := (14.0 if combo_step < 3 else 20.0) if wid == "khadga" else ((18.0 if combo_step < 3 else 22.0) if wid == "vajra_shula" else (24.0 if combo_step < 3 else 28.0))
	state_timer = (total_f / 60.0) / spd
	_swing_elapsed = 0.0
	_active_start = (start_f / 60.0) / spd
	_active_end = ((start_f + active_f) / 60.0) / spd
	_swing_confirmed_hit = false
	_hit_enemies_this_swing.clear()
	_attack_window_active = true
	var reach_bonus := float(GameState.modifiers.get("reach_bonus", 0.0)) + (1.2 if GameState.susanoo_active_timer > 0.0 else 0.0)
	var arc_bonus := float(GameState.modifiers.get("arc_bonus", 0.0))
	var susanoo_mult := 1.40 if GameState.susanoo_active_timer > 0.0 else 1.0
	_attack_damage = ((24.0 if combo_step < 3 else 38.0) * float(GameState.modifiers.get("damage_mult", 1.0))) * susanoo_mult
	_attack_posture_dmg = (24.0 if combo_step < 3 else 40.0) * float(GameState.modifiers.get("posture_mult", 1.0))
	_attack_range = (3.35 if combo_step < 3 else 3.95) + reach_bonus
	_attack_arc_dot = 0.05 - arc_bonus

	if GameState.susanoo_active_timer > 0.0:
		if susanoo_anim and susanoo_anim.has_animation("attack"):
			susanoo_anim.play("attack", 0.05, 1.35)
	if combo_step == 3 and bool(GameState.modifiers.get("pull_vortex", false)):
		_pull_enemies_inward(global_position, 5.2, 0.45)

	var lunge := 4.8 if combo_step < 3 else 7.2
	velocity.x = facing_dir.x * lunge
	velocity.z = facing_dir.z * lunge

	var clip := "attack%d" % combo_step
	_play_anim(clip, 1.50 * spd)
	if weapon_ribbon:
		weapon_ribbon.trigger_weapon_sweep(GameState.active_weapon, global_position, facing_dir, clip, GameState.active_element, reach_bonus)
	var slash_col := Color("#c084fc") if GameState.active_weapon == "vajra_shula" else (Color("#38bdf8") if GameState.active_weapon == "khadga" else _element_color(GameState.active_element))
	emit_signal("slash_fx_triggered", global_position + facing_dir * 1.8, slash_col, 1.30 if combo_step == 3 else 0.90, false)
	if GameState.active_weapon == "vajra_shula":
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + facing_dir * 2.2 + Vector3(0, 1.0, 0), Color("#e4b4ff"), 12)
	elif GameState.active_weapon == "khadga" and combo_step == 3:
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + facing_dir * 1.8 + Vector3(0, 1.0, 0), Color("#38bdf8"), 12)
	elif combo_step == 3:
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + facing_dir * 2.0 + Vector3(0, 1.0, 0), _element_color(GameState.active_element), 14)
	if sfx_swing:
		sfx_swing.play()


func _start_vritti_heavy() -> void:
	iframe_timer = 0.0
	_is_sprinting = false
	_aim_toward_cursor_or_input()
	state = ActionState.HEAVY
	_swing_elapsed = 0.0
	_active_start = 0.075
	_active_end = 0.24
	_swing_confirmed_hit = false
	_hit_enemies_this_swing.clear()
	_attack_window_active = true
	var vritti := GameState.active_vritti
	var dmg_mult := float(GameState.modifiers.get("damage_mult", 1.0)) * (1.40 if GameState.susanoo_active_timer > 0.0 else 1.0)
	var pos_mult := float(GameState.modifiers.get("posture_mult", 1.0))
	var reach_bonus := float(GameState.modifiers.get("reach_bonus", 0.0)) + (1.2 if GameState.susanoo_active_timer > 0.0 else 0.0)
	var forge_crater := bool(GameState.modifiers.get("heavy_crater", false))
	var crater_mult := 1.35 if forge_crater else 1.0

	if vritti == "pillar":
		state_timer = 0.42
		auto_parry_timer = 0.40
		_attack_damage = 42.0 * dmg_mult * crater_mult
		_attack_posture_dmg = 52.0 * pos_mult
		_attack_range = 4.2 + reach_bonus
		_attack_arc_dot = -1.0
		velocity.x = 0.0
		velocity.z = 0.0
		_play_anim("cast", 1.45)
		if weapon_ribbon:
			weapon_ribbon.trigger_weapon_sweep(GameState.active_weapon, global_position, facing_dir, "heavy_pillar", "vayu", reach_bonus)
		VfxBurstFactory.spawn_pillar_spire(get_parent(), global_position + facing_dir * 1.4, Color("#3ee0a8"))
		emit_signal("slash_fx_triggered", global_position + facing_dir * 1.4, Color("#3ee0a8"), 1.45, false)
		if sfx_wind:
			sfx_wind.play()
		if bool(GameState.modifiers.get("pull_vortex", false)):
			_pull_enemies_inward(global_position, 5.5, 0.55)
	elif vritti == "thrust":
		state_timer = 0.34
		_attack_damage = 48.0 * dmg_mult * crater_mult
		_attack_posture_dmg = 44.0 * pos_mult
		_attack_range = 4.5 + reach_bonus
		_attack_arc_dot = 0.35
		velocity.x = facing_dir.x * 16.5
		velocity.z = facing_dir.z * 16.5
		_play_anim("heavy", 1.55)
		if weapon_ribbon:
			weapon_ribbon.trigger_weapon_sweep(GameState.active_weapon, global_position, facing_dir, "heavy_thrust", "vajra", reach_bonus)
		emit_signal("slash_fx_triggered", global_position + facing_dir * 2.5, Color("#b975ff"), 1.4, false)
		if sfx_lightning:
			sfx_lightning.play()
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color("#b975ff"), 18)
	else:
		state_timer = 0.42
		_attack_damage = 54.0 * dmg_mult * crater_mult
		_attack_posture_dmg = 62.0 * pos_mult
		_attack_range = 4.25 + reach_bonus
		_attack_arc_dot = -0.15
		velocity.x = facing_dir.x * 6.5
		velocity.z = facing_dir.z * 6.5
		_play_anim("heavy", 1.35)
		if weapon_ribbon:
			weapon_ribbon.trigger_weapon_sweep(GameState.active_weapon, global_position, facing_dir, "heavy_smash", GameState.active_element, reach_bonus)
		VfxBurstFactory.spawn_flipbook_burst(get_parent(), global_position + facing_dir * 2.0 + Vector3(0, 1.05, 0), "res://assets/vfx/clean_parashu_slashes_3x3.png", 3, 3, 4.5, _element_color(GameState.active_element), 0.24, true)
		emit_signal("slash_fx_triggered", global_position + facing_dir * 2.0, _element_color(GameState.active_element), 1.65, true)
		if sfx_heavy:
			sfx_heavy.play()
		if forge_crater:
			VfxBurstFactory.spawn_flipbook_burst(get_parent(), global_position + facing_dir * 1.8 + Vector3(0, 0.12, 0), "res://assets/vfx/clean_molten_slag_4x2.png", 4, 2, 3.6, Color("#ff6a18"), 0.35, true)

	GameState.shift_karma(3, true)


func _handle_astra_press(element_id: String) -> void:
	# Upasamhara (Withdraw active Astra blast for Prana refund + Samyama shift!)
	if upasamhara_window > 0.0 and active_astra_name == element_id:
		upasamhara_window = 0.0
		active_astra_name = ""
		GameState.prana = minf(GameState.max_prana, GameState.prana + 18.0)
		GameState.shift_karma(-8, false)
		VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#7ea8cc"), 2.4, 0.22)
		emit_signal("combat_callout", "UPASAMHARA · ASTRA WITHDRAWN (+18 PRANA · SAMYAMA)", Color("#9fd4ff"))
		emit_signal("astra_cast_triggered", element_id, true)
		return

	if GameState.prana < 25.0:
		emit_signal("combat_callout", "LOW PRANA (NEED 25)", Color("#ff8a66"))
		return

	GameState.prana -= 25.0
	active_astra_name = element_id
	upasamhara_window = 0.90
	_aim_toward_cursor_or_input()
	state = ActionState.CAST
	state_timer = 0.28
	_play_anim("cast", 1.6)

	match element_id:
		"agni":
			if sfx_fire: sfx_fire.play()
			VfxBurstFactory.spawn_ring_burst(get_parent(), global_position + facing_dir * 2.2, Color("#ff5e36"), 4.6, 0.35)
			VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + facing_dir * 2.0 + Vector3(0, 1.0, 0), Color("#ffb347"), 22)
			_damage_radius(global_position + facing_dir * 2.2, 4.4, 64.0, 48.0, "agni")
			emit_signal("combat_callout", "AGNEYASTRA [Q] (TAP AGAIN FOR UPASAMHARA)", Color("#ff884d"))
		"vajra":
			if sfx_lightning: sfx_lightning.play()
			VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.2, 0), Color("#d7a3ff"), 24)
			_damage_radius(global_position, 5.2, 56.0, 42.0, "vajra")
			emit_signal("combat_callout", "VAJRASTRA [R] · CHAIN THUNDER", Color("#c896ff"))
		"varuna":
			if sfx_water: sfx_water.play()
			GameState.toggle_varuna_infusion()
			VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#38bdf8"), 4.0, 0.35)
			_damage_radius(global_position, 4.0, 44.0, 54.0, "varuna")
			emit_signal("combat_callout", "VARUNA CONSTANT FLUX [4]", Color("#5ce6ff"))

	emit_signal("hit_stop_requested", 0.05, 0.35)
	emit_signal("astra_cast_triggered", element_id, false)


func _trigger_narayanastra_restraint() -> void:
	GameState.shift_karma(-12, false)
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#c678ff"), 5.5, 0.42)
	emit_signal("combat_callout", "NARAYANASTRA RESTRAINT · WRATH NULLIFIED", Color("#df9eff"))
	emit_signal("hit_stop_requested", 0.07, 0.45)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.global_position.distance_to(global_position) <= 5.8 and enemy.has_method("apply_restraint_stun"):
			enemy.apply_restraint_stun(2.4)


func _cycle_vritti_form() -> void:
	var order := ["smash", "pillar", "thrust"]
	var idx := order.find(GameState.active_vritti)
	var next_form: String = order[(idx + 1) % order.size()]
	GameState.set_vritti(next_form)
	var forms := {"smash": "SMASH · PRAHARA", "pillar": "PILLAR · STAMBHA", "thrust": "THRUST · BHEDA"}
	var label: String = str(forms.get(next_form, next_form))
	emit_signal("combat_callout", "VRITTI FORM: " + label, Color("#f2c45a"))


func _try_drink_flask() -> void:
	if GameState.prana_flasks <= 0 or GameState.hp >= GameState.max_hp:
		return
	GameState.prana_flasks -= 1
	var heal_amt := GameState.max_hp * CombatConstants.PRANA_FLASK_HEAL_RATIO
	GameState.hp = minf(GameState.max_hp, GameState.hp + heal_amt)
	GameState.emit_signal("state_changed")
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#3ee0a8"), 2.2, 0.3)
	emit_signal("combat_callout", "PRANA FLASK (+%d HP)" % int(heal_amt), Color("#3ee0a8"))


func _update_state(delta: float) -> void:
	if state == ActionState.DASH:
		_afterimage_step += delta
		if _afterimage_step >= 0.055:
			_afterimage_step = 0.0
			VfxBurstFactory.spawn_dash_afterimage(get_parent(), global_position, visual_root.rotation.y, Color("#4be8ff"))
		state_timer -= delta
		if state_timer <= 0.0:
			_is_sprinting = Input.is_action_pressed("dash")
			state = ActionState.IDLE
			if not _is_sprinting:
				velocity.x = 0.0
				velocity.z = 0.0
		return

	if state == ActionState.PARRY:
		perfect_parry_window = maxf(0.0, perfect_parry_window - delta)
		state_timer -= delta
		if state_timer <= 0.0 and not Input.is_action_pressed("parry"):
			state = ActionState.IDLE
		return

	if state in [ActionState.ATTACK, ActionState.HEAVY, ActionState.CAST, ActionState.HURT]:
		velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
		state_timer -= delta
		if state_timer <= 0.0:
			_end_swing_visuals()
			state = ActionState.IDLE
		return

	# IDLE / MOVE (60 Hz crisp acceleration + Dash-to-Sprint flow)
	var mv := _get_move_vector()
	if mv.length_squared() > 0.01:
		state = ActionState.MOVE
		facing_dir = mv
		_snap_visual_yaw()
		if not Input.is_action_pressed("dash"):
			_is_sprinting = false
		var cur_max_spd := CombatConstants.SPRINT_SPEED if _is_sprinting else CombatConstants.MOVE_SPEED
		var target_vx := mv.x * cur_max_spd
		var target_vz := mv.z * cur_max_spd
		var accel := cur_max_spd / (float(CombatConstants.ACCEL_FRAMES) / 60.0)
		velocity.x = move_toward(velocity.x, target_vx, accel * delta)
		velocity.z = move_toward(velocity.z, target_vz, accel * delta)
		_play_anim("run", 1.42 if _is_sprinting else 1.2)
	else:
		_is_sprinting = false
		state = ActionState.IDLE
		velocity.x = move_toward(velocity.x, 0.0, 60.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 60.0 * delta)
		_play_anim("idle", 1.0)


func _end_swing_visuals() -> void:
	_attack_window_active = false
	if weapon_ribbon:
		weapon_ribbon.end_swing()


func _evaluate_melee_hits() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if _hit_enemies_this_swing.has(enemy):
			continue
		if not is_instance_valid(enemy) or not enemy.has_method("receive_player_hit"):
			continue
		var to_e: Vector3 = enemy.global_position - global_position
		to_e.y = 0.0
		var dist := to_e.length()
		if dist > _attack_range * CombatConstants.WEAPON_HITBOX_SCALE:
			continue
		var dir_e := to_e.normalized() if dist > 0.01 else facing_dir
		if dir_e.dot(facing_dir) < _attack_arc_dot:
			continue

		_hit_enemies_this_swing.append(enemy)
		_swing_confirmed_hit = true
		var dmg := _attack_damage
		var is_crit := guarantee_next_crit or (randf() < float(GameState.modifiers.get("crit_chance", 0.08)))
		if is_crit:
			dmg *= float(GameState.modifiers.get("crit_mult", 1.65))
			guarantee_next_crit = false
		var executed: bool = enemy.receive_player_hit(dmg, _attack_posture_dmg, dir_e * 7.5, GameState.active_element, is_crit)
		if executed:
			var heal_ratio := CombatConstants.EXECUTION_SAMYAMA_HEAL_RATIO if GameState.karma_balance <= -20 else CombatConstants.EXECUTION_HEAL_RATIO
			GameState.hp = minf(GameState.max_hp, GameState.hp + GameState.max_hp * heal_ratio)
			GameState.emit_signal("state_changed")
		GameState.prana = minf(GameState.max_prana, GameState.prana + 8.0)
		if sfx_hit:
			sfx_hit.pitch_scale = randf_range(0.93, 1.07)
			sfx_hit.play()
		var ecol := _element_color(GameState.active_element)
		VfxBurstFactory.spawn_sakuga_hit_clash(get_parent(), enemy.global_position, dir_e, ecol, is_crit or state == ActionState.HEAVY or combo_step == 3)
		if state == ActionState.HEAVY or combo_step == 3:
			VfxBurstFactory.spawn_ground_elemental_scar(get_parent(), enemy.global_position, GameState.active_element)
		emit_signal("slash_fx_triggered", enemy.global_position, ecol, 1.5 if is_crit else 1.0, is_crit or state == ActionState.HEAVY)
		var hs_frames := 9.0 if state == ActionState.HEAVY else (3.0 if GameState.active_weapon == "khadga" else (4.0 if GameState.active_weapon == "vajra_shula" else (6.0 if combo_step < 3 else 8.0)))
		var hs_sec := hs_frames / 60.0
		var zoom_p := 0.03 if (state == ActionState.HEAVY or is_crit or combo_step == 3) else 0.012
		emit_signal("directional_camera_impulse", dir_e, 0.24 if state == ActionState.HEAVY else 0.14, zoom_p)
		emit_signal("hit_stop_requested", hs_sec, 0.22 if state == ActionState.ATTACK else 0.48)


func _damage_radius(center: Vector3, radius: float, dmg: float, posture_dmg: float, element_id: String) -> void:
	for e_raw in get_tree().get_nodes_in_group("enemies"):
		var enemy := e_raw as Node3D
		if enemy == null or not is_instance_valid(enemy) or not enemy.has_method("receive_player_hit"):
			continue
		if enemy.global_position.distance_to(center) <= radius:
			var kb: Vector3 = enemy.global_position - center
			kb.y = 0.0
			kb = kb.normalized() * 8.0 if kb.length_squared() > 0.01 else facing_dir * 8.0
			enemy.receive_player_hit(dmg, posture_dmg, kb, element_id, false)


func receive_enemy_attack(attacker: Node, raw_damage: float, attack_type: String = "parryable") -> void:
	# attack_type: "parryable" (white-gold), "unblockable" (crimson), "restraint" (violet)
	if iframe_timer > 0.0:
		return

	var can_parry := (state == ActionState.PARRY or auto_parry_timer > 0.0) and attack_type == "parryable"
	if can_parry:
		var is_perfect := (perfect_parry_window > 0.0) or (auto_parry_timer > 0.0)
		if is_perfect:
			_parry_spam_count = 0
			GameState.prana = minf(GameState.max_prana, GameState.prana + 18.0)
			GameState.shift_karma(-6, false)
			VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ffd86b"), 3.0, 0.26)
			if sfx_parry:
				sfx_parry.play()
			_play_rudra_voice("parry")
			emit_signal("combat_callout", "PERFECT PARRY!", Color("#ffd86b"))
			emit_signal("directional_camera_impulse", -facing_dir, 0.28, 0.035)
			emit_signal("hit_stop_requested", 8.0 / 60.0, 0.45)
			if is_instance_valid(attacker) and attacker.has_method("on_parried"):
				attacker.on_parried(true)
			if bool(GameState.modifiers.get("parry_shockwave", false)):
				_damage_radius(global_position, 4.5, 46.0, 45.0, "vajra")
				VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#c896ff"), 4.5, 0.30)
			return
		else:
			GameState.posture = maxf(0.0, GameState.posture - 18.0)
			if sfx_parry:
				sfx_parry.play()
			emit_signal("combat_callout", "GUARDED", Color("#e5d7b8"))
			return

	var dmg: float = raw_damage * (0.70 if GameState.savitri_grace_assist else 1.0)
	GameState.hp = maxf(0.0, GameState.hp - dmg)
	GameState.emit_signal("state_changed")
	emit_signal("player_damaged", dmg)
	GameState.emit_damage_number(global_position + Vector3(0, 1.8, 0), "-" + str(int(round(dmg))), Color("#ff5a6e"), false)
	emit_signal("hit_stop_requested", 0.05, 0.5)
	state = ActionState.HURT
	state_timer = 0.18
	_end_swing_visuals()
	_play_anim("hurt", 1.3)

	if GameState.hp <= 0.0:
		var kname := "Asura Blade"
		if is_instance_valid(attacker) and attacker.get("display_name") != null:
			kname = str(attacker.get("display_name"))
		GameState.handle_player_death(kname)


func _try_summon_susanoo() -> void:
	if GameState.susanoo_active_timer > 0.0:
		return
	if GameState.prana < 55.0:
		emit_signal("combat_callout", "NEED 55 PRANA FOR KALA-BHAIRAVA SUSANOO [Z]", Color("#ff7a8a"))
		return
	GameState.prana -= 55.0
	GameState.susanoo_active_timer = 6.0
	GameState.emit_signal("state_changed")
	if sfx_susanoo:
		sfx_susanoo.play()
	_play_rudra_voice("susanoo")
	if susanoo_anim and susanoo_anim.has_animation("roar"):
		susanoo_anim.play("roar", 0.05, 1.25)
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ff2e4d"), 5.5, 0.45)
	VfxBurstFactory.spawn_pillar_spire(get_parent(), global_position, Color("#b91c48"))
	emit_signal("combat_callout", "KALA-BHAIRAVA SUSANOO AWAKENED (6.0s)!", Color("#ff4d6d"))
	emit_signal("hit_stop_requested", 0.075, 0.65)


func _try_execute_staggered_enemy() -> bool:
	for e_raw in get_tree().get_nodes_in_group("enemies"):
		var enemy := e_raw as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy is TrainingDummy:
			continue
		if enemy.global_position.distance_to(global_position) <= 3.8 and enemy.get("stun_timer") != null and float(enemy.get("stun_timer")) > 0.2:
			facing_dir = (enemy.global_position - global_position)
			facing_dir.y = 0.0
			facing_dir = facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector3.FORWARD
			_snap_visual_yaw()
			global_position = enemy.global_position - facing_dir * 1.4
			var killed: bool = enemy.receive_player_hit(115.0, 0.0, facing_dir * 4.0, GameState.active_element, true)
			var heal_r := CombatConstants.EXECUTION_SAMYAMA_HEAL_RATIO if GameState.karma_balance <= -20 else CombatConstants.EXECUTION_HEAL_RATIO
			GameState.hp = minf(GameState.max_hp, GameState.hp + GameState.max_hp * heal_r)
			GameState.emit_signal("state_changed")
			GameState.emit_damage_number(global_position + Vector3(0, 1.9, 0), "+%d HP" % int(GameState.max_hp * heal_r), Color("#3ee0a8"), true)
			VfxBurstFactory.spawn_ring_burst(get_parent(), enemy.global_position, Color("#ffd86b"), 3.6, 0.3)
			_play_rudra_voice("execute")
			emit_signal("combat_callout", "EXECUTION%s! (+%d%% HP)" % [" · LETHAL" if killed else "", int(heal_r * 100.0)], Color("#ffd86b"))
			emit_signal("hit_stop_requested", 0.07, 0.6)
			return true
	return false


func _pull_enemies_inward(center: Vector3, radius: float, strength: float) -> void:
	for e_raw in get_tree().get_nodes_in_group("enemies"):
		if e_raw is CharacterBody3D and is_instance_valid(e_raw):
			var enemy := e_raw as CharacterBody3D
			if enemy.global_position.distance_to(center) <= radius:
				enemy.global_position = enemy.global_position.lerp(center + (enemy.global_position - center).normalized() * 1.5, strength)


func _play_anim(anim_name: String, speed: float = 1.0) -> void:
	if anim_player and anim_player.has_animation(anim_name):
		if anim_player.current_animation != anim_name:
			anim_player.play(anim_name, 0.06, speed)


func _element_color(elem: String) -> Color:
	match elem:
		"varuna": return Color("#38bdf8")
		"vayu": return Color("#34d399")
		"vajra": return Color("#c084fc")
	return Color("#ff6a18")


func _apply_cel_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surf_idx in range(mi.get_surface_override_material_count()):
			var orig_mat := mi.get_active_material(surf_idx)
			var cel_mat := ShaderMaterial.new()
			cel_mat.shader = cel_shader
			cel_mat.set_shader_parameter("tint_color", Color(1.0, 0.98, 0.95))
			cel_mat.set_shader_parameter("brightness_lift", 1.16)
			cel_mat.set_shader_parameter("saturation_boost", 1.22)
			cel_mat.set_shader_parameter("self_lit_strength", 0.24)
			cel_mat.set_shader_parameter("shadow_tint", Color("#160d24"))
			cel_mat.set_shader_parameter("shadow_tint_strength", 0.54)
			cel_mat.set_shader_parameter("rim_color", Color("#ffe8c2"))
			cel_mat.set_shader_parameter("rim_strength", 0.72)
			cel_mat.set_shader_parameter("under_glow_color", _element_color(GameState.active_element))
			cel_mat.set_shader_parameter("under_glow_strength", 0.24)
			if orig_mat is StandardMaterial3D and orig_mat.albedo_texture:
				cel_mat.set_shader_parameter("albedo_tex", orig_mat.albedo_texture)
			var out_mat := ShaderMaterial.new()
			out_mat.shader = outline_shader
			out_mat.set_shader_parameter("outline_color", Color("#080509"))
			out_mat.set_shader_parameter("outline_width_px", 1.85)
			cel_mat.next_pass = out_mat
			_rudra_cel_mats.append(cel_mat)
			mi.set_surface_override_material(surf_idx, cel_mat)
	for child in node.get_children():
		_apply_cel_recursive(child)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim(c)
		if f:
			return f
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f:
			return f
	return null
