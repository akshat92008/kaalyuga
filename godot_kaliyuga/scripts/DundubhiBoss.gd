extends CharacterBody3D
class_name SovereignBossActor

## Act I Bosses:
## - "dundubhi" (Room 4 War-Drum Mandapa): Horn-Rush into DestructiblePillars -> 45% Posture Break + Stun
## - "vrikodara" (Room 5 Furnace Sanctum): Blood-Brother Vacuum Pull + Molten Slam + Violet Restraint Dome

signal boss_stats_changed(boss_name: String, hp: float, max_hp: float, posture: float, max_posture: float)
signal boss_callout(text: String, color: Color)
signal boss_phase_changed(boss_id: String, new_phase: int)
signal boss_defeated(boss_id: String)

@export var boss_id: String = "dundubhi" # "dundubhi" | "vrikodara"

var display_name: String = "DUNDUBHI · BRONZE WAR-DRUM"
var hp: float = 480.0
var max_hp: float = 480.0
var posture: float = 320.0
var max_posture: float = 320.0
var phase: int = 1
var is_dead: bool = false

enum BossState { APPROACH, WINDUP, CHARGING, RECOVER, STAGGERED }
var bstate: BossState = BossState.APPROACH
var state_timer: float = 0.0
var action_cooldown: float = 1.6
var current_move: String = "swipe" # swipe (parryable), charge (unblockable), slam (unblockable), wrath_dome (restraint)
var charge_dir: Vector3 = Vector3.FORWARD

var player_ref: Node3D
var visual_root: Node3D
var anim_player: AnimationPlayer
var telegraph_mesh: MeshInstance3D
var _telegraph_charge_sp: Sprite3D
var _telegraph_slam_sp: Sprite3D
var sfx_drum: AudioStreamPlayer
var sfx_roar: AudioStreamPlayer
var voice_player: AudioStreamPlayer
var _mace_mount: Dictionary = {}
var cel_shader: Shader = preload("res://shaders/demon_slayer_cel.gdshader")
var outline_shader: Shader = preload("res://shaders/sumi_ink_outline.gdshader")
var _cel_mats: Array[ShaderMaterial] = []
var _hit_flash_timer: float = 0.0
var _taal_beats_left: int = 0
var _taal_beat_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	if boss_id == "vrikodara":
		display_name = "VRIKODARA · BLOOD-BROTHER OF THE MAW"
		max_hp = 620.0
		max_posture = 420.0
	else:
		display_name = "DUNDUBHI · BRONZE WAR-DRUM"
		max_hp = 480.0
		max_posture = 320.0
	hp = max_hp
	posture = max_posture

	_setup_collider()
	_setup_visuals()
	_setup_telegraph()

	sfx_drum = AudioStreamPlayer.new()
	sfx_drum.bus = "SFX"
	if ResourceLoader.exists("res://assets/sfx/drum.wav"):
		sfx_drum.stream = load("res://assets/sfx/drum.wav")
	sfx_drum.volume_db = -5.0
	add_child(sfx_drum)

	sfx_roar = AudioStreamPlayer.new()
	sfx_roar.bus = "SFX"
	if ResourceLoader.exists("res://assets/sfx/boss_roar_deep.wav"):
		sfx_roar.stream = load("res://assets/sfx/boss_roar_deep.wav")
	sfx_roar.volume_db = -4.0
	add_child(sfx_roar)

	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voice"
	voice_player.volume_db = -2.0
	add_child(voice_player)
	_play_boss_voice("intro")
	emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)


func _setup_collider() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.95
	cap.height = 2.9
	col.shape = cap
	col.position = Vector3(0, 1.45, 0)
	add_child(col)


