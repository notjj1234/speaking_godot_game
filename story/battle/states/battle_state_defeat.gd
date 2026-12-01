## Everyone fell: no harsh penalty (the comeback theme). The party wakes at
## the last rest spot with full HP and keeps its coins (StorySession).
class_name BattleStateDefeat
extends BattleState


func enter() -> void:
	_run()


func _run() -> void:
	await battle.say("Everyone is too tired to fight...", 1.2)
	await battle.say("But every fall teaches something. Get up again!", 1.4)
	StoryParty.heal_all()
	battle.finish("lost")
