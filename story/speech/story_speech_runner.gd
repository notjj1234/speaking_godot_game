## One story-mode speaking moment (docs/story_mode/PLAN.md §4 "Speech").
##
##   var runner := StorySpeechRunner.new(); add_child(runner)
##   runner.run("cmd_attack", {"min_tier": 0, "vars": {"foe": "slime"}})
##   var result: Dictionary = await runner.finished
##   # {passed, tier, score, by_tile, tries_used, heard, word, cancelled}
##
## Any tier at or above min_tier is accepted (the highest one matched wins);
## the shown phrase is the player's suggested tier. The flow mirrors the
## horde challenge (enemy.gd) without touching it: STT only through
## STTManager, substring + fuzzy (0.72) matching, the web partial rule (the
## same matching partial twice), the web phoneme pass (>= 75), 3 tries,
## picture tiles after a miss / mic error / 10 s of silence / no STT, never a
## failure on web silence, WordTracker.speech_challenge_active while open
## (Sfx silent, pause blocked), music ducked. Results feed StoryCurriculum and
## the shared Journal (WordTracker.add_spoken_word; tiles are not logged).
class_name StorySpeechRunner
extends Node

signal finished(result: Dictionary)

const MAX_TRIES := 3
const TILES_AFTER_SEC := 10.0
const TILE_COUNT := 3
const PASS_SCORE := 75.0
const FEEDBACK_SEC := 0.7
const RELISTEN_SEC := 0.4
const STT_ERRORS_BEFORE_TILES := 3
const MIC_DENIED := -1

var word_id := ""
var vars: Dictionary = {}
var min_tier := 0
var shown_tier := 0
var target := ""
var tries_left := 0
var panel: StorySpeechPanel
## Tests read these.
var last_heard := ""

var _active := false
var _voice := false
var _in_flight := false
var _last_partial := ""
var _tile_token := 0
var _listen_token := 0
var _error_streak := 0
var _tiles_on := false
var _listening := false
var _cancellable := false
var _record := true
var _finishing := false
var _heading := "Say it!"


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return _active


## True from run() until `finished` is emitted (includes the feedback beat).
func is_busy() -> bool:
	return _active or _finishing


## opts: min_tier (0), vars ({}), heading ("Say it!"), auto_read (true at T0),
## cancellable (false), record (true: curriculum + Journal).
func run(id: String, opts: Dictionary = {}) -> void:
	if _active:
		push_warning("StorySpeechRunner: already running")
		return
	word_id = id
	vars = opts.get("vars", {})
	min_tier = clampi(int(opts.get("min_tier", 0)), 0, StoryWords.top_tier(id))
	_cancellable = bool(opts.get("cancellable", false))
	_record = bool(opts.get("record", true))
	shown_tier = StoryCurriculum.suggested_tier(id, min_tier)
	target = StoryWords.display(id, shown_tier, vars)
	tries_left = MAX_TRIES
	_active = true
	_error_streak = 0
	_last_partial = ""
	_tiles_on = false
	last_heard = ""

	panel = StorySpeechPanel.new()
	add_child(panel)
	_heading = str(opts.get("heading", "Say it!"))
	panel.open(target, StoryWords.icon(id), _heading, shown_tier)
	panel.tile_picked.connect(_on_tile)
	panel.listen_pressed.connect(_on_listen_pressed)
	panel.speak_pressed.connect(_on_speak_pressed)
	panel.typed_submitted.connect(submit)
	panel.tier_nudged.connect(_on_nudge)
	panel.cancel_pressed.connect(cancel)

	var tracker := get_node_or_null("/root/WordTracker")
	if tracker:
		tracker.speech_challenge_active = true
	var music := get_node_or_null("/root/MusicManager")
	if music:
		music.set_ducked(true)
	_set_challenge_mic(true)

	var stt = _stt()
	_voice = stt != null and stt.is_speech_available()
	if _voice:
		_connect_stt()
	_refresh_tools()
	panel.set_tries(tries_left, MAX_TRIES)
	if not _voice:
		_offer_tiles()
		return
	_schedule_tiles()
	var auto_read := bool(opts.get("auto_read", shown_tier == 0))
	if auto_read and _read_aloud():
		return
	_listen()


