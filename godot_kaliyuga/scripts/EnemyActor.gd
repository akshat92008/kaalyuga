extends CharacterBody3D
class_name EnemyActor

## Distinct Non-Cloned Act I Enemy Controller
## Archetypes:
## - "vanguard" (Crimson Skull Warlord - fast melee, White-Gold Parryable)
## - "warden" (Bellhorn Heavy - Crimson Unblockable slam)
## - "surpanakha" (Mini-Boss - Violet-Halo Narayanastra Restraint cast + fast dashes)

signal defeated(enemy: EnemyActor)
signal posture_broken(enemy: EnemyActor)

@export var archetype: String = "vanguard"
@export var display_name: String = "Asura Vanguard"
@export var trait_id: String = "" # "" | "rakshasa_frenzy" | "vajra_shield" | "agni_aura"
@export var max_hp: float = 110.0
@export var max_posture: float = 80.0
@export var move_speed: float = 3.8

var hp: float = 110.0
var posture: float = 80.0
var scorch_timer: float = 0.0
var scorch_dps: float = 0.0
var stun_timer: float = 0.0
var attack_cooldown: float = 1.1
var windup_timer: float = 0.0
var windup_duration: float = 0.62
var current_attack_type: String = "parryable" # parryable | unblockable | restraint
var is_winding_up: bool = false
var is_dead: bool = false
var wall_slam_armed: bool = false
var _knockback_vel: Vector3 = Vector3.ZERO
var ranged_cooldown: float = 1.8

var director: AggressionDirector
var player_ref: Node3D
var visual_root: Node3D
var anim_player: AnimationPlayer
var telegraph_ring: MeshInstance3D
var _weapon_mounts: Array[Dictionary] = []
var _sfx_player: AudioStreamPlayer
var cel_shader: Shader = preload("res://shaders/demon_slayer_cel.gdshader")
var outline_shader: Shader = preload("res://shaders/sumi_ink_outline.gdshader")
var _cel_mats: Array[ShaderMaterial] = []
var _telegraph_cone_sp: Sprite3D
var _flinch_offset: Vector3 = Vector3.ZERO
var _flinch_tilt: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	if trait_id == "rakshasa_frenzy":
		move_speed *= 1.32
	elif trait_id == "vajra_shield":
		max_posture *= 1.55
	hp = max_hp
	posture = max_posture
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)
	_setup_collider()
	_setup_visuals()
	_setup_telegraph()


func _setup_collider() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.72 if archetype in ["warden", "brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "bleeding_guardian", "warbringer"] else 0.52
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0, 0.95, 0)
	add_child(col)


