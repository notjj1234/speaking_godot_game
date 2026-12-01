## Story mode talks (docs/story_mode/PLAN.md §3-4). One per story scene, in
## group "camp_conversation", with CampConversation's start() signature, so
## the existing NPC.player_interact() works unchanged.
##
## A talk is a list of beats from StoryLines (picked by the NPC's id and the
## story state). Beats:
##   {"say": text, "pics": [icons]}     a line (Next chip); pics = picture bubble
##   {"pics": [icons]}                  Vale-talk: pictures only
##   {"ask": word, "min": t, "heading": h, "pass": [...], "fail": [...], "place": true}
##   {"choose": [{"label", "icon", "word"?, "then": [...]}], "say": prompt}
##   {"set"/"unset": flag} {"quest": id} {"step": [id, n]} {"done": id}
##   {"coins": n} {"item": path, "n": k} {"weapon": id} {"join": id}
##   {"battle": encounter, "won": [...], "lost": [...]} {"shop": id}
##   {"rest": true} {"save": true} {"chapter": n} {"card": text}
##   {"if": cond, "then": [...], "else": [...]} {"goto": script} {"end": true}
##   {"look": true} {"travel": [scene, marker]} {"kingdom": action, ...}
## cond: {"flag": f} {"not": f} {"coins": n} {"quest": [id, step]}
##       {"done": id} {"member": id} {"chapter": n} (>=), lists = all of them.
## "{title}" in text = the title the player chose ("friend" before).
class_name StoryConversation
extends Node

signal started(npc_id: String)
signal ended

const NEXT_ICON := "right"

var npc_id := ""
var _portrait: Texture
var _hframes := 1
var _on_end: Callable
var _active := false
var _ending := false
## A battle or the look screen closed the bar on purpose: not the end.
var _suspended := false
var _queue: Array = []
var _choice_box: Dictionary = {}
var _bubble: StoryPictureBubble
var runner: StorySpeechRunner
## Tests: the beat being shown and the last line.
var last_line := ""


func _ready() -> void:
	add_to_group("camp_conversation")
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return _active


func start(id: String, portrait: Texture, portrait_hframes: int, on_end: Callable) -> void:
	if _active:
		return
	npc_id = id
	_portrait = portrait
	_hframes = maxi(portrait_hframes, 1)
	_on_end = on_end
	_active = true
	_ending = false
	var data := StoryLines.npc(id)
	var speaker := str(data.get("name", ""))
	DialogSystem.show_conversation(speaker, _portrait, _hframes, _on_dialog_closed)
	DialogSystem.set_purse(PlayerManager.bonfire_points, "")
	started.emit(id)
	_queue = StoryLines.beats_for(id).duplicate(true)
	_step()


## Starts a script that isn't an NPC's (rest spots, signs, cutscenes).
func run_script(script_id: String, portrait: Texture = null, on_end: Callable = Callable()) -> void:
	start(script_id, portrait, 1, on_end)


func leave() -> void:
	_end()


# --- the interpreter -------------------------------------------------------------

func _step() -> void:
	while _active and not _queue.is_empty():
		var beat: Dictionary = _queue.pop_front()
		var wait := await _do(beat)
		if wait:
			return
	if _active and _queue.is_empty():
		_end()


