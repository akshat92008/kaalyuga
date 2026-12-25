extends Node

## Locked 60 Hz Hades × Sekiro Combat & Visual Spec Constants (from Unified Act I Bible & Blueprint)
const MOVE_SPEED: float = 7.4
const SPRINT_SPEED: float = 9.4
const ACCEL_FRAMES: int = 3
const DASH_DISTANCE: float = 4.6
const DASH_DURATION_FRAMES: int = 12
const DASH_IFRAMES: int = 11 # 183.4 ms @ 60 Hz

const PARRY_GUARD_FRAMES: int = 15
const PERFECT_PARRY_FRAMES: int = 10 # 166.7 ms @ 60 Hz (decays to 4f on spam)
const PARRY_MIN_FRAMES: int = 4
const INPUT_BUFFER_SEC: float = 0.22
const HEAVY_CHARGE_SEC: float = 0.28
const OVERCHARGE_RAJAS_SEC: float = 0.40
const RESTRAINT_SHEATHE_SEC: float = 0.60

const PLAYER_HURTBOX_SCALE: float = 0.88 # 12% narrower than model
const WEAPON_HITBOX_SCALE: float = 1.08  # +8% forgiving arc

## Camera (2.5D Hades Isometric)
const CAMERA_PITCH_DEG: float = 43.0
const CAMERA_FOV_DEG: float = 34.0
const CAMERA_PULLBACK_M: float = 13.5

## Aggression Token Caps (Prevents chaotic dogpiles)
const REGION1_MAX_MELEE_TOKENS: int = 2
const REGION1_MAX_RANGED_TOKENS: int = 1

## Deterministic Healing (Zero RNG droughts)
const PRANA_FLASK_HEAL_RATIO: float = 0.35
const PRE_BOSS_LOTUS_HEAL_RATIO: float = 0.40
const EXECUTION_HEAL_RATIO: float = 0.05
const EXECUTION_SAMYAMA_HEAL_RATIO: float = 0.08

## Canonical v7 Data Loaded From JSON
var story_data: Dictionary = {}
var hub_data: Dictionary = {}
var boons_data: Dictionary = {}


func _ready() -> void:
	if ProjectSettings.get_setting("application/run/main_scene") in ["res://sanctum/Sanctum.tscn", "res://bell/Sanctum.tscn"]:
		return
	story_data = _load_json("res://data/story_v7.json")
	hub_data = _load_json("res://data/hub_v7.json")
	boons_data = _load_json("res://data/boons_v7.json")


func _load_json(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		push_warning("Missing data file: " + res_path)
		return {}
	var txt := FileAccess.get_file_as_string(res_path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}
