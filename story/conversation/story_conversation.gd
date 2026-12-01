## Story mode talks (docs/story_mode/PLAN.md §3-4). One per story scene, in
## group "camp_conversation", with CampConversation's start() signature, so
## the existing NPC.player_interact() works unchanged.
##
## A talk is a list of beats from StoryLines (picked by the NPC's id and the
## story state). Every talk shows a picture (StoryScenePanel) above the text
## bar: the level's picture with the speaker, unless a beat names one. Beats:
##   {"say": text, "pics": [icons], "by": who}  a line (Next chip); pics = a
##                                      Vale-talk bubble over `by` in the picture
##   {"pics": [icons]}                  Vale-talk: pictures only
##   {"panel": id}                      the picture to show (StoryPanels)
##   {"ask": word, "min": t, "heading": h, "pass": [...], "fail": [...], "place": true}
##   {"choose": [{"label", "icon", "word"?, "then": [...]}], "say": prompt}
##   {"set"/"unset": flag} {"setv": {flag: value}} {"quest": id} {"step": [id, n]} {"done": id}
##   {"coins": n} {"steal": true} {"refund": bonus} {"item": path, "n": k}
##   {"weapon": id} {"join": id} {"note": text}
##   {"battle": encounter, "won": [...], "lost": [...]} {"shop": id}
##   {"rest": true} {"save": true} {"chapter": n} {"card": text, "card_panel": bg}
##   {"if": cond, "then": [...], "else": [...]} {"goto": script} {"end": true}
##   {"look": true} {"travel": [scene, marker]} {"kingdom": action, ...}
## cond: {"flag": f} {"not": f} {"coins": n} {"quest": [id, step]}
##       {"done": id} {"member": id} {"chapter": n} (>=), lists = all of them.
## "{title}" in text = the title the player chose ("friend" before).
##
## Leaving early (the Leave button) never loses progress: the state beats
## still waiting in the talk are applied silently (_flush_state), so a quest
## can't be stranded half way (the old softlocks).
class_name StoryConversation
extends Node

signal started(npc_id: String)
signal ended

const NEXT_ICON := "right"
## Beat keys that change the story state (applied even when a talk is left).
## Resting is left out: leaving a "Rest here?" talk must not rest.
const STATE_KEYS := ["set", "unset", "setv", "quest", "step", "done", "coins", "steal", "refund",
	"item", "weapon", "join", "chapter", "kingdom", "save"]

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
## The ask / choose beat waiting for the player (flushed if the talk is left).
var _pending: Dictionary = {}
var _bubble: StoryPictureBubble
var scene_panel: StoryScenePanel
var runner: StorySpeechRunner
## Tests: the last line shown, and every picture shown in this session.
var last_line := ""
var panels_shown: Array = []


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
	_pending = {}
	var data := StoryLines.npc(id)
	var speaker := str(data.get("name", ""))
	DialogSystem.show_conversation(speaker, _portrait, _hframes, _on_dialog_closed)
	DialogSystem.set_purse(PlayerManager.bonfire_points, "")
	started.emit(id)
	_queue = StoryLines.beats_for(id).duplicate(true)
	_open_panel()
	_step()


## Starts a script that isn't an NPC's (rest spots, signs, cutscenes).
func run_script(script_id: String, portrait: Texture = null, on_end: Callable = Callable()) -> void:
	start(script_id, portrait, 1, on_end)


func leave() -> void:
	_end()


# --- the picture ------------------------------------------------------------------

## The level's own picture with the speaker, unless the talk's first beats
## name one (then that one shows straight away, no flash of the default).
func _open_panel() -> void:
	if scene_panel == null:
		scene_panel = StoryScenePanel.new()
		add_child(scene_panel)
	scene_panel.visible = true
	for b in _queue:
		if b is Dictionary and b.has("panel"):
			_show_panel(str(b.panel))
			return
		if b is Dictionary and (b.has("say") or b.has("ask") or b.has("choose") or b.has("pics")):
			break
	var level := get_parent()
	var bg := str(level.get("default_panel")) if level and level.get("default_panel") != null else ""
	if bg == "":
		bg = "dunmire"
	_set_panel("auto:" + npc_id, StoryPanels.auto(bg, npc_id))


func _show_panel(id: String) -> void:
	if StoryPanels.has_panel(id):
		_set_panel(id, StoryPanels.get_panel(id))


func _set_panel(id: String, data: Dictionary) -> void:
	if scene_panel == null:
		return
	if scene_panel.panel_id != id:
		panels_shown.append(id)
	scene_panel.show_panel(id, data)


