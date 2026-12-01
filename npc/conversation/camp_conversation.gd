class_name CampConversation
extends Node
## Runs one camp conversation at a time (NPCs and the fire) as a small step
## machine: ASK what you want -> OFFER a price -> PRACTICE a phrase to close
## the deal. Options always show as lettered chips (A, B, C...). With a working
## mic a tap only opens the Say-it box and the spoken phrase confirms it; with
## no STT (or the mic denied) a tap acts at once and skips practice.
## The Smith's "Weapons" opens ARMORY: one chip per weapon (buy or switch).

enum Step { IDLE, ASK, OFFER, PRACTICE, ARMORY }

## A conversation opened (npc_id is "fire" for the camp fire).
signal started(npc_id: String)
signal purchase_made(offer_id: String, paid: int)
signal action_chosen(action_id: String)
signal ended

const WEB_SCORE_PASS := 75.0
const FALLBACK_AFTER_MISSES := 3
const FAREWELL_HOLD_SEC := 1.2
const RELISTEN_DELAY_SEC := 0.4
const MIC_DENIED := -1
## Same bar as enemy.gd: this many STT errors in a row means the mic is not
## working (e.g. Android permission error 9), so fall back to tap choices.
const STT_ERRORS_BEFORE_TAP := 3
const SAY_MISS_TEXT := "Not quite. Try again."
## How long a feedback cue lifts the mic's game-sound mute.
const CUE_LIFT_SEC := 0.8

var _active := false
var _leaving := false
var _step: int = Step.IDLE
var _voice := false
var _npc_id := ""
var _data: Dictionary = {}
var _on_end: Callable = Callable()
var _line := ""
var _offer_id := ""
var _target := ""
var _attempts := 0
## True while a practice attempt awaits its web score; results arriving then
## are dropped so one utterance never counts as two attempts.
var _scoring := false
var _clarify_index := 0
var _listening := false
var _audio_quieted_by_us := false
var _sfx_was_muted := false
var _cue_lifting := false
var _cue_lift_token := 0
var _fallback_shown := false
## The current answer came from a word tile (no first-try discount for it).
var _tile_pick := false
var _tiles_for := ""
var _error_streak := 0
var _token := 0
var _pending_choice := ""
var _say_misses := 0
## Bumped by every Listen press; a read-aloud that ends after a newer Listen
## (or after leaving) must not restart the mic.
var _listen_token := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("camp_conversation")


func _exit_tree() -> void:
	if _active:
		leave()


func start(npc_id: String, portrait: Texture, portrait_hframes: int, on_end: Callable) -> void:
	if _active:
		return
	_scoring = false
	var data := CampLines.npc(npc_id)
	if data.is_empty():
		print("❌ CampConversation: no lines for '%s'" % npc_id)
		return
	_active = true
	_leaving = false
	_token += 1
	_npc_id = npc_id
	_data = data
	_on_end = on_end
	_offer_id = ""
	_attempts = 0
	_clarify_index = 0
	_fallback_shown = false
	_error_streak = 0
	_pending_choice = ""
	var stt = _stt()
	_voice = stt != null and stt.is_speech_available()
	if stt:
		stt.listening_completed.connect(_on_listening_completed)
		stt.error.connect(_on_stt_error)
	if _is_web():
		_set_web_challenge_mic(true)
	if not DialogSystem.say_cancelled.is_connected(_on_say_cancelled):
		DialogSystem.say_cancelled.connect(_on_say_cancelled)
	if not DialogSystem.say_listen_pressed.is_connected(_on_say_listen):
		DialogSystem.say_listen_pressed.connect(_on_say_listen)
	if not DialogSystem.say_speak_pressed.is_connected(_on_speak_pressed):
		DialogSystem.say_speak_pressed.connect(_on_speak_pressed)
	if not DialogSystem.say_typed_submitted.is_connected(submit_transcript):
		DialogSystem.say_typed_submitted.connect(submit_transcript)
	if not DialogSystem.say_tile_picked.is_connected(_on_say_tile):
		DialogSystem.say_tile_picked.connect(_on_say_tile)
	DialogSystem.show_conversation(str(data.get("name", npc_id)), portrait, portrait_hframes, _on_dialog_closed)
	print("✅ CampConversation: talking to %s (%s)" % [npc_id, "voice" if _voice else "tap"])
	_step = Step.ASK
	started.emit(npc_id)
	var greet: Array = data.get("greet", ["..."])
	if _first_visit() and data.has("greet_first"):
		greet = data["greet_first"]
	_say(str(greet[randi() % greet.size()]))


