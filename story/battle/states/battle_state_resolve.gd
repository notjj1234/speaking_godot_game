## Applies the chosen action, then: victory, the next member, or the monsters.
class_name BattleStateResolve
extends BattleState


func enter() -> void:
	_run()


func _run() -> void:
	var actor := battle.current_actor()
	await battle.resolve_action(actor, battle.pending_cmd, battle.pending_result)
	battle.pending_result = {}
	if battle.outcome == "fled":
		go("End")
		return
	if battle.living_foes().is_empty():
		go("Victory")
		return
	if battle.advance_actor():
		go("Choose")
	else:
		go("EnemyTurn")
