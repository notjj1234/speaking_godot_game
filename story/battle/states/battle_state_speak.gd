## A tapped command: say its phrase in the speech panel (item = the item's
## name, talk = the monster's talk word).
class_name BattleStateSpeak
extends BattleState


func enter() -> void:
	_run()


func _run() -> void:
	var actor := battle.current_actor()
	var who := StoryParty.display_name(str(actor.id))
	var cmd := battle.pending_cmd
	var word := cmd
	var heading := BattleScreen._command_label(cmd) if str(actor.id) == "hero" \
		else "%s: %s" % [who, BattleScreen._command_label(cmd)]
	if cmd == "cmd_item":
		word = "potion" if battle.pending_item.ends_with("potion.tres") else "apple"
		heading = "%s: say the item" % who
	elif cmd == "cmd_talk":
		var foe := battle._talk_target()
		if not foe.is_empty():
			await battle.say(str(foe.data.talk.get("hint", "")), 1.4)
			word = str(foe.data.talk.word)
			heading = "Talk to the %s" % foe.data.noun
	battle.pending_result = await battle.speak(word, heading)
	go("Resolve")