## The tour, or a player who has never fallen in the horde: no "back from the
## dead" lines yet.
func _first_visit() -> bool:
	if TrainingState.tour_mode:
		return true
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker == null or not tracker.has_method("lifetime"):
		return false
	var life: Dictionary = tracker.lifetime()
	return int(life.get("runs", 0)) == 0


func is_active() -> bool:
	return _active


func step() -> int:
	return _step


func current_line() -> String:
	return _line


func voice_mode() -> bool:
	return _voice


## The option tapped in voice mode and waiting to be said, or "".
func pending_choice() -> String:
	return _pending_choice


## The single entry for STT results, the typed fallback and tests.
func submit_transcript(text: String) -> void:
	if not _active or _scoring:
		return
	_end_listen()
	_error_streak = 0
	var heard := text.strip_edges()
	if heard == "":
		# Never fail or advance on silence: just listen again.
		_listen()
		return
	DialogSystem.set_heard(heard)
	if _pending_choice != "":
		await _handle_pending(heard)
		return
	match _step:
		Step.ASK:
			_handle_ask(heard)
		Step.OFFER:
			_handle_offer(heard)
		Step.PRACTICE:
			_handle_practice(heard)
		Step.ARMORY:
			_handle_armory(heard)


## Tap-chip entry point. In voice mode a tap only opens (or retargets) the
## Say-it box; the spoken phrase confirms it in _handle_pending.
func choose(choice_id: String) -> void:
	if not _active:
		return
	if _voice:
		_open_say_box(choice_id)
		return
	_act_on(choice_id)


func _act_on(choice_id: String) -> void:
	match _step:
		Step.ASK:
			_pick_offer(choice_id)
		Step.OFFER:
			if choice_id == "yes" and _voice:
				_enter_practice()
			elif choice_id == "yes":
				_complete_purchase(false, -1.0)
			else:
				_back_to_ask(str(_data.get("anything_else", "")))
		Step.ARMORY:
			if choice_id == "back":
				_back_to_ask(str(_data.get("anything_else", "")))
			elif choice_id == "bye":
				_farewell()
			elif CampShop.weapon_id(choice_id) != "":
				_pick_weapon(CampShop.weapon_id(choice_id))


func leave() -> void:
	if not _active or _leaving:
		return
	_leaving = true
	_token += 1
	var stt = _stt()
	if stt:
		# Always: submit_transcript already cleared _listening, but the web
		# recognizer is continuous and keeps running after a final result.
		stt.stop()
		if stt.listening_completed.is_connected(_on_listening_completed):
			stt.listening_completed.disconnect(_on_listening_completed)
		if stt.error.is_connected(_on_stt_error):
			stt.error.disconnect(_on_stt_error)
	_end_listen()
	_hide_fallback()
	_abandon_scorer_capture()
	_clear_pending()
	if DialogSystem.say_cancelled.is_connected(_on_say_cancelled):
		DialogSystem.say_cancelled.disconnect(_on_say_cancelled)
	if DialogSystem.say_listen_pressed.is_connected(_on_say_listen):
		DialogSystem.say_listen_pressed.disconnect(_on_say_listen)
	if DialogSystem.say_speak_pressed.is_connected(_on_speak_pressed):
		DialogSystem.say_speak_pressed.disconnect(_on_speak_pressed)
	if DialogSystem.say_typed_submitted.is_connected(submit_transcript):
		DialogSystem.say_typed_submitted.disconnect(submit_transcript)
	if DialogSystem.say_tile_picked.is_connected(_on_say_tile):
		DialogSystem.say_tile_picked.disconnect(_on_say_tile)
	_listen_token += 1
	if _is_web():
		_set_web_challenge_mic(false)
	_step = Step.IDLE
	_active = false
	if DialogSystem.is_open and DialogSystem.is_conversation():
		DialogSystem.close()
	var callback := _on_end
	_on_end = Callable()
	if callback.is_valid():
		callback.call()
	_leaving = false
	print("✅ CampConversation: left %s" % _npc_id)
	ended.emit()


