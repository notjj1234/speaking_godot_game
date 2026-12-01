## Story mode's turn-based battle (docs/story_mode/PLAN.md §3 "Battle detail").
##
##   var battle := BattleScreen.start(level, "slime_one", {"first_strike": true})
##   var outcome: String = await battle.finished   # won / peace / fled / lost
##
## A full-screen CanvasLayer over the paused world: monsters face the camera
## (frame 0 of their sheets), the party is seen from behind (frame 3; the hero
## in their own look through PlayerLook), command chips in a 3-column grid.
## Picking a command: tap it (then say its phrase in StorySpeechPanel), or say
## the phrase straight away while the chips are up. The phrase's tier sets
## the power (StoryCurriculum.power_for); a failed phrase still acts at half
## power. WordTracker.speech_challenge_active stays on for the whole battle so
## pause is blocked (the world is paused under it); sounds lift it briefly.
class_name BattleScreen
extends CanvasLayer

signal finished(outcome: String)

const LAYER := 7
const HERO_SHEET := preload("res://player/Sprites/PlayerSprite03.png")
const BG_TILE := "res://tile_maps/sprites/grass_tile.png"
const HIT_FLASH := Color(2.2, 2.2, 2.2)
const MSG_SEC := 0.9

## {id, data, hp, max_hp, phase, phases, node, sprite, bar, label, def_mult}
var foes: Array = []
## Live party dicts (StoryParty.fighters()) + runtime "defending".
var fighters: Array = []
var actor_index := 0
var round_no := 0
var min_tier := 0
var boss := false
var first_strike := false
var encounter_id := ""
var outcome := ""
var pending_cmd := ""
var pending_item := ""
var pending_result: Dictionary = {}
var runner: StorySpeechRunner
var machine: BattleStateMachine
## Rewards summed on victory.
var reward_xp := 0
var reward_coins := 0
var reward_items: Array = []

var _bg: TextureRect
## Tests: the backdrop in use ("" = the tinted grass fallback).
var backdrop_id := ""
var _shade: ColorRect
var _msg_panel: PanelContainer
var _msg: Label
var _grid: GridContainer
var _turn_label: Label
var _party_nodes: Array = []
var _layer_id := 0
var _prev_music: StringName = &""
var _was_paused := false


static func start(host: Node, id: String, opts: Dictionary = {}) -> BattleScreen:
	var b := BattleScreen.new()
	b.encounter_id = id
	b.first_strike = bool(opts.get("first_strike", false))
	host.get_tree().root.add_child(b)
	return b


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "BattleScreen"


func _ready() -> void:
	add_to_group("story_battle")
	var enc := StoryMonsters.encounter(encounter_id)
	boss = bool(enc.get("boss", false))
	min_tier = mini(StoryChapters.min_tier(StoryState.chapter), 1)
	_was_paused = get_tree().paused
	get_tree().paused = true
	_set_flag(true)
	_suppress_gameplay(true)
	var music := get_node_or_null("/root/MusicManager")
	if music:
		_prev_music = music.current_track()
		music.play_track(StringName(enc.get("music", &"story_battle" if _has_track(&"story_battle") else &"ruins")))
	_build_ui()
	_layer_id = UiInputRouter.push_layer(&"story_battle", self)
	for id in enc.get("pack", ["mud_slime"]):
		_add_foe(str(id))
	fighters = StoryParty.fighters()
	for m in fighters:
		m["defending"] = false
		if int(m.get("hp", 0)) <= 0:
			m["hp"] = 1 if str(m.id) == "hero" else 0
		_add_party_node(m)
	runner = StorySpeechRunner.new()
	add_child(runner)
	get_viewport().size_changed.connect(_layout)
	_layout()
	machine = BattleStateMachine.new()
	machine.name = "StateMachine"
	for pair in [["Intro", BattleStateIntro], ["Choose", BattleStateChoose], ["Speak", BattleStateSpeak],
			["Resolve", BattleStateResolve], ["EnemyTurn", BattleStateEnemyTurn],
			["Victory", BattleStateVictory], ["Defeat", BattleStateDefeat], ["End", BattleStateEnd]]:
		var node: BattleState = pair[1].new()
		node.name = pair[0]
		machine.add_child(node)
	add_child(machine)
	machine.initialize(self)


