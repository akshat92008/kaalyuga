extends Node3D

## Act I Master Hades Chamber & Run Director
## - Renders pre-painted 2.5D isometric chamber art camera-locked 1:1 to Orthographic Camera3D
## - Zero procedural gray box environments, zero shadow-map/OmniLight3D GPU bottlenecks
## - Full 8-Chamber Act I progression with 2-Wave Escalations, Enemy Traits, Blood Eclipse Phase 2 & Path Choices

var rudra: RudraPlayer
var hud: GameHUD
var aggression_director: AggressionDirector
var bgm_player: AudioStreamPlayer
var _active_bgm_path: String = ""

var cam_pivot: Node3D
var cam: Camera3D
var _backdrop_quad: MeshInstance3D
var _backdrop_mat: ShaderMaterial
var _diorama_shader: Shader = preload("res://shaders/diorama_chamber.gdshader")
var _slash_omni_light: OmniLight3D
var _slash_light_timer: float = 0.0
var _bw_impact_timer: float = 0.0
var _animated_flames: Array[Sprite3D] = []
var _flame_clock: float = 0.0
var _bg_offset_m := Vector2(0.0, -0.35)
var camera_trauma: float = 0.0
var _cam_spring_offset: Vector2 = Vector2.ZERO
var _cam_zoom_punch: float = 0.0
var _hit_stop_until_usec: int = 0

var room_content_root: Node3D
var interactables: Array[Dictionary] = []
var _active_enemies_count: int = 0
var _current_wave: int = 1
var _pending_wave2: Array = []
var _room_cleared: bool = false
var _gates_unlocked: bool = false
var _boon_orb_node: Node3D
var _gate_chain_nodes: Array[Node3D] = []
var _gate_preview_labels: Array[Label3D] = []
var _nw_gate_pos := Vector3(-7.6, 0.0, -1.2)
var _ne_gate_pos := Vector3(-1.2, 0.0, -7.6)
var _room_choices := { "nw": 2, "ne": 2 }
var _next_entry_bonus := { "nw": "boon", "ne": "amrita" }
var _pending_entry_bonus: String = "boon"
var _arena_bounds: float = 8.4

# Per-chamber painted backdrop vertical alignment & closer heroic Hades framing (14-17% viewport Rudra)
const CAMERA_ORTHO_SIZE := 13.0
const BACKDROP_OVERSCAN := 1.28


func _ready() -> void:
	cam_pivot = $CameraPivot
	cam = $CameraPivot/Camera3D
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CAMERA_ORTHO_SIZE

	_setup_painted_backdrop()

	aggression_director = AggressionDirector.new()
	add_child(aggression_director)

	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = "BGM"
	bgm_player.volume_db = -10.0
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bgm_player)

	room_content_root = Node3D.new()
	add_child(room_content_root)

	hud = GameHUD.new()
	add_child(hud)
	hud.modal_state_changed.connect(_on_modal_toggled)
	hud.boon_chosen.connect(_on_boon_chosen)
	hud.forge_chosen.connect(_on_forge_chosen)
	hud.title_play_requested.connect(_on_title_play_requested)
	hud.title_screen_requested.connect(_on_title_screen_requested)

	rudra = RudraPlayer.new()
	add_child(rudra)
	rudra.hit_stop_requested.connect(_trigger_hit_stop)
	rudra.directional_camera_impulse.connect(_on_directional_camera_impulse)
	rudra.slash_fx_triggered.connect(_on_slash_fx_triggered)
	rudra.interact_requested.connect(_handle_interact)
	rudra.combat_callout.connect(func(txt, col): hud.show_callout(txt, col))

	_slash_omni_light = OmniLight3D.new()
	_slash_omni_light.light_energy = 0.0
	_slash_omni_light.omni_range = 9.0
	_slash_omni_light.omni_attenuation = 1.6
	_slash_omni_light.shadow_enabled = false
	add_child(_slash_omni_light)

	GameState.room_transition_requested.connect(_load_room)
	GameState.run_summary_requested.connect(func(is_vic, snap): hud.show_run_summary(is_vic, snap))

	if "--qa-capture" in OS.get_cmdline_user_args():
		GameState.prologue_completed = true
		_run_qa_capture_sequence()
	else:
		_on_title_screen_requested()


func _setup_painted_backdrop() -> void:
	_backdrop_quad = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	_backdrop_quad.mesh = qm
	_backdrop_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = _diorama_shader
	_backdrop_mat.set_shader_parameter("water_lava_pulse", 0.25)
	_backdrop_mat.set_shader_parameter("slash_light_intensity", 0.0)
	_backdrop_mat.set_shader_parameter("impact_bw_flash", 0.0)
	_backdrop_quad.material_override = _backdrop_mat
	cam.add_child(_backdrop_quad)
	_sync_backdrop_transform()


func _set_chamber_backdrop(tex_path: String, offset_m: Vector2 = Vector2(0.0, -0.35)) -> void:
	_bg_offset_m = offset_m
	var tex := AssetCache.get_tex(tex_path)
	if tex and _backdrop_mat:
		_backdrop_mat.set_shader_parameter("chamber_tex", tex)
		var pulse := 0.32
		var sh_tint := Color(0.11, 0.15, 0.38)
		var ac_tint := Color(0.28, 0.40, 0.82)
		match GameState.current_room:
			GameState.RoomType.HUB_SAVITRI_BOAT, GameState.RoomType.CHAMBER_1_VAITARANI_GHAT:
				pulse = 0.46
				sh_tint = Color(0.12, 0.14, 0.38)
				ac_tint = Color(0.32, 0.48, 0.90)
			GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE, GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE, GameState.RoomType.CHAMBER_7_ASURA_FORGE_CISTERNS:
				pulse = 0.56
				sh_tint = Color(0.16, 0.10, 0.34)
				ac_tint = Color(0.86, 0.34, 0.24)
			GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA:
				pulse = 0.44
				sh_tint = Color(0.14, 0.11, 0.36)
				ac_tint = Color(0.68, 0.38, 0.88)
			GameState.RoomType.CHAMBER_5_SHATTERED_CAUSEWAY, GameState.RoomType.CHAMBER_6_SOUL_FIRE_COLONNADE:
				pulse = 0.42
				sh_tint = Color(0.10, 0.12, 0.40)
				ac_tint = Color(0.56, 0.32, 0.96)
			GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM:
				pulse = 0.62
				sh_tint = Color(0.20, 0.06, 0.28)
				ac_tint = Color(0.95, 0.20, 0.38)
		_backdrop_mat.set_shader_parameter("water_lava_pulse", pulse)
		_backdrop_mat.set_shader_parameter("mood_shadow_tint", Vector3(sh_tint.r, sh_tint.g, sh_tint.b))
		_backdrop_mat.set_shader_parameter("mood_accent_tint", Vector3(ac_tint.r, ac_tint.g, ac_tint.b))
		_backdrop_mat.set_shader_parameter("backdrop_sat", 1.46)
	_sync_backdrop_transform()


func _sync_backdrop_transform() -> void:
	if cam == null or _backdrop_quad == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var h := CAMERA_ORTHO_SIZE * BACKDROP_OVERSCAN
	var w := h * aspect
	_backdrop_quad.scale = Vector3(w, h, 1.0)
	var local_origin := cam.to_local(Vector3.ZERO)
	_backdrop_quad.position = Vector3(local_origin.x + _bg_offset_m.x, local_origin.y + _bg_offset_m.y, -56.0)