# --- the interpreter -------------------------------------------------------------

func _step() -> void:
	while _active and not _queue.is_empty():
		var beat: Dictionary = _queue.pop_front()
		var wait := await _do(beat)
		if wait:
			return
	if _active and _queue.is_empty():
		_end()


## The beat's story-state changes (shared by the talk and the Leave flush).
func _apply_state(beat: Dictionary) -> void:
	if beat.has("set"):
		StoryState.flags[str(beat.set)] = true
	if beat.has("unset"):
		StoryState.flags.erase(str(beat.unset))
	if beat.has("setv"):
		for k in beat.setv:
			StoryState.flags[str(k)] = beat.setv[k]
	if beat.has("quest"):
		StoryQuests.start(str(beat.quest))
	if beat.has("step"):
		StoryQuests.set_step(str(beat.step[0]), int(beat.step[1]))
	if beat.has("done"):
		if StoryQuests.complete(str(beat.done)):
			_toast("Quest done: %s" % StoryQuests.title(str(beat.done)), true)
	if beat.has("coins"):
		PlayerManager.bonfire_points = maxi(0, PlayerManager.bonfire_points + int(beat.coins))
		_purse()
		if int(beat.coins) > 0:
			_toast("+%d coins" % int(beat.coins), true)
	if beat.has("steal"):
		# The purse is taken: remembered, so winning it back returns exactly it.
		StoryState.flags["stolen"] = int(StoryState.flags.get("stolen", 0)) + PlayerManager.bonfire_points
		PlayerManager.bonfire_points = 0
		_purse()
	if beat.has("refund"):
		var back := int(StoryState.flags.get("stolen", 0)) + int(beat.refund)
		StoryState.flags.erase("stolen")
		PlayerManager.bonfire_points += back
		_purse()
		_toast("+%d coins" % back, true)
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


## Runs one beat; true when it waits for the player (Next, a choice, speech).
func _do(beat: Dictionary) -> bool:
	if beat.has("if"):
		_prepend(beat.get("then", []) if StoryLines.check(beat["if"]) else beat.get("else", []))
		return false
	if beat.has("panel"):
		_show_panel(str(beat.panel))
	_apply_state(beat)
	if beat.has("note"):
		_toast(_fill(str(beat.note)), true)
	if beat.has("goto"):
		_queue = StoryLines.beats_for(str(beat.goto)).duplicate(true)
		return false
	if beat.has("end"):
		_queue.clear()
		return false
	if beat.has("card"):
		if scene_panel:
			scene_panel.visible = false
		await StoryCard.show_card(self, _fill(str(beat.card)), "", str(beat.get("card_panel", "")))
		if scene_panel and _active:
			scene_panel.visible = true
	if beat.has("look"):
		_suspend(true)
		await LookScreen.open(get_tree().current_scene, false).closed
		_suspend(false)
		_reopen()
		return false
	if beat.has("travel"):
		_queue.clear()
		_end()
		StorySession.travel(str(beat.travel[0]), str(beat.travel[1]) if beat.travel.size() > 1 else "")
		return true
	if beat.has("kingdom_screen"):
		_suspend(true)
		await KingdomScreen.open(get_tree()).closed
		_suspend(false)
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
		_purse()
		_cue(&"purchase" if bool(r.ok) else &"error")
		_line(str(r.say), [str(beat.good)] if bool(r.ok) else ["coin"], "")
		# Back to the shop's goods after the line.
		_prepend(StoryShop.beats(str(beat.buy)))
		return true
	if beat.has("ask"):
		_pending = beat
		return await _ask(beat)
	if beat.has("choose"):
		_pending = beat
		_choose(beat)
		return true
	if beat.has("say") or beat.has("pics"):
		_line(str(beat.get("say", "...")), beat.get("pics", []), str(beat.get("by", "")))
		return true
	return false


func _prepend(beats: Array) -> void:
	var b := beats.duplicate(true)
	b.append_array(_queue)
	_queue = b


func _line(text: String, pics: Array, by: String) -> void:
	last_line = _fill(text)
	DialogSystem.set_conversation_line(last_line)
	_show_pics(pics, by)
	DialogSystem.set_choices([{"id": "next", "label": "Next", "icon": StoryWords.icon(NEXT_ICON)}], _on_next)


func _on_next(_id: String) -> void:
	if not _active or (runner and runner.is_busy()):
		return
	_show_pics([], "")
	_step()