## Ends without a result being counted (the player pressed Back).
func cancel() -> void:
	if not _active or not _cancellable:
		return
	_finish({"passed": false, "tier": shown_tier, "score": -1, "by_tile": false, "cancelled": true})


## Judges a transcript (STT, developer typing, tests).
func submit(text: String) -> void:
	if not _active or _in_flight:
		return
	_in_flight = true
	await _judge(text, false)
	_in_flight = false


# --- judging -----------------------------------------------------------------

## The highest tier (>= min_tier) any of whose variants is in `heard`, or -1.
func match_tier(heard: String) -> int:
	return tier_in(word_id, heard, min_tier, vars)


## Static form (the battle's command listener uses it): whole words only, so
## "no" is not heard inside "know"; then the fuzzy pass (0.72).
static func tier_in(id: String, heard: String, from_tier: int, fill_vars: Dictionary) -> int:
	var h := normalize(heard)
	if h.is_empty():
		return -1
	for t in range(StoryWords.top_tier(id), from_tier - 1, -1):
		for v in StoryWords.variants(id, t, fill_vars):
			var n := normalize(str(v))
			if n.is_empty():
				continue
			if (" %s " % n) in (" %s " % h) 					or PhoneticMatcher.transcript_contains_fuzzy(h, n, PhoneticMatcher.FUZZY_MIN_SIMILARITY):
				return t
	return -1


func _judge(text: String, by_tile: bool) -> void:
	last_heard = text
	panel.set_heard(text, "I heard:")
	var t := match_tier(text)
	if t >= 0:
		_pass(t, 100, by_tile)
		return
	var score := -1.0
	if OS.has_feature("web") and not by_tile:
		score = await _score_web()
	if score >= PASS_SCORE:
		_pass(shown_tier, int(round(score)), false)
		return
	_miss()


func _pass(tier: int, score: int, by_tile: bool) -> void:
	_finish({"passed": true, "tier": tier if not by_tile else min_tier, "score": score, "by_tile": by_tile})


func _miss() -> void:
	tries_left -= 1
	if tries_left <= 0:
		_finish({"passed": false, "tier": shown_tier, "score": -1, "by_tile": false})
		return
	_play_cue(&"wrong")
	panel.set_status("Not quite. %d %s left." % [tries_left, "try" if tries_left == 1 else "tries"])
	_offer_tiles()
	if _voice:
		_listen()


func _finish(result: Dictionary) -> void:
	if not _active:
		return
	_active = false
	_finishing = true
	result["word"] = word_id
	result["heard"] = last_heard
	result["tries_used"] = MAX_TRIES - tries_left + (1 if bool(result.get("passed", false)) else 0)
	result["cancelled"] = bool(result.get("cancelled", false))
	_end_io()
	var cancelled: bool = result["cancelled"]
	if not cancelled:
		if bool(result.passed):
			panel.set_status(("Good!" if bool(result.by_tile) else "Great!") \
				+ (" (%d)" % int(result.score) if int(result.score) >= 0 and int(result.score) < 100 else ""), true)
			_play_cue(&"correct")
		else:
			panel.set_status("Keep practising - you will get it!")
			_play_cue(&"wrong")
		if _record:
			StoryCurriculum.record(word_id, result)
			if bool(result.passed) and not bool(result.by_tile):
				var tracker := get_node_or_null("/root/WordTracker")
				if tracker:
					tracker.add_spoken_word(StoryWords.display(word_id, int(result.tier), vars))
		panel.set_tiles([])
		panel.set_tools(false, false, false, false, false)
		await get_tree().create_timer(FEEDBACK_SEC, true, false, true).timeout
	_restore()
	if is_instance_valid(panel):
		panel.queue_free()
	panel = null
	_finishing = false
	finished.emit(result)


# --- speech I/O ----------------------------------------------------------------