func _on_title_screen_requested() -> void:
	_load_room(GameState.RoomType.HUB_SAVITRI_BOAT)
	_play_bgm_path("res://assets/bgm/title_bleeding_crown.mp3")
	hud.show_title_screen(true)


func _on_title_play_requested() -> void:
	hud.show_title_screen(false)
	_update_room_bgm(GameState.current_room)
	if not GameState.prologue_completed:
		hud.show_prologue_scroll(0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and hud and not hud.is_title_open():
		if hud.is_pause_open():
			hud.close_modal()
		elif not hud.is_modal_open():
			hud.show_pause_menu()
		get_viewport().set_input_as_handled()


func _run_qa_capture_sequence() -> void:
	var out_dir := "/Users/ashishsingh/.gemini/antigravity/brain/7de577fd-9692-416c-ba16-3ab76a473aa8"
	var fps_samples: Array[float] = []
	get_tree().paused = false
	Engine.time_scale = 1.0

	# 0. Title Screen
	_load_room(GameState.RoomType.HUB_SAVITRI_BOAT)
	hud.show_title_screen(true)
	await get_tree().create_timer(0.35).timeout
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_title.png")
	hud.show_title_screen(false)

	# 1. Savitri's Boat Hub + Close-Up Cel Shading Inspection (Rudra + Savitri + Lohakara)
	_load_room(GameState.RoomType.HUB_SAVITRI_BOAT)
	hud.close_modal()
	GameState.active_weapon = "khadga"
	rudra._sync_weapon_visual()
	rudra.global_position = Vector3(-0.6, 0.1, 0.2)
	await get_tree().create_timer(0.60).timeout
	fps_samples.append(Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_hub.png")
	cam.size = 5.4
	cam_pivot.global_position = Vector3(-1.8, 0.65, 0.75)
	_sync_backdrop_transform()
	await get_tree().create_timer(0.14).timeout
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_closeup_cel.png")
	cam.size = CAMERA_ORTHO_SIZE
	_sync_backdrop_transform()
	print("[QA] Captured DS Hub & Close-up Cel (FPS=", Engine.get_frames_per_second(), ")")

	# 2. Weapon 1 Showcase: PARASHU Great-Axe (Hinokami Sun Cleave) + Susanoo in Chamber I
	hud.close_modal()
	GameState.enter_combat_run()
	GameState.active_weapon = "parashu"
	GameState.active_element = "agni"
	var sample_boons := GameState.roll_three_boons()
	if not sample_boons.is_empty():
		GameState.add_boon(sample_boons[0])
	await get_tree().create_timer(0.55).timeout
	hud.close_modal()
	rudra.global_position = Vector3(-1.2, 0.1, 0.4)
	rudra.facing_dir = Vector3(-0.6, 0, -0.8).normalized()
	rudra._mouse_aim_fresh = false
	rudra._snap_visual_yaw()
	rudra._sync_weapon_visual()
	rudra._try_summon_susanoo()
	rudra.combo_step = 2 # Next light triggers full 240-deg Parashu Hinokami cleave
	rudra._execute_action("light")
	await get_tree().create_timer(0.09).timeout
	fps_samples.append(Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_w1_parashu.png")
	print("[QA] Captured Weapon 1 Parashu Agni (FPS=", Engine.get_frames_per_second(), ")")

	# 3. Weapon 2 Showcase: KHADGA Ritual Longsword (Dual Hokusai Water Ribbons) in Chamber II
	GameState.susanoo_active_timer = 0.0
	GameState.go_to_room(GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE)
	await get_tree().create_timer(0.45).timeout
	hud.close_modal()
	GameState.active_weapon = "khadga"
	GameState.active_element = "varuna"
	rudra._sync_weapon_visual()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyActor:
			enemy.global_position = Vector3(-2.6, 0.0, -1.2)
			enemy._face_dir((rudra.global_position - enemy.global_position).normalized())
			enemy._begin_windup()
			break
	rudra.global_position = Vector3(-0.4, 0.1, 0.6)
	rudra.facing_dir = Vector3(-0.7, 0.0, -0.7).normalized()
	rudra._mouse_aim_fresh = false
	rudra._snap_visual_yaw()
	rudra.combo_step = 2
	rudra._execute_action("light")
	await get_tree().create_timer(0.08).timeout
	fps_samples.append(Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_w2_khadga.png")
	print("[QA] Captured Weapon 2 Khadga Dual Hokusai (FPS=", Engine.get_frames_per_second(), ")")

	# 4. Weapon 3 Showcase: VAJRA SHULA Trident (Triple Z-Bolt Thunderclap Storm) vs Dundubhi
	GameState.go_to_room(GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA)
	await get_tree().create_timer(0.55).timeout
	hud.close_modal()
	GameState.active_weapon = "vajra_shula"
	GameState.active_element = "vajra"
	GameState.set_vritti("thrust")
	rudra._sync_weapon_visual()
	for b in get_tree().get_nodes_in_group("bosses"):
		if b is SovereignBossActor:
			b._pick_next_move(6.0, (rudra.global_position - b.global_position).normalized())
			b.receive_player_hit(35.0, 20.0, Vector3.ZERO, "vajra", true)
			break
	rudra.global_position = Vector3(1.2, 0.1, 1.2)
	rudra.facing_dir = Vector3(-0.7, 0.0, -0.7).normalized()
	rudra._mouse_aim_fresh = false
	rudra._snap_visual_yaw()
	rudra._execute_action("heavy")
	await get_tree().create_timer(0.08).timeout
	fps_samples.append(Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_w3_vajra_shula.png")
	print("[QA] Captured Weapon 3 Vajra Shula Z-Bolt (FPS=", Engine.get_frames_per_second(), ")")

	# 5. Chamber VIII: Vrikodara Blood Eclipse Phase II + Parashu Agni Heavy Smash Crescent
	GameState.go_to_room(GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM)
	await get_tree().create_timer(0.5).timeout
	hud.close_modal()
	_on_boss_phase_changed("vrikodara", 2)
	GameState.active_weapon = "parashu"
	GameState.active_element = "agni"
	GameState.set_vritti("smash")
	rudra._sync_weapon_visual()
	rudra.global_position = Vector3(0.6, 0.1, 0.8)
	rudra.facing_dir = Vector3(-0.7, 0.0, -0.7).normalized()
	rudra._mouse_aim_fresh = false
	rudra._snap_visual_yaw()
	rudra._execute_action("heavy")
	await get_tree().create_timer(0.08).timeout
	fps_samples.append(Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(out_dir + "/godot_ds_ch8_eclipse.png")
	print("[QA] Captured Chamber VIII Blood Eclipse (FPS=", Engine.get_frames_per_second(), ")")

	# 6. Automated 50-Chain Combat Fluency & Buffer Stress Test (outside save_png stalls)
	_load_room(GameState.RoomType.HUB_SAVITRI_BOAT)
	hud.close_modal()
	get_tree().paused = false
	Engine.time_scale = 1.0
	_hit_stop_until_usec = 0
	if rudra.weapon_ribbon:
		rudra.weapon_ribbon.set_hitstop_frozen(false)
	rudra.global_position = Vector3(-3.0, 0.1, 0.4)
	await get_tree().process_frame
	var dropped_transitions := 0
	var hit_stop_stuck := 0
	var stress_fps: Array[float] = []
	for cycle in range(25):
		var steps := ["light", "light", "dash", "parry"]
		for act in steps:
			if act == "dash":
				rudra._dash_cooldown = 0.0
			rudra._queue_buffer(act)
			var transitioned := false
			for _f in range(18):
				await get_tree().physics_frame
				var ok: bool = (
					(act == "light" and rudra.state == RudraPlayer.ActionState.ATTACK)
					or (act == "dash" and rudra.state == RudraPlayer.ActionState.DASH)
					or (act == "parry" and rudra.state == RudraPlayer.ActionState.PARRY)
				)
				if ok:
					transitioned = true
					break
			if not transitioned:
				dropped_transitions += 1
			if cycle % 5 == 0:
				stress_fps.append(Engine.get_frames_per_second())
		# Verify transient hit-stop never locks Engine.time_scale
		_trigger_hit_stop(0.055, 0.35)
		await get_tree().create_timer(0.11, true, false, true).timeout
		await get_tree().process_frame
		_sync_hit_stop()
		if Engine.time_scale < 0.99:
			hit_stop_stuck += 1
			Engine.time_scale = 1.0

	var avg_fps := 0.0
	for f in fps_samples:
		avg_fps += f
	avg_fps /= maxf(1.0, float(fps_samples.size()))
	var avg_stress_fps := 0.0
	for f in stress_fps:
		avg_stress_fps += f
	avg_stress_fps /= maxf(1.0, float(stress_fps.size()))
	var report := "[QA] Average Showcase FPS: %s | Steady Combat Stress FPS: %s\n[QA] 50-Chain Combat Stress Result -> dropped_transitions=%d hit_stop_stuck=%d" % [
		str(snappedf(avg_fps, 0.1)),
		str(snappedf(avg_stress_fps, 0.1)),
		dropped_transitions,
		hit_stop_stuck
	]
	print(report)
	var rf := FileAccess.open(out_dir + "/godot_qa_report.txt", FileAccess.WRITE)
	if rf:
		rf.store_string(report + "\n")
		rf.flush()
		rf.close()
	GameState.save_progress()
	await get_tree().process_frame
	get_tree().quit(0 if (dropped_transitions == 0 and hit_stop_stuck == 0) else 2)


func _on_modal_toggled(is_open: bool) -> void:
	if is_open:
		_hit_stop_until_usec = 0
		Engine.time_scale = 1.0
		if rudra and rudra.weapon_ribbon:
			rudra.weapon_ribbon.set_hitstop_frozen(false)
	get_tree().paused = is_open
	hud.process_mode = Node.PROCESS_MODE_ALWAYS


func _sync_hit_stop() -> void:
	if _hit_stop_until_usec > 0 and Time.get_ticks_usec() >= _hit_stop_until_usec:
		_hit_stop_until_usec = 0
		Engine.time_scale = 1.0
		if rudra and rudra.weapon_ribbon:
			rudra.weapon_ribbon.set_hitstop_frozen(false)


func _physics_process(_delta: float) -> void:
	_sync_hit_stop()


func _process(delta: float) -> void:
	_sync_hit_stop()

	var real_delta := delta / maxf(0.05, Engine.time_scale)
	if _slash_light_timer > 0.0:
		_slash_light_timer = maxf(0.0, _slash_light_timer - real_delta)
		var norm := clampf(_slash_light_timer / 0.18, 0.0, 1.0)
		if _backdrop_mat:
			_backdrop_mat.set_shader_parameter("slash_light_intensity", norm * 1.45)
		if _slash_omni_light:
			_slash_omni_light.light_energy = norm * 2.6
	elif _slash_omni_light and _slash_omni_light.light_energy > 0.0:
		_slash_omni_light.light_energy = 0.0

	if _bw_impact_timer > 0.0:
		_bw_impact_timer = maxf(0.0, _bw_impact_timer - real_delta)
		if _backdrop_mat:
			_backdrop_mat.set_shader_parameter("impact_bw_flash", 0.85 if _bw_impact_timer > 0.0 else 0.0)
		if _bw_impact_timer <= 0.0 and hud:
			hud.trigger_speed_lines(Color("#ffe89e"), 0.14)

	if not get_tree().paused and GameState.current_room > 0:
		GameState.run_elapsed_sec += delta

	_flame_clock += real_delta
	for idx in range(_animated_flames.size()):
		var fl := _animated_flames[idx]
		if is_instance_valid(fl):
			fl.frame = int(_flame_clock * 11.0 + float(idx)) % 4
			var s := 0.94 + sin(_flame_clock * 14.0 + float(idx) * 1.7) * 0.12
			fl.scale = Vector3(s, 0.92 + cos(_flame_clock * 12.0 + float(idx)) * 0.14, s)

	_update_hades_camera(delta)
	_update_nearest_interact_prompt()

	if _gates_unlocked and rudra:
		if rudra.global_position.distance_to(_nw_gate_pos) < 2.2:
			_gates_unlocked = false
			_pending_entry_bonus = _next_entry_bonus.get("nw", "boon")
			GameState.go_to_room(_room_choices["nw"])
		elif rudra.global_position.distance_to(_ne_gate_pos) < 2.2:
			_gates_unlocked = false
			_pending_entry_bonus = _next_entry_bonus.get("ne", "amrita")
			GameState.go_to_room(_room_choices["ne"])


func _update_hades_camera(delta: float) -> void:
	if cam_pivot == null or rudra == null:
		return
	var raw_target: Vector3 = rudra.global_position * 0.26 + rudra.facing_dir * 0.55
	var target := Vector3(clampf(raw_target.x, -1.75, 1.75), 0.55, clampf(raw_target.z, -1.75, 1.75))
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, clampf(delta * 6.5, 0.0, 1.0))

	# Directional spring impulse + Sakuga micro-zoom punch (replaces noisy random jitter)
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	_cam_spring_offset = _cam_spring_offset.lerp(Vector2.ZERO, clampf(real_dt * 18.0, 0.0, 1.0))
	_cam_zoom_punch = lerpf(_cam_zoom_punch, 0.0, clampf(real_dt * 14.0, 0.0, 1.0))
	cam.size = CAMERA_ORTHO_SIZE * (1.0 - _cam_zoom_punch)
	if camera_trauma > 0.0:
		camera_trauma = maxf(0.0, camera_trauma - real_dt * 3.2)
	cam.h_offset = _cam_spring_offset.x
	cam.v_offset = _cam_spring_offset.y

	_sync_backdrop_transform()


func _on_directional_camera_impulse(world_dir: Vector3, strength: float, zoom_punch: float) -> void:
	if cam == null:
		return
	var screen_dir := (cam.global_basis.inverse() * world_dir)
	_cam_spring_offset = Vector2(screen_dir.x, screen_dir.y).normalized() * strength if Vector2(screen_dir.x, screen_dir.y).length_squared() > 0.001 else Vector2(0.0, -strength)
	_cam_zoom_punch = clampf(maxf(_cam_zoom_punch, zoom_punch), 0.0, 0.06)


func _trigger_hit_stop(duration_sec: float, trauma: float) -> void:
	camera_trauma = minf(0.85, camera_trauma + trauma)
	var wall_usec := int(clampf(duration_sec, 0.025, 0.16) * 1_000_000.0)
	_hit_stop_until_usec = maxi(_hit_stop_until_usec, Time.get_ticks_usec() + wall_usec)
	Engine.time_scale = 0.06
	if rudra and rudra.weapon_ribbon:
		rudra.weapon_ribbon.set_hitstop_frozen(true)


func _on_slash_fx_triggered(world_pos: Vector3, color: Color, intensity: float, bw_impact: bool) -> void:
	if _backdrop_quad and _backdrop_mat:
		var lpos := _backdrop_quad.to_local(world_pos)
		var uv := Vector2(clampf(lpos.x + 0.5, 0.0, 1.0), clampf(0.5 - lpos.y, 0.0, 1.0))
		_backdrop_mat.set_shader_parameter("slash_light_uv", uv)
		_backdrop_mat.set_shader_parameter("slash_light_color", color)
		_backdrop_mat.set_shader_parameter("slash_light_intensity", clampf(intensity * 1.35, 0.0, 2.4))
		if bw_impact:
			_bw_impact_timer = 0.036
			_backdrop_mat.set_shader_parameter("impact_bw_flash", 0.85)
			if hud:
				hud.trigger_speed_lines(color, 0.22)
		elif hud and intensity >= 0.70:
			hud.trigger_speed_lines(color, 0.16)
	_slash_light_timer = 0.18
	if _slash_omni_light:
		_slash_omni_light.global_position = world_pos + Vector3(0.0, 1.35, 0.0)
		_slash_omni_light.light_color = color
		_slash_omni_light.light_energy = 2.6 * clampf(intensity, 0.4, 1.6)


func _clear_room_content() -> void:
	for c in room_content_root.get_children():
		c.queue_free()
	interactables.clear()
	_gate_chain_nodes.clear()
	_gate_preview_labels.clear()
	_pending_wave2.clear()
	_animated_flames.clear()
	_boon_orb_node = null
	_room_cleared = false
	_gates_unlocked = false
	_current_wave = 1
	hud.set_boss_hud(false)
	hud.set_eclipse_screen_fx(false)


func _load_room(room_idx: int) -> void:
	_clear_room_content()

	# Apply Amrita Nectar path heal when entering through NE Amrita Gate
	if room_idx > 1 and _pending_entry_bonus == "amrita":
		var heal_amt := roundf(GameState.max_hp * 0.30)
		GameState.hp = minf(GameState.max_hp, GameState.hp + heal_amt)
		GameState.emit_signal("state_changed")
		hud.show_callout("AMRITA RESTORATION · +%d HP" % int(heal_amt), Color("#3ee0a8"), 2.1)
	_pending_entry_bonus = "boon"

	# Start Rudra near bottom entrance of the isometric diamond
	rudra.global_position = Vector3(4.2, 0.1, 4.2) if room_idx > 0 else Vector3(1.5, 0.1, 2.2)
	rudra.facing_dir = Vector3(-0.707, 0.0, -0.707)
	rudra._snap_visual_yaw()
	rudra.velocity = Vector3.ZERO
	hud.refresh_hud()

	var spec: Dictionary = GameState.CHAMBER_SPECS.get(room_idx, GameState.CHAMBER_SPECS[1])
	_arena_bounds = float(spec.get("bounds", 8.4))
	_set_chamber_backdrop(str(spec.get("bg", "")), Vector2(0.0, -0.35))
	_update_room_bgm(room_idx)
	_build_arena_collision_and_gates(room_idx)

	if room_idx == GameState.RoomType.HUB_SAVITRI_BOAT:
		_populate_savitris_boat_hub()
		hud.show_callout("SAVITRI'S BOAT · WALK TO ANY STATION [E]", Color("#f5b952"), 2.4)
		return

	hud.show_callout(str(spec.get("title", "ACT I CHAMBER")), Color("#ffd86b"), 2.2)
	_spawn_look_pedestal_for_room(room_idx)
	_spawn_room_encounter(room_idx)


func _update_room_bgm(room_idx: int) -> void:
	var target := "res://assets/bgm/combat_mythic.mp3"
	match room_idx:
		GameState.RoomType.HUB_SAVITRI_BOAT:
			target = "res://assets/bgm/hub_vaitarani.mp3"
		GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA:
			target = "res://assets/bgm/boss_dundubhi.mp3"
		GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM:
			target = "res://assets/bgm/boss_vrikodara.mp3"
	_play_bgm_path(target)


func _play_bgm_path(target: String) -> void:
	if bgm_player == null:
		return
	if target == _active_bgm_path and bgm_player.playing:
		return
	if ResourceLoader.exists(target):
		var st := load(target)
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		bgm_player.stream = st
		bgm_player.play()
		_active_bgm_path = target


func _build_arena_collision_and_gates(room_idx: int) -> void:
	# Invisible 3D floor & perimeter collision matching the painted isometric plaza (zero gray box slab!)
	var floor_body := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(_arena_bounds * 2.4, 1.0, _arena_bounds * 2.4)
	fcol.shape = fbox
	fcol.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fcol)
	room_content_root.add_child(floor_body)

	var b := _arena_bounds
	for wall_spec in [
		[Vector3(0, 1.5, -b - 0.5), Vector3(b * 2.3, 3.0, 1.0)],
		[Vector3(0, 1.5, b + 0.5), Vector3(b * 2.3, 3.0, 1.0)],
		[Vector3(-b - 0.5, 1.5, 0), Vector3(1.0, 3.0, b * 2.3)],
		[Vector3(b + 0.5, 1.5, 0), Vector3(1.0, 3.0, b * 2.3)],
	]:
		var wb := StaticBody3D.new()
		var wc := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = wall_spec[1]
		wc.shape = ws
		wb.position = wall_spec[0]
		wb.add_child(wc)
		room_content_root.add_child(wb)

	# Multi-Layer Living Demon Slayer Atmosphere (Floating Embers, Wisteria/Spirit Petals & Swirling Mist)
	_spawn_living_atmosphere(room_idx)

	# Kurukshetra Pyre (Room 3): Subtle dash-across Molten Fissure strip (minimal cost)
	if room_idx == GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE:
		var chasm := StaticBody3D.new()
		chasm.collision_layer = 2
		chasm.collision_mask = 0
		var ccol := CollisionShape3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(11.0, 2.2, 1.4)
		ccol.shape = cbox
		chasm.position = Vector3(0.0, 0.5, 0.0)
		chasm.add_child(ccol)
		var cvis := MeshInstance3D.new()
		var cplane := PlaneMesh.new()
		cplane.size = Vector2(11.0, 1.4)
		cvis.mesh = cplane
		cvis.position = Vector3(0.0, -0.46, 0.0)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.albedo_color = Color(0.95, 0.28, 0.08, 0.62)
		cvis.material_override = cmat
		chasm.add_child(cvis)
		room_content_root.add_child(chasm)

	# Hand-painted Isometric Floor Traps (Rooms 1..3, 5..7)
	if room_idx in [1, 2, 3, 5, 6, 7]:
		var trap_coords := [
			[Vector3(-3.6, 0, 1.2), "agni_vent"],
			[Vector3(2.4, 0, -2.6), "iron_spikes"],
		]
		for tc in trap_coords:
			var trap := HazardTrap.new()
			trap.position = tc[0]
			trap.kind = tc[1]
			room_content_root.add_child(trap)

	# 4 Destructible Kurukshetra Pillars ONLY in Dundubhi Mandapa (authentic horn-charge mechanic!)
	if room_idx == GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA:
		for p_coord in [Vector3(-4.8, 0, -1.2), Vector3(-1.2, 0, -4.8), Vector3(4.8, 0, 1.2), Vector3(1.2, 0, 4.8)]:
			var pil := DestructiblePillar.new()
			pil.position = p_coord
			pil.pillar_shattered.connect(func(_pos): _trigger_hit_stop(0.08, 0.7))
			room_content_root.add_child(pil)

	# Painted NW & NE Exit Archway Thresholds (Aligned to upper-left & upper-right archways of the painting)
	if room_idx > 0 and room_idx < GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM:
		var orbs_tex := AssetCache.get_tex("res://assets/vfx/painted_orbs_2x2.png")
		for idx in range(2):
			var g_pos := _nw_gate_pos if idx == 0 else _ne_gate_pos
			var seal_ring := _make_ground_ring(g_pos, Color(0.72, 0.54, 0.27, 0.18), 0.72, 0.80)
			room_content_root.add_child(seal_ring)
			_gate_chain_nodes.append(seal_ring)

			var reward_sp := Sprite3D.new()
			if orbs_tex:
				reward_sp.texture = orbs_tex
				reward_sp.hframes = 2
				reward_sp.vframes = 2
				reward_sp.frame = 3 if (room_idx in [3, 7]) else (0 if idx == 0 else 1)
				reward_sp.pixel_size = 1.45 / float(maxi(1, orbs_tex.get_width() / 2))
			reward_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			reward_sp.shaded = false
			reward_sp.position = g_pos + Vector3(0, 1.45, 0)
			reward_sp.visible = false
			room_content_root.add_child(reward_sp)
			reward_sp.set_meta("is_reward_orb", true)
			_gate_chain_nodes.append(reward_sp)

			var lbl := Label3D.new()
			lbl.position = g_pos + Vector3(0, 2.55, 0)
			lbl.font_size = 32
			lbl.outline_size = 8
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.modulate = Color("#ffd86b")
			lbl.visible = false
			room_content_root.add_child(lbl)
			_gate_preview_labels.append(lbl)


func _spawn_living_atmosphere(room_idx: int) -> void:
	# 1. Rising Luminous Embers / Spirit Motes
	var ember_col := Color("#ff7030")
	var petal_col := Color("#ffb86c")
	var flame_tint := Color("#ff8a36")
	match room_idx:
		GameState.RoomType.HUB_SAVITRI_BOAT, GameState.RoomType.CHAMBER_1_VAITARANI_GHAT:
			ember_col = Color("#4be8ff")
			petal_col = Color("#ff5c8a")
			flame_tint = Color("#38d8ff")
		GameState.RoomType.CHAMBER_5_SHATTERED_CAUSEWAY, GameState.RoomType.CHAMBER_6_SOUL_FIRE_COLONNADE:
			ember_col = Color("#c87dff")
			petal_col = Color("#e0aaff")
			flame_tint = Color("#b366ff")
		GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM:
			ember_col = Color("#ff2e58")
			petal_col = Color("#ff6b8b")
			flame_tint = Color("#ff3848")

	var amb := GPUParticles3D.new()
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.055
	pmesh.height = 0.11
	pmesh.radial_segments = 6
	pmesh.rings = 3
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = ember_col * 1.45
	amb.draw_pass_1 = pmesh
	amb.material_override = pmat
	var amb_proc := ParticleProcessMaterial.new()
	amb_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	amb_proc.emission_box_extents = Vector3(9.5, 0.4, 9.5)
	amb_proc.direction = Vector3(-0.22, 1.0, -0.18)
	amb_proc.spread = 28.0
	amb_proc.initial_velocity_min = 0.85
	amb_proc.initial_velocity_max = 1.95
	amb_proc.gravity = Vector3(0.0, 0.35, 0.0)
	amb_proc.color = ember_col
	amb.process_material = amb_proc
	amb.position = Vector3(0, 0.4, 0)
	amb.amount = 48
	amb.lifetime = 3.0
	room_content_root.add_child(amb)

	# 2. Floating Drifting Wisteria / Flame Petals Across Viewport (GPU accelerated)
	var petals := GPUParticles3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(0.14, 0.025, 0.09)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = petal_col * 1.28
	petals.draw_pass_1 = qm
	petals.material_override = qmat
	var pet_proc := ParticleProcessMaterial.new()
	pet_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pet_proc.emission_box_extents = Vector3(9.5, 1.2, 9.5)
	pet_proc.direction = Vector3(-0.85, -0.25, -0.45)
	pet_proc.spread = 35.0
	pet_proc.initial_velocity_min = 1.4
	pet_proc.initial_velocity_max = 2.6
	pet_proc.angular_velocity_min = -180.0
	pet_proc.angular_velocity_max = 180.0
	pet_proc.gravity = Vector3(0.0, -0.35, 0.0)
	pet_proc.color = petal_col
	petals.process_material = pet_proc
	petals.position = Vector3(0, 3.6, 0)
	petals.amount = 26
	petals.lifetime = 4.2
	room_content_root.add_child(petals)

	# 3. Grounded Corner Flame Braziers (ember ring pedestal + dark stone base + flickering plume)
	var flame_tex := AssetCache.get_tex("res://assets/vfx/painted_flame_4x1.png")
	if flame_tex:
		var corners := [Vector3(-7.6, 0.0, 4.4), Vector3(7.6, 0.0, -4.4), Vector3(-7.0, 0.0, -6.2), Vector3(7.0, 0.0, 6.2)]
		for idx in range(corners.size()):
			var cpos: Vector3 = corners[idx]
			var bowl := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.44
			cyl.bottom_radius = 0.30
			cyl.height = 0.42
			bowl.mesh = cyl
			var bmat := StandardMaterial3D.new()
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.albedo_color = Color("#1e1638")
			bowl.material_override = bmat
			bowl.position = cpos + Vector3(0.0, 0.21, 0.0)
			room_content_root.add_child(bowl)

			var fsp := Sprite3D.new()
			fsp.texture = flame_tex
			fsp.hframes = 4
			fsp.vframes = 1
			fsp.frame = idx % 4
			fsp.pixel_size = 1.45 / float(maxi(1, flame_tex.get_width() / 4))
			fsp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			fsp.shaded = false
			fsp.modulate = Color(flame_tint.r * 1.35, flame_tint.g * 1.35, flame_tint.b * 1.35, 0.94)
			fsp.position = cpos + Vector3(0.0, 0.82, 0.0)
			room_content_root.add_child(fsp)
			_animated_flames.append(fsp)


func _make_ground_ring(pos: Vector3, col: Color, inner_r: float, outer_r: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.position = pos + Vector3(0, 0.06, 0)
	ring.scale = Vector3(1.0, 0.10, 1.0)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = col
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	return ring


func _populate_savitris_boat_hub() -> void:
	# Uses painted hub_vaitarani_shore.jpg + animated 3D Savitri & Lohakara + clean ground Yantra rings!
	var sav_sc := AssetCache.get_scene("res://assets/models/npc_savitri.glb")
	if sav_sc:
		var sav := sav_sc.instantiate() as Node3D
		sav.position = Vector3(-4.2, 0.0, 1.8)
		sav.rotation.y = 1.25
		sav.scale = Vector3.ONE * 1.12
		_apply_npc_cel(sav, Color("#ffae52"), 1.9)
		sav.add_child(AssetCache.create_contact_shadow(1.5))
		room_content_root.add_child(sav)
		var sap := sav.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if sap and sap.has_animation("idle"):
			sap.play("idle")

	var lohakara_sc := AssetCache.get_scene("res://assets/models/npc_lohakara.glb")
	if lohakara_sc:
		var npc := lohakara_sc.instantiate() as Node3D
		npc.position = Vector3(4.2, 0.0, -3.2)
		npc.rotation.y = -0.35
		npc.scale = Vector3.ONE * 1.16
		_apply_npc_cel(npc, Color("#ff7a32"), 1.9)
		npc.add_child(AssetCache.create_contact_shadow(1.8))
		room_content_root.add_child(npc)
		var nap := npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if nap and nap.has_animation("idle"):
			nap.play("idle")

	var dummy := TrainingDummy.new()
	dummy.position = Vector3(4.8, 0.0, 1.2)
	room_content_root.add_child(dummy)


func _apply_npc_cel(node: Node, rim_col: Color, outline_px: float = 1.9) -> void:
	var c_sh: Shader = preload("res://shaders/demon_slayer_cel.gdshader")
	var o_sh: Shader = preload("res://shaders/sumi_ink_outline.gdshader")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var orig := mi.get_active_material(i)
			var cel := ShaderMaterial.new()
			cel.shader = c_sh
			cel.set_shader_parameter("brightness_lift", 1.22)
			cel.set_shader_parameter("saturation_boost", 1.20)
			cel.set_shader_parameter("self_lit_strength", 0.26)
			cel.set_shader_parameter("rim_color", rim_col)
			cel.set_shader_parameter("rim_strength", 0.72)
			if orig is StandardMaterial3D and orig.albedo_texture:
				cel.set_shader_parameter("albedo_tex", orig.albedo_texture)
			var out := ShaderMaterial.new()
			out.shader = o_sh
			out.set_shader_parameter("outline_color", Color("#080509"))
			out.set_shader_parameter("outline_width_px", outline_px)
			cel.next_pass = out
			mi.set_surface_override_material(i, cel)
	for ch in node.get_children():
		_apply_npc_cel(ch, rim_col, outline_px)

	var stations := [
		["savitri", Vector3(-3.8, 0, 1.8), "Speak with Savitri (Lantern & Assist)", Color("#f5b952"), -1],
		["altar", Vector3(-4.4, 0, -2.6), "Shattered Mani Altar (Smriti Upgrades)", Color("#5ce6ff"), 2],
		["forge", Vector3(3.6, 0, -2.8), "Lohakara's Forge (Weapons & Vritti Forms)", Color("#ff8a47"), -1],
		["sanjaya", Vector3(0.2, 0, 4.4), "Sanjaya's Brazier (Chronicle & Corrections)", Color("#ffd86b"), -1],
		["pier", Vector3(-2.0, 0, -6.4), "Descent Pier (Start 8-Chamber Act I Run)", Color("#3ee0a8"), 1],
	]
	for st in stations:
		var sid: String = str(st[0])
		_add_beacon(st[1], st[3], st[2], func(): hud.show_hub_station_modal(sid), int(st[4]))

	_add_beacon(Vector3(0.2, 0, -0.4), Color("#d4a548"), "Replay Prologue Scrolls (1-5)", func():
		hud.show_prologue_scroll(0)
	, -1)


func _add_beacon(pos: Vector3, col: Color, prompt: String, cb: Callable, orb_frame: int = 0, show_label: bool = true) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	room_content_root.add_child(holder)

	if orb_frame >= 0:
		holder.add_child(AssetCache.create_contact_shadow(1.05))
		var orbs_tex := AssetCache.get_tex("res://assets/vfx/painted_orbs_2x2.png")
		if orbs_tex:
			var sp := Sprite3D.new()
			sp.texture = orbs_tex
			sp.hframes = 2
			sp.vframes = 2
			sp.frame = orb_frame
			sp.pixel_size = 1.05 / float(maxi(1, orbs_tex.get_width() / 2))
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.shaded = false
			sp.position = Vector3(0, 1.05, 0)
			holder.add_child(sp)

	if show_label:
		var lbl := Label3D.new()
		lbl.text = prompt.split(" (")[0]
		lbl.position = Vector3(0, 2.05 if orb_frame >= 0 else 2.25, 0)
		lbl.font_size = 26
		lbl.outline_size = 7
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = col
		holder.add_child(lbl)

	interactables.append({"pos": pos, "prompt": prompt, "callback": cb, "node": holder})
	return holder


func _spawn_look_pedestal_for_room(room_idx: int) -> void:
	var clue := GameState.get_next_look_clue_for_room(room_idx)
	if clue.is_empty():
		return
	var pos := Vector3(-5.8, 0.0, 3.2) if room_idx != 4 else Vector3(-6.2, 0.0, 2.5)
	_add_beacon(pos, Color("#9fd4ff"), "LOOK [E]: " + str(clue.get("title", "")), func():
		hud.show_look_clue(clue)
	, 2, false)


func _spawn_room_encounter(room_idx: int) -> void:
	_active_enemies_count = 0
	_current_wave = 1
	_pending_wave2.clear()
	var pact_scale := 1.0 + float(GameState.karma_pact_level) * 0.20

	match room_idx:
		GameState.RoomType.CHAMBER_1_VAITARANI_GHAT:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE, "ne": GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE }
			_spawn_wave([
				{ "arch": "charnel_ghoul", "name": "Ash-Bound Ghoul", "pos": Vector3(-2.6, 0, -2.0), "hp": 85.0 * pact_scale, "pos_v": 65.0 },
				{ "arch": "charnel_ghoul", "name": "Charnel Ghoul", "pos": Vector3(2.8, 0, -2.5), "hp": 85.0 * pact_scale, "pos_v": 65.0 },
				{ "arch": "ashen_oracle", "name": "Ashen Oracle", "pos": Vector3(-5.0, 0, -4.5), "hp": 72.0 * pact_scale, "pos_v": 55.0 },
			])
			_pending_wave2 = [
				{ "arch": "charnel_ghoul", "name": "Frenzied Ghoul", "pos": Vector3(-4.2, 0, -1.8), "hp": 90.0 * pact_scale, "pos_v": 65.0, "trait": "rakshasa_frenzy" },
				{ "arch": "bloodmaw_brute", "name": "Kapala · Bloodmaw Ghat-Warden", "pos": Vector3(0.0, 0, -4.0), "hp": 165.0 * pact_scale, "pos_v": 120.0, "trait": "agni_aura" },
			]
		GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE, "ne": GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE }
			_spawn_wave([
				{ "arch": "ashen_oracle", "name": "Ashen Oracle", "pos": Vector3(-4.2, 0, -4.0), "hp": 80.0 * pact_scale, "pos_v": 60.0 },
				{ "arch": "ironmaw_gladiator", "name": "Ironmaw Gladiator", "pos": Vector3(0.5, 0, -3.5), "hp": 118.0 * pact_scale, "pos_v": 90.0 },
				{ "arch": "charnel_ghoul", "name": "Charnel Ghoul", "pos": Vector3(3.8, 0, -1.5), "hp": 90.0 * pact_scale, "pos_v": 65.0 },
			])
			_pending_wave2 = [
				{ "arch": "semi_boss_bloodforge", "name": "Raktabija · Horned Bloodforge Warlord", "pos": Vector3(-0.5, 0, -3.8), "hp": 220.0 * pact_scale, "pos_v": 145.0, "trait": "vajra_shield" },
				{ "arch": "ashen_oracle", "name": "Pyre Oracle", "pos": Vector3(-4.8, 0, -3.2), "hp": 88.0 * pact_scale, "pos_v": 60.0, "trait": "agni_aura" },
			]
		GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA, "ne": GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA }
			_spawn_wave([
				{ "arch": "ironmaw_gladiator", "name": "Shielded Gladiator", "pos": Vector3(-2.5, 0, -3.0), "hp": 125.0 * pact_scale, "pos_v": 95.0, "trait": "vajra_shield" },
				{ "arch": "charnel_ghoul", "name": "Ash-Bound Ghoul", "pos": Vector3(2.8, 0, -2.5), "hp": 95.0 * pact_scale, "pos_v": 70.0 },
				{ "arch": "ashen_oracle", "name": "Ashen Oracle", "pos": Vector3(-4.8, 0, -4.8), "hp": 85.0 * pact_scale, "pos_v": 60.0 },
			])
			_pending_wave2 = [
				{ "arch": "bloodmaw_brute", "name": "Agnimukha · Pyre Colossus", "pos": Vector3(0.0, 0, -3.8), "hp": 210.0 * pact_scale, "pos_v": 135.0, "trait": "agni_aura" },
				{ "arch": "ironmaw_gladiator", "name": "Ironmaw Bastion", "pos": Vector3(-3.6, 0, -2.2), "hp": 130.0 * pact_scale, "pos_v": 95.0, "trait": "vajra_shield" },
			]
		GameState.RoomType.CHAMBER_4_DUNDUBHI_MANDAPA:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_5_SHATTERED_CAUSEWAY, "ne": GameState.RoomType.CHAMBER_5_SHATTERED_CAUSEWAY }
			_spawn_boss("dundubhi")
		GameState.RoomType.CHAMBER_5_SHATTERED_CAUSEWAY:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_6_SOUL_FIRE_COLONNADE, "ne": GameState.RoomType.CHAMBER_6_SOUL_FIRE_COLONNADE }
			_spawn_wave([
				{ "arch": "preta_bowman", "name": "Skullclad Preta-Bowman", "pos": Vector3(-4.8, 0, -3.5), "hp": 92.0 * pact_scale, "pos_v": 65.0 },
				{ "arch": "preta_bowman", "name": "Preta Marksman", "pos": Vector3(3.6, 0, -4.6), "hp": 92.0 * pact_scale, "pos_v": 65.0 },
				{ "arch": "bleeding_guardian", "name": "Bleeding Guardian", "pos": Vector3(0.0, 0, -2.5), "hp": 145.0 * pact_scale, "pos_v": 105.0 },
			])
			_pending_wave2 = [
				{ "arch": "ash_cyclone_warden", "name": "Bhasma-Vayu · Ash Cyclone Warden", "pos": Vector3(-0.6, 0, -3.6), "hp": 230.0 * pact_scale, "pos_v": 140.0, "trait": "agni_aura" },
				{ "arch": "ironmaw_gladiator", "name": "Ironmaw Votary", "pos": Vector3(3.4, 0, -1.8), "hp": 135.0 * pact_scale, "pos_v": 95.0, "trait": "vajra_shield" },
			]
		GameState.RoomType.CHAMBER_6_SOUL_FIRE_COLONNADE:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_7_ASURA_FORGE_CISTERNS, "ne": GameState.RoomType.CHAMBER_7_ASURA_FORGE_CISTERNS }
			_spawn_wave([
				{ "arch": "surpanakha", "name": "Surpanakha (Shard IV Weaver)", "pos": Vector3(-0.8, 0, -4.2), "hp": 225.0 * pact_scale, "pos_v": 150.0 },
				{ "arch": "preta_bowman", "name": "Preta Bowman", "pos": Vector3(4.2, 0, -3.4), "hp": 96.0 * pact_scale, "pos_v": 70.0 },
				{ "arch": "charnel_ghoul", "name": "Frenzied Ghoul", "pos": Vector3(-4.0, 0, -1.6), "hp": 96.0 * pact_scale, "pos_v": 70.0, "trait": "rakshasa_frenzy" },
			])
			_pending_wave2 = [
				{ "arch": "eternal_wheel_warden", "name": "Kala-Chakra · Eternal Wheel Warden", "pos": Vector3(0.0, 0, -4.0), "hp": 245.0 * pact_scale, "pos_v": 155.0, "trait": "vajra_shield" },
				{ "arch": "ash_cyclone_warden", "name": "Cyclone Disciple", "pos": Vector3(-3.8, 0, -2.8), "hp": 165.0 * pact_scale, "pos_v": 110.0 },
			]
		GameState.RoomType.CHAMBER_7_ASURA_FORGE_CISTERNS:
			_room_choices = { "nw": GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM, "ne": GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM }
			_spawn_wave([
				{ "arch": "ash_cyclone_warden", "name": "Ash Cyclone Warden", "pos": Vector3(-2.6, 0, -3.2), "hp": 175.0 * pact_scale, "pos_v": 115.0 },
				{ "arch": "eternal_wheel_warden", "name": "Chakra Warden", "pos": Vector3(3.2, 0, -3.4), "hp": 180.0 * pact_scale, "pos_v": 120.0 },
				{ "arch": "preta_bowman", "name": "Forge Bowman", "pos": Vector3(-4.8, 0, -4.8), "hp": 100.0 * pact_scale, "pos_v": 72.0 },
			])
			_pending_wave2 = [
				{ "arch": "molten_titan_warden", "name": "Jatharagni · Emberforged Titan", "pos": Vector3(-0.2, 0, -3.8), "hp": 280.0 * pact_scale, "pos_v": 170.0, "trait": "agni_aura" },
				{ "arch": "warbringer", "name": "Horned Warbringer", "pos": Vector3(3.6, 0, -1.8), "hp": 165.0 * pact_scale, "pos_v": 115.0, "trait": "rakshasa_frenzy" },
			]
		GameState.RoomType.CHAMBER_8_VRIKODARA_SANCTUM:
			_spawn_boss("vrikodara")