func _has_track(track: StringName) -> bool:
	var music := get_node_or_null("/root/MusicManager")
	if music == null:
		return false
	var tracks = music.get("TRACKS")
	return tracks is Dictionary and tracks.has(track)


func _exit_tree() -> void:
	if _layer_id != 0:
		UiInputRouter.pop_layer(_layer_id)
		_layer_id = 0


# --- turn bookkeeping -----------------------------------------------------------

func living_foes() -> Array:
	return foes.filter(func(f): return int(f.hp) > 0)


func living_fighters() -> Array:
	return fighters.filter(func(m): return int(m.hp) > 0)


func current_actor() -> Dictionary:
	return fighters[actor_index] if actor_index < fighters.size() else {}


## The next living party member after the current one; false at round end.
func advance_actor() -> bool:
	actor_index += 1
	while actor_index < fighters.size() and int(fighters[actor_index].hp) <= 0:
		actor_index += 1
	return actor_index < fighters.size()


func begin_round() -> void:
	round_no += 1
	actor_index = -1
	for m in fighters:
		m["defending"] = false
	advance_actor()


func target_foe() -> Dictionary:
	var alive := living_foes()
	return alive[0] if not alive.is_empty() else {}


func foe_noun() -> String:
	var t := target_foe()
	return str(t.data.get("noun", "monster")) if not t.is_empty() else "monster"


func any_talkable() -> bool:
	return living_foes().any(func(f): return f.data.has("talk") and not bool(f.data.get("boss", false)))


# --- effects ----------------------------------------------------------------------

## Applies the pending command for `actor` with `result` (a speech result).
func resolve_action(actor: Dictionary, cmd: String, result: Dictionary) -> void:
	var power := StoryCurriculum.power_for(result)
	var crit := StoryCurriculum.is_crit(result)
	var who := StoryParty.display_name(str(actor.id))
	var tier_note := _tier_note(result)
	match cmd:
		"cmd_attack", "cmd_shoot", "cmd_magic":
			var foe := target_foe()
			if foe.is_empty():
				return
			var mult: float = {"cmd_attack": 1.0, "cmd_shoot": 1.1, "cmd_magic": 1.3}[cmd]
			var def := float(foe.data.get("def", 0)) * float(foe.get("def_mult", 1.0))
			if cmd == "cmd_magic":
				def *= 0.5
			var dmg := maxi(1, int(round(float(StoryParty.attack_of(actor)) * power * mult * (1.5 if crit else 1.0) \
				* randf_range(0.9, 1.1) - def)))
			await _actor_lunge(actor)
			_sfx_combat(_weapon_sound(actor, cmd))
			await damage_foe(foe, dmg, crit)
			await say("%s %s the %s! %d damage.%s" % [who, {"cmd_attack": "hits", "cmd_shoot": "shoots",
				"cmd_magic": "burns"}[cmd], foe.data.name, dmg, tier_note])
		"cmd_defend":
			actor["defending"] = true
			await say("%s gets ready to block.%s" % [who, tier_note])
		"cmd_guard_all":
			for m in living_fighters():
				m["defending"] = true
			await say("%s protects everyone!%s" % [who, tier_note])
		"cmd_sing", "cmd_heal":
			var total := 0
			for m in living_fighters():
				var amt := maxi(1, int(round(float(m.max_hp) * 0.3 * power)))
				total += heal_member(m, amt)
			_sfx(&"correct")
			await say("%s sings. Everyone feels better! (+%d)%s" % [who, total, tier_note])
		"cmd_wisdom":
			for f in living_foes():
				f["def_mult"] = 0.4
			var foe := target_foe()
			var dmg := maxi(1, int(round(float(StoryParty.attack_of(actor)) * 0.6 * power)))
			await damage_foe(foe, dmg, false)
			await say("%s finds the weak spot! Their guard is down.%s" % [who, tier_note])
		"cmd_item":
			var item: ItemData = load(pending_item) if pending_item != "" else null
			if item == null or not StoryParty.consume_item(pending_item):
				await say("The bag is empty.")
				return
			var heal := 4
			for e in item.effects:
				if e is ItemEffectHeal:
					heal = int(e.heal_amount)
			var m := _weakest_fighter()
			var got := heal_member(m, maxi(1, int(round(float(heal) * maxf(power, 1.0) * 1.5))))
			_sfx(&"purchase")
			await say("%s uses the %s. %s +%d HP." % [who, item.name.to_lower(), StoryParty.display_name(str(m.id)), got])
		"cmd_talk":
			var foe := _talk_target()
			if foe.is_empty():
				await say("Nobody here wants to talk.")
				return
			if bool(result.get("passed", false)):
				var gift := int(foe.data.talk.get("gift", 1))
				reward_coins += gift + int(foe.data.get("coins", 0)) / 2
				reward_xp += int(foe.data.get("xp", 0)) / 2
				foe["hp"] = 0
				foe["peace"] = true
				await _fade_foe(foe)
				_sfx(&"victory")
				await say("The %s understands you and leaves in peace. (+%d coins)" % [foe.data.name, gift])
			else:
				await say("The %s does not understand. Try other words." % foe.data.name)
		"cmd_run":
			if boss:
				await say("You can't run from this fight!")
				return
			if bool(result.get("passed", false)) or randf() < 0.4:
				outcome = "fled"
				await say("You run away!")
			else:
				await say("You couldn't get away!")


