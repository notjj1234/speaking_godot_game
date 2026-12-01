extends Node
## Story mode M3/M5: data integrity and a scripted play-through.
##   Godot --headless --path <copy> res://tools/tests/test_story_world.tscn
## - every story script compiles; every story level loads as a StoryLevel
## - every word, quest, encounter and NPC script referenced exists
## - the Prologue and Chapter 1 can be played start to finish through the
##   real StoryConversation (speech answered through STTManager)
## - story overhaul: every talk shows a picture (scene panel) that hides
##   while a speech card is open; every named picture has art; leaving a
##   talk early still applies its progress

const FakeStt := preload("res://tools/tests/fake_stt_provider.gd")
const FORBIDDEN := ["EndlessHorde", "Training", "Camp"]

var passes := 0
var failures := 0
var _picks := 0
## Buildings the driver orders when the Kingdom board opens.
var _builds: Array = []
## Frames where a talk was open without a picture / a picture showed over a speech card.
var _no_picture := 0
var _picture_over_speech := 0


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


func _wait(cond: Callable, limit: float = 15.0) -> bool:
	var timer := get_tree().create_timer(limit, true, false, true)
	while timer.time_left > 0.0:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	get_tree().current_scene = null
	_test_scripts_compile()
	_test_levels()
	_test_data_refs()
	_test_old_save_mapping()
	var fake := FakeStt.new()
	STTManager.add_child(fake)
	STTManager.provider = fake
	await _test_playthrough()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _files(dir: String, ext: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_files(dir.path_join(sub), ext))
	return out


func _test_scripts_compile() -> void:
	var bad: Array = []
	for path in _files("res://story", ".gd"):
		var s = load(path)
		if not (s is GDScript) or not s.can_instantiate():
			bad.append(path)
	_check("every story script compiles", bad.is_empty(), str(bad))


func _test_levels() -> void:
	var bad: Array = []
	for path in _files("res://story/levels", ".tscn"):
		var ps: PackedScene = load(path)
		var inst = ps.instantiate() if ps else null
		if inst == null or not (inst is StoryLevel) or FORBIDDEN.has(str(inst.name)):
			bad.append(path)
		if inst:
			inst.free()
	_check("every story level is a StoryLevel", bad.is_empty(), str(bad))


func _walk_beats(beats: Array, words: Dictionary, quests: Dictionary, scripts: Dictionary) -> void:
	for b in beats:
		if not (b is Dictionary):
			continue
		for k in ["ask"]:
			if b.has(k):
				words[str(b[k])] = true
		if b.has("quest"):
			quests[str(b.quest)] = true
		if b.has("done"):
			quests[str(b.done)] = true
		if b.has("step"):
			quests[str(b.step[0])] = true
		if b.has("goto"):
			scripts[str(b.goto)] = true
		if b.has("panel"):
			_panel_refs[str(b.panel)] = true
		if b.has("card_panel"):
			_bg_refs[str(b.card_panel)] = true
		for k in ["pass", "fail", "then", "else", "won", "lost", "tier2"]:
			if b.get(k) is Array:
				_walk_beats(b[k], words, quests, scripts)
		if b.get("choose") is Array:
			for opt in b.choose:
				if opt.has("word"):
					words[str(opt.word)] = true
				_walk_beats(opt.get("then", []), words, quests, scripts)


var _panel_refs := {}
var _bg_refs := {}


