## Every living monster acts. From chapter 2, a monster with questions may
## ask one instead of a plain attack; a fitting answer halves the hit.
class_name BattleStateEnemyTurn
extends BattleState

const QUESTION_CHANCE := 0.4


func enter() -> void:
	_run()


func _run() -> void:
	for foe in battle.living_foes():
		var targets := battle.living_fighters()
		if targets.is_empty():
			break
		var target: Dictionary = targets[randi() % targets.size()]
		var guard := 1.0
		var qs: Array = foe.data.get("questions", [])
		if not qs.is_empty() and StoryState.chapter >= 2 and randf() < QUESTION_CHANCE \
				and StoryWords.has(str(qs[0].word)):
			var q: Dictionary = qs[randi() % qs.size()]
			await battle.say("%s asks: \"%s\"" % [foe.data.name, q.ask], 1.2)
			var res: Dictionary = await battle.speak(str(q.word), "Answer: %s" % q.ask)
			if bool(res.get("passed", false)):
				guard = 0.5 if not bool(res.get("by_tile", false)) else 0.75
				await battle.say("Good answer! The attack is weaker.", 0.8)
		await battle.foe_attack(foe, target, guard)
	if battle.living_fighters().is_empty():
		go("Defeat")
		return
	battle.begin_round()
	go("Choose")