func heal_member(m: Dictionary, amount: int) -> int:
	var before := int(m.hp)
	m["hp"] = mini(int(m.max_hp), int(m.hp) + amount)
	_refresh_party()
	return int(m.hp) - before


func damage_foe(foe: Dictionary, dmg: int, crit: bool) -> void:
	foe["hp"] = maxi(0, int(foe.hp) - dmg)
	var sprite: Sprite2D = foe.sprite
	DamageNumber.spawn(foe.node.position + Vector2(0, -sprite_height(foe) * 0.6), dmg, crit, self)
	await _flash(sprite)
	_refresh_foes()
	if int(foe.hp) <= 0:
		if int(foe.phase) < int(foe.phases) - 1:
			foe["phase"] = int(foe.phase) + 1
			foe["hp"] = int(foe.max_hp)
			min_tier = mini(mini(int(foe.phase), StoryState.tier_pref + 1), StoryWords.MAX_TIER)
			_refresh_foes()
			_sfx(&"phase")
			await say("%s gets angry! (phase %d/%d)" % [foe.data.name, int(foe.phase) + 1, int(foe.phases)])
		else:
			reward_xp += int(foe.data.get("xp", 0))
			reward_coins += int(foe.data.get("coins", 0))
			for drop in foe.data.get("drops", []):
				if randi() % 100 < int(drop[1]):
					reward_items.append(str(drop[0]))
			_sfx_combat("enemy_%s_die" % str(foe.data.get("sound", "slime")))
			await _fade_foe(foe)


## One monster's attack on a fighter; `guard_mult` from an answered question.
func foe_attack(foe: Dictionary, target: Dictionary, guard_mult: float = 1.0) -> void:
	var dmg := maxi(1, int(round(float(foe.data.atk) * randf_range(0.85, 1.15) \
		- float(StoryParty.defense_of(target)) * 0.5)))
	if bool(target.get("defending", false)):
		dmg = maxi(1, dmg / 2)
	dmg = maxi(1, int(round(float(dmg) * guard_mult * StoryKingdom.monster_weaken())))
	var node: Node2D = foe.node
	var t := create_tween()
	t.tween_property(node, "position:y", node.position.y + 14.0, 0.1)
	t.tween_property(node, "position:y", node.position.y, 0.12)
	await t.finished
	_sfx_combat("hit_player")
	target["hp"] = maxi(0, int(target.hp) - dmg)
	var pn := _party_node(str(target.id))
	if pn:
		DamageNumber.spawn(pn.position + Vector2(0, -60), dmg, false, self)
		await _flash(pn.get_node("Body"))
	_refresh_party()
	await say("%s hits %s for %d.%s" % [foe.data.name, StoryParty.display_name(str(target.id)), dmg,
		" (blocked half)" if bool(target.get("defending", false)) else ""])
	if int(target.hp) <= 0:
		await say("%s falls!" % StoryParty.display_name(str(target.id)))


func _weakest_fighter() -> Dictionary:
	var best: Dictionary = fighters[0]
	for m in living_fighters():
		if float(m.hp) / float(m.max_hp) < float(best.hp) / float(maxi(int(best.max_hp), 1)) or int(best.hp) <= 0:
			best = m
	return best