func _test_data_refs() -> void:
	var words := {}
	var quests := {}
	var scripts := {}
	var all := StoryLines.SCRIPTS.duplicate()
	all.merge(StoryLinesLater.SCRIPTS)
	for id in all:
		for v in all[id]:
			_walk_beats(v.get("beats", []), words, quests, scripts)
	for shop in StoryShop.SHOPS:
		for good in StoryShop.SHOPS[shop].goods:
			words[str(good.word)] = true
	var missing_words := words.keys().filter(func(w): return not StoryWords.has(str(w)))
	_check("every asked word exists", missing_words.is_empty(), str(missing_words))
	var missing_q := quests.keys().filter(func(q): return not StoryQuests.QUESTS.has(str(q)))
	_check("every quest exists", missing_q.is_empty(), str(missing_q))
	var missing_s := scripts.keys().filter(func(s): return not StoryLines.has_script(str(s)))
	_check("every goto target exists", missing_s.is_empty(), str(missing_s))
	var bad_mon: Array = []
	for e in StoryMonsters.ENCOUNTERS:
		for m in StoryMonsters.ENCOUNTERS[e].pack:
			if not StoryMonsters.MONSTERS.has(m):
				bad_mon.append(m)
	_check("every encounter monster exists", bad_mon.is_empty(), str(bad_mon))
	var bad_talk: Array = []
	for m in StoryMonsters.MONSTERS:
		var d: Dictionary = StoryMonsters.MONSTERS[m]
		if d.has("talk") and not StoryWords.has(str(d.talk.word)):
			bad_talk.append(d.talk.word)
		for q in d.get("questions", []):
			if not StoryWords.has(str(q.word)):
				bad_talk.append(q.word)
		if not ResourceLoader.exists(str(d.art.sheet)):
			bad_talk.append(d.art.sheet)
	_check("monster talk / question words and art exist", bad_talk.is_empty(), str(bad_talk))
	var bad_cmd: Array = []
	for id in StoryParty.MEMBERS:
		for c in StoryParty.MEMBERS[id].commands:
			if not StoryWords.has(str(c)):
				bad_cmd.append(c)
		var sheet := str(StoryParty.MEMBERS[id].sheet)
		if not ResourceLoader.exists(sheet):
			bad_cmd.append(sheet)
	_check("party commands and sheets exist", bad_cmd.is_empty(), str(bad_cmd))
	var bad_npc: Array = []
	for path in _files("res://story/npcs", ".tres"):
		var r: NPCResource = load(path)
		if r == null or not StoryLines.has_script(r.conversation_id):
			bad_npc.append(path)
	_check("every story NPC has its talk", bad_npc.is_empty(), str(bad_npc))
	var bad_k: Array = []
	for b in StoryKingdom.BUILDINGS:
		if not StoryWords.has(str(StoryKingdom.BUILDINGS[b].word)):
			bad_k.append(StoryKingdom.BUILDINGS[b].word)
	_check("every kingdom order phrase exists", bad_k.is_empty(), str(bad_k))
	var bad_p: Array = _panel_refs.keys().filter(func(p): return not StoryPanels.has_panel(str(p)))
	_check("every named picture exists", bad_p.is_empty(), str(bad_p))
	var bgs := _bg_refs.duplicate()
	for id in StoryPanels.PANELS:
		bgs[str(StoryPanels.PANELS[id].bg)] = true
	var bad_level: Array = []
	for path in _files("res://story/levels", ".tscn"):
		var inst = (load(path) as PackedScene).instantiate()
		var pic := str(inst.get("default_panel"))
		if pic == "":
			bad_level.append(path)
		else:
			bgs[pic] = true
		var biome := str(inst.get("battle_backdrop"))
		if biome == "" or not ResourceLoader.exists(StoryPanels.battle_path(biome)):
			bad_level.append(path + " backdrop " + biome)
		inst.free()
	_check("every level has a picture and a battle backdrop", bad_level.is_empty(), str(bad_level))
	var missing_art: Array = bgs.keys().filter(func(b): return not ResourceLoader.exists(StoryPanels.bg_path(str(b))))
	_check("every picture has art", missing_art.is_empty(), str(missing_art))
	var bad_actor: Array = []
	for id in StoryPanels.PANELS:
		for a in StoryPanels.PANELS[id].actors:
			var who := str(a.who)
			if who.begins_with("m:"):
				if not StoryMonsters.MONSTERS.has(who.substr(2)):
					bad_actor.append(who)
			elif who != "hero" and not ResourceLoader.exists("res://story/npcs/%s.tres" % who):
				bad_actor.append(who)
	_check("every picture's characters exist", bad_actor.is_empty(), str(bad_actor))


