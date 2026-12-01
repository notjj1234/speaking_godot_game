## The current party member's turn: command chips, and the mic listens so
## the player can simply say the action ("I hit the slime" = Attack at T2).
## A tap goes to Speak (say the phrase); a spoken match goes to Resolve.
class_name BattleStateChoose
extends BattleState

var _listening := false
var _cmds: Array = []


func enter() -> void:
	var actor := battle.current_actor()
	if actor.is_empty():
		go("EnemyTurn")
		return
	battle.pending_item = ""
	_cmds = StoryParty.commands(str(actor.id))
	if not battle.any_talkable():
		_cmds.erase("cmd_talk")
	if battle.boss:
		_cmds.erase("cmd_run")
	var hero := str(actor.id) == "hero"
	var who := StoryParty.display_name(str(actor.id))
	battle.set_turn_label(("Your" if hero else who + "'s") + " turn - tap or say an action")
	battle.say("What will %s do?" % ("you" if hero else who), 0.01)
	battle.show_commands(_cmds, _on_pick)
	_start_listening()


func exit() -> void:
	super()
	_stop_listening()
	battle.set_turn_label("")


func _on_pick(cmd: String) -> void:
	if state_machine.current != self:
		return
	battle.pending_cmd = cmd
	if cmd == "cmd_item":
		_stop_listening()
		var any := battle.show_items(_on_item)
		if not any:
			battle.say("The bag is empty.", 0.01)
		return
	go("Speak")


func _on_item(path: String) -> void:
	if state_machine.current != self:
		return
	if path == "":
		battle.show_commands(_cmds, _on_pick)
		_start_listening()
		return
	battle.pending_item = path
	go("Speak")


## Voice: the best tier any command was said in.
func hear(text: String) -> void:
	# One result per listen (native); process() starts the next listen.
	_listening = false
	if state_machine.current != self or next != null:
		return
	var best_cmd := ""
	var best_tier := -1
	var vars := {"foe": battle.foe_noun()}
	for cmd in _cmds:
		if cmd == "cmd_item":
			continue
		var t := StorySpeechRunner.tier_in(str(cmd), text, battle.min_tier, vars)
		if t > best_tier:
			best_tier = t
			best_cmd = str(cmd)
	if best_cmd == "":
		return
	battle.pending_cmd = best_cmd
	battle.pending_result = {"passed": true, "tier": best_tier, "score": 100, "by_tile": false,
		"tries_used": 1, "heard": text}
	StoryCurriculum.record(best_cmd, battle.pending_result)
	var tracker := get_node_or_null("/root/WordTracker")
	if tracker:
		tracker.add_spoken_word(StoryWords.display(best_cmd, best_tier, vars))
	go("Resolve")


func _start_listening() -> void:
	var stt = get_node_or_null("/root/STTManager")
	if stt == null or not stt.is_speech_available():
		return
	if not stt.listening_completed.is_connected(hear):
		stt.listening_completed.connect(hear)
	if not stt.error.is_connected(_on_error):
		stt.error.connect(_on_error)
	_listening = true
	if OS.has_feature("web") and stt.has_method("begin_challenge_listen"):
		stt.begin_challenge_listen()
	else:
		stt.listen()


func _stop_listening() -> void:
	var stt = get_node_or_null("/root/STTManager")
	if stt == null:
		return
	if stt.listening_completed.is_connected(hear):
		stt.listening_completed.disconnect(hear)
	if stt.error.is_connected(_on_error):
		stt.error.disconnect(_on_error)
	if _listening:
		_listening = false
		if OS.has_feature("web") and stt.has_method("end_challenge_listen"):
			stt.end_challenge_listen()
		else:
			stt.stop()


func _on_error(code) -> void:
	if state_machine.current != self:
		return
	_listening = false
	if str(code) == "-1":
		return
	await get_tree().create_timer(0.5, true, false, true).timeout
	if state_machine.current == self and not _listening:
		_start_listening()


## Keeps listening after each heard phrase that wasn't a command.
func process(delta: float) -> BattleState:
	var n := super(delta)
	if n == null and not _listening and state_machine.current == self:
		var stt = get_node_or_null("/root/STTManager")
		if stt and stt.is_speech_available() and not stt.mic_held() \
				and battle.runner != null and not battle.runner.is_active():
			_start_listening()
	return n
