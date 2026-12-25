extends Node

## Central Run, Story (v7 Bible), Weapons, Astra Forges, Save Persistence & Karma State

signal state_changed
signal lantern_changed(lantern_state: Dictionary)
signal room_transition_requested(target_room_idx: int)
signal run_summary_requested(is_victory: bool, summary: Dictionary)
signal damage_number_requested(world_pos: Vector3, txt: String, col: Color, is_big: bool)

enum RoomType {
	HUB_SAVITRI_BOAT = 0,
	CHAMBER_1_VAITARANI_GHAT = 1,
	CHAMBER_2_RAKTABIJA_GATE = 2,
	CHAMBER_3_KURUKSHETRA_PYRE = 3,
	CHAMBER_4_DUNDUBHI_MANDAPA = 4,
	CHAMBER_5_SHATTERED_CAUSEWAY = 5,
	CHAMBER_6_SOUL_FIRE_COLONNADE = 6,
	CHAMBER_7_ASURA_FORGE_CISTERNS = 7,
	CHAMBER_8_VRIKODARA_SANCTUM = 8,
}

const CHAMBER_SPECS := {
	0: {
		"title": "SAVITRI'S BOAT · VAITARANI ASH SHORE",
		"sanskrit": "वैतरणी तट · SANCTUARY",
		"bg": "res://assets/chambers/hub_vaitarani_shore.jpg",
		"ambient": Color("#3a324d"),
		"rim": Color("#f5b952"),
		"bounds": 9.0,
		"is_circle": false,
		"quote": "“Get up. You owe a lot of people. Every time you fall, it costs me.”",
	},
	1: {
		"title": "VAITARANI FERRY GHAT · I OF VIII",
		"sanskrit": "वैतरणी घाट · CHAMBER I OF VIII",
		"bg": "res://assets/chambers/ch1_vaitarani_ghat.jpg",
		"ambient": Color("#382a3d"),
		"rim": Color("#ff8e4c"),
		"bounds": 8.2,
		"is_circle": false,
		"quote": "“The Vaitarani boils with marrow and broken crowns. Sharabha hounds feast on the unburied.”",
	},
	2: {
		"title": "SEALED GATE OF RAKTABIJA · II OF VIII",
		"sanskrit": "रक्तबीज द्वार · CHAMBER II OF VIII",
		"bg": "res://assets/chambers/ch2_raktabija_locked.jpg",
		"unlocked_bg": "res://assets/chambers/ch2_raktabija_unlocked.jpg",
		"ambient": Color("#3d2832"),
		"rim": Color("#ff703a"),
		"bounds": 8.0,
		"is_circle": false,
		"quote": "“Golden chains seal the northern archway! Break Raktabija’s Molten Aegis to shatter the gate!”",
	},
	3: {
		"title": "KURUKSHETRA CHARIOT PYRE · III OF VIII",
		"sanskrit": "रथश्मशान · CHAMBER III OF VIII",
		"bg": "res://assets/chambers/ch3_kurukshetra_pyre.jpg",
		"ambient": Color("#3d2c28"),
		"rim": Color("#ff8238"),
		"bounds": 8.6,
		"is_circle": true,
		"quote": "“The axles are fused with molten brass and bone. Shatter the Ironmaw Legion before Dundubhi’s war-drum sounds!”",
	},
	4: {
		"title": "MANDAPA OF THE WAR-DRUM · IV OF VIII",
		"sanskrit": "दुन्दुभि मण्डप · SOVEREIGN MID-BOSS",
		"bg": "res://assets/chambers/ch4_dundubhi_mandapa.jpg",
		"ambient": Color("#3c2624"),
		"rim": Color("#ff9442"),
		"bounds": 8.4,
		"is_circle": true,
		"quote": "“Dundubhi’s Chola-bronze hide deflects raw steel! Bait his horn-charge into the outer Kurukshetra Pillars!”",
	},
	5: {
		"title": "CAUSEWAY OF SHATTERED CHARIOTS · V OF VIII",
		"sanskrit": "भग्न-रथ सेतु · CHAMBER V OF VIII",
		"bg": "res://assets/chambers/ch5_shattered_causeway.jpg",
		"ambient": Color("#352834"),
		"rim": Color("#ff7e48"),
		"bounds": 8.6,
		"is_circle": false,
		"quote": "“Skullclad Preta-Bowmen rain burning arrows, while the Ashen Cyclone Warden sweeps in crimson spirals!”",
	},
	6: {
		"title": "SOUL-FIRE COLONNADE · VI OF VIII",
		"sanskrit": "प्रेताग्नि स्तम्भ · CHAMBER VI OF VIII",
		"bg": "res://assets/chambers/ch6_soul_fire_colonnade.jpg",
		"ambient": Color("#34243e"),
		"rim": Color("#c88cff"),
		"bounds": 8.2,
		"is_circle": false,
		"quote": "“Azure and crimson ghost-fire spirals through the colonnade! Beware the Sovereign of the Eternal Wheel!”",
	},
	7: {
		"title": "CISTERNS OF THE ASURA FORGE · VII OF VIII",
		"sanskrit": "असुर-अग्नि कुण्ड · CHAMBER VII OF VIII",
		"bg": "res://assets/chambers/ch7_asura_forge_cisterns.jpg",
		"ambient": Color("#3d2224"),
		"rim": Color("#ff622e"),
		"bounds": 8.2,
		"is_circle": false,
		"quote": "“Magma erupts beneath your sandals! Slay Jatharagni to unseal Vrikodara’s inner sanctum!”",
	},
	8: {
		"title": "SANCTUM OF THE INFERNAL MAW · VIII OF VIII",
		"sanskrit": "वृकोदर गर्भगृह · ACT I FINAL BOSS",
		"bg": "res://assets/chambers/ch8_vrikodara_phase1.jpg",
		"phase2_bg": "res://assets/chambers/ch8_vrikodara_eclipse.jpg",
		"ambient": Color("#381f2c"),
		"rim": Color("#ff4a5c"),
		"bounds": 8.6,
		"is_circle": true,
		"quote": "“Behold Vrikodara! When the blood-eclipse rises, his twin Tridents tear the cosmos!”",
	},
}