## Saves from before the story overhaul keep working (StoryState._migrate_overhaul).
func _test_old_save_mapping() -> void:
	StoryState.apply({"quests": {"p_dream": 3, "p_slimes": -1}, "party": [{"id": "lyra"}], "flags": {}})
	_check("old save: selling to Tobin maps to the new trade step", StoryQuests.step("p_dream") == 6
		and StoryWorld.flag("lyra_joined") and StoryWorld.flag("met_lyra"), str(StoryState.quests))
	StoryState.apply({"quests": {"p_dream": 1}, "flags": {}})
	_check("old save: 'go to the well' maps to meeting the bard", StoryQuests.step("p_dream") == 2)
	StoryState.apply({"quests": {"p_dream": -1, "c3_plot": 0}, "flags": {}})
	_check("old save: Tam is there for chapter 3", StoryWorld.flag("builder_here"))
	StoryState.apply({"quests": {"p_dream": 4}, "flags": {"story_v2": true}})
	_check("new saves are never mapped twice", StoryQuests.step("p_dream") == 4)
	StoryState.reset()


# --- play-through ----------------------------------------------------------------

func _conv() -> StoryConversation:
	var scene := get_tree().current_scene
	return scene.get("conversation") if scene is StoryLevel else null


## Drives the open conversation to its end: speech is answered with the
## shown phrase, Next is pressed, the first choice is taken (Bye once the
## shop was used).
func _drive(limit: float = 40.0) -> bool:
	var conv := _conv()
	var timer := get_tree().create_timer(limit, true, false, true)
	while timer.time_left > 0.0:
		await get_tree().process_frame
		if not is_instance_valid(conv) or not conv.is_active():
			if get_tree().get_nodes_in_group("story_card").is_empty():
				return true
			continue
		if DialogSystem.is_open and (conv.scene_panel == null or conv.scene_panel._bg.texture == null):
			_no_picture += 1
		if conv.runner and conv.runner.is_busy():
			if conv.scene_panel and conv.scene_panel.is_shown():
				_picture_over_speech += 1
			if conv.runner.is_active() and conv.runner.panel and not conv.runner._in_flight:
				STTManager.listening_completed.emit(conv.runner.target)
				await _frames(4)
			continue
		var ks := get_tree().get_first_node_in_group("kingdom_screen") as KingdomScreen
		if ks:
			if ks.runner and ks.runner.is_busy():
				if ks.runner.is_active() and not ks.runner._in_flight:
					STTManager.listening_completed.emit(ks.runner.target)
					await _frames(4)
			elif not _builds.is_empty():
				ks._on_build(str(_builds.pop_front()))
				await _frames(3)
			else:
				ks.close()
				await _frames(3)
			continue
		if not get_tree().get_nodes_in_group("quest_log").is_empty():
			continue
		if not conv._choice_box.is_empty():
			var pick := ""
			for id in conv._choice_box:
				if str(conv._choice_box[id].get("label", "")) == "Bye" and _picks > 0:
					pick = id
			if pick == "":
				pick = conv._choice_box.keys()[0]
				_picks += 1
			else:
				_picks = 0
			conv._on_choice(pick)
			await _frames(3)
			continue
		if DialogSystem.is_open:
			conv._on_next("next")
			await _frames(3)
	return false


func _talk(npc_name: String) -> bool:
	var npc := get_tree().current_scene.find_child(npc_name, true, false)
	if npc == null:
		_check("found %s" % npc_name, false)
		return false
	_picks = 0
	npc.player_interact()
	await _frames(2)
	return await _drive()


func _run_script(id: String) -> bool:
	_picks = 0
	_conv().run_script(id)
	await _frames(2)
	return await _drive()


func _go(path: String, marker: String) -> bool:
	StorySession.travel(path, marker)
	var ok := await _wait(func(): return not LevelManager.is_loading and get_tree().current_scene is StoryLevel \
		and get_tree().current_scene.scene_file_path == path, 15.0)
	await _frames(10)
	if _conv() and _conv().is_active():
		await _drive()
	return ok