func _spawn_wave(entries: Array) -> void:
	for item in entries:
		var pos: Vector3 = item["pos"]
		VfxBurstFactory.spawn_ring_burst(room_content_root, pos, Color("#ff3b4e"), 2.1, 0.32)
		_spawn_enemy(str(item["arch"]), str(item["name"]), pos, float(item["hp"]), float(item["pos_v"]), str(item.get("trait", "")))


func _spawn_enemy(arch: String, enemy_name: String, pos: Vector3, hp_val: float, pos_val: float, trait_val: String = "") -> void:
	var e := EnemyActor.new()
	e.archetype = arch
	e.display_name = enemy_name
	e.trait_id = trait_val
	e.max_hp = hp_val
	e.max_posture = pos_val
	e.director = aggression_director
	e.position = pos
	e.defeated.connect(_on_enemy_defeated)
	room_content_root.add_child(e)
	_active_enemies_count += 1


func _spawn_boss(boss_id: String) -> void:
	var b := SovereignBossActor.new()
	b.boss_id = boss_id
	b.position = Vector3(-2.6, 0.0, -2.6)
	b.boss_stats_changed.connect(func(n, h, mh, p, mp): hud.set_boss_hud(true, n, h, mh, p, mp))
	b.boss_callout.connect(func(txt, col): hud.show_callout(txt, col, 2.2))
	b.boss_phase_changed.connect(_on_boss_phase_changed)
	b.boss_defeated.connect(_on_boss_defeated)
	room_content_root.add_child(b)
	_active_enemies_count = 1