func _setup_visuals() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)
	add_child(AssetCache.create_contact_shadow(2.75))
	var path := "res://assets/models/boss_vrikodara.glb" if boss_id == "vrikodara" else "res://assets/models/boss_dundubhi.glb"
	var scene := AssetCache.get_scene(path)
	if scene:
		var inst := scene.instantiate() as Node3D
		var target_scale := 1.48 if boss_id == "dundubhi" else 1.45
		inst.scale = Vector3.ONE * target_scale
		visual_root.add_child(inst)
		_apply_cel(inst)
		anim_player = _find_anim(inst)
		_play("idle")
		if boss_id == "vrikodara":
			_mount_boss_weapon(inst, "res://assets/models/mace_embermaw.glb", Vector3.ONE * 2.05, Vector3(85.0, 0.0, 10.0))
		else:
			_mount_boss_weapon(inst, "res://assets/models/minotaur_axe_weapon.glb", Vector3.ONE * 1.95, Vector3(85.0, 0.0, 90.0))


func _mount_boss_weapon(inst: Node3D, wpath: String, wscale: Vector3, euler_deg: Vector3) -> void:
	var skel := _find_skel(inst)
	if skel == null:
		return
	var bone_idx := -1
	for cand in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]:
		bone_idx = skel.find_bone(cand)
		if bone_idx >= 0:
			break
	if bone_idx < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = skel.get_bone_name(bone_idx)
	skel.add_child(attach)
	var w_sc := load(wpath) as PackedScene
	if w_sc:
		var w_inst := w_sc.instantiate() as Node3D
		w_inst.top_level = true
		_apply_cel(w_inst)
		add_child(w_inst)
		_mace_mount = {"attach": attach, "node": w_inst, "scale": wscale, "euler": euler_deg}


