## Rewards: XP (level ups), coins into the story purse, drops into the bag.
class_name BattleStateVictory
extends BattleState


func enter() -> void:
	_run()


func _run() -> void:
	var peaceful := battle.foes.all(func(f): return bool(f.get("peace", false)))
	battle._sfx(&"victory")
	await battle.say("Victory!" if not peaceful else "Peace!", 0.9)
	battle.reward_xp = int(round(float(battle.reward_xp) * StoryKingdom.xp_bonus()))
	var ups := StoryParty.give_xp(battle.reward_xp)
	PlayerManager.bonfire_points += battle.reward_coins
	var got := []
	for path in battle.reward_items:
		var item: ItemData = load(path)
		if item and PlayerManager.INVENTORY_DATA.add_item(item):
			got.append(item.name)
	var line := "+%d XP  +%d coins" % [battle.reward_xp, battle.reward_coins]
	if not got.is_empty():
		line += "  Found: %s" % ", ".join(got)
	await battle.say(line, 1.3)
	for who in ups:
		battle._sfx(&"phase")
		await battle.say("%s is stronger! (level up)" % who, 1.0)
	battle.finish("peace" if peaceful else "won")