# --- steps ------------------------------------------------------------------

func _handle_ask(heard: String) -> void:
	var intents := {}
	var offers: Dictionary = _data.get("offers", {})
	for id in offers:
		intents[id] = offers[id].get("phrases", [])
	intents["bye"] = CampLines.BYE
	if _has_armory():
		# "Axe!" at the Smith goes straight to the axe.
		for id in WeaponCatalog.ids():
			if id != PlayerManager.equipped_weapon:
				intents[CampShop.WEAPON_PREFIX + id] = WeaponCatalog.get_weapon(id).phrases
	var talk: Array = _data.get("small_talk", [])
	for i in talk.size():
		intents["talk:%d" % i] = talk[i].get("expect", [])
	var intent := IntentMatcher.best_intent(heard, intents)
	if intent == "bye":
		_farewell()
	elif offers.has(intent):
		_pick_offer(intent)
	elif CampShop.weapon_id(intent) != "":
		_pick_weapon(CampShop.weapon_id(intent))
	elif intent.begins_with("talk:"):
		_say(str(talk[int(intent.substr(5))].get("reply", "")))
	else:
		var clarify: Array = _data.get("clarify", ["Say again?"])
		_say(str(clarify[_clarify_index % clarify.size()]))
		_clarify_index += 1


func _pick_offer(offer_id: String) -> void:
	var offers: Dictionary = _data.get("offers", {})
	if not offers.has(offer_id):
		_say(str(_data.get("anything_else", "")))
		return
	var offer: Dictionary = offers[offer_id]
	if offer.get("action", false):
		print("✅ CampConversation: action %s" % offer_id)
		leave()
		action_chosen.emit(offer_id)
		return
	if offer.get("menu", "") == "armory":
		_open_armory()
		return
	var refused := CampShop.refusal(offer_id)
	if refused != "":
		var refuse: Dictionary = _data.get("refuse", {})
		var line := str(refuse.get(refused, ""))
		if line == "":
			line = "Can't do that one right now."
		var why := {"broke": _broke_text(offer_id), "full": "Satchel full - Pip can sew a bigger one",
			"maxed": "Already maxed out"}
		_feedback(&"error", str(why.get(refused, "")), false)
		_back_to_ask(line)
		return
	_offer_id = offer_id
	_step = Step.OFFER
	_say(_offer_line())


func _offer_line() -> String:
	var wid := CampShop.weapon_id(_offer_id)
	if wid != "":
		return WeaponCatalog.get_weapon(wid).offer_line % CampShop.price(_offer_id)
	var offer: Dictionary = _data["offers"][_offer_id]
	return str(offer.get("offer", "%d coins. Deal?")) % CampShop.price(_offer_id)


# --- weapons (the Smith) ---------------------------------------------------

func _has_armory() -> bool:
	var offers: Dictionary = _data.get("offers", {})
	for id in offers:
		if offers[id].get("menu", "") == "armory":
			return true
	return false


func _open_armory() -> void:
	_step = Step.ARMORY
	_say(str(_data.get("armory_line", "Pick one.")))