const SAVE_PATH := "user://kaliyuga_act1_save.json"

const WEAPON_CATALOG := {
	"parashu": {
		"name": "Bloodforged Parashu",
		"scale": Vector3(0.95, 0.95, 0.95),
		"aspects": {
			"ash_bearer": { "name": "Ash-Bearer", "desc": "+15% Strike Damage & Heavy Shockwaves", "dmg": 0.15, "spd": 0.0, "crit": 0.0, "pos": 0.12, "reach": 0.0 },
			"vow_samyama": { "name": "Vow of Samyama", "desc": "+25% Parry Posture Break & +20% Prana Gain", "dmg": 0.05, "spd": 0.05, "crit": 0.04, "pos": 0.25, "reach": 0.0 },
		},
	},
	"khadga": {
		"name": "Khadga of Shishira",
		"scale": Vector3(0.72, 1.15, 0.55),
		"aspects": {
			"cinder_edge": { "name": "Cinder-Edge", "desc": "+16% Attack Speed & +8% Crit Chance", "dmg": 0.0, "spd": 0.16, "crit": 0.08, "pos": 0.0, "reach": 0.1 },
			"restraint_vow": { "name": "Blade of Upasamhara", "desc": "+18% Crit & +15% Astra Withdrawal Refund", "dmg": 0.08, "spd": 0.10, "crit": 0.10, "pos": 0.15, "reach": 0.1 },
		},
	},
	"vajra_shula": {
		"name": "Vajra-Shula Spear",
		"scale": Vector3(0.60, 1.32, 0.60),
		"aspects": {
			"cloud_piercer": { "name": "Piercer of Clouds", "desc": "+25% Reach & Lightning Thrust Lunge", "dmg": 0.08, "spd": 0.06, "crit": 0.05, "pos": 0.08, "reach": 0.25 },
			"twin_fang": { "name": "Twin-Fang Aspect", "desc": "+14% Crit Chance & +30% Crit Damage", "dmg": 0.04, "spd": 0.12, "crit": 0.14, "pos": 0.0, "reach": 0.20 },
		},
	},
}