func _on_boss_phase_changed(boss_id: String, new_phase: int) -> void:
	if boss_id == "vrikodara" and new_phase >= 2:
		var spec: Dictionary = GameState.CHAMBER_SPECS.get(8, {})
		var ec_path := str(spec.get("phase2_bg", ""))
		if not ec_path.is_empty():
			_set_chamber_backdrop(ec_path, Vector2(0.0, -0.35))
			hud.set_eclipse_screen_fx(true)
			VfxBurstFactory.spawn_ring_burst(room_content_root, Vector3.ZERO, Color("#ff2a48"), 9.5, 0.55)


func _on_enemy_defeated(_e: EnemyActor) -> void:
	_active_enemies_count = maxi(0, _active_enemies_count - 1)
	GameState.smriti_ash += 14
	GameState.emit_signal("state_changed")
	if _active_enemies_count == 0 and not _room_cleared:
		if _current_wave == 1 and not _pending_wave2.is_empty():
			_current_wave = 2
			hud.show_callout("WAVE II REINFORCEMENTS SUMMONED!", Color("#ff6842"), 1.6)
			var w2 := _pending_wave2.duplicate()
			_pending_wave2.clear()
			var tw := create_tween()
			tw.tween_interval(0.55)
			tw.tween_callback(func(): _spawn_wave(w2))
		else:
			_on_chamber_cleared()