func _handle_armory(heard: String) -> void:
	var intents := {"back": ["back", "go back", "never mind", "nothing"], "bye": CampLines.BYE}
	for id in WeaponCatalog.ids():
		if id != PlayerManager.equipped_weapon:
			intents[CampShop.WEAPON_PREFIX + id] = WeaponCatalog.get_weapon(id).phrases
	var intent := IntentMatcher.best_intent(heard, intents)
	if intent == "":
		_say(str(_data.get("armory_line", "Pick one.")))
		return
	_act_on(intent)


## Owned: switch for free. Not owned: the usual offer -> practice -> buy.
func _pick_weapon(id: String) -> void:
	var w := WeaponCatalog.get_weapon(id)
	if PlayerManager.owns_weapon(id):
		if PlayerManager.equipped_weapon == id:
			_back_to_ask(str(_data.get("holding", "")))
			return
		PlayerManager.equip_weapon(id)
		_feedback(&"accept", "Now holding: %s" % w.display_name, true)
		_back_to_ask(str(_data.get("switch", "")))
		return
	var offer_id := CampShop.WEAPON_PREFIX + id
	var refused := CampShop.refusal(offer_id)
	if refused != "":
		var refuse: Dictionary = _data.get("refuse", {})
		var line := str(refuse.get(refused, ""))
		_feedback(&"error", _broke_text(offer_id) if refused == "broke" else "Can't buy that", false)
		_back_to_ask(line if line != "" else "Can't do that one right now.")
		return
	_offer_id = offer_id
	_step = Step.OFFER
	_say(_offer_line())


## One chip per weapon except the one in his hand. No Back chip: the Leave
## button ends the talk (saying "back" still returns to the Smith's menu).
func _armory_choices() -> Array:
	var raw: Array = []
	for id in WeaponCatalog.ids():
		if id == PlayerManager.equipped_weapon:
			continue
		var w := WeaponCatalog.get_weapon(id)
		var label := "%s - %d coins" % [w.display_name, w.price]
		if PlayerManager.owns_weapon(id):
			label = "Use %s" % w.display_name
		raw.append({"id": CampShop.WEAPON_PREFIX + id, "label": label, "say": w.display_name, "icon": w.texture})
	return raw


func _handle_offer(heard: String) -> void:
	var answer := IntentMatcher.best_intent(heard, {"yes": CampLines.YES, "no": CampLines.NO})
	if answer == "yes":
		if _voice:
			_enter_practice()
		else:
			_complete_purchase(false, -1.0)
	elif answer == "no":
		_back_to_ask(str(_data.get("anything_else", "")))
	else:
		_say(_offer_line())


func _enter_practice() -> void:
	_step = Step.PRACTICE
	_attempts = 0
	var stage := 1
	var tracker := get_node_or_null("/root/ProgressTracker")
	if tracker and tracker.has_method("horde_resume_stage"):
		stage = maxi(int(tracker.horde_resume_stage()), 1)
	_target = WordTracker.get_speech_challenge_for_stage(stage)
	_say(str(_data.get("practice_intro", "Say: '%s'")) % _target)
	DialogSystem.show_say_box("", _target)
	_offer_typed_test_input()


func _handle_practice(heard: String) -> void:
	_attempts += 1
	var token := _token
	var score := -1.0
	var passed := IntentMatcher.contains_phrase(heard, _target)
	if not passed and _is_web():
		_scoring = true
		score = await _score_web_attempt()
		_scoring = false
		if token != _token or not _active or _step != Step.PRACTICE:
			return
		passed = score >= WEB_SCORE_PASS
	if passed:
		_hide_fallback()
		_play_sfx(&"correct")
		_complete_purchase(_attempts == 1 and not _tile_pick, score)
		return
	_play_sfx(&"wrong")
	_say(str(_data.get("retry", "Again.")))
	if _attempts >= FALLBACK_AFTER_MISSES:
		_show_fallback()