const ASTRA_FORGES := [
	{ "id": "forge_twin_cleave", "name": "Twin-Cleave Calligraph", "desc": "+35% Melee Sweep Arc & +15% Strike Damage" },
	{ "id": "forge_solar_crater", "name": "Solar Cratering Smash", "desc": "Heavy [RMB] deals +35% Damage & leaves fiery Agni bursts" },
	{ "id": "forge_zero_parry", "name": "Zero-Frame Repel", "desc": "Perfect Parry fires an AoE Vajra lightning shockwave" },
	{ "id": "forge_riptide_spin", "name": "Riptide Undertow", "desc": "Combo-3 & Pillar pull enemies inward +30% Posture Break" },
]

# Persistent Meta Progression
var prologue_completed: bool = false
var opening_completed: bool = false
var deaths: int = 0
var rage_uses: int = 0
var smriti_ash: int = 60
var mani_upgrades: Dictionary = {
	"vitality": 0,
	"flask_charge": 0,
	"posture_edge": 0,
	"crit_mantra": 0,
}
var looks_found: Array[String] = []
var sanjaya_corrections_unlocked: Array[int] = []
var shard1_recovered: bool = false
var ferry1_choice: String = ""
var dundubhi_defeated: bool = false
var vrikodara_defeated: bool = false
var runs_attempted: int = 0
var karma_pact_level: int = 0 # Unlocked after beating Vrikodara (Act I clear)

# Selected Loadout
var active_weapon: String = "parashu"
var active_aspect: String = "ash_bearer"
var active_vritti: String = "smash"
var active_element: String = "agni"
var deity_incense: String = "any" # "any" | patron_id

# Current Run Combat State
var current_room: int = RoomType.CHAMBER_1_VAITARANI_GHAT
var hp: float = 120.0
var max_hp: float = 120.0
var posture: float = 100.0
var max_posture: float = 100.0
var prana: float = 75.0
var max_prana: float = 100.0
var prana_flasks: int = 1
var max_prana_flasks: int = 1
var aksha_rerolls: int = 3
var karma_balance: int = 0 # -100 (Samyama) .. +100 (Rajas)
var mudra_gold: int = 0
var savitri_grace_assist: bool = false
var susanoo_active_timer: float = 0.0

# Run Telemetry & Audio/Display Settings
var run_elapsed_sec: float = 0.0
var run_kills: int = 0
var run_damage_dealt: float = 0.0
var run_smriti_earned: int = 0
var run_last_killer: String = "Ash & Charnel"

var vol_master: float = 0.85
var vol_bgm: float = 0.72
var vol_sfx: float = 0.88
var vol_voice: float = 0.95
var is_fullscreen: bool = false

var owned_boon_ids: Array[String] = []
var owned_forge_ids: Array[String] = []
var modifiers: Dictionary = {}


func _ready() -> void:
	if ProjectSettings.get_setting("application/run/main_scene") in ["res://sanctum/Sanctum.tscn", "res://bell/Sanctum.tscn"]:
		return
	_ensure_audio_buses()
	load_progress()
	apply_audio_settings()
	apply_display_settings()
	start_new_run(true)


func _ensure_audio_buses() -> void:
	for bname in ["BGM", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")


func apply_audio_settings() -> void:
	_set_bus_linear("Master", vol_master)
	_set_bus_linear("BGM", vol_bgm)
	_set_bus_linear("SFX", vol_sfx)
	_set_bus_linear("Voice", vol_voice)


func _set_bus_linear(bname: String, lin: float) -> void:
	var idx := AudioServer.get_bus_index(bname)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, lin <= 0.01)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.01, lin)))


func apply_display_settings() -> void:
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if is_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


func emit_damage_number(world_pos: Vector3, txt: String, col: Color, is_big: bool = false) -> void:
	emit_signal("damage_number_requested", world_pos, txt, col, is_big)