func _find_skel(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skel(c)
		if f:
			return f
	return null


func _play_boss_voice(cue: String) -> void:
	if voice_player == null:
		return
	var vpath := "res://assets/voice/%s_%s.mp3" % [boss_id, cue]
	if ResourceLoader.exists(vpath):
		voice_player.stream = load(vpath)
		voice_player.play()


func _setup_telegraph() -> void:
	telegraph_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.2
	torus.outer_radius = 2.6
	telegraph_mesh.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ff3b4e")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_mesh.material_override = mat
	telegraph_mesh.position = Vector3(0, 0.14, 0)
	telegraph_mesh.visible = false
	add_child(telegraph_mesh)

	var ctex := AssetCache.get_tex("res://assets/vfx/telegraph_charge.png")
	if ctex:
		_telegraph_charge_sp = Sprite3D.new()
		_telegraph_charge_sp.texture = ctex
		_telegraph_charge_sp.pixel_size = 7.8 / float(maxi(1, ctex.get_height()))
		_telegraph_charge_sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_telegraph_charge_sp.shaded = false
		_telegraph_charge_sp.modulate = Color(1.0, 0.35, 0.32, 0.78)
		_telegraph_charge_sp.position = Vector3(0, 0.08, 0)
		_telegraph_charge_sp.visible = false
		add_child(_telegraph_charge_sp)

	var stex := AssetCache.get_tex("res://assets/vfx/telegraph_slam.png")
	if stex:
		_telegraph_slam_sp = Sprite3D.new()
		_telegraph_slam_sp.texture = stex
		_telegraph_slam_sp.pixel_size = 9.4 / float(maxi(1, stex.get_width()))
		_telegraph_slam_sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_telegraph_slam_sp.shaded = false
		_telegraph_slam_sp.modulate = Color(1.0, 0.42, 0.25, 0.78)
		_telegraph_slam_sp.position = Vector3(0, 0.08, 0)
		_telegraph_slam_sp.visible = false
		add_child(_telegraph_slam_sp)


func _hide_telegraphs() -> void:
	if telegraph_mesh:
		telegraph_mesh.visible = false
	if _telegraph_charge_sp:
		_telegraph_charge_sp.visible = false
	if _telegraph_slam_sp:
		_telegraph_slam_sp.visible = false


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	if _taal_beats_left > 0:
		_taal_beat_timer -= delta
		if _taal_beat_timer <= 0.0:
			_taal_beats_left -= 1
			_taal_beat_timer = 0.42
			_fire_taal_shockwave_beat()
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		var f_val := clampf(_hit_flash_timer / 0.09, 0.0, 1.0)
		for m in _cel_mats:
			if is_instance_valid(m):
				m.set_shader_parameter("hit_flash", f_val)

	if is_dead:
		return
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = get_tree().get_first_node_in_group("player") as Node3D
		if player_ref == null:
			return

	var to_p := player_ref.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD

	match bstate:
		BossState.STAGGERED, BossState.RECOVER:
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
			if state_timer <= 0.0:
				bstate = BossState.APPROACH
				action_cooldown = 1.15
		BossState.WINDUP:
			state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 26.0 * delta)
			if current_move != "charge":
				_face_dir(dir)
			var pulse := 1.0 + sin(state_timer * 20.0) * 0.12
			telegraph_mesh.scale = Vector3(pulse, 0.15, pulse)
			if _telegraph_slam_sp and _telegraph_slam_sp.visible:
				_telegraph_slam_sp.scale = Vector3.ONE * (0.95 + sin(state_timer * 18.0) * 0.08)
			if _telegraph_charge_sp and _telegraph_charge_sp.visible:
				_telegraph_charge_sp.modulate.a = 0.65 + sin(state_timer * 22.0) * 0.25
			if state_timer <= 0.0:
				_unleash_move(dist)
		BossState.CHARGING:
			state_timer -= delta
			velocity.x = charge_dir.x * 16.0
			velocity.z = charge_dir.z * 16.0
			move_and_slide()
			_check_pillar_collision()
			if dist < 2.2 and player_ref.has_method("receive_enemy_attack"):
				player_ref.receive_enemy_attack(self, 28.0, "unblockable")
				_enter_recover(0.95)
			elif state_timer <= 0.0:
				_enter_recover(0.85)
			return
		BossState.APPROACH:
			action_cooldown = maxf(0.0, action_cooldown - delta)
			_face_dir(dir)
			var spd := 3.6 if phase == 1 else 4.5
			if dist > 3.2:
				velocity.x = dir.x * spd
				velocity.z = dir.z * spd
				_play("run", 1.05)
			else:
				velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
				_play("idle")

			if action_cooldown <= 0.0:
				_pick_next_move(dist, dir)

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	move_and_slide()

	if not _mace_mount.is_empty():
		var attach: BoneAttachment3D = _mace_mount.get("attach")
		var mace: Node3D = _mace_mount.get("node")
		var m_scale: Vector3 = _mace_mount.get("scale", Vector3.ONE)
		var ed: Vector3 = _mace_mount.get("euler", Vector3(85.0, 0.0, 10.0))
		if is_instance_valid(attach) and is_instance_valid(mace):
			var hb := attach.global_transform.basis.orthonormalized()
			mace.global_position = attach.global_position + hb.y * 0.12
			var b := hb * Basis.from_euler(Vector3(deg_to_rad(ed.x), deg_to_rad(ed.y), deg_to_rad(ed.z)))
			mace.global_basis = b.scaled(m_scale)