func _talk_target() -> Dictionary:
	for f in living_foes():
		if f.data.has("talk") and not bool(f.data.get("boss", false)):
			return f
	return {}


func _tier_note(result: Dictionary) -> String:
	if not bool(result.get("passed", false)):
		return " (weak)"
	if bool(result.get("by_tile", false)):
		return ""
	if StoryCurriculum.is_crit(result):
		return " Perfect!"
	return ["", " Good words!", " Great words!", " Amazing words!"][clampi(int(result.get("tier", 0)), 0, 3)]


# --- speech -------------------------------------------------------------------------

## Runs the speech panel for a word; restores the battle's flag afterwards.
func speak(word: String, heading: String, extra_vars: Dictionary = {}) -> Dictionary:
	_show_grid(false)
	var vars := {"foe": foe_noun()}
	vars.merge(extra_vars, true)
	runner.run(word, {"min_tier": min_tier, "vars": vars, "heading": heading})
	var result: Dictionary = await runner.finished
	_set_flag(true)
	return result


func say(text: String, sec: float = MSG_SEC) -> void:
	_msg.text = text
	_msg_panel.visible = true
	await get_tree().create_timer(sec, true, false, true).timeout


func set_turn_label(text: String) -> void:
	_turn_label.text = text


## Command chips for the current actor; `on_pick(cmd)`.
func show_commands(cmds: Array, on_pick: Callable) -> void:
	_clear_grid()
	for cmd in cmds:
		var label := _command_label(str(cmd))
		_add_chip(label, StoryWords.icon(str(cmd)), func(): on_pick.call(str(cmd)))
	_show_grid(true)


## Item chips (story bag heals); `on_pick(path)`, "" = back.
func show_items(on_pick: Callable) -> bool:
	_clear_grid()
	var any := false
	for path in ["res://items/apple.tres", "res://items/potion.tres"]:
		var n := PlayerManager.item_count(path)
		if n <= 0:
			continue
		any = true
		var item: ItemData = load(path)
		_add_chip("%s x%d" % [item.name, n], item.texture, func(): on_pick.call(path))
	_add_chip("Back", StoryWords.icon("left"), func(): on_pick.call(""))
	_show_grid(true)
	return any


func command_chip(cmd: String) -> Button:
	var label := _command_label(cmd)
	for b in _grid.get_children():
		if b is Button and b.text == label:
			return b
	return null


static func _command_label(cmd: String) -> String:
	return {"cmd_attack": "Attack", "cmd_defend": "Defend", "cmd_item": "Item", "cmd_talk": "Talk",
		"cmd_run": "Run", "cmd_sing": "Sing", "cmd_magic": "Magic", "cmd_shoot": "Shoot",
		"cmd_guard_all": "Protect", "cmd_wisdom": "Weak spot", "cmd_heal": "Heal"}.get(cmd, cmd)


# --- ending ---------------------------------------------------------------------------

func finish(result: String) -> void:
	outcome = result
	_set_flag(false)
	_suppress_gameplay(false)
	for m in fighters:
		m.erase("defending")
	StoryParty.sync_hero_to_player()
	var music := get_node_or_null("/root/MusicManager")
	if music and _prev_music != &"":
		music.play_track(_prev_music)
	get_tree().paused = _was_paused
	finished.emit(outcome)
	queue_free()


# --- UI ------------------------------------------------------------------------------

func _build_ui() -> void:
	_bg = TextureRect.new()
	# The level's generated backdrop (build_story_panels.py), cropped to fill
	# the screen; the old tinted grass tile only when there is none.
	var level := get_tree().current_scene
	var biome := str(level.get("battle_backdrop")) if level and level.get("battle_backdrop") != null else ""
	var backdrop := StoryPanels.battle_path(biome) if biome != "" else ""
	if backdrop != "" and ResourceLoader.exists(backdrop):
		_bg.texture = load(backdrop)
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		backdrop_id = biome
	else:
		if ResourceLoader.exists(BG_TILE):
			_bg.texture = load(BG_TILE)
		_bg.stretch_mode = TextureRect.STRETCH_TILE
		_bg.modulate = StoryChapters.battle_tint(StoryState.chapter)
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.25)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_turn_label = Label.new()
	_turn_label.add_theme_font_size_override("font_size", 16)
	_turn_label.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_turn_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	_turn_label.add_theme_constant_override("outline_size", 4)
	add_child(_turn_label)
	_msg_panel = PanelContainer.new()
	_msg_panel.add_theme_stylebox_override("panel", DialogSystemNode.parchment_style(2, 8, 8))
	_msg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_msg_panel)
	_msg = Label.new()
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 16)
	_msg.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	_msg_panel.add_child(_msg)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)