func _setup_visuals() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var is_heavy := archetype in ["warden", "brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "bleeding_guardian", "warbringer"]
	add_child(AssetCache.create_contact_shadow(2.05 if is_heavy else 1.55))

	var model_path := "res://assets/models/enemy_asura_vanguard.glb"
	var scale_f := 1.08
	match archetype:
		"ghoul", "charnel_ghoul":
			model_path = "res://assets/models/enemy_ghoul.glb"
			scale_f = 1.05
		"acolyte", "ashen_oracle":
			model_path = "res://assets/models/enemy_ashen_oracle.glb"
			scale_f = 1.06
		"preta_bowman":
			model_path = "res://assets/models/enemy_surpanakha_archer.glb"
			scale_f = 1.08
		"brute", "bloodmaw_brute":
			model_path = "res://assets/models/enemy_bloodmaw_brute.glb"
			scale_f = 1.32
		"warden":
			model_path = "res://assets/models/enemy_bellhorn_warden.glb"
			scale_f = 1.24
		"bloodforge", "semi_boss_bloodforge":
			model_path = "res://assets/models/enemy_bloodforge_warden.glb"
			scale_f = 1.32 if archetype == "semi_boss_bloodforge" else 1.22
		"surpanakha":
			model_path = "res://assets/models/enemy_surpanakha_archer.glb"
			scale_f = 1.18
		"gold_warlord", "eternal_wheel_warden":
			model_path = "res://assets/models/enemy_infernal_gold_warlord.glb"
			scale_f = 1.22
		"ember_titan", "molten_titan_warden":
			model_path = "res://assets/models/enemy_emberforged_titan.glb"
			scale_f = 1.32
		"ashen_warlord", "ash_cyclone_warden":
			model_path = "res://assets/models/enemy_ashen_warlord.glb"
			scale_f = 1.22
		"bleeding_guardian":
			model_path = "res://assets/models/enemy_bleeding_guardian.glb"
			scale_f = 1.18
		"gladiator", "ironmaw_gladiator":
			model_path = "res://assets/models/enemy_ironmaw_gladiator.glb"
			scale_f = 1.15
		"warbringer":
			model_path = "res://assets/models/enemy_horned_warbringer.glb"
			scale_f = 1.22

	var trait_tint := Color(0.84, 0.78, 0.84) if archetype in ["ghoul", "charnel_ghoul"] else Color.WHITE
	var trait_rim := Color(1.0, 0.88, 0.72)
	if trait_id == "rakshasa_frenzy":
		trait_tint = Color(1.12, 0.84, 0.88)
		trait_rim = Color("#ff3b5c")
	elif trait_id == "vajra_shield":
		trait_tint = Color(0.92, 1.02, 1.14)
		trait_rim = Color("#5ce6ff")
	elif trait_id == "agni_aura":
		trait_tint = Color(1.10, 0.94, 0.84)
		trait_rim = Color("#ff7828")

	var scene := AssetCache.get_scene(model_path)
	if scene:
		var inst := scene.instantiate() as Node3D
		inst.scale = Vector3.ONE * scale_f
		visual_root.add_child(inst)
		_apply_cel(inst, trait_tint, trait_rim)
		anim_player = _find_anim(inst)
		_play("idle")

		var skel := _find_skel(inst)
		if skel:
			if archetype in ["ghoul", "charnel_ghoul"]:
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/reaver_weapon.glb", Vector3.ONE * 0.85, Vector3(85.0, 0.0, 90.0))
			elif archetype in ["bloodforge", "semi_boss_bloodforge"]:
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/khadga_weapon.glb", Vector3.ONE * 1.15, Vector3(85.0, 0.0, 12.0))
				_mount_weapon_to_bone(skel, ["mixamorig:LeftHand", "mixamorig_LeftHand", "LeftHand"], "res://assets/models/shield_aegis.glb", Vector3.ONE * 0.65, Vector3(0.0, 90.0, 0.0))
			elif archetype in ["gold_warlord", "eternal_wheel_warden"]:
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/trident_axe_weapon.glb", Vector3.ONE * 1.28, Vector3(85.0, 0.0, 12.0))
			elif archetype in ["ashen_warlord", "ash_cyclone_warden"]:
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/reaver_weapon.glb", Vector3.ONE * 0.92, Vector3(85.0, 0.0, 90.0))
			elif archetype == "bleeding_guardian":
				_mount_weapon_to_bone(skel, ["mixamorig:LeftHand", "mixamorig_LeftHand", "LeftHand"], "res://assets/models/shield_aegis.glb", Vector3.ONE * 0.68, Vector3(0.0, 90.0, 0.0))
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/khadga_weapon.glb", Vector3.ONE * 1.12, Vector3(85.0, 0.0, 12.0))
			elif archetype in ["gladiator", "ironmaw_gladiator"]:
				_mount_weapon_to_bone(skel, ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand"], "res://assets/models/khadga_weapon.glb", Vector3.ONE * 1.22, Vector3(85.0, 0.0, 12.0))


func _mount_weapon_to_bone(skel: Skeleton3D, bone_cands: Array, res_path: String, w_scale: Vector3, euler_deg: Vector3) -> void:
	var bone_idx := -1
	for cand in bone_cands:
		bone_idx = skel.find_bone(str(cand))
		if bone_idx >= 0:
			break
	if bone_idx < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = skel.get_bone_name(bone_idx)
	skel.add_child(attach)
	var w_sc := AssetCache.get_scene(res_path)
	if w_sc:
		var w_inst := w_sc.instantiate() as Node3D
		w_inst.top_level = true
		_apply_cel(w_inst, Color.WHITE)
		add_child(w_inst)
		_weapon_mounts.append({
			"attach": attach,
			"node": w_inst,
			"scale": w_scale,
			"euler": euler_deg,
		})


func _find_skel(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skel(c)
		if f:
			return f
	return null


func _play_enemy_sfx(res_path: String) -> void:
	if _sfx_player and ResourceLoader.exists(res_path):
		_sfx_player.stream = load(res_path)
		_sfx_player.play()


func _setup_telegraph() -> void:
	telegraph_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.60
	telegraph_ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffd86b")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_ring.material_override = mat
	telegraph_ring.position = Vector3(0, 0.08, 0)
	telegraph_ring.visible = false
	add_child(telegraph_ring)

	_telegraph_cone_sp = Sprite3D.new()
	var ctex := AssetCache.get_tex("res://assets/vfx/telegraph_cone.png")
	if ctex:
		_telegraph_cone_sp.texture = ctex
		_telegraph_cone_sp.pixel_size = 3.6 / float(maxi(1, ctex.get_width()))
	_telegraph_cone_sp.shaded = false
	_telegraph_cone_sp.rotation_degrees.x = -90.0
	_telegraph_cone_sp.position = Vector3(0, 0.09, 1.55)
	_telegraph_cone_sp.visible = false
	if visual_root:
		visual_root.add_child(_telegraph_cone_sp)
	else:
		add_child(_telegraph_cone_sp)


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or is_dead:
		return
	if _flinch_offset.length_squared() > 0.0001 or absf(_flinch_tilt) > 0.001:
		_flinch_offset = _flinch_offset.lerp(Vector3.ZERO, minf(1.0, delta * 18.0))
		_flinch_tilt = lerpf(_flinch_tilt, 0.0, minf(1.0, delta * 18.0))
		if visual_root:
			visual_root.position = _flinch_offset
			visual_root.rotation.x = _flinch_tilt
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = get_tree().get_first_node_in_group("player") as Node3D
		if player_ref == null:
			return

	# Apply Scorch DoT if burning from Agni boon
	if scorch_timer > 0.0:
		scorch_timer -= delta
		hp -= scorch_dps * delta
		if hp <= 0.0:
			_die()
			return

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = velocity.move_toward(Vector3.ZERO, 18.0 * delta)
		move_and_slide()
		return

	var to_p := player_ref.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD

	if is_winding_up:
		windup_timer -= delta
		velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
		_face_dir(dir)
		var pulse := 1.0 + sin(windup_timer * 24.0) * 0.14
		telegraph_ring.scale = Vector3(pulse, 0.15, pulse)
		if windup_timer <= 0.0:
			_execute_strike(dist)
		move_and_slide()
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if archetype in ["acolyte", "ashen_oracle", "preta_bowman"]:
		ranged_cooldown = maxf(0.0, ranged_cooldown - delta)
		if dist < 5.0:
			velocity.x = -dir.x * (move_speed * 0.85)
			velocity.z = -dir.z * (move_speed * 0.85)
		elif dist > 9.0:
			velocity.x = dir.x * (move_speed * 0.85)
			velocity.z = dir.z * (move_speed * 0.85)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		_face_dir(dir)
		if ranged_cooldown <= 0.0 and (director == null or director.request_token(self, true)):
			_begin_ranged_windup()
	else:
		var engage_dist := 3.0 if archetype in ["warden", "brute", "bloodmaw_brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "bleeding_guardian", "warbringer"] else 2.6
		if dist > engage_dist:
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			_face_dir(dir)
			_play("run", 1.1)
		else:
			if attack_cooldown <= 0.0 and (director == null or director.request_token(self, false)):
				_begin_windup()
			else:
				var tangent := Vector3(-dir.z, 0.0, dir.x)
				velocity.x = tangent.x * (move_speed * 0.55)
				velocity.z = tangent.z * (move_speed * 0.55)
				_face_dir(dir)
				_play("idle")

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	move_and_slide()

	for m in _weapon_mounts:
		var attach: BoneAttachment3D = m.get("attach")
		var w_node: Node3D = m.get("node")
		var w_scale: Vector3 = m.get("scale", Vector3.ONE)
		var euler_deg: Vector3 = m.get("euler", Vector3(85.0, 0.0, 15.0))
		if is_instance_valid(attach) and is_instance_valid(w_node):
			var hb := attach.global_transform.basis.orthonormalized()
			w_node.global_position = attach.global_position
			var b := hb * Basis.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
			w_node.global_basis = b.scaled(w_scale)

	# Hades Wall-Slam Physics: knockback driving an enemy into perimeter wall or pillar deals bonus damage
	if wall_slam_armed:
		if is_on_wall() or _near_pillar():
			wall_slam_armed = false
			hp -= 45.0
			posture = maxf(0.0, posture - 50.0)
			VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ffb866"), 2.6, 0.25)
			VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color("#d9c29c"), 14)
			if player_ref and player_ref.has_signal("combat_callout"):
				player_ref.emit_signal("combat_callout", "WALL SLAM! +45 DMG", Color("#ffb866"))
			if hp <= 0.0:
				_die()
				return
		elif Vector2(velocity.x, velocity.z).length() < 1.5:
			wall_slam_armed = false


func _begin_windup() -> void:
	is_winding_up = true
	var spd_mult := 0.78 if trait_id == "rakshasa_frenzy" else 1.0
	if archetype in ["warden", "brute", "bloodmaw_brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "bleeding_guardian", "warbringer"]:
		current_attack_type = "unblockable" if randf() < 0.55 else "parryable"
		windup_duration = 0.78 * spd_mult
		_play("heavy" if current_attack_type == "unblockable" else "attack", 0.85)
	elif archetype in ["surpanakha", "eternal_wheel_warden"]:
		current_attack_type = "restraint" if randf() < 0.4 else "parryable"
		windup_duration = (0.85 if current_attack_type == "restraint" else 0.58) * spd_mult
		_play("heavy" if current_attack_type == "restraint" else "attack", 0.9)
	else:
		current_attack_type = "parryable"
		windup_duration = 0.60 * spd_mult
		_play("attack", 0.95)

	windup_timer = windup_duration
	telegraph_ring.visible = true
	var mat := telegraph_ring.material_override as StandardMaterial3D
	var tcol := Color("#ffd86b")
	if current_attack_type == "unblockable":
		tcol = Color("#ff3b4e")
	elif current_attack_type == "restraint":
		tcol = Color("#c875ff")
	mat.albedo_color = tcol
	if _telegraph_cone_sp:
		_telegraph_cone_sp.modulate = Color(tcol.r, tcol.g, tcol.b, 0.88)
		_telegraph_cone_sp.visible = true


func _begin_ranged_windup() -> void:
	is_winding_up = true
	current_attack_type = "ranged_orb"
	windup_duration = 0.72
	windup_timer = windup_duration
	_play("heavy", 0.9)
	telegraph_ring.visible = true
	(telegraph_ring.material_override as StandardMaterial3D).albedo_color = Color("#ff8833")
	if _telegraph_cone_sp:
		_telegraph_cone_sp.modulate = Color(1.0, 0.54, 0.2, 0.85)
		_telegraph_cone_sp.visible = true


func _execute_strike(dist_to_player: float) -> void:
	if not is_inside_tree() or get_parent() == null or not get_parent().is_inside_tree():
		return
	is_winding_up = false
	telegraph_ring.visible = false
	if _telegraph_cone_sp:
		_telegraph_cone_sp.visible = false
	if director:
		director.release_token(self)

	if current_attack_type == "ranged_orb":
		ranged_cooldown = 2.2
		if player_ref:
			var d := player_ref.global_position - global_position
			d.y = 0.0
			var orb := RangedProjectile.new()
			orb.direction = d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD
			get_parent().add_child(orb)
			orb.global_position = global_position + Vector3(0, 1.15, 0) + orb.direction * 0.9
		return

	attack_cooldown = (1.45 if archetype in ["vanguard", "ghoul", "charnel_ghoul", "gladiator", "ironmaw_gladiator"] else 1.75) * (0.72 if trait_id == "rakshasa_frenzy" else 1.0)
	_play_enemy_sfx("res://assets/sfx/axe_heavy_swing.wav" if archetype in ["warden", "brute", "bloodmaw_brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "warbringer"] else "res://assets/sfx/slash_fast.wav")

	var hit_reach := 3.3 if current_attack_type != "restraint" else 5.2
	var bda_col := Color("#c875ff") if current_attack_type == "restraint" else (Color("#ff2e4c") if current_attack_type == "unblockable" else Color("#ffae42"))
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, bda_col, 2.2 if current_attack_type != "restraint" else 4.2, 0.24)
	if dist_to_player <= hit_reach and player_ref and player_ref.has_method("receive_enemy_attack"):
		VfxBurstFactory.spawn_sakuga_hit_clash(get_parent(), player_ref.global_position, (player_ref.global_position - global_position).normalized(), bda_col, current_attack_type != "parryable")
		var base_dmg := 16.0 if archetype in ["vanguard", "ghoul", "charnel_ghoul", "gladiator", "ironmaw_gladiator"] else (24.0 if archetype in ["warden", "brute", "bloodmaw_brute", "bloodforge", "semi_boss_bloodforge", "ember_titan", "molten_titan_warden", "warbringer"] else 22.0)
		var dmg := base_dmg * (1.28 if trait_id == "agni_aura" else 1.0)
		player_ref.receive_enemy_attack(self, dmg, current_attack_type)


func _near_pillar() -> bool:
	for p in get_tree().get_nodes_in_group("destructible_pillars"):
		if p is DestructiblePillar and p.is_intact and p.global_position.distance_to(global_position) < 1.65:
			return true
	return false


func is_in_dangerous_strike() -> bool:
	return is_winding_up and windup_timer < 0.24


func on_parried(is_perfect: bool) -> void:
	is_winding_up = false
	telegraph_ring.visible = false
	if _telegraph_cone_sp:
		_telegraph_cone_sp.visible = false
	if director:
		director.release_token(self)
	stun_timer = 1.4 if is_perfect else 0.65
	posture = maxf(0.0, posture - (max_posture * 0.35 if is_perfect else 15.0))
	if posture <= 0.0:
		stun_timer = 2.4
		posture = max_posture
		emit_signal("posture_broken", self)


func apply_restraint_stun(duration: float) -> void:
	is_winding_up = false
	telegraph_ring.visible = false
	if _telegraph_cone_sp:
		_telegraph_cone_sp.visible = false
	if director:
		director.release_token(self)
	stun_timer = duration
	posture = maxf(0.0, posture - max_posture * 0.5)
	VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color("#d79eff"), 14)


func receive_player_hit(dmg: float, posture_dmg: float, knockback: Vector3, element_id: String, is_crit: bool) -> bool:
	if not is_inside_tree() or is_dead:
		return false
	_trigger_hit_flash()
	var kb_dir := knockback.normalized() if knockback.length_squared() > 0.01 else Vector3.BACK
	_flinch_offset = Vector3(kb_dir.x * 0.22, 0.04, kb_dir.z * 0.22)
	_flinch_tilt = -0.22 if is_crit else -0.14
	var mult := 1.45 if stun_timer > 0.0 else 1.0
	var final_dmg := dmg * mult
	hp -= final_dmg
	GameState.run_damage_dealt += final_dmg
	posture = maxf(0.0, posture - posture_dmg)
	velocity.x = knockback.x * 1.35
	velocity.z = knockback.z * 1.35
	wall_slam_armed = knockback.length() > 5.0

	var dmg_col := Color("#ffd86b") if is_crit else Color("#fff4dc")
	GameState.emit_damage_number(global_position + Vector3(0, 1.9, 0), str(int(round(final_dmg))) + (" CRIT!" if is_crit else ""), dmg_col, is_crit)

	if element_id == "agni" and float(GameState.modifiers.get("scorch_dps", 0.0)) > 0.0:
		scorch_dps = float(GameState.modifiers.get("scorch_dps", 18.0))
		scorch_timer = 3.0

	if posture <= 0.0 and hp > 0.0:
		stun_timer = 2.0
		posture = max_posture
		GameState.emit_damage_number(global_position + Vector3(0, 2.35, 0), "STAGGERED!", Color("#d79eff"), true)
		emit_signal("posture_broken", self)

	if hp <= 0.0:
		_die()
		return true
	elif not is_winding_up:
		_play("hurt", 1.2)
		if is_crit:
			VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#fff3a8"), 2.0, 0.2)
	return false


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_winding_up = false
	telegraph_ring.visible = false
	if _telegraph_cone_sp:
		_telegraph_cone_sp.visible = false
	GameState.run_kills += 1
	if director:
		director.release_token(self)
	_play("death", 1.2)
	if is_inside_tree() and get_parent() and get_parent().is_inside_tree():
		VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color("#ff6842"), 20)
	emit_signal("defeated", self)
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(queue_free)


func _face_dir(d: Vector3) -> void:
	if visual_root and d.length_squared() > 0.001:
		visual_root.rotation.y = atan2(d.x, d.z)


func _play(clip: String, speed: float = 1.0) -> void:
	if anim_player == null:
		return
	var fallbacks := {
		"slam": ["slam", "heavy", "attack"],
		"swipe": ["swipe", "attack"],
		"attack": ["attack", "punch", "shoot", "heavy"],
		"hurt": ["hurt", "hit", "stagger"],
		"run": ["run", "walk", "idle"],
	}
	var cands: Array = fallbacks.get(clip, [clip, "idle"])
	for c in cands:
		if anim_player.has_animation(str(c)):
			if anim_player.current_animation != str(c):
				anim_player.play(str(c), 0.08, speed)
			return


func _trigger_hit_flash() -> void:
	for cm in _cel_mats:
		if is_instance_valid(cm):
			cm.set_shader_parameter("hit_flash", 0.92)
			var tw := create_tween()
			tw.tween_method(func(v: float):
				if is_instance_valid(cm):
					cm.set_shader_parameter("hit_flash", v)
			, 0.92, 0.0, 0.11)


func _apply_cel(node: Node, tint: Color, rim_col: Color = Color(1.0, 0.88, 0.72)) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var orig := mi.get_active_material(i)
			var cel := ShaderMaterial.new()
			cel.shader = cel_shader
			cel.set_shader_parameter("tint_color", tint)
			cel.set_shader_parameter("rim_color", rim_col)
			cel.set_shader_parameter("anti_chalk", 1.0)
			cel.set_shader_parameter("saturation_boost", 1.24)
			cel.set_shader_parameter("brightness_lift", 1.14)
			cel.set_shader_parameter("self_lit_strength", 0.22)
			cel.set_shader_parameter("shadow_tint", Color("#160d24"))
			cel.set_shader_parameter("shadow_tint_strength", 0.52)
			cel.set_shader_parameter("rim_strength", 0.72)
			cel.set_shader_parameter("under_glow_color", Color("#ff6b35"))
			cel.set_shader_parameter("under_glow_strength", 0.22)
			if orig is StandardMaterial3D and orig.albedo_texture:
				cel.set_shader_parameter("albedo_tex", orig.albedo_texture)
			var out := ShaderMaterial.new()
			out.shader = outline_shader
			out.set_shader_parameter("outline_color", Color("#080509"))
			out.set_shader_parameter("outline_width_px", 1.85)
			cel.next_pass = out
			_cel_mats.append(cel)
			mi.set_surface_override_material(i, cel)
	for c in node.get_children():
		_apply_cel(c, tint, rim_col)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim(c)
		if f:
			return f
	return null
