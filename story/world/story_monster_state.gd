## Base state for StoryMonster (instance vars, like EnemyState).
class_name StoryMonsterState
extends Node

var monster: StoryMonster
var state_machine: StoryMonsterStateMachine


func init() -> void:
	pass


func enter() -> void:
	pass


func exit() -> void:
	pass


func process(_delta: float) -> StoryMonsterState:
	return null


func physics(_delta: float) -> StoryMonsterState:
	return null


func near_player() -> bool:
	return monster.can_chase() and monster.global_position.distance_to(monster.player_pos()) < monster.chase_radius
