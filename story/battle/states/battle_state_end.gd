## Leaving without a result (ran away).
class_name BattleStateEnd
extends BattleState


func enter() -> void:
	battle.finish(battle.outcome if battle.outcome != "" else "fled")
