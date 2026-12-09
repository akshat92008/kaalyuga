extends Node
class_name AggressionDirector

## Hades / Arkham Aggression Token System
## Ensures at most 2 melee + 1 ranged enemy wind up attacks at the same instant
## so combat stays fair, readable, and parryable.

var _melee_holders: Array[Node] = []
var _ranged_holders: Array[Node] = []


func request_token(enemy: Node, is_ranged: bool = false) -> bool:
	_prune()
	var list := _ranged_holders if is_ranged else _melee_holders
	if list.has(enemy):
		return true
	var cap := CombatConstants.REGION1_MAX_RANGED_TOKENS if is_ranged else CombatConstants.REGION1_MAX_MELEE_TOKENS
	if list.size() >= cap:
		return false
	list.append(enemy)
	return true


func release_token(enemy: Node) -> void:
	_melee_holders.erase(enemy)
	_ranged_holders.erase(enemy)


func _prune() -> void:
	_melee_holders = _melee_holders.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	_ranged_holders = _ranged_holders.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