func _listen() -> void:
	if not _active or not _voice:
		return
	var stt = _stt()
	if stt == null:
		return
	_listening = true
	panel.set_listening(true)
	_begin_capture()
	if OS.has_feature("web") and stt.has_method("begin_challenge_listen"):
		stt.begin_challenge_listen()
	else:
		stt.listen()


func _stop_listening() -> void:
	var stt = _stt()
	if stt:
		if OS.has_feature("web") and stt.has_method("end_challenge_listen"):
			stt.end_challenge_listen()
		else:
			stt.stop()
	_listening = false
	if panel:
		panel.set_listening(false)


func _on_listening_completed(result: String) -> void:
	_listening = false
	if panel:
		panel.set_listening(false)
	_error_streak = 0
	submit(result)


func _on_partial(partial: String) -> void:
	if not _active or _in_flight:
		return
	panel.set_heard(partial)
	if not OS.has_feature("web"):
		return
	var n := normalize(partial)
	if match_tier(n) >= 0:
		if n == _last_partial:
			_last_partial = ""
			submit(partial)
			return
		_last_partial = n
	else:
		_last_partial = ""


func _on_stt_error(code) -> void:
	if not _active:
		return
	_listening = false
	panel.set_listening(false)
	var c := int(code) if (code is int or (code is String and str(code).is_valid_int())) else MIC_DENIED
	if c == MIC_DENIED:
		print("⚠️ StorySpeechRunner: mic refused, offering tiles")
		_voice = false
		_refresh_tools()
		_offer_tiles()
		return
	_error_streak += 1
	if _error_streak >= STT_ERRORS_BEFORE_TILES:
		_offer_tiles()
	# Web never fails on silence: keep listening.
	await get_tree().create_timer(RELISTEN_SEC, true, false, true).timeout
	if _active and not _listening:
		_listen()


func _on_speak_pressed() -> void:
	if _active and _voice and not _listening:
		_listen()


## Listen: the mic stops, the phrase is read aloud, then listening resumes.
func _on_listen_pressed() -> void:
	if not _active:
		return
	_read_aloud()


func _read_aloud() -> bool:
	var tts := get_node_or_null("/root/TTSManager")
	if tts == null or not tts.is_available():
		return false
	if _listening:
		_stop_listening()
	_abandon_capture()
	_listen_token += 1
	var token := _listen_token
	if not tts.speak(target):
		_listen()
		return false
	tts.speech_finished.connect(func():
		if token == _listen_token and _active and not _listening:
			_listen(), CONNECT_ONE_SHOT)
	return true


func _on_tile(text: String) -> void:
	if not _active or _in_flight:
		return
	if normalize(text) == normalize(target):
		last_heard = text
		_pass(min_tier, -1, true)
		return
	_in_flight = true
	last_heard = text
	_miss()
	_in_flight = false


func _on_nudge(delta: int) -> void:
	if not _active:
		return
	StoryCurriculum.nudge_tier(delta)
	var t := StoryCurriculum.suggested_tier(word_id, min_tier)
	if t == shown_tier:
		return
	shown_tier = t
	target = StoryWords.display(word_id, shown_tier, vars)
	panel.open(target, StoryWords.icon(word_id), _heading, shown_tier)
	panel.set_tries(tries_left, MAX_TRIES)
	if _tiles_on:
		_tiles_on = false
		_offer_tiles()


func _schedule_tiles() -> void:
	_tile_token += 1
	var token := _tile_token
	await get_tree().create_timer(TILES_AFTER_SEC, true, false, true).timeout
	if token == _tile_token and _active:
		_offer_tiles()


func _offer_tiles() -> void:
	if not _active or _tiles_on:
		return
	_tiles_on = true
	var opts: Array = [{"text": target, "icon": StoryWords.icon(word_id)}]
	for other in StoryWords.lookalikes(word_id, TILE_COUNT - 1):
		var t := mini(shown_tier, StoryWords.top_tier(other))
		opts.append({"text": StoryWords.display(other, t, vars), "icon": StoryWords.icon(other)})
	opts.shuffle()
	panel.set_tiles(opts)
	_refresh_tools()


