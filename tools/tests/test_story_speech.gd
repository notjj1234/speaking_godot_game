extends Node
## Story mode M2: StoryWords, StoryCurriculum and StorySpeechRunner.
##   Godot --headless --path <copy> res://tools/tests/test_story_speech.tscn
## - every story phrase has an icon and only ASCII text
## - any tier >= the minimum passes and the highest one said counts
## - whole words only ("no" is not heard inside "know")
## - 3 misses fail; picture tiles pass (logged as a tile, not spoken)
## - no STT: tiles straight away
## - the suggested tier rises after 5 first-try passes, falls after 3 tiles
## - speech_challenge_active is set while open and cleared after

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


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	StoryState.reset()
	_test_table()
	var real_provider = STTManager.provider
	var fake := FakeStt.new()
	STTManager.add_child(fake)
	STTManager.provider = fake
	await _test_tiers()
	await _test_misses_and_tiles()
	await _test_curriculum()
	STTManager.provider = null
	await _test_no_stt()
	STTManager.provider = real_provider
	fake.queue_free()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_table() -> void:
	var ids := StoryWords.ids()
	_check("phrase table loads", ids.size() >= 60, str(ids.size()))
	var missing := []
	var non_ascii := []
	for id in ids:
		if not ResourceLoader.exists(StoryWords.ICON_DIR + StoryWords.icon_id(id) + ".png"):
			missing.append(id)
		for t in StoryWords.top_tier(id) + 1:
			for v in StoryWords.variants(id, t):
				for ch in str(v):
					if ch.unicode_at(0) > 126:
						non_ascii.append(v)
						break
	_check("every phrase has its icon", missing.is_empty(), str(missing))
	_check("phrases are ASCII", non_ascii.is_empty(), str(non_ascii))
	_check("{foe} filled", StoryWords.display("cmd_attack", 1, {"foe": "slime"}) == "Hit the slime")
	_check("lookalikes keep battle words apart",
		StoryWords.lookalikes("cmd_attack", 2).all(func(o): return StoryWords.topic_of(o) == "battle"))


func _start(id: String, opts: Dictionary = {}) -> StorySpeechRunner:
	var r := StorySpeechRunner.new()
	add_child(r)
	opts["auto_read"] = false
	r.run(id, opts)
	return r


func _say(r: StorySpeechRunner, text: String) -> Dictionary:
	var box := {"res": {}}
	r.finished.connect(func(res): box["res"] = res, CONNECT_ONE_SHOT)
	STTManager.listening_completed.emit(text)
	var timer := get_tree().create_timer(3.0, true, false, true)
	while box["res"].is_empty() and timer.time_left > 0.0:
		await get_tree().process_frame
	return box["res"]


func _test_tiers() -> void:
	var r := _start("cmd_attack", {"vars": {"foe": "slime"}})
	_check("challenge flag set while open", WordTracker.speech_challenge_active)
	_check("panel shows the T0 phrase", r.panel.target_text == "Attack", r.panel.target_text)
	var res := await _say(r, "um I hit the slime now")
	_check("T2 sentence passes", bool(res.get("passed")), str(res))
	_check("highest tier counts", int(res.get("tier", -1)) == 2, str(res))
	_check("challenge flag cleared", not WordTracker.speech_challenge_active)
	r.queue_free()

	r = _start("no")
	_check("no runner keeps listening", r.is_active())
	r.submit("i do not know")
	await _frames(3)
	_check("'no' not heard inside 'know'", r.is_active() and r.tries_left == 2, str(r.tries_left))
	res = await _say(r, "no thanks")
	_check("then 'no thanks' passes at T1", bool(res.get("passed")) and int(res.tier) == 1, str(res))
	r.queue_free()

	r = _start("cmd_attack", {"min_tier": 1, "vars": {"foe": "beetle"}})
	r.submit("attack")
	await _frames(3)
	_check("below the minimum tier is a miss", r.is_active() and r.tries_left == 2)
	res = await _say(r, "attack the beetle")
	_check("min tier phrase passes", bool(res.get("passed")) and int(res.tier) == 1, str(res))
	r.queue_free()


func _test_misses_and_tiles() -> void:
	var r := _start("bread")
	r.submit("banana")
	await _frames(2)
	_check("a miss offers picture tiles", r.panel.tile_texts().size() == 3, str(r.panel.tile_texts()))
	_check("tiles include the target", r.panel.tile_texts().has(r.target))
	var box := {"res": {}}
	r.finished.connect(func(res): box["res"] = res, CONNECT_ONE_SHOT)
	r.panel.tile_picked.emit(r.target)
	var timer := get_tree().create_timer(3.0, true, false, true)
	while box["res"].is_empty() and timer.time_left > 0.0:
		await get_tree().process_frame
	_check("right tile passes", bool(box.res.get("passed")) and bool(box.res.get("by_tile")), str(box.res))
	_check("tile pass counted as a tile", int(StoryState.words["bread"].get("tile", 0)) == 1)
	r.queue_free()

	r = _start("water")
	box = {"res": {}}
	r.finished.connect(func(res): box["res"] = res, CONNECT_ONE_SHOT)
	for i in 3:
		r.submit("zebra")
		await _frames(2)
	timer = get_tree().create_timer(3.0, true, false, true)
	while box["res"].is_empty() and timer.time_left > 0.0:
		await get_tree().process_frame
	_check("3 misses fail", not box.res.is_empty() and not bool(box.res.get("passed")), str(box.res))
	_check("fail power is half", StoryCurriculum.power_for(box.res) == 0.5)
	r.queue_free()


func _test_curriculum() -> void:
	StoryState.tier_pref = 0
	StoryState.curriculum = {}
	for i in 5:
		var r := _start("hello")
		await _say(r, "hello")
		r.queue_free()
	_check("tier rises after 5 first-try passes", StoryState.tier_pref == 1, str(StoryState.tier_pref))
	var r2 := _start("hello")
	_check("suggested tier shown", r2.panel.target_text == "Hello, friend", r2.panel.target_text)
	await _say(r2, "hello friend")
	r2.queue_free()
	for i in 3:
		StoryCurriculum.record("hello", {"passed": true, "by_tile": true, "tier": 0})
	_check("tier falls after 3 tile passes", StoryState.tier_pref == 0, str(StoryState.tier_pref))
	_check("hello is known", StoryCurriculum.is_known("hello"))
	StoryCurriculum.place(2)
	_check("placement to T2 for a sentence", StoryState.tier_pref == 2)


func _test_no_stt() -> void:
	StoryState.tier_pref = 0
	var r := _start("apple")
	_check("no STT: tiles straight away", r.panel.tile_texts().size() == 3)
	r.cancel()
	await _frames(2)
	_check("not cancellable unless asked", r.is_active())
	r.panel.tile_picked.emit(r.target)
	await get_tree().create_timer(1.5, true, false, true).timeout
	_check("tile closes it", not r.is_active())
	r.queue_free()
