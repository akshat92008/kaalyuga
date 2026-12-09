extends Area3D
class_name RangedProjectile

## Parryable & Varuna-Deflectable Cinder Acolyte Fire Orb

var direction: Vector3 = Vector3.FORWARD
var speed: float = 9.5
var damage: float = 16.0
var is_deflected: bool = false
var lifetime: float = 3.2
var _mesh: MeshInstance3D


func _ready() -> void:
	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.42
	col.shape = sp
	add_child(col)

	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	_mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ff5e36")
	_mesh.material_override = mat
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	global_position += direction * speed * delta

	if not is_deflected:
		var p := get_tree().get_first_node_in_group("player") as RudraPlayer
		if p and p.global_position.distance_to(global_position) < 1.1:
			# Varuna Dash Deflect OR Parry reflects right back!
			var can_deflect := (p.state == RudraPlayer.ActionState.PARRY) or (p.iframe_timer > 0.0 and bool(GameState.modifiers.get("dash_deflect", false)))
			if can_deflect:
				is_deflected = true
				direction = -direction
				speed *= 1.5
				damage *= 2.5
				if _mesh and _mesh.material_override is StandardMaterial3D:
					(_mesh.material_override as StandardMaterial3D).albedo_color = Color("#5ce6ff")
				VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#5ce6ff"), 1.8, 0.2)
				p.emit_signal("combat_callout", "ORB DEFLECTED!", Color("#5ce6ff"))
			else:
				p.receive_enemy_attack(null, damage, "parryable")
				VfxBurstFactory.spawn_element_sparks(get_parent(), global_position, Color("#ff6836"), 8)
				queue_free()
	else:
		for e_raw in get_tree().get_nodes_in_group("enemies"):
			var enemy := e_raw as Node3D
			if enemy and is_instance_valid(enemy) and enemy.global_position.distance_to(global_position) < 1.25:
				if enemy.has_method("receive_player_hit"):
					enemy.receive_player_hit(damage, 35.0, direction * 6.0, "varuna", true)
				VfxBurstFactory.spawn_ring_burst(get_parent(), global_position, Color("#5ce6ff"), 2.2, 0.25)
				queue_free()
				return
