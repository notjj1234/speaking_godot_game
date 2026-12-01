## "A Mud Slime appears!" then the first round (a first strike skips the
## monsters' first turn: the party simply acts first, as always).
class_name BattleStateIntro
extends BattleState


func enter() -> void:
	_run()


func _run() -> void:
	var names := battle.foes.map(func(f): return str(f.data.name))
	var text := "%s appears!" % names[0] if names.size() == 1 else "%s and %s appear!" % [", ".join(names.slice(0, -1)), names[-1]]
	if battle.first_strike:
		text += " You strike first!"
	await battle.say(text, 1.1)
	battle.begin_round()
	if battle.first_strike:
		# A free hit before anyone moves.
		var foe := battle.target_foe()
		if not foe.is_empty():
			await battle.damage_foe(foe, maxi(1, StoryParty.attack_of(battle.fighters[0]) / 2), false)
	go("Choose")