func _choose(beat: Dictionary) -> void:
	_last_choose_beat = beat
	if beat.has("say"):
		last_line = _fill(str(beat.say))
		DialogSystem.set_conversation_line(last_line)
	_show_pics(beat.get("pics", []), str(beat.get("by", "")))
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
	_show_pics([], "")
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
	_pending = {}
	_prepend(opt.get("then", []))
	_step()


var _last_choose_beat: Dictionary = {}


func _ask(beat: Dictionary) -> bool:
	DialogSystem.set_choices([], Callable())
	_show_pics([], "")
	if beat.has("say"):
		last_line = _fill(str(beat.say))
		DialogSystem.set_conversation_line(last_line)
	var min_tier := int(beat.get("min", StoryChapters.min_tier(StoryState.chapter)))
	var res := await _speak(str(beat.ask), min_tier, str(beat.get("heading", "Say it!")), false, beat.get("vars", {}))
	if not _active:
		return true
	_pending = {}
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
	_suspend(true)
	var battle := BattleScreen.start(self, str(beat.battle))
	var outcome: String = await battle.finished
	_suspend(false)
	StoryWorld.after_battle(str(beat.battle), outcome)
	if outcome == "lost":
		var lost: Array = beat.get("lost", [])
		if lost.is_empty():
			_active = false
			_free_panel()
			StorySession.respawn_at_rest()
			return true
		_reopen()
		_prepend(lost)
		return false
	_reopen()
	_prepend(beat.get("won", []))
	return false


## A battle, the look screen or the kingdom board takes over the screen.
func _suspend(on: bool) -> void:
	_suspended = on
	if on:
		DialogSystem.close()
	if scene_panel:
		scene_panel.visible = not on


## After a battle or the look screen the dialog bar comes back.
func _reopen() -> void:
	if not _active:
		return
	var data := StoryLines.npc(npc_id)
	DialogSystem.show_conversation(str(data.get("name", "")), _portrait, _hframes, _on_dialog_closed)
	_purse()


func _show_pics(pics: Array, by: String) -> void:
	# Pictures go in a bubble inside the scene picture; the old floating row
	# is only the fallback when there is no picture.
	if scene_panel and scene_panel.bg_id != "":
		scene_panel.set_bubble(pics, by)
		return
	if pics.is_empty():
		if _bubble:
			_bubble.queue_free()
			_bubble = null
		return
	if _bubble == null:
		_bubble = StoryPictureBubble.new()
		add_child(_bubble)
	_bubble.show_icons(pics)


func _purse() -> void:
	if DialogSystem.is_open:
		DialogSystem.set_purse(PlayerManager.bonfire_points, "")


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


## Leaving early: whatever the rest of the talk would have changed still
## happens (flags, quest steps, coins, joins, chapters, saves), silently.
## An ask or choice that was waiting counts as passed / its first option.
## Battles and travel can't happen silently, so the flush stops there.
func _flush_state() -> void:
	var rest: Array = []
	if not _pending.is_empty():
		if _pending.has("ask"):
			rest.append_array(_pending.get("pass", []))
		elif _pending.has("choose") and not (_pending.choose as Array).is_empty():
			for opt in _pending.choose:
				if not opt.has("if") or StoryLines.check(opt["if"]):
					rest.append_array(opt.get("then", []))
					break
	_pending = {}
	rest.append_array(_queue)
	_queue = []
	var guard := 0
	while not rest.is_empty() and guard < 500:
		guard += 1
		var b = rest.pop_front()
		if not (b is Dictionary):
			continue
		if b.has("battle") or b.has("travel") or b.has("end"):
			break
		if b.has("if"):
			var branch: Array = b.get("then", []) if StoryLines.check(b["if"]) else b.get("else", [])
			rest = branch.duplicate(true) + rest
			continue
		if b.has("goto"):
			rest = StoryLines.beats_for(str(b.goto)).duplicate(true)
			continue
		if b.has("ask"):
			rest = (b.get("pass", []) as Array).duplicate(true) + rest
			continue
		if b.has("choose"):
			for opt in b.choose:
				if not opt.has("if") or StoryLines.check(opt["if"]):
					rest = (opt.get("then", []) as Array).duplicate(true) + rest
					break
			continue
		var touches := false
		for k in STATE_KEYS:
			if b.has(k):
				touches = true
				break
		if touches:
			_apply_state(b)


func _free_panel() -> void:
	if scene_panel:
		scene_panel.queue_free()
		scene_panel = null


func _end() -> void:
	if not _active:
		return
	_active = false
	_ending = true
	_flush_state()
	_show_pics([], "")
	_free_panel()
	if _bubble:
		_bubble.queue_free()
		_bubble = null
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
