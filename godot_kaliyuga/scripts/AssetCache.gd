extends Node

## Preloads and caches painted chambers, GLBs, weapons, SFX, and VFX sprites once at boot
## so transitions, enemy waves, and boss phases run with zero disk I/O hitches.

var _scene_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _shadow_mesh: PlaneMesh
var _shadow_mat: StandardMaterial3D


func _ready() -> void:
	if ProjectSettings.get_setting("application/run/main_scene") in ["res://sanctum/Sanctum.tscn", "res://bell/Sanctum.tscn"]:
		return
	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2(1.0, 1.0)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.no_depth_test = false
	_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
	if ResourceLoader.exists("res://assets/vfx/contact_shadow.png"):
		_shadow_mat.albedo_texture = get_tex("res://assets/vfx/contact_shadow.png")
	_warm_core_assets()


func _warm_core_assets() -> void:
	var core_textures := [
		"res://assets/chambers/hub_vaitarani_shore.jpg",
		"res://assets/chambers/ch1_vaitarani_ghat.jpg",
		"res://assets/chambers/ch2_raktabija_locked.jpg",
		"res://assets/chambers/ch2_raktabija_unlocked.jpg",
		"res://assets/chambers/ch3_kurukshetra_pyre.jpg",
		"res://assets/chambers/ch4_dundubhi_mandapa.jpg",
		"res://assets/chambers/ch5_shattered_causeway.jpg",
		"res://assets/chambers/ch6_soul_fire_colonnade.jpg",
		"res://assets/chambers/ch7_asura_forge_cisterns.jpg",
		"res://assets/chambers/ch8_vrikodara_phase1.jpg",
		"res://assets/chambers/ch8_vrikodara_eclipse.jpg",
		"res://assets/vfx/painted_traps_2x2.png",
		"res://assets/vfx/painted_orbs_2x2.png",
		"res://assets/vfx/painted_flame_4x1.png",
		"res://assets/vfx/contact_shadow.png",
		"res://assets/vfx/clean_shockwave_4x2.png",
		"res://assets/vfx/clean_damage_hit_8x1.png",
		"res://assets/vfx/clean_parry_sparks_4x2.png",
		"res://assets/vfx/clean_blood_slash_8x1.png",
		"res://assets/vfx/clean_molten_burst_4x2.png",
		"res://assets/vfx/clean_parashu_slashes_3x3.png",
		"res://assets/vfx/clean_charge_dust_8x1.png",
		"res://assets/vfx/clean_blood_splatter_4x2.png",
	]
	for tp in core_textures:
		get_tex(tp)

	var core_scenes := [
		"res://assets/models/rudra_hero.glb",
		"res://assets/models/parashu_weapon.glb",
		"res://assets/models/khadga_weapon.glb",
		"res://assets/models/vajra_shula_weapon.glb",
		"res://assets/models/enemy_ghoul.glb",
		"res://assets/models/enemy_ashen_oracle.glb",
		"res://assets/models/enemy_bloodmaw_brute.glb",
		"res://assets/models/enemy_ironmaw_gladiator.glb",
		"res://assets/models/enemy_bloodforge_warden.glb",
		"res://assets/models/enemy_surpanakha_archer.glb",
		"res://assets/models/enemy_ashen_warlord.glb",
		"res://assets/models/enemy_infernal_gold_warlord.glb",
		"res://assets/models/enemy_emberforged_titan.glb",
		"res://assets/models/boss_dundubhi.glb",
		"res://assets/models/boss_vrikodara.glb",
		"res://assets/models/npc_savitri.glb",
		"res://assets/models/npc_lohakara.glb",
	]
	for sp in core_scenes:
		get_scene(sp)


func get_scene(res_path: String) -> PackedScene:
	if res_path.is_empty():
		return null
	if _scene_cache.has(res_path):
		return _scene_cache[res_path] as PackedScene
	if not ResourceLoader.exists(res_path):
		return null
	var sc := ResourceLoader.load(res_path, "PackedScene") as PackedScene
	if sc:
		_scene_cache[res_path] = sc
	return sc


func get_tex(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	if not ResourceLoader.exists(res_path):
		return null
	var tex := ResourceLoader.load(res_path, "Texture2D") as Texture2D
	if tex:
		_tex_cache[res_path] = tex
	return tex


func create_contact_shadow(diameter: float = 1.6) -> MeshInstance3D:
	var sh := MeshInstance3D.new()
	sh.mesh = _shadow_mesh
	sh.material_override = _shadow_mat
	sh.scale = Vector3(diameter, 1.0, diameter)
	sh.position = Vector3(0.0, 0.02, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sh