func save_progress() -> void:
	var payload := {
		"prologue_completed": prologue_completed,
		"opening_completed": opening_completed,
		"deaths": deaths,
		"rage_uses": rage_uses,
		"smriti_ash": smriti_ash,
		"mani_upgrades": mani_upgrades,
		"looks_found": looks_found,
		"sanjaya_corrections_unlocked": sanjaya_corrections_unlocked,
		"shard1_recovered": shard1_recovered,
		"ferry1_choice": ferry1_choice,
		"dundubhi_defeated": dundubhi_defeated,
		"vrikodara_defeated": vrikodara_defeated,
		"runs_attempted": runs_attempted,
		"karma_pact_level": karma_pact_level,
		"active_weapon": active_weapon,
		"active_aspect": active_aspect,
		"active_vritti": active_vritti,
		"deity_incense": deity_incense,
		"vol_master": vol_master,
		"vol_bgm": vol_bgm,
		"vol_sfx": vol_sfx,
		"vol_voice": vol_voice,
		"is_fullscreen": is_fullscreen,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	prologue_completed = bool(d.get("prologue_completed", false))
	opening_completed = bool(d.get("opening_completed", false))
	deaths = int(d.get("deaths", 0))
	rage_uses = int(d.get("rage_uses", 0))
	smriti_ash = int(d.get("smriti_ash", 60))
	if typeof(d.get("mani_upgrades")) == TYPE_DICTIONARY:
		for k in mani_upgrades.keys():
			mani_upgrades[k] = int(d["mani_upgrades"].get(k, 0))
	looks_found.clear()
	for lk in d.get("looks_found", []):
		looks_found.append(str(lk))
	sanjaya_corrections_unlocked.clear()
	for sc in d.get("sanjaya_corrections_unlocked", []):
		sanjaya_corrections_unlocked.append(int(sc))
	shard1_recovered = bool(d.get("shard1_recovered", false))
	ferry1_choice = str(d.get("ferry1_choice", ""))
	dundubhi_defeated = bool(d.get("dundubhi_defeated", false))
	vrikodara_defeated = bool(d.get("vrikodara_defeated", false))
	runs_attempted = int(d.get("runs_attempted", 0))
	karma_pact_level = int(d.get("karma_pact_level", 0))
	active_weapon = str(d.get("active_weapon", "parashu"))
	active_aspect = str(d.get("active_aspect", "ash_bearer"))
	set_vritti(str(d.get("active_vritti", "smash")))
	deity_incense = str(d.get("deity_incense", "any"))
	vol_master = clampf(float(d.get("vol_master", 0.85)), 0.0, 1.0)
	vol_bgm = clampf(float(d.get("vol_bgm", 0.72)), 0.0, 1.0)
	vol_sfx = clampf(float(d.get("vol_sfx", 0.88)), 0.0, 1.0)
	vol_voice = clampf(float(d.get("vol_voice", 0.95)), 0.0, 1.0)
	is_fullscreen = bool(d.get("is_fullscreen", false))


func start_new_run(from_hub: bool = false) -> void:
	max_hp = 120.0 + float(mani_upgrades.get("vitality", 0)) * 20.0
	hp = max_hp
	posture = max_posture
	prana = 75.0
	max_prana_flasks = 1 + (1 if int(mani_upgrades.get("flask_charge", 0)) > 0 else 0)
	prana_flasks = max_prana_flasks
	aksha_rerolls = 3
	karma_balance = 0
	mudra_gold = 0
	susanoo_active_timer = 0.0
	run_elapsed_sec = 0.0
	run_kills = 0
	run_damage_dealt = 0.0
	run_smriti_earned = 0
	run_last_killer = "Kurukshetra Trial"
	owned_boon_ids.clear()
	owned_forge_ids.clear()
	recompute_boon_modifiers()
	current_room = RoomType.HUB_SAVITRI_BOAT if from_hub else RoomType.CHAMBER_1_VAITARANI_GHAT
	if not from_hub:
		runs_attempted += 1
	emit_signal("state_changed")
	emit_signal("lantern_changed", get_lantern_state())


func enter_combat_run() -> void:
	start_new_run(false)
	save_progress()
	emit_signal("room_transition_requested", current_room)


func go_to_room(room_idx: int) -> void:
	current_room = room_idx
	emit_signal("room_transition_requested", room_idx)
	emit_signal("state_changed")


func set_weapon_loadout(weapon_id: String, aspect_id: String) -> void:
	if WEAPON_CATALOG.has(weapon_id):
		active_weapon = weapon_id
		var aspects: Dictionary = WEAPON_CATALOG[weapon_id]["aspects"]
		active_aspect = aspect_id if aspects.has(aspect_id) else aspects.keys()[0]
		recompute_boon_modifiers()
		save_progress()
		emit_signal("state_changed")


func set_vritti(vritti: String) -> void:
	active_vritti = vritti
	match vritti:
		"smash":
			active_element = "agni"
		"pillar":
			active_element = "vayu"
		"thrust":
			active_element = "vajra"
	emit_signal("state_changed")


func toggle_varuna_infusion() -> void:
	if active_element == "varuna":
		set_vritti(active_vritti)
	else:
		active_element = "varuna"
		emit_signal("state_changed")


func shift_karma(delta: int, is_rage: bool = false) -> void:
	karma_balance = clampi(karma_balance + delta, -100, 100)
	if is_rage:
		rage_uses += 1
		emit_signal("lantern_changed", get_lantern_state())
	recompute_boon_modifiers()
	emit_signal("state_changed")


func record_look_clue(clue_id: String) -> void:
	if not looks_found.has(clue_id):
		looks_found.append(clue_id)
		smriti_ash += 25
		shift_karma(-8, false)
		save_progress()
		emit_signal("state_changed")


func handle_player_death(killer_name: String = "Asura Ambush") -> void:
	deaths += 1
	smriti_ash += 20
	run_smriti_earned += 20
	run_last_killer = killer_name
	var snap := build_run_summary_snapshot()
	save_progress()
	emit_signal("lantern_changed", get_lantern_state())
	emit_signal("run_summary_requested", false, snap)


func trigger_act1_victory_summary() -> void:
	run_smriti_earned += 120
	var snap := build_run_summary_snapshot()
	save_progress()
	emit_signal("run_summary_requested", true, snap)


func build_run_summary_snapshot() -> Dictionary:
	return {
		"elapsed_sec": run_elapsed_sec,
		"kills": run_kills,
		"damage_dealt": int(round(run_damage_dealt)),
		"smriti_earned": run_smriti_earned,
		"killer": run_last_killer,
		"weapon": active_weapon,
		"aspect": active_aspect,
		"vritti": active_vritti,
		"boons": owned_boon_ids.duplicate(),
		"forges": owned_forge_ids.duplicate(),
		"deaths": deaths,
		"pact_level": karma_pact_level,
	}


func refill_flasks_after_boss() -> void:
	prana_flasks = max_prana_flasks
	hp = minf(max_hp, hp + max_hp * CombatConstants.PRE_BOSS_LOTUS_HEAL_RATIO)
	save_progress()
	emit_signal("state_changed")


func add_boon(boon_spec: Dictionary) -> void:
	var bid := str(boon_spec.get("id", ""))
	if bid.is_empty() or owned_boon_ids.has(bid):
		return
	owned_boon_ids.append(bid)
	recompute_boon_modifiers()
	emit_signal("state_changed")


func add_astra_forge(forge_spec: Dictionary) -> void:
	var fid := str(forge_spec.get("id", ""))
	if fid.is_empty() or owned_forge_ids.has(fid):
		return
	owned_forge_ids.append(fid)
	recompute_boon_modifiers()
	emit_signal("state_changed")


func roll_three_boons() -> Array[Dictionary]:
	var all_boons: Array = CombatConstants.boons_data.get("boons", [])
	# Enforce 3-Patron cap per run once player has boons from 3 distinct patrons
	var owned_patrons := {}
	for b in all_boons:
		if typeof(b) == TYPE_DICTIONARY and owned_boon_ids.has(str(b.get("id", ""))):
			owned_patrons[str(b.get("patronId", ""))] = true

	var pool: Array[Dictionary] = []
	for b in all_boons:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var bid := str(b.get("id", ""))
		var pid := str(b.get("patronId", ""))
		if owned_boon_ids.has(bid):
			continue
		if owned_patrons.size() >= 3 and not owned_patrons.has(pid):
			continue
		pool.append(b)
	pool.shuffle()

	# Deity Incense prioritizes chosen Patron in slot 1 on early rooms
	if deity_incense != "any":
		for i in range(pool.size()):
			if str(pool[i].get("patronId", "")) == deity_incense:
				var preferred := pool[i]
				pool.remove_at(i)
				pool.push_front(preferred)
				break

	var picks: Array[Dictionary] = []
	for i in range(mini(3, pool.size())):
		picks.append(pool[i])
	return picks


func roll_two_forges() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for f in ASTRA_FORGES:
		if not owned_forge_ids.has(str(f["id"])):
			pool.append(f)
	pool.shuffle()
	var picks: Array[Dictionary] = []
	for i in range(mini(2, pool.size())):
		picks.append(pool[i])
	return picks


func recompute_boon_modifiers() -> void:
	var w_data: Dictionary = WEAPON_CATALOG.get(active_weapon, WEAPON_CATALOG["parashu"])
	var aspects: Dictionary = w_data["aspects"]
	var asp: Dictionary = aspects.get(active_aspect, aspects.values()[0])

	modifiers = {
		"damage_mult": 1.0 + float(asp.get("dmg", 0.0)),
		"attack_speed_mult": 1.0 + float(asp.get("spd", 0.0)),
		"crit_chance": 0.08 + float(asp.get("crit", 0.0)) + float(mani_upgrades.get("crit_mantra", 0)) * 0.06,
		"crit_mult": 1.75 if karma_balance <= -25 else 1.65,
		"posture_mult": 1.0 + float(asp.get("pos", 0.0)) + float(mani_upgrades.get("posture_edge", 0)) * 0.15,
		"reach_bonus": float(asp.get("reach", 0.0)),
		"scorch_dps": 0.0,
		"dash_nova_dmg": 0.0,
		"chain_lightning_dmg": 0.0,
		"dash_deflect": false,
		"arc_bonus": 0.0,
		"heavy_crater": false,
		"parry_shockwave": false,
		"pull_vortex": false,
	}

	# Dual Mastery Tactical Balance (no healing nerf on Rajas!)
	if karma_balance >= 25:
		modifiers["damage_mult"] += 0.18
	elif karma_balance <= -25:
		modifiers["posture_mult"] += 0.25
		modifiers["crit_chance"] += 0.08

	for bid in owned_boon_ids:
		if bid.contains("scorch") or bid.contains("blaze") or bid.contains("agni"):
			modifiers["damage_mult"] += 0.12
			modifiers["scorch_dps"] += 18.0
		if bid.contains("dash") or bid.contains("blazing"):
			modifiers["dash_nova_dmg"] += 38.0
		if bid.contains("lightning") or bid.contains("indra"):
			modifiers["chain_lightning_dmg"] += 26.0
			modifiers["attack_speed_mult"] += 0.08
		if bid.contains("crit") or bid.contains("third_eye"):
			modifiers["crit_chance"] += 0.14
		if bid.contains("deflect") or bid.contains("varuna") or bid.contains("tidal"):
			modifiers["dash_deflect"] = true
			modifiers["posture_mult"] += 0.18
		if bid.contains("breaker") or bid.contains("sovereign") or bid.contains("heavy"):
			modifiers["posture_mult"] += 0.28
			modifiers["damage_mult"] += 0.15

	for fid in owned_forge_ids:
		if fid == "forge_twin_cleave":
			modifiers["arc_bonus"] += 0.35
			modifiers["damage_mult"] += 0.15
		elif fid == "forge_solar_crater":
			modifiers["heavy_crater"] = true
			modifiers["damage_mult"] += 0.10
		elif fid == "forge_zero_parry":
			modifiers["parry_shockwave"] = true
		elif fid == "forge_riptide_spin":
			modifiers["pull_vortex"] = true
			modifiers["posture_mult"] += 0.30


func get_lantern_state() -> Dictionary:
	var toll: int = deaths * 2 + int(rage_uses / 2)
	if toll <= 1:
		return {
			"state": "warm",
			"label": "WARM OCHRE FLAME",
			"color": Color("#f5b952"),
			"line": "“Get up. You owe a lot of people. Every time you fall, it costs me.”"
		}
	if toll <= 4:
		return {
			"state": "dim",
			"label": "DIMMING AMBER WICK",
			"color": Color("#d9823b"),
			"line": "“Again? My years are in that wick, Rudra. Stand up and LOOK this time.”"
		}
	return {
		"state": "cool",
		"label": "COOL PALE EMBER",
		"color": Color("#7ea8cc"),
		"line": "“(Whispering) The flame is almost cold. Climb the mountain and finish it.”"
	}


func get_next_look_clue_for_room(room_idx: int) -> Dictionary:
	var mapped_id := room_idx
	if room_idx >= 5 and room_idx <= 7:
		mapped_id = 3 if room_idx == 6 else (5 if room_idx == 7 else 2)
	elif room_idx == 8:
		mapped_id = 5
	var clues: Array = CombatConstants.story_data.get("act1LookObjects", [])
	for c in clues:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("chamberId", -1)) == mapped_id and not looks_found.has(str(c.get("id", ""))):
			return c
	return {}
