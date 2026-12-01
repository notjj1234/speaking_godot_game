extends Node
## Story mode M4: the turn-based battle.
##   Godot --headless --path <copy> res://tools/tests/test_story_battle.tscn
## - the world pauses under the battle; pause stays blocked; all restored after
## - saying an action while the chips are up resolves it at that tier
## - tap, then say the phrase; the tier sets the damage
## - victory gives XP and coins; Talk ends a fight in peace; Run escapes
## - a defeated party is healed and the outcome is "lost"

const FakeStt := preload("res://tools/tests/fake_stt_provider.gd")

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _wait(cond: Callable, limit: float = 8.0) -> bool:
	var timer := get_tree().create_timer(limit, true, false, true)
	while timer.time_left > 0.0:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _state(b: BattleScreen) -> String:
	return str(b.machine.current.name) if is_instance_valid(b) and b.machine and b.machine.current else ""


func _run() -> void:
	StoryState.reset()
	StoryParty.ensure_hero()
	var fake := FakeStt.new()
	STTManager.add_child(fake)
	var real = STTManager.provider
	STTManager.provider = fake
	await _test_voice_attack()
	await _test_tap_attack()
	await _test_talk()
	await _test_run()
	await _test_defeat()
	STTManager.provider = real
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _start(id: String) -> Dictionary:
	var box := {"outcome": ""}
	var b := BattleScreen.start(self, id)
	b.finished.connect(func(o): box["outcome"] = o)
	box["b"] = b
	return box


func _test_voice_attack() -> void:
	PlayerManager.bonfire_points = 0
	var box := _start("slime_one")
	var b: BattleScreen = box.b
	await get_tree().process_frame
	_check("world paused under the battle", get_tree().paused)
	_check("pause blocked (challenge flag on)", WordTracker.speech_challenge_active)
	_check("reaches the command turn", await _wait(func(): return _state(b) == "Choose"))
	_check("command chips shown", b.command_chip("cmd_attack") != null)
	var foe: Dictionary = b.foes[0]
	var hp_before := int(foe.hp)
	STTManager.listening_completed.emit("I hit the slime")
	_check("spoken action resolves", await _wait(func(): return int(foe.hp) < hp_before))
	_check("T2 damage (atk 4 x 1.5 = 6ish)", hp_before - int(foe.hp) >= 5, str(hp_before - int(foe.hp)))
	await _wait(func(): return _state(b) == "Choose" or box.outcome != "", 12.0)
	if box.outcome == "":
		STTManager.listening_completed.emit("attack the slime")
	_check("battle won", await _wait(func(): return box.outcome == "won", 12.0), str(box.outcome))
	_check("world unpaused after", not get_tree().paused)
	_check("challenge flag cleared after", not WordTracker.speech_challenge_active)
	_check("coins rewarded", PlayerManager.bonfire_points >= 2, str(PlayerManager.bonfire_points))
	_check("xp rewarded", int(StoryParty.member("hero").xp) > 0 or int(StoryParty.member("hero").level) > 1)


func _test_tap_attack() -> void:
	var box := _start("beetle_one")
	var b: BattleScreen = box.b
	await _wait(func(): return _state(b) == "Choose")
	var foe: Dictionary = b.foes[0]
	var hp_before := int(foe.hp)
	b.machine.current._on_pick("cmd_attack")
	_check("tap opens the speech panel", await _wait(func(): return b.runner.is_active()))
	STTManager.listening_completed.emit("attack")
	_check("T0 phrase resolves the attack", await _wait(func(): return int(foe.hp) < hp_before))
	# Finish it quickly.
	foe["hp"] = 1
	await _wait(func(): return _state(b) == "Choose" or box.outcome != "", 12.0)
	if box.outcome == "":
		STTManager.listening_completed.emit("hit the beetle")
	await _wait(func(): return box.outcome != "", 12.0)
	_check("tap path battle ends", box.outcome == "won", str(box.outcome))


func _test_talk() -> void:
	var box := _start("cutpurse")
	var b: BattleScreen = box.b
	await _wait(func(): return _state(b) == "Choose")
	_check("talk offered for a talkable monster", b.command_chip("cmd_talk") != null)
	b.machine.current._on_pick("cmd_talk")
	_check("talk asks for the monster's word", await _wait(func(): return b.runner.is_active() and b.runner.word_id == "hungry", 6.0))
	STTManager.listening_completed.emit("are you hungry")
	_check("talking ends in peace", await _wait(func(): return box.outcome == "peace", 10.0), str(box.outcome))


func _test_run() -> void:
	var box := _start("slime_two")
	var b: BattleScreen = box.b
	await _wait(func(): return _state(b) == "Choose")
	STTManager.listening_completed.emit("run away")
	_check("saying run away escapes", await _wait(func(): return box.outcome == "fled", 8.0), str(box.outcome))


func _test_defeat() -> void:
	var hero := StoryParty.member("hero")
	hero["hp"] = 1
	var box := _start("varl")
	var b: BattleScreen = box.b
	await _wait(func(): return _state(b) == "Choose")
	_check("no run in a boss fight", b.command_chip("cmd_run") == null)
	STTManager.listening_completed.emit("defend")
	_check("defeat ends the battle", await _wait(func(): return box.outcome == "lost", 12.0), str(box.outcome))
	_check("party healed after defeat", int(StoryParty.member("hero").hp) == int(StoryParty.member("hero").max_hp))