func _complete_purchase(first_try: bool, score: float) -> void:
	var offer_id := _offer_id
	var paid := CampShop.discounted_price(offer_id) if first_try else CampShop.price(offer_id)
	if not CampShop.buy(offer_id, first_try):
		var refuse: Dictionary = _data.get("refuse", {})
		var code := CampShop.refusal(offer_id)
		var why := str(refuse.get(code, ""))
		_feedback(&"error", _broke_text(offer_id) if code == "broke" else "Couldn't buy that", false)
		_back_to_ask(why if why != "" else "Hm. Your pack has no room for that.")
		return
	_feedback(&"purchase", "Bought! -%d coins" % paid, true)
	purchase_made.emit(offer_id, paid)
	var praise := str(_data.get("praise_first" if first_try else "praise", ""))
	if score >= 0.0:
		praise += " (score %d/100)" % int(round(score))
	var wid := CampShop.weapon_id(offer_id)
	var done := ""
	if wid != "":
		done = WeaponCatalog.get_weapon(wid).done_line
	else:
		done = str(_data["offers"][offer_id].get("done", ""))
	_back_to_ask(("%s %s" % [praise, done]).strip_edges())


func _back_to_ask(line: String) -> void:
	_clear_pending()
	_step = Step.ASK
	_offer_id = ""
	_target = ""
	var tail := str(_data.get("anything_else", ""))
	if line == "" or line == tail:
		_say(tail)
	else:
		_say("%s %s" % [line, tail])


func _farewell() -> void:
	_step = Step.IDLE
	_say(str(_data.get("farewell", "Bye.")))
	var token := _token
	await get_tree().create_timer(FAREWELL_HOLD_SEC, true, false, true).timeout
	if token == _token and _active:
		leave()


func _say(text: String) -> void:
	if _step != Step.PRACTICE and _pending_choice == "" and DialogSystem.is_say_box_open():
		DialogSystem.hide_say_box()
	_line = text
	DialogSystem.set_conversation_line(text)
	_refresh_purse()
	if _step == Step.IDLE or _step == Step.PRACTICE:
		# Practice has nothing to pick: the phrase to say is in the line.
		DialogSystem.set_choices([], Callable())
	else:
		DialogSystem.set_choices(_choices(), choose)
	if _step != Step.IDLE and _voice:
		_listen()


## Each choice: {"id", "label" (lettered, shown on the chip), "say" (the phrase
## to speak after tapping it)}.
func _choices() -> Array:
	var raw: Array = []
	if _step == Step.OFFER:
		raw.append({"id": "yes", "label": "Yes", "say": "Yes"})
		raw.append({"id": "no", "label": "No", "say": "No"})
	elif _step == Step.ARMORY:
		raw = _armory_choices()
	else:
		var offers: Dictionary = _data.get("offers", {})
		for id in offers:
			var offer: Dictionary = offers[id]
			var label := str(offer.get("label", id))
			var say := str(offer.get("say", label))
			if not offer.get("action", false) and offer.get("menu", "") == "":
				label = "%s - %d coins" % [label, CampShop.price(id)]
			raw.append({"id": id, "label": label, "say": say})
		# No Bye chip: the Leave button ends the talk (saying "bye" still does).
	for i in raw.size():
		raw[i]["letter"] = _letter(i)
		raw[i]["label"] = "%s  %s" % [_letter(i), raw[i]["label"]]
	return raw


## Shops show the player's coins next to the NPC's name; the Cook and Pip also
## show what the satchel holds ("Apples 2/3  Potions 3/3 (full)"). The fire and
## Mira sell nothing, so they show nothing.
func _refresh_purse() -> void:
	var offers: Dictionary = _data.get("offers", {})
	var sells := false
	var heals := false
	for id in offers:
		if not offers[id].get("action", false):
			sells = true
		if CampShop.ITEM_PATHS.has(id) or id == "satchel":
			heals = true
	if not sells:
		DialogSystem.set_purse(-1, "")
		return
	DialogSystem.set_purse(PlayerManager.bonfire_points, CampShop.bag_text() if heals else "")


static func _letter(index: int) -> String:
	return String.chr(65 + index)


# --- tap then say -----------------------------------------------------------