func _pick_next_move(dist: float, dir: Vector3) -> void:
	bstate = BossState.WINDUP
	_hide_telegraphs()
	var mat := telegraph_mesh.material_override as StandardMaterial3D

	if boss_id == "dundubhi":
		if dist > 4.6 or randf() < 0.42:
			current_move = "charge"
			charge_dir = dir
			state_timer = 0.85
			mat.albedo_color = Color("#ff3b4e")
			if _telegraph_charge_sp:
				_telegraph_charge_sp.visible = true
				_telegraph_charge_sp.rotation_degrees = Vector3(-90.0, rad_to_deg(atan2(charge_dir.x, charge_dir.z)), 0.0)
				_telegraph_charge_sp.position = charge_dir * 4.2 + Vector3(0, 0.08, 0)
			else:
				telegraph_mesh.visible = true
			_play("roar", 1.1)
			emit_signal("boss_callout", "DUNDUBHI LOWERS HORNS — BAIT INTO A PILLAR!", Color("#ff6b78"))
		elif phase >= 2 and randf() < 0.45:
			current_move = "taal_wave"
			state_timer = 0.72
			mat.albedo_color = Color("#ffd86b")
			if _telegraph_slam_sp:
				_telegraph_slam_sp.visible = true
			else:
				telegraph_mesh.visible = true
			_play("slam", 0.92)
			emit_signal("boss_callout", "TAAL OF CALAMITY — PARRY THE 4 DRUM BEATS!", Color("#f4a936"))
		elif phase >= 2 and randf() < 0.40:
			current_move = "slam"
			state_timer = 0.80
			mat.albedo_color = Color("#ff3b4e")
			if _telegraph_slam_sp:
				_telegraph_slam_sp.visible = true
			else:
				telegraph_mesh.visible = true
			_play("slam", 0.9)
		else:
			current_move = "swipe"
			state_timer = 0.66 if phase < 3 else 0.56
			mat.albedo_color = Color("#ffd86b")
			telegraph_mesh.visible = true
			_play("swipe", 0.95 if phase < 3 else 1.15)
	else:
		# Vrikodara
		if phase == 2 and randf() < 0.45:
			current_move = "wrath_dome"
			state_timer = 1.05
			mat.albedo_color = Color("#c875ff")
			telegraph_mesh.visible = true
			_play("roar", 1.0)
			emit_signal("boss_callout", "FURNACE WRATH DOME — HOLD PARRY [SHIFT] FOR NARAYANASTRA RESTRAINT!", Color("#df9eff"))
		elif randf() < 0.50:
			current_move = "slam"
			state_timer = 0.80
			mat.albedo_color = Color("#ff3b4e")
			if _telegraph_slam_sp:
				_telegraph_slam_sp.visible = true
			else:
				telegraph_mesh.visible = true
			_play("heavy", 0.95)
		else:
			current_move = "swipe"
			state_timer = 0.65
			mat.albedo_color = Color("#ffd86b")
			telegraph_mesh.visible = true
			_play("attack", 0.95)


func _unleash_move(dist_to_player: float) -> void:
	_hide_telegraphs()
	if current_move == "charge":
		bstate = BossState.CHARGING
		state_timer = 0.72
		_play("run", 1.7)
		if sfx_drum:
			sfx_drum.play()
		if boss_id == "dundubhi":
			_play_boss_voice("charge")
		return

	if current_move == "taal_wave":
		_taal_beats_left = 4
		_taal_beat_timer = 0.05
		_enter_recover(1.85)
		return
	elif current_move == "slam":
		VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ff3b36"), 5.4, 0.36)
		VfxBurstFactory.spawn_ground_elemental_scar(get_parent(), global_position, "agni")
		if sfx_drum:
			sfx_drum.play()
		if dist_to_player <= 5.0 and player_ref.has_method("receive_enemy_attack"):
			VfxBurstFactory.spawn_sakuga_hit_clash(get_parent(), player_ref.global_position, (player_ref.global_position - global_position).normalized(), Color("#ff3b36"), true)
			player_ref.receive_enemy_attack(self, 26.0, "unblockable")
	elif current_move == "wrath_dome":
		VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#c875ff"), 6.6, 0.42)
		VfxBurstFactory.spawn_ground_elemental_scar(get_parent(), global_position, "vajra")
		if dist_to_player <= 6.2 and player_ref.has_method("receive_enemy_attack"):
			VfxBurstFactory.spawn_sakuga_hit_clash(get_parent(), player_ref.global_position, (player_ref.global_position - global_position).normalized(), Color("#c875ff"), true)
			player_ref.receive_enemy_attack(self, 30.0, "restraint")
	else:
		# Parryable cleave
		if dist_to_player <= 3.9 and player_ref.has_method("receive_enemy_attack"):
			VfxBurstFactory.spawn_sakuga_hit_clash(get_parent(), player_ref.global_position, (player_ref.global_position - global_position).normalized(), Color("#ffd86b"), false)
			player_ref.receive_enemy_attack(self, 20.0, "parryable")

	_enter_recover(1.0)