func _test_playthrough() -> void:
	DirAccess.remove_absolute("user://save.sav")
	StoryState.reset()
	PlayerManager.look_chosen = true
	StorySession.start_from_title()
	_check("prologue starts in Dunmire", await _wait(func(): return get_tree().current_scene is StoryLevel \
		and get_tree().current_scene.name == "Dunmire" and not LevelManager.is_loading))
	await _frames(10)
	_check("arrival scene plays", await _drive())
	_check("arrival shows the dawn picture", _conv().panels_shown.has("p_dawn"), str(_conv().panels_shown))
	_check("main quest started", StoryQuests.step("p_dream") == 0, str(StoryState.quests))
	_check("HUD shows the goal", get_tree().current_scene.hud != null and StoryQuests.current_goal() == "Talk to Grandma Hesk")
	await _talk("Hesk")
	_check("Hesk gives the baskets", StoryQuests.step("p_dream") == 1 and int(StoryState.flags.get("baskets", 0)) == 3)
	await _talk("Tobin")
	_check("Tobin laughs: no words, no deal", StoryQuests.step("p_dream") == 2 and _conv().panels_shown.has("p_laugh"))
	_check("the bard is nameless until met", StoryLines.npc("lyra").name == "The Bard")
	await _talk("Lyra")
	_check("Lyra teaches and joins", StoryParty.has_member("lyra") and StoryQuests.step("p_dream") == 3,
		str(StoryState.quests))
	_check("placement ran", StoryCurriculum.is_placed())
	await _frames(2)
	_check("Lyra leaves her spot once she joins", get_tree().current_scene.find_child("Lyra", true, false) == null)
	await _talk("Fenn")
	_check("Fenn: clear the reed bed", StoryQuests.is_active("p_slimes") and StoryQuests.step("p_dream") == 4)
	_check("the arrow points at the reed bed", StoryQuests.current_target() == "ReedBed")
	StoryWorld.after_battle("slime_one", "won")
	StoryWorld.after_battle("slime_one", "won")
	_check("two slimes clear the reeds", StoryQuests.step("p_slimes") == 1 and StoryQuests.step("p_dream") == 5)
	await _talk("Fenn")
	_check("Fenn thanks you: five baskets", StoryQuests.is_done("p_slimes") and StoryQuests.step("p_dream") == 6
		and int(StoryState.flags.get("baskets", 0)) == 5)
	await _talk("Pell")
	var goat := get_tree().current_scene.find_child("Goat", true, false)
	goat._in_range = true
	goat.player_interact()
	await _frames(2)
	await _drive()
	_check("goat called home", StoryQuests.step("p_goat") == 1)
	await _talk("Pell")
	_check("goat quest done", StoryQuests.is_done("p_goat"))
	await _talk("Tobin")
	_check("baskets sold, seed bought", StoryWorld.flag("sold_baskets") and StoryWorld.flag("has_seed"))
	_check("quest at bring the seed", StoryQuests.step("p_dream") == 7, str(StoryState.quests))
	await _talk("Hesk")
	_check("the dam is found, the dream told", StoryQuests.step("p_dream") == 8 and _conv().panels_shown.has("p_dry"))
	var fire := get_tree().current_scene.find_child("RestFire", true, false)
	fire._in_range = true
	fire.player_interact()
	await _frames(2)
	await _drive()
	_check("the village pools its baskets", StoryWorld.flag("baskets_pooled") and _conv().panels_shown.has("p_night"))
	_check("prologue done -> chapter 1", StoryQuests.is_done("p_dream") and StoryState.chapter == 1
		and StoryWorld.flag("road_open") and StoryQuests.is_active("c1_market"), str(StoryState.quests))
	_check("rest saved the story", StoryState.is_started(SaveManager.read_saved_story()))

	# --- chapter 1
	_check("to the Reedway", await _go("res://story/levels/reedway.tscn", "WestGate"))
	_check("to Cobbleford", await _go("res://story/levels/cobbleford.tscn", "WestGate"))
	_check("arrival sets the market step", StoryQuests.step("c1_market") == 1, str(StoryState.quests))
	# Leaving Marla at her first line still sells the baskets (the Leave flush).
	var coins_before := PlayerManager.bonfire_points
	var marla := get_tree().current_scene.find_child("Marla", true, false)
	marla.player_interact()
	await _frames(4)
	_conv().leave()
	await _frames(4)
	_check("leaving a talk keeps its progress", StoryQuests.step("c1_market") == 2
		and PlayerManager.bonfire_points == coins_before + 20,
		"%s coins %d -> %d" % [StoryState.quests, coins_before, PlayerManager.bonfire_points])
	_check("no talk is left open", not _conv().is_active() and not DialogSystem.is_open)
	await _talk("Bram")
	_check("cart bought", StoryWorld.flag("has_cart") and StoryQuests.step("c1_market") == 3, str(StoryState.flags))
	await _talk("Dyer")
	_check("dyer quest", StoryQuests.is_done("c1_colors"))
	await _talk("Baker")
	await _talk("Ada")
	await _talk("Baker")
	_check("bread quest", StoryQuests.is_done("c1_bread"))
	_check("side jobs pay for the deed", PlayerManager.bonfire_points >= 20, str(PlayerManager.bonfire_points))
	await _talk("Clerk")
	_check("deed bought", StoryWorld.flag("has_deed") and StoryWorld.flag("robbery_pending")
		and StoryQuests.step("c1_market") == 4, "%s %s" % [StoryState.quests, StoryState.flags])
	var purse := PlayerManager.bonfire_points
	_check("back on the Reedway", await _go("res://story/levels/reedway.tscn", "EastGate"))
	_check("robbed of purse and deed!", StoryWorld.flag("robbed") and PlayerManager.bonfire_points == 0
		and not StoryWorld.flag("has_deed") and int(StoryState.flags.get("stolen", -1)) == purse)
	var arrow = get_tree().current_scene.hud._target()
	_check("the arrow points at the hideout", arrow != null and arrow.name == "ExitHideout", str(arrow))
	_check("into the hideout", await _go("res://story/levels/goblin_hideout.tscn", "Entry"))
	_check("the Tollmaster is there", get_tree().current_scene.find_child("Tollmaster", true, false) != null)
	# The boss fight itself is covered by test_story_battle; here: its aftermath.
	StoryWorld.after_battle("tollmaster", "won")
	await _run_script("tollmaster_after")
	_check("exactly the purse back, plus a reward", PlayerManager.bonfire_points == purse + 10,
		"%d vs %d" % [PlayerManager.bonfire_points, purse])
	_check("deed back -> chapter 2", StoryWorld.flag("has_deed") and StoryState.chapter == 2
		and StoryQuests.is_done("c1_market") and StoryQuests.is_active("c2_scout"), str(StoryState.quests))
	_check("party kept", StoryParty.has_member("lyra"))
	StoryParty.ensure_hero()
	_check("hero HP mirrored to the hearts", PlayerManager.player.max_hp == int(StoryParty.member("hero").max_hp))
	_check("to Cobbleford again", await _go("res://story/levels/cobbleford.tscn", "WestGate"))
	await _chapters_2_to_6()
	_check("every talk showed a picture", _no_picture == 0, "%d frames without" % _no_picture)
	_check("pictures hide under speech cards", _picture_over_speech == 0, "%d frames over" % _picture_over_speech)