func _open_say_box(choice_id: String) -> void:
	for choice in _choices():
		if choice["id"] == choice_id:
			_pending_choice = choice_id
			_say_misses = 0
			_target = str(choice["say"])
			_abandon_scorer_capture()
			DialogSystem.show_say_box(str(choice["letter"]), str(choice["say"]))
			_offer_typed_test_input()
			if not _listening:
				_listen()
			return
	print("⚠️ CampConversation: unknown choice '%s'" % choice_id)


## Phrases that confirm a tapped option: its own label plus the words the
## free-speech matcher already knows for it.
func _phrases_for(choice_id: String) -> Array:
	var out: Array = []
	for choice in _choices():
		if choice["id"] == choice_id:
			out.append(str(choice["say"]))
	match choice_id:
		"yes":
			out.append_array(CampLines.YES)
		"no":
			out.append_array(CampLines.NO)
		"back":
			out.append_array(["back", "go back", "never mind"])
		_:
			if CampShop.weapon_id(choice_id) != "":
				out.append_array(WeaponCatalog.get_weapon(CampShop.weapon_id(choice_id)).phrases)
			var offers: Dictionary = _data.get("offers", {})
			if offers.has(choice_id):
				out.append_array(offers[choice_id].get("phrases", []))
	return out


func _handle_pending(heard: String) -> void:
	var choice_id := _pending_choice
	var token := _token
	var matched := false
	for phrase in _phrases_for(choice_id):
		if IntentMatcher.contains_phrase(heard, str(phrase)):
			matched = true
			break
	if not matched and _is_web():
		_scoring = true
		var score := await _score_web_attempt()
		_scoring = false
		if token != _token or not _active or _pending_choice != choice_id:
			return
		matched = score >= WEB_SCORE_PASS
	if matched:
		_play_sfx(&"accept")
		_clear_pending()
		_act_on(choice_id)
		return
	_say_misses += 1
	_play_sfx(&"wrong")
	DialogSystem.set_say_feedback(SAY_MISS_TEXT)
	if _say_misses >= FALLBACK_AFTER_MISSES:
		_show_fallback()
	_listen()


func _clear_pending() -> void:
	if _pending_choice == "" and not DialogSystem.is_say_box_open():
		return
	_pending_choice = ""
	_say_misses = 0
	if _step != Step.PRACTICE:
		_target = ""
	_hide_fallback()
	_abandon_scorer_capture()
	DialogSystem.hide_say_box()


func _on_say_cancelled() -> void:
	if not _active:
		return
	_pending_choice = ""
	_say_misses = 0
	_listen_token += 1
	_hide_fallback()
	_abandon_scorer_capture()
	if _step == Step.PRACTICE:
		# Cancelling the practice phrase backs out of the deal.
		_step = Step.OFFER
		_say(_offer_line())
	else:
		_target = ""


## Feedback cues must be heard even while the mic listens (game sounds are
## muted then): the SFX bus is lifted for the length of the cue.
func _play_sfx(cue: StringName) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.play(cue)
	_lift_sfx_for_cue()


func _lift_sfx_for_cue() -> void:
	var index := AudioServer.get_bus_index("SFX")
	if index == -1:
		return
	_cue_lift_token += 1
	var token := _cue_lift_token
	_cue_lifting = true
	if _audio_quieted_by_us:
		AudioServer.set_bus_mute(index, _sfx_was_muted)
	await get_tree().create_timer(CUE_LIFT_SEC, true, false, true).timeout
	if token != _cue_lift_token:
		return
	_cue_lifting = false
	if _audio_quieted_by_us:
		AudioServer.set_bus_mute(index, true)


func is_listening() -> bool:
	return _listening


## A purchase or refusal: its sound plus a short line the player can't miss.
func _feedback(cue: StringName, text: String, good: bool) -> void:
	_play_sfx(cue)
	if text != "":
		DialogSystem.show_toast(text, good)


func _broke_text(offer_id: String) -> String:
	return "Need %d coins - you have %d" % [CampShop.price(offer_id), PlayerManager.bonfire_points]