func _check_pillar_collision() -> void:
	for p in get_tree().get_nodes_in_group("destructible_pillars"):
		if p is DestructiblePillar and p.is_intact:
			if p.global_position.distance_to(global_position) <= 2.35:
				p.shatter()
				posture = maxf(0.0, posture - max_posture * 0.45)
				bstate = BossState.STAGGERED
				state_timer = 2.6
				_play("stagger", 0.85)
				emit_signal("boss_callout", "PILLAR SHATTERED — DUNDUBHI STUNNED!", Color("#ffd86b"))
				emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)
				return


func _enter_recover(dur: float) -> void:
	bstate = BossState.RECOVER
	state_timer = dur
	_play("idle")


func is_in_dangerous_strike() -> bool:
	return bstate == BossState.WINDUP and state_timer < 0.25


func on_parried(is_perfect: bool) -> void:
	if bstate == BossState.WINDUP or current_move in ["swipe", "taal_wave"]:
		_hide_telegraphs()
		if current_move == "taal_wave" and is_perfect:
			# Acoustic Posture reflection on Dundubhi's Taal shockwave
			posture = maxf(0.0, posture - max_posture * 0.22)
			emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)
			VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.4, 0), Color("#ffd86b"), 14)
			return
		posture = maxf(0.0, posture - (max_posture * 0.25 if is_perfect else 25.0))
		bstate = BossState.STAGGERED
		state_timer = 1.65 if is_perfect else 0.8
		_play("stagger", 0.9)
		emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)


func _fire_taal_shockwave_beat() -> void:
	if not is_inside_tree() or is_dead or get_parent() == null:
		return
	if sfx_drum:
		sfx_drum.pitch_scale = randf_range(0.95, 1.12)
		sfx_drum.play()
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#f4a936"), 6.4, 0.32)
	if player_ref and is_instance_valid(player_ref) and player_ref.global_position.distance_to(global_position) <= 6.2 and player_ref.has_method("receive_enemy_attack"):
		player_ref.receive_enemy_attack(self, 15.0, "parryable")


func apply_restraint_stun(duration: float) -> void:
	_hide_telegraphs()
	bstate = BossState.STAGGERED
	state_timer = duration
	posture = maxf(0.0, posture - max_posture * 0.35)
	_play("stagger", 0.85)
	emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)