## Runs one beat; true when it waits for the player (Next, a choice, speech).
func _do(beat: Dictionary) -> bool:
	if beat.has("if"):
		_prepend(beat.get("then", []) if StoryLines.check(beat["if"]) else beat.get("else", []))
		return false
	if beat.has("set"):
		StoryState.flags[str(beat.set)] = true
	if beat.has("unset"):
		StoryState.flags.erase(str(beat.unset))
	if beat.has("quest"):
		StoryQuests.start(str(beat.quest))
	if beat.has("step"):
		StoryQuests.set_step(str(beat.step[0]), int(beat.step[1]))
	if beat.has("done"):
		if StoryQuests.complete(str(beat.done)):
			_toast("Quest done: %s" % StoryQuests.title(str(beat.done)), true)
	if beat.has("coins"):
		PlayerManager.bonfire_points = maxi(0, PlayerManager.bonfire_points + int(beat.coins))
		DialogSystem.set_purse(PlayerManager.bonfire_points, "")
		if int(beat.coins) > 0:
			_toast("+%d coins" % int(beat.coins), true)
	if beat.has("item"):
		var item: ItemData = load(str(beat.item))
		for i in int(beat.get("n", 1)):
			PlayerManager.INVENTORY_DATA.add_item(item)
		_toast("Got: %s" % item.name, true)
	if beat.has("weapon"):
		PlayerManager.unlock_weapon(str(beat.weapon))
		PlayerManager.equip_weapon(str(beat.weapon))
		_toast("New weapon: %s" % WeaponCatalog.get_weapon(str(beat.weapon)).display_name, true)
	if beat.has("join"):
		if StoryParty.join(str(beat.join)):
			_toast("%s joined you!" % StoryParty.display_name(str(beat.join)), true)
	if beat.has("chapter"):
		StoryState.chapter = maxi(StoryState.chapter, int(beat.chapter))
	if beat.has("kingdom"):
		StoryKingdom.apply(beat)
	if beat.has("rest"):
		StoryParty.heal_all()
		StorySession.set_rest_point()
		_toast("Rested. Your game is saved.", true)
		SaveManager.save_game()
	if beat.has("save"):
		SaveManager.save_game()
	if beat.has("goto"):
		_queue = StoryLines.beats_for(str(beat.goto)).duplicate(true)
		return false
	if beat.has("end"):
		_queue.clear()
		return false
	if beat.has("card"):
		await StoryCard.show_card(self, _fill(str(beat.card)))
	if beat.has("look"):
		_suspended = true
		DialogSystem.close()
		await LookScreen.open(get_tree().current_scene, false).closed
		_suspended = false
		_reopen()
		return false
	if beat.has("travel"):
		_queue.clear()
		_end()
		StorySession.travel(str(beat.travel[0]), str(beat.travel[1]) if beat.travel.size() > 1 else "")
		return true
	if beat.has("kingdom_screen"):
		_suspended = true
		DialogSystem.close()
		await KingdomScreen.open(get_tree()).closed
		_suspended = false
		_reopen()
		return false
	if beat.has("review"):
		# Spaced review: a word from this chapter, or a known one from before.
		var pool := StoryWords.in_chapter(StoryState.chapter).filter(
			func(w): return StoryWords.topic_of(w) != "battle" and StoryWords.topic_of(w) != "kingdom")
		if pool.is_empty():
			pool = StoryWords.in_chapter(0)
		var word := StoryCurriculum.pick(pool, StoryState.chapter)
		_prepend([{"ask": word, "heading": "Practice", "min": 0,
			"pass": [{"say": "Well said!"}], "fail": [{"say": "Almost! Again soon."}]}])
		return false
	if beat.has("battle"):
		return await _battle(beat)
	if beat.has("shop"):
		_prepend(StoryShop.beats(str(beat.shop)))
		return false
	if beat.has("buy"):
		var r := StoryShop.buy(str(beat.buy), str(beat.good), int(StoryState.flags.get("_last_tier", 0)))
		DialogSystem.set_purse(PlayerManager.bonfire_points, "")
		_cue(&"purchase" if bool(r.ok) else &"error")
		_line(str(r.say), [str(beat.good)] if bool(r.ok) else ["coin"])
		# Back to the shop's goods after the line.
		_prepend(StoryShop.beats(str(beat.buy)))
		return true
	if beat.has("ask"):
		return await _ask(beat)
	if beat.has("choose"):
		_choose(beat)
		return true
	if beat.has("say") or beat.has("pics"):
		_line(str(beat.get("say", "...")), beat.get("pics", []))
		return true
	return false


func _prepend(beats: Array) -> void:
	var b := beats.duplicate(true)
	b.append_array(_queue)
	_queue = b


func _line(text: String, pics: Array) -> void:
	last_line = _fill(text)
	DialogSystem.set_conversation_line(last_line)
	_show_pics(pics)
	DialogSystem.set_choices([{"id": "next", "label": "Next", "icon": StoryWords.icon(NEXT_ICON)}], _on_next)


func _on_next(_id: String) -> void:
	if not _active or (runner and runner.is_busy()):
		return
	_show_pics([])
	_step()


func _choose(beat: Dictionary) -> void:
	_last_choose_beat = beat
	if beat.has("say"):
		last_line = _fill(str(beat.say))
		DialogSystem.set_conversation_line(last_line)
	_show_pics(beat.get("pics", []))
	var chips: Array = []
	_choice_box = {}
	var i := 0
	for opt in beat.choose:
		if opt.has("if") and not StoryLines.check(opt["if"]):
			continue
		var id := "c%d" % i
		i += 1
		_choice_box[id] = opt
		var icon_key := str(opt.get("icon", opt.get("word", "speech")))
		chips.append({"id": id, "label": _fill(str(opt.get("label", "..."))), "icon": StoryWords.icon(icon_key)})
	DialogSystem.set_choices(chips, _on_choice)


