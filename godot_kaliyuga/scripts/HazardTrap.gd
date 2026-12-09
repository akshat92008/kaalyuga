extends Node3D
class_name HazardTrap

## Hades Hand-Painted Isometric Agni Lotus / Spike Pressure-Plate Trap
## Uses extracted painted_traps_2x2.png (0: idle, 1: priming, 2: spikes, 3: agni lotus flame)

var radius: float = 1.65
var kind: String = "agni_vent" # "agni_vent" | "iron_spikes"
var armed: bool = false
var arm_timer: float = 0.0
var cooldown_timer: float = 0.0
var _trap_sprite: Sprite3D


func _ready() -> void:
	_trap_sprite = Sprite3D.new()
	var tex := AssetCache.get_tex("res://assets/vfx/painted_traps_2x2.png")
	if tex:
		_trap_sprite.texture = tex
		_trap_sprite.hframes = 2
		_trap_sprite.vframes = 2
		_trap_sprite.frame = 0
		_trap_sprite.pixel_size = 3.2 / float(maxi(1, tex.get_width() / 2))
	_trap_sprite.shaded = false
	_trap_sprite.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_trap_sprite.position = Vector3(0, 0.04, 0)
	add_child(_trap_sprite)


func _physics_process(delta: float) -> void:
	if cooldown_timer > 0.0:
		cooldown_timer -= delta
		if cooldown_timer <= 2.15 and _trap_sprite and _trap_sprite.frame != 0:
			_trap_sprite.frame = 0
			_trap_sprite.modulate = Color.WHITE
		return

	if armed:
		arm_timer -= delta
		if _trap_sprite:
			var pulse := 0.78 + 0.22 * sin(arm_timer * 30.0)
			_trap_sprite.modulate = Color(1.15, 0.72 + 0.35 * pulse, 0.55)
		if arm_timer <= 0.0:
			_detonate()
		return

	var stepped := false
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.global_position.distance_to(global_position) <= radius:
		stepped = true
	if not stepped:
		for e_raw in get_tree().get_nodes_in_group("enemies"):
			var e := e_raw as Node3D
			if e and is_instance_valid(e) and e.global_position.distance_to(global_position) <= radius:
				stepped = true
				break
	if stepped:
		armed = true
		arm_timer = 0.52
		if _trap_sprite:
			_trap_sprite.frame = 1


func _detonate() -> void:
	armed = false
	cooldown_timer = 2.6
	if _trap_sprite:
		_trap_sprite.frame = 3 if kind == "agni_vent" else 2
		_trap_sprite.modulate = Color.WHITE
	VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#ff5a28") if kind == "agni_vent" else Color("#d4a548"), radius * 1.4, 0.32)
	VfxBurstFactory.spawn_element_sparks(get_parent(), global_position + Vector3(0, 0.5, 0), Color("#ffaa3b"), 14)

	var p := get_tree().get_first_node_in_group("player") as RudraPlayer
	if p and p.global_position.distance_to(global_position) <= radius * 1.15:
		p.receive_enemy_attack(null, 18.0, "unblockable")

	for e_raw in get_tree().get_nodes_in_group("enemies"):
		var e := e_raw as Node3D
		if e and is_instance_valid(e) and e.global_position.distance_to(global_position) <= radius * 1.3 and e.has_method("receive_player_hit"):
			e.receive_player_hit(58.0, 70.0, (e.global_position - global_position).normalized() * 6.0, "agni", true)