func receive_player_hit(dmg: float, posture_dmg: float, _knockback: Vector3, _element_id: String, is_crit: bool) -> bool:
	if is_dead:
		return false
	_hit_flash_timer = 0.09
	var mult := 1.45 if bstate == BossState.STAGGERED else 1.0
	var final_dmg := dmg * mult
	hp = maxf(0.0, hp - final_dmg)
	GameState.run_damage_dealt += final_dmg
	posture = maxf(0.0, posture - posture_dmg)
	GameState.emit_damage_number(global_position + Vector3(0, 2.5, 0), str(int(round(final_dmg))) + (" CRIT!" if is_crit else ""), Color("#ffd86b") if is_crit else Color("#fff4dc"), is_crit)

	if phase == 1 and hp <= max_hp * 0.65 and hp > 0.0:
		phase = 2
		_play("roar", 1.1)
		if sfx_roar:
			sfx_roar.play()
		if sfx_drum:
			sfx_drum.play()
		if boss_id == "vrikodara":
			_play_boss_voice("phase2")
		VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ff6b42"), 5.5, 0.38)
		emit_signal("boss_phase_changed", boss_id, phase)
		emit_signal("boss_callout", display_name + (" · TAAL OF CALAMITY (PHASE II)!" if boss_id == "dundubhi" else " · BLOOD ECLIPSE PHASE II!"), Color("#ff985c"))
	elif phase == 2 and boss_id == "dundubhi" and hp <= max_hp * 0.25 and hp > 0.0:
		phase = 3
		action_cooldown = 0.45
		_play("roar", 1.25)
		if sfx_roar:
			sfx_roar.play()
		for cm in _cel_mats:
			if is_instance_valid(cm):
				cm.set_shader_parameter("rim_color", Color("#ff4c2e"))
				cm.set_shader_parameter("under_glow_color", Color("#c084fc"))
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.5, 0), Color("#ff4c2e"), 24)
		emit_signal("boss_phase_changed", boss_id, phase)
		emit_signal("boss_callout", "DUNDUBHI · THE CRACKED DRUM (PHASE III)!", Color("#ff4c6a"))

	if posture <= 0.0 and hp > 0.0:
		posture = max_posture
		bstate = BossState.STAGGERED
		state_timer = 2.4
		_play("stagger", 0.9)
		_play_boss_voice("stagger")
		emit_signal("boss_callout", "POSTURE BROKEN — EXECUTE!", Color("#ffd86b"))

	emit_signal("boss_stats_changed", display_name, hp, max_hp, posture, max_posture)
	if hp <= 0.0:
		_die()
		return true
	return false


func _die() -> void:
	is_dead = true
	_hide_telegraphs()
	_play("death", 1.0)
	_play_boss_voice("death")
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ffd86b"), 7.0, 0.5)
	emit_signal("boss_defeated", boss_id)
	var tw := create_tween()
	tw.tween_interval(0.95)
	tw.tween_callback(queue_free)


func _face_dir(d: Vector3) -> void:
	if visual_root and d.length_squared() > 0.001:
		visual_root.rotation.y = atan2(d.x, d.z)


func _play(clip: String, speed: float = 1.0) -> void:
	if anim_player and anim_player.has_animation(clip):
		if anim_player.current_animation != clip:
			anim_player.play(clip, 0.08, speed)
	elif clip == "stagger" and anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle", 0.08, 0.5)


func _apply_cel(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var orig := mi.get_active_material(i)
			var cel := ShaderMaterial.new()
			cel.shader = cel_shader
			cel.set_shader_parameter("tint_color", Color(1.0, 0.98, 0.95))
			cel.set_shader_parameter("anti_chalk", 1.0)
			cel.set_shader_parameter("saturation_boost", 1.24)
			cel.set_shader_parameter("brightness_lift", 1.15)
			cel.set_shader_parameter("self_lit_strength", 0.22)
			cel.set_shader_parameter("shadow_tint", Color("#160d24"))
			cel.set_shader_parameter("rim_color", Color(1.0, 0.49, 0.20, 1.0))
			cel.set_shader_parameter("rim_power", 3.1)
			cel.set_shader_parameter("rim_strength", 0.78)
			cel.set_shader_parameter("under_glow_color", Color(1.0, 0.36, 0.14, 1.0))
			cel.set_shader_parameter("under_glow_strength", 0.28)
			if orig is StandardMaterial3D and orig.albedo_texture:
				cel.set_shader_parameter("albedo_tex", orig.albedo_texture)
			var out := ShaderMaterial.new()
			out.shader = outline_shader
			out.set_shader_parameter("outline_color", Color("#080509"))
			out.set_shader_parameter("outline_width_px", 2.0)
			cel.next_pass = out
			mi.set_surface_override_material(i, cel)
			_cel_mats.append(cel)
	for c in node.get_children():
		_apply_cel(c)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim(c)
		if f:
			return f
	return null