func _boss(id: String, script_id: String) -> void:
	var node := get_tree().current_scene.find_child(id.capitalize(), true, false)
	_check("%s is awake" % id, node != null and not node.is_dormant(), str(node))
	StoryWorld.after_battle(id, "won")
	await _run_script(script_id)


func _chapters_2_to_6() -> void:
	# --- chapter 2
	_check("into Whisperwood", await _go("res://story/levels/whisperwood.tscn", "WestGate"))
	_check("lost in the woods", _conv().panels_shown.has("c2_lost"))
	await _talk("Wren")
	_check("Wren joins", StoryParty.has_member("wren") and StoryQuests.step("c2_scout") == 1)
	await _frames(2)
	_check("Wren leaves her spot", get_tree().current_scene.find_child("Wren", true, false) == null)
	await _talk("Hermit")
	_check("hermit gives the way", StoryQuests.step("c2_scout") == 2)
	await _talk("Caravan")
	_check("caravan guided", StoryWorld.flag("caravan_safe") and StoryQuests.step("c2_scout") == 3)
	await _frames(3)
	await _boss("rootkeeper", "rootkeeper_after")
	_check("chapter 3 begins", StoryState.chapter == 3 and StoryWorld.flag("hamlet_open"))
	# --- chapter 3
	_check("to the hamlet", await _go("res://story/levels/hamlet.tscn", "WestGate"))
	_check("kingdom founded", StoryKingdom.founded())
	await _frames(3)
	_check("Oda is not here yet", get_tree().current_scene.find_child("Oda", true, false) == null)
	await _talk("Builder")
	_check("Wren and Tam settle", StoryKingdom.settlers().size() == 2 and StoryQuests.step("c3_plot") == 1,
		str(StoryKingdom.settlers()))
	PlayerManager.bonfire_points += 100
	_builds = ["well", "houses"]
	var board := get_tree().current_scene.find_child("KingdomBoard", true, false)
	board._in_range = true
	board.player_interact()
	await _frames(2)
	await _drive()
	_check("well and houses built", StoryKingdom.has_building("well") and StoryKingdom.has_building("houses"))
	_check("the flood comes", StoryWorld.flag("flood_coming") and StoryQuests.step("c3_plot") == 2)
	await _frames(3)
	await _boss("floodcrown", "floodcrown_after")
	_check("the flood brings Dunmire's people", StoryQuests.step("c3_plot") == 3 and StoryWorld.flag("oda_here"))
	await _frames(3)
	await _talk("Oda")
	_check("Oda joins and settles", StoryParty.has_member("oda") and StoryKingdom.settlers().has("oda"))
	_check("chapter 4 begins", StoryState.chapter == 4 and StoryWorld.flag("ashvale_open")
		and StoryKingdom.settlers().size() == 5, str(StoryKingdom.settlers()))
	# --- chapter 4
	_check("to Ashvale", await _go("res://story/levels/ashvale.tscn", "SouthGate"))
	await _talk("Judge")
	_check("first hearing lost", StoryQuests.step("c4_neighbours") == 1)
	await _talk("Witness")
	_check("witness found", StoryWorld.flag("witness_found") and StoryQuests.step("c4_neighbours") == 2)
	await _talk("Judge")
	_check("second hearing won", StoryWorld.flag("champion_called"))
	await _frames(3)
	await _boss("champion", "champion_after")
	_check("Corrin joins, chapter 5", StoryParty.has_member("corrin") and StoryState.chapter == 5)
	# --- chapter 5
	_check("home for the council", await _go("res://story/levels/hamlet.tscn", "NorthGate"))
	await _frames(3)
	await _talk("Elder")
	await _talk("Envoy")
	_check("betrayal", StoryWorld.flag("sable_betrayed") and StoryQuests.step("c5_council") == 1, str(StoryState.quests))
	await _talk("Envoy")
	_check("valleys won back", StoryWorld.flag("bridge_open"))
	_check("to the old bridge", await _go("res://story/levels/old_bridge.tscn", "NorthGate"))
	await _boss("sable", "sable_after")
	_check("chapter 6 begins", StoryState.chapter == 6 and StoryWorld.flag("pass_open"))
	# --- chapter 6
	_check("back home", await _go("res://story/levels/hamlet.tscn", "SouthGate"))
	_check("to the pass", await _go("res://story/levels/varl_pass.tscn", "WestGate"))
	await _talk("Soldier")
	_check("soldiers won over", StoryWorld.flag("soldiers_won"))
	await _frames(3)
	await _boss("varl", "varl_after")
	_check("back for the speech", await _wait(func(): return not LevelManager.is_loading \
		and get_tree().current_scene is StoryLevel and get_tree().current_scene.name == "NewDunmire", 15.0))
	await _frames(10)
	if _conv() and _conv().is_active():
		await _drive()
	var podium := get_tree().current_scene.find_child("Podium", true, false)
	podium._in_range = true
	podium.player_interact()
	await _frames(2)
	await _drive()
	_check("the story is complete", StoryWorld.flag("story_complete") and StoryQuests.is_done("c6_crown"))
	_check("a title was chosen", str(StoryState.flags.get("title", "")) != "", str(StoryState.flags.get("title")))
	_check("the whole party", ["lyra", "wren", "oda", "corrin"].all(func(m): return StoryParty.has_member(m)))