func _add_foe(id: String) -> void:
	var data := StoryMonsters.get_monster(id)
	var node := Node2D.new()
	add_child(node)
	var art: Dictionary = data.art
	var sprite := Sprite2D.new()
	sprite.name = "Body"
	sprite.texture = load(str(art.sheet))
	sprite.hframes = int(art.hframes)
	sprite.vframes = int(art.vframes)
	sprite.frame = 0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = data.get("tint", Color.WHITE)
	sprite.scale = Vector2.ONE * (2.0 if int(art.cell) == 64 else 1.25)
	sprite.offset = Vector2(0, -float(art.cell) * 0.5)
	node.add_child(sprite)
	var label := _small_label(str(data.name))
	node.add_child(label)
	var bar := _bar(Color(0.8, 0.2, 0.2))
	node.add_child(bar)
	var phases := int(data.get("phases", 1))
	foes.append({"id": id, "data": data, "hp": int(data.hp), "max_hp": int(data.hp), "phase": 0,
		"phases": phases, "node": node, "sprite": sprite, "bar": bar, "label": label, "def_mult": 1.0})
	var t := sprite.create_tween().set_loops()
	t.tween_property(sprite, "position:y", -3.0, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(sprite, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_SINE)


func sprite_height(foe: Dictionary) -> float:
	var art: Dictionary = foe.data.art
	return float(art.cell) * (2.0 if int(art.cell) == 64 else 1.25)


func _add_party_node(m: Dictionary) -> void:
	var node := Node2D.new()
	node.name = "Party_%s" % m.id
	add_child(node)
	var sprite := Sprite2D.new()
	sprite.name = "Body"
	var d: Dictionary = StoryParty.MEMBERS.get(str(m.id), StoryParty.MEMBERS.hero)
	sprite.texture = HERO_SHEET if str(m.id) == "hero" else (load(str(d.sheet)) if ResourceLoader.exists(str(d.sheet)) else HERO_SHEET)
	sprite.hframes = 16
	sprite.vframes = 3
	sprite.frame = 3
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(1.5, 1.5)
	sprite.offset = Vector2(0, -22)
	node.add_child(sprite)
	if str(m.id) == "hero":
		var look := PlayerLook.new()
		look.name = "Look"
		look.look = PlayerManager.appearance.duplicate()
		sprite.add_child(look)
	var label := _small_label(StoryParty.display_name(str(m.id)))
	label.name = "Name"
	node.add_child(label)
	var bar := _bar(Color(0.25, 0.75, 0.3))
	bar.name = "Bar"
	node.add_child(bar)
	_party_nodes.append(node)


func _party_node(id: String) -> Node2D:
	for n in _party_nodes:
		if n.name == "Party_%s" % id:
			return n
	return null


func _small_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(96, 0)
	l.position = Vector2(-48, 4)
	return l


func _bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(72, 8)
	b.size = Vector2(72, 8)
	b.position = Vector2(-36, 24)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.08, 0.06, 0.85)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _refresh_foes() -> void:
	for f in foes:
		var bar: ProgressBar = f.bar
		bar.max_value = int(f.max_hp)
		bar.value = int(f.hp)
		var label: Label = f.label
		label.text = str(f.data.name) + (" %d/%d" % [int(f.phase) + 1, int(f.phases)] if int(f.phases) > 1 else "")