func _on_boss_defeated(boss_id: String) -> void:
	_active_enemies_count = 0
	hud.set_boss_hud(false)
	GameState.smriti_ash += 75
	GameState.refill_flasks_after_boss()
	if boss_id == "dundubhi":
		GameState.dundubhi_defeated = true
		_on_chamber_cleared()
		hud.show_callout("DUNDUBHI SHATTERED · CLAIM BOON & ADVANCE TO ACT II THRESHOLD", Color("#ffd86b"), 3.0)
	elif boss_id == "vrikodara":
		GameState.vrikodara_defeated = true
		_room_cleared = true
		hud.show_shard1_and_ferry1()


func _on_chamber_cleared() -> void:
	_room_cleared = true
	VfxBurstFactory.spawn_ring_burst(room_content_root, rudra.global_position, Color("#ffd86b"), 6.5, 0.45)

	# Chamber II Locked Gate -> Unlocked Teal Portal visual transformation!
	if GameState.current_room == GameState.RoomType.CHAMBER_2_RAKTABIJA_GATE:
		var spec: Dictionary = GameState.CHAMBER_SPECS.get(2, {})
		var un_bg := str(spec.get("unlocked_bg", ""))
		if not un_bg.is_empty():
			_set_chamber_backdrop(un_bg, Vector2(0.0, -0.35))

	if GameState.current_room in [GameState.RoomType.CHAMBER_3_KURUKSHETRA_PYRE, GameState.RoomType.CHAMBER_7_ASURA_FORGE_CISTERNS]:
		hud.show_callout("CHAMBER CLEAR · CLAIM ASTRA FORGE MUTATION", Color("#ff8a47"), 2.4)
		_boon_orb_node = _add_beacon(Vector3(0.0, 0.0, 0.0), Color("#ff8a47"), "Claim Astra Forge Mutation", func():
			var fpicks := GameState.roll_two_forges()
			if not fpicks.is_empty():
				hud.show_astra_forge_picker(fpicks)
			else:
				_unlock_exit_gates()
		, 0)
	else:
		hud.show_callout("CHAMBER CLEAR · CLAIM DEVA ANUGRAHA", Color("#ffd86b"), 2.4)
		_boon_orb_node = _add_beacon(Vector3(0.0, 0.0, 0.0), Color("#ffd86b"), "Claim Deva Boon Orb", func():
			var picks := GameState.roll_three_boons()
			if not picks.is_empty():
				hud.show_boon_picker(picks)
			else:
				_unlock_exit_gates()
		, 0)