# --- speech -----------------------------------------------------------------

func _listen() -> void:
	if not _active or not _voice or _step == Step.IDLE:
		return
	var stt = _stt()
	if stt == null:
		return
	_quiet_for_mic()
	_listening = true
	DialogSystem.set_listening(true)
	if _step == Step.PRACTICE or _pending_choice != "":
		_begin_scorer_capture()
	if _is_web():
		stt.begin_challenge_listen()
	else:
		stt.listen()


func _end_listen() -> void:
	_listening = false
	_restore_after_mic()
	DialogSystem.set_listening(false)


func _on_listening_completed(result: String) -> void:
	submit_transcript(result)


func _on_stt_error(code) -> void:
	if not _active:
		return
	_end_listen()
	if str(code) == str(MIC_DENIED):
		print("⚠️ CampConversation: mic denied, switching to tap choices")
		_switch_to_tap()
		return
	_error_streak += 1
	if _error_streak >= STT_ERRORS_BEFORE_TAP:
		print("⚠️ CampConversation: %d STT errors in a row, switching to tap choices" % _error_streak)
		_switch_to_tap()
		return
	var token := _token
	await get_tree().create_timer(RELISTEN_DELAY_SEC, true, false, true).timeout
	if token == _token and _active and not _listening:
		_listen()


func _switch_to_tap() -> void:
	_voice = false
	_play_sfx(&"error")
	_clear_pending()
	_hide_fallback()
	_abandon_scorer_capture()
	if _step == Step.PRACTICE:
		_step = Step.OFFER
		_say(_offer_line())
	elif _step != Step.IDLE:
		DialogSystem.set_choices(_choices(), choose)


func _on_dialog_closed() -> void:
	leave()


func _on_speak_pressed() -> void:
	if _active and _voice and not _listening:
		_listen()


func _show_fallback() -> void:
	if _fallback_shown:
		return
	_fallback_shown = true
	_refresh_say_tools()


## Developer mode (PlayerHud.typed_test_input): the Say-it box offers its
## typing row from the start.
func _offer_typed_test_input() -> void:
	_refresh_say_tools()


func _hide_fallback() -> void:
	if not _fallback_shown:
		return
	_fallback_shown = false
	_refresh_say_tools()


## The open Say-it box's helpers. Listen whenever read-aloud works; Speak and
## pick-the-word tiles after the misses fallback; typing only in developer
## mode (PlayerHud.typed_test_input) - players have no keyboard.
func _refresh_say_tools() -> void:
	if not DialogSystem.is_say_box_open():
		return
	var hud := get_node_or_null("/root/PlayerHud")
	var tts := get_node_or_null("/root/TTSManager")
	var listen: bool = tts != null and tts.is_available() and _target != ""
	var typed: bool = hud != null and bool(hud.typed_test_input)
	var speak := _fallback_shown and _voice
	DialogSystem.set_say_tools(listen, speak, typed)
	if _fallback_shown and _target != "":
		if _tiles_for != _target:
			_tiles_for = _target
			DialogSystem.set_say_tiles(_tile_options())
	else:
		_tiles_for = ""
		DialogSystem.set_say_tiles([])


## The phrase to say plus two others: the other choices' phrases while
## confirming a tapped option, otherwise practice phrases.
func _tile_options() -> Array:
	var options: Array = [_target]
	var pool: Array = []
	if _pending_choice != "":
		for choice in _choices():
			pool.append(str(choice["say"]))
	else:
		pool = WordTracker.lookalike_phrases(_target, 4)
	pool.shuffle()
	for phrase in pool:
		if options.size() >= 3:
			break
		var p := str(phrase)
		if p != "" and not options.any(func(o): return str(o).to_lower() == p.to_lower()):
			options.append(p)
	options.shuffle()
	return options


func _on_say_tile(text: String) -> void:
	if not _active:
		return
	_tile_pick = true
	submit_transcript(text)
	_tile_pick = false