## A chip: with a word, it is said first (any tier; tiles if needed).
func _on_choice(id: String) -> void:
	if not _active or not _choice_box.has(id):
		return
	var opt: Dictionary = _choice_box[id]
	_choice_box = {}
	_show_pics([])
	if opt.has("word") and StoryWords.has(str(opt.word)):
		DialogSystem.set_choices([], Callable())
		var res := await _speak(str(opt.word), int(opt.get("min", StoryChapters.min_tier(StoryState.chapter))),
			"Say it to choose", true)
		if not _active:
			return
		if bool(res.get("cancelled", false)):
			_prepend([_last_choose_beat])
			_step()
			return
		StoryState.flags["_last_tier"] = int(res.get("tier", 0))
	_prepend(opt.get("then", []))
	_step()


var _last_choose_beat: Dictionary = {}


func _ask(beat: Dictionary) -> bool:
	DialogSystem.set_choices([], Callable())
	if beat.has("say"):
		last_line = _fill(str(beat.say))
		DialogSystem.set_conversation_line(last_line)
	var min_tier := int(beat.get("min", StoryChapters.min_tier(StoryState.chapter)))
	var res := await _speak(str(beat.ask), min_tier, str(beat.get("heading", "Say it!")), false, beat.get("vars", {}))
	if not _active:
		return true
	if bool(beat.get("place", false)) and bool(res.get("passed", false)) and not bool(res.get("by_tile", false)):
		StoryCurriculum.place(int(res.get("tier", 0)))
	StoryState.flags["_last_tier"] = int(res.get("tier", 0))
	if bool(beat.get("set_title", false)):
		var heard := StorySpeechRunner.normalize(str(res.get("heard", "")))
		for t in ["founder", "chief", "ruler"]:
			if t in heard:
				StoryState.flags["title"] = t.capitalize()
		if not StoryState.flags.has("title"):
			StoryState.flags["title"] = "Founder"
	if bool(res.get("passed", false)):
		var bonus: Array = beat.get("tier2", []) if int(res.get("tier", 0)) >= 2 and not bool(res.get("by_tile", false)) else []
		var then: Array = (beat.get("pass", []) as Array).duplicate(true)
		then = bonus + then
		_prepend(then)
	else:
		_prepend(beat.get("fail", [{"say": "Let's try that again later."}]))
	return false


func _speak(word: String, min_tier: int, heading: String, cancellable: bool, vars: Dictionary = {}) -> Dictionary:
	if runner == null:
		runner = StorySpeechRunner.new()
		add_child(runner)
	runner.run(word, {"min_tier": min_tier, "heading": heading, "cancellable": cancellable, "vars": vars})
	return await runner.finished


func _battle(beat: Dictionary) -> bool:
	_suspended = true
	DialogSystem.close()
	var battle := BattleScreen.start(self, str(beat.battle))
	var outcome: String = await battle.finished
	_suspended = false
	StoryWorld.after_battle(str(beat.battle), outcome)
	if outcome == "lost":
		var lost: Array = beat.get("lost", [])
		if lost.is_empty():
			_active = false
			StorySession.respawn_at_rest()
			return true
		_reopen()
		_prepend(lost)
		return false
	_reopen()
	_prepend(beat.get("won", []))
	return false


## After a battle or the look screen the dialog bar comes back.
func _reopen() -> void:
	if not _active:
		return
	var data := StoryLines.npc(npc_id)
	DialogSystem.show_conversation(str(data.get("name", "")), _portrait, _hframes, _on_dialog_closed)
	DialogSystem.set_purse(PlayerManager.bonfire_points, "")


func _show_pics(pics: Array) -> void:
	if pics.is_empty():
		if _bubble:
			_bubble.queue_free()
			_bubble = null
		return
	if _bubble == null:
		_bubble = StoryPictureBubble.new()
		add_child(_bubble)
	_bubble.show_icons(pics)


func _cue(cue: StringName) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.play(cue)


func _toast(text: String, good: bool) -> void:
	if DialogSystem.is_open:
		DialogSystem.show_toast(text, good)
	else:
		PlayerHud.show_notice(text)


func _fill(text: String) -> String:
	return text.replace("{title}", str(StoryState.flags.get("title", "friend")))


func _on_dialog_closed() -> void:
	# The Leave button (or a battle / look screen closing the bar on purpose).
	if _ending or not _active or _suspended:
		return
	_end()


func _end() -> void:
	if not _active:
		return
	_active = false
	_ending = true
	_queue.clear()
	_show_pics([])
	if runner:
		runner.queue_free()
		runner = null
	if DialogSystem.is_open and DialogSystem.is_conversation():
		DialogSystem.close()
	_ending = false
	if _on_end.is_valid():
		_on_end.call()
	ended.emit()
	StoryHud.refresh_all(get_tree())