func _refresh_tools() -> void:
	var tts := get_node_or_null("/root/TTSManager")
	var hud := get_node_or_null("/root/PlayerHud")
	var typed: bool = hud != null and bool(hud.get("typed_test_input"))
	panel.set_tools(tts != null and tts.is_available(), _voice, typed,
		StoryWords.top_tier(word_id) > min_tier, _cancellable)


# --- web phoneme pass (pattern from enemy.gd) -----------------------------------

func _scorer():
	if not OS.has_feature("web"):
		return null
	var pm := get_node_or_null("/root/PronunciationManager")
	return pm.get_scorer() if pm else null


func _begin_capture() -> void:
	var scorer = _scorer()
	if scorer == null or not scorer.is_available():
		return
	var pm := get_node_or_null("/root/PronunciationManager")
	if pm == null or pm.phonemes_for(target).is_empty():
		return
	if not scorer.is_capturing():
		scorer.begin_capture()


func _abandon_capture() -> void:
	var scorer = _scorer()
	if scorer != null and scorer.is_capturing():
		scorer.abandon_capture()


func _score_web() -> float:
	var scorer = _scorer()
	if scorer == null or not scorer.is_available() or not scorer.is_capturing():
		return -1.0
	var pm := get_node_or_null("/root/PronunciationManager")
	var phonemes: String = pm.phonemes_for(target) if pm else ""
	if phonemes.is_empty():
		scorer.abandon_capture()
		return -1.0
	var done := {"ok": false}
	scorer.end_capture_and_score(phonemes, func(_r: Dictionary) -> void: done["ok"] = true)
	if not done["ok"]:
		var timer := get_tree().create_timer(6.0, true, false, true)
		while not done["ok"] and timer.time_left > 0.0:
			await get_tree().process_frame
	return float(scorer.last_result.get("score", -1))


# --- plumbing ------------------------------------------------------------------

func _connect_stt() -> void:
	var stt = _stt()
	if stt == null:
		return
	_disconnect_stt()
	stt.listening_completed.connect(_on_listening_completed)
	stt.partial_transcript.connect(_on_partial)
	stt.error.connect(_on_stt_error)


func _disconnect_stt() -> void:
	var stt = _stt()
	if stt == null:
		return
	if stt.listening_completed.is_connected(_on_listening_completed):
		stt.listening_completed.disconnect(_on_listening_completed)
	if stt.partial_transcript.is_connected(_on_partial):
		stt.partial_transcript.disconnect(_on_partial)
	if stt.error.is_connected(_on_stt_error):
		stt.error.disconnect(_on_stt_error)


func _end_io() -> void:
	_tile_token += 1
	_listen_token += 1
	if _listening or _voice:
		_stop_listening()
	_disconnect_stt()
	_abandon_capture()


func _restore() -> void:
	var tracker := get_node_or_null("/root/WordTracker")
	if tracker:
		tracker.speech_challenge_active = false
	var music := get_node_or_null("/root/MusicManager")
	if music:
		music.set_ducked(false)
	_set_challenge_mic(false)


func _exit_tree() -> void:
	if _active:
		_active = false
		_end_io()
		_restore()


func _set_challenge_mic(on: bool) -> void:
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if on and node.has_method("begin_challenge_mic"):
			node.begin_challenge_mic()
		elif not on and node.has_method("end_challenge_mic"):
			node.end_challenge_mic()


## Feedback cues play through Sfx after speech_challenge_active is cleared.
func _play_cue(cue: StringName) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	var tracker := get_node_or_null("/root/WordTracker")
	var was: bool = tracker != null and tracker.speech_challenge_active
	if tracker:
		tracker.speech_challenge_active = false
	sfx.play(cue)
	if tracker and _active:
		tracker.speech_challenge_active = was


func _stt():
	return get_node_or_null("/root/STTManager")


static func normalize(text: String) -> String:
	var cleaned := ""
	for i in text.length():
		var ch := text.substr(i, 1).to_lower()
		var code := ch.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			cleaned += ch
		elif ch == " " or ch == "\t" or ch == "\n" or ch == "-":
			cleaned += " "
		# apostrophes vanish: "don't" -> "dont"
	return " ".join(cleaned.split(" ", false))