func _on_boon_chosen(boon_spec: Dictionary) -> void:
	if is_instance_valid(_boon_orb_node):
		interactables = interactables.filter(func(i): return i["node"] != _boon_orb_node)
		_boon_orb_node.queue_free()
	hud.show_callout("BLESSING RECEIVED: " + str(boon_spec.get("name", "")).to_upper(), Color("#ffd86b"), 2.2)
	_unlock_exit_gates()


func _on_forge_chosen(forge_spec: Dictionary) -> void:
	if is_instance_valid(_boon_orb_node):
		interactables = interactables.filter(func(i): return i["node"] != _boon_orb_node)
		_boon_orb_node.queue_free()
	hud.show_callout("ASTRA FORGED: " + str(forge_spec.get("name", "")).to_upper(), Color("#ff8a47"), 2.2)
	_unlock_exit_gates()


func _unlock_exit_gates() -> void:
	_gates_unlocked = true
	for ch in _gate_chain_nodes:
		if is_instance_valid(ch):
			if ch.has_meta("is_reward_orb"):
				ch.visible = true
			else:
				VfxBurstFactory.spawn_element_sparks(room_content_root, ch.global_position, Color("#ffd86b"), 12)
				ch.queue_free()

	var nw_target := int(_room_choices["nw"])
	var ne_target := int(_room_choices["ne"])
	var nw_spec: Dictionary = GameState.CHAMBER_SPECS.get(nw_target, {})
	var ne_spec: Dictionary = GameState.CHAMBER_SPECS.get(ne_target, {})

	if _gate_preview_labels.size() >= 2:
		if nw_target in [4, 8]:
			_gate_preview_labels[0].text = "PATH OF THE SOVEREIGN\n" + str(nw_spec.get("title", "BOSS")).split(" · ")[0]
			_gate_preview_labels[0].modulate = Color("#ff7066")
			_gate_preview_labels[1].text = "PATH OF THE SHRINE (+30% HP)\n" + str(ne_spec.get("title", "BOSS")).split(" · ")[0]
			_gate_preview_labels[1].modulate = Color("#3ee0a8")
		else:
			_gate_preview_labels[0].text = "PATH OF DEVA BOONS\n-> " + str(nw_spec.get("title", "NEXT")).split(" · ")[0]
			_gate_preview_labels[0].modulate = Color("#ffd86b")
			_gate_preview_labels[1].text = "PATH OF AMRITA (+30% HP)\n-> " + str(ne_spec.get("title", "NEXT")).split(" · ")[0]
			_gate_preview_labels[1].modulate = Color("#3ee0a8")
		_gate_preview_labels[0].visible = true
		_gate_preview_labels[1].visible = true


func _update_nearest_interact_prompt() -> void:
	if rudra == null or interactables.is_empty():
		hud.set_interact_prompt("")
		return
	var best_prompt := ""
	var best_d := 2.6
	for item in interactables:
		if not is_instance_valid(item["node"]):
			continue
		var ipos: Vector3 = item["pos"]
		var d: float = rudra.global_position.distance_to(ipos)
		if d < best_d:
			best_d = d
			best_prompt = str(item["prompt"])
	hud.set_interact_prompt(best_prompt)


func _handle_interact(p_pos: Vector3) -> void:
	var best_item: Dictionary = {}
	var best_d := 2.8
	for item in interactables:
		if not is_instance_valid(item["node"]):
			continue
		var ipos: Vector3 = item["pos"]
		var d: float = p_pos.distance_to(ipos)
		if d < best_d:
			best_d = d
			best_item = item
	if not best_item.is_empty():
		best_item["callback"].call()