func _refresh_party() -> void:
	for m in fighters:
		var n := _party_node(str(m.id))
		if n == null:
			continue
		var bar: ProgressBar = n.get_node("Bar")
		bar.max_value = int(m.max_hp)
		bar.value = int(m.hp)
		var label: Label = n.get_node("Name")
		label.text = "%s %d/%d" % [StoryParty.display_name(str(m.id)), int(m.hp), int(m.max_hp)]
		n.modulate = Color(1, 1, 1, 0.45) if int(m.hp) <= 0 else Color.WHITE


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var portrait := view.y > view.x
	var w := view.x
	var h := view.y
	for i in foes.size():
		var node: Node2D = foes[i].node
		node.position = Vector2(w * (float(i) + 1.0) / float(foes.size() + 1), h * (0.3 if portrait else 0.3))
	for i in _party_nodes.size():
		var node: Node2D = _party_nodes[i]
		node.position = Vector2(w * (float(i) + 1.0) / float(_party_nodes.size() + 1), h * (0.62 if portrait else 0.665))
	var mw := minf(w - 24.0, 440.0)
	_msg_panel.custom_minimum_size = Vector2(mw, 0)
	_msg_panel.size = Vector2(mw, 0)
	_msg_panel.reset_size()
	_msg_panel.position = Vector2((w - mw) * 0.5, h * (0.42 if portrait else 0.385))
	var cols := 3
	var chip_w := minf((w - 24.0 - 12.0) / float(cols), 140.0)
	for b in _grid.get_children():
		b.custom_minimum_size = Vector2(chip_w, 48)
	_grid.reset_size()
	var gs := _grid.get_combined_minimum_size()
	_grid.position = Vector2((w - gs.x) * 0.5, h - gs.y - 12.0)
	_turn_label.position = Vector2(12, h * (0.62 if portrait else 0.665) + 36.0)
	_turn_label.size = Vector2(w - 24, 24)
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.position.y = minf(_turn_label.position.y, _grid.position.y - 24.0)
	_refresh_foes()
	_refresh_party()


func _clear_grid() -> void:
	for b in _grid.get_children():
		UiInputRouter.unbind(b)
		_grid.remove_child(b)
		b.queue_free()


func _add_chip(text: String, icon: Texture2D, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.icon = icon
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", DialogSystemNode.SAY_INK)
	b.add_theme_stylebox_override("normal", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("hover", DialogSystemNode.parchment_style(2, 6, 6))
	b.add_theme_stylebox_override("pressed", DialogSystemNode.parchment_style(3, 6, 6, Color(0.9, 0.95, 0.85)))
	_grid.add_child(b)
	UiInputRouter.bind_button(b, cb, _layer_id)
	_layout()


func _show_grid(on: bool) -> void:
	_grid.visible = on


func _flash(item: CanvasItem) -> void:
	if item == null:
		return
	item.self_modulate = HIT_FLASH
	var t := item.create_tween()
	t.tween_property(item, "self_modulate", Color.WHITE, 0.25)
	await t.finished


func _fade_foe(foe: Dictionary) -> void:
	var node: Node2D = foe.node
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", 0.0, 0.35)
	await t.finished
	node.visible = false


func _actor_lunge(actor: Dictionary) -> void:
	var n := _party_node(str(actor.id))
	if n == null:
		return
	var t := n.create_tween()
	t.tween_property(n, "position:y", n.position.y - 16.0, 0.08)
	t.tween_property(n, "position:y", n.position.y, 0.12)
	await t.finished


func _weapon_sound(actor: Dictionary, cmd: String) -> String:
	if cmd == "cmd_magic":
		return "weapon_staff_hit"
	if str(actor.id) == "hero":
		return "weapon_%s_hit" % PlayerManager.equipped_weapon
	return "weapon_stick_hit"


## Sounds: the battle keeps speech_challenge_active on (no pause), so lift it.
func _sfx(cue: StringName) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	_set_flag(false)
	sfx.play(cue)
	_set_flag(true)


func _sfx_combat(id: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null or not sfx.has_method("play_combat"):
		return
	_set_flag(false)
	sfx.play_combat(id, boss)
	_set_flag(true)


func _set_flag(on: bool) -> void:
	var tracker := get_node_or_null("/root/WordTracker")
	if tracker:
		tracker.speech_challenge_active = on


func _suppress_gameplay(on: bool) -> void:
	for group in ["touch_controls", "pause_button"]:
		for n in get_tree().get_nodes_in_group(group):
			if n.has_method("set_gameplay_suppressed"):
				n.set_gameplay_suppressed(on)