## Listen: read the phrase aloud with the mic off, then listen again by itself.
func _on_say_listen() -> void:
	if not _active or _target == "":
		return
	var stt = _stt()
	if stt and _listening:
		if _is_web():
			stt.end_challenge_listen()
		else:
			stt.stop()
	_end_listen()
	_abandon_scorer_capture()
	_listen_token += 1
	var token := _listen_token
	var tts := get_node_or_null("/root/TTSManager")
	if tts and tts.is_available() and tts.speak(_target):
		tts.speech_finished.connect(_on_listen_done.bind(token), CONNECT_ONE_SHOT)
		return
	_listen()


func _on_listen_done(token: int) -> void:
	if token != _listen_token or not _active or not DialogSystem.is_say_box_open():
		return
	if not _listening:
		_listen()


# --- web phoneme scoring (pattern from enemy.gd) -----------------------------

func _scorer():
	if not _is_web():
		return null
	var pm := get_node_or_null("/root/PronunciationManager")
	if pm == null:
		return null
	return pm.get_scorer()


func _begin_scorer_capture() -> void:
	var scorer = _scorer()
	if scorer == null or not scorer.is_available() or _target == "":
		return
	var pm := get_node_or_null("/root/PronunciationManager")
	if pm == null or pm.phonemes_for(_target).is_empty():
		return
	if not scorer.is_capturing():
		scorer.begin_capture()


func _abandon_scorer_capture() -> void:
	var scorer = _scorer()
	if scorer != null and scorer.is_capturing():
		scorer.abandon_capture()


## Returns the 0-100 phoneme score of the clip just captured, or -1.
func _score_web_attempt() -> float:
	var scorer = _scorer()
	if scorer == null or not scorer.is_available() or not scorer.is_capturing():
		return -1.0
	var pm := get_node_or_null("/root/PronunciationManager")
	var phonemes: String = pm.phonemes_for(_target) if pm else ""
	if phonemes.is_empty():
		scorer.abandon_capture()
		return -1.0
	var done := {"ok": false}
	var on_done := func(_r: Dictionary) -> void:
		done["ok"] = true
	scorer.end_capture_and_score(phonemes, on_done)
	if not done["ok"]:
		# Bound the wait so a lost JS callback cannot hang the conversation.
		var timer := get_tree().create_timer(6.0, true, false, true)
		while not done["ok"] and timer.time_left > 0.0:
			await get_tree().process_frame
	return float(scorer.last_result.get("score", -1))


# --- helpers ----------------------------------------------------------------

## While the mic listens: game sounds (SFX bus) off, the music only lowered,
## as in speech challenges, so the NPC's theme keeps playing under the mic.
func _quiet_for_mic() -> void:
	if _audio_quieted_by_us:
		return
	_audio_quieted_by_us = true
	var index := AudioServer.get_bus_index("SFX")
	if index != -1:
		_sfx_was_muted = AudioServer.is_bus_mute(index)
		if not _cue_lifting:  # a feedback cue is playing: it re-mutes when done
			AudioServer.set_bus_mute(index, true)
	var music := get_node_or_null("/root/MusicManager")
	if music:
		music.set_ducked(true)


func _restore_after_mic() -> void:
	if not _audio_quieted_by_us:
		return
	_audio_quieted_by_us = false
	var index := AudioServer.get_bus_index("SFX")
	if index != -1 and not _cue_lifting:
		AudioServer.set_bus_mute(index, _sfx_was_muted)
	var music := get_node_or_null("/root/MusicManager")
	if music:
		music.set_ducked(false)


func _set_web_challenge_mic(on: bool) -> void:
	for node in get_tree().get_nodes_in_group("touch_controls"):
		if on and node.has_method("begin_challenge_mic"):
			node.begin_challenge_mic()
		elif not on and node.has_method("end_challenge_mic"):
			node.end_challenge_mic()


func _stt():
	return get_node_or_null("/root/STTManager")


func _is_web() -> bool:
	return OS.has_feature("web")
