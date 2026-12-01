## World consequences shared by monsters, talks and levels.
class_name StoryWorld
extends RefCounted


## Marks a fight as beaten (bosses and placed monsters with an id don't
## come back), and runs story hooks for special fights.
static func after_battle(encounter: String, outcome: String) -> void:
	if outcome != "won" and outcome != "peace":
		return
	StoryState.flags["beat_" + encounter] = true
	var enc := StoryMonsters.encounter(encounter)
	if bool(enc.get("boss", false)) and not StoryState.bosses.has(encounter):
		StoryState.bosses.append(encounter)
	# The reed-bed slimes quest counts its fights.
	if StoryQuests.is_active("p_slimes") and StoryQuests.step("p_slimes") == 0 and encounter.begins_with("slime"):
		var n := int(StoryState.flags.get("reed_slimes", 0)) + 1
		StoryState.flags["reed_slimes"] = n
		if n >= 2:
			StoryQuests.set_step("p_slimes", 1)
			# The Prologue's main line waits on the same slimes.
			if StoryQuests.step("p_dream") == 4:
				StoryQuests.set_step("p_dream", 5)


static func flag(f: String) -> bool:
	return bool(StoryState.flags.get(f, false))
