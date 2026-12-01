## Story mode monsters and encounters. Art reuses the project's own enemy
## sheets (frame 0 = facing the camera); names are the story's own.
## noun = the English word the player says in "{foe}" phrases.
## talk = the peaceful way out (cmd_talk): the word to say, the line that
## hints at it, and what happens. questions (chapter 2+) = an enemy turn that
## asks something; a fitting answer halves the damage.
class_name StoryMonsters
extends RefCounted

const SLIME := {"sheet": "res://enemies/slime/Slime.png", "hframes": 16, "vframes": 2, "cell": 64}
const BEETLE := {"sheet": "res://enemies/beetle/Beetle.png", "hframes": 16, "vframes": 2, "cell": 64}
const GOBLIN := {"sheet": "res://enemies/goblin/goblin.png", "hframes": 8, "vframes": 3, "cell": 64}
const BANDIT := {"sheet": "res://enemies/bandit/bandit.png", "hframes": 8, "vframes": 3, "cell": 64}
const ORC := {"sheet": "res://enemies/orc/orc.png", "hframes": 8, "vframes": 3, "cell": 64}
const SKELETON := {"sheet": "res://enemies/skeleton/skeleton.png", "hframes": 8, "vframes": 3, "cell": 64}
## Story bosses: one 128 px front frame each (tools/story_build/build_story_bosses.py).
const B_TOLL := {"sheet": "res://story/monsters/tollmaster.png", "hframes": 1, "vframes": 1, "cell": 128}
const B_ROOT := {"sheet": "res://story/monsters/rootkeeper.png", "hframes": 1, "vframes": 1, "cell": 128}
const B_FLOOD := {"sheet": "res://story/monsters/flood_crown.png", "hframes": 1, "vframes": 1, "cell": 128}
const B_CHAMP := {"sheet": "res://story/monsters/bone_champion.png", "hframes": 1, "vframes": 1, "cell": 128}
const B_SABLE := {"sheet": "res://story/monsters/sable.png", "hframes": 1, "vframes": 1, "cell": 128}
const B_VARL := {"sheet": "res://story/monsters/varl.png", "hframes": 1, "vframes": 1, "cell": 128}

const MONSTERS := {
	"mud_slime": {"name": "Mud Slime", "noun": "slime", "art": SLIME, "tint": Color(0.85, 0.7, 0.5),
		"hp": 7, "atk": 2, "def": 0, "spd": 3, "xp": 4, "coins": 2, "sound": "slime",
		"drops": [["res://items/slime_ball.tres", 40]],
		"talk": {"word": "go_away", "hint": "The slime wobbles. It only wants to go home.", "gift": 1}},
	"reed_beetle": {"name": "Reed Beetle", "noun": "beetle", "art": BEETLE, "tint": Color(1, 1, 1),
		"hp": 10, "atk": 3, "def": 1, "spd": 4, "xp": 6, "coins": 3, "sound": "beetle",
		"drops": [["res://items/apple.tres", 25]],
		"talk": {"word": "go_away", "hint": "The beetle clicks. It wants you out of its reeds.", "gift": 1}},
	"goblin_cutpurse": {"name": "Goblin Cutpurse", "noun": "goblin", "art": GOBLIN, "tint": Color(1, 1, 1),
		"hp": 13, "atk": 4, "def": 1, "spd": 6, "xp": 9, "coins": 5, "sound": "goblin",
		"drops": [["res://items/apple.tres", 30], ["res://items/potion.tres", 10]],
		"talk": {"word": "hungry", "hint": "The goblin's belly rumbles. Maybe it is just hungry?", "gift": 2}},
	"tollmaster": {"name": "Tollmaster Grubb", "noun": "goblin", "art": B_TOLL, "tint": Color(1, 1, 1),
		"hp": 30, "atk": 5, "def": 2, "spd": 5, "xp": 40, "coins": 20, "sound": "orc", "boss": true, "phases": 3,
		"drops": [["res://items/potion.tres", 100]]},
	"forest_wolf": {"name": "Whisper Wolf", "noun": "wolf", "art": BANDIT, "tint": Color(0.6, 0.6, 0.7),
		"hp": 16, "atk": 6, "def": 2, "spd": 8, "xp": 12, "coins": 5, "sound": "bandit",
		"drops": [["res://items/apple.tres", 30]],
		"talk": {"word": "go_away", "hint": "The wolf is lost and scared, like you.", "gift": 2},
		"questions": [{"ask": "Where are you going?", "word": "ans_going"}]},
	"road_bandit": {"name": "Road Bandit", "noun": "bandit", "art": BANDIT, "tint": Color(1, 1, 1),
		"hp": 18, "atk": 6, "def": 2, "spd": 7, "xp": 14, "coins": 8, "sound": "bandit",
		"drops": [["res://items/potion.tres", 20]],
		"talk": {"word": "ans_food_share", "hint": "The bandit is thin. They steal because they are hungry.", "gift": 3},
		"questions": [{"ask": "Where are you going?", "word": "ans_going"}, {"ask": "What is in your bag?", "word": "ans_bag"}]},
	"wood_spirit": {"name": "Old Rootkeeper", "noun": "monster", "art": B_ROOT, "tint": Color(1, 1, 1),
		"hp": 55, "atk": 7, "def": 3, "spd": 6, "xp": 70, "coins": 30, "sound": "slime", "boss": true, "phases": 3,
		"questions": [{"ask": "Which way is the river?", "word": "ans_direction"}]},
	"flood_skeleton": {"name": "Drowned Bones", "noun": "skeleton", "art": SKELETON, "tint": Color(0.8, 0.9, 1),
		"hp": 22, "atk": 8, "def": 3, "spd": 5, "xp": 18, "coins": 9, "sound": "skeleton",
		"talk": {"word": "ans_rest_now", "hint": "The bones are tired of wandering.", "gift": 3},
		"questions": [{"ask": "What can you do?", "word": "ans_can"}]},
	"marsh_orc": {"name": "Marsh Brute", "noun": "orc", "art": ORC, "tint": Color(0.8, 0.9, 0.7),
		"hp": 30, "atk": 9, "def": 4, "spd": 4, "xp": 24, "coins": 12, "sound": "orc",
		"talk": {"word": "ans_we_need", "hint": "The brute only wants work and food.", "gift": 4},
		"questions": [{"ask": "What do you need?", "word": "ans_we_need"}]},
	"flood_king": {"name": "The Flood Crown", "noun": "monster", "art": B_FLOOD, "tint": Color(1, 1, 1),
		"hp": 90, "atk": 10, "def": 4, "spd": 6, "xp": 120, "coins": 50, "sound": "slime", "boss": true, "phases": 3,
		"questions": [{"ask": "Why did you come here?", "word": "ans_why_here"}]},
	"ash_raider": {"name": "Ashvale Raider", "noun": "bandit", "art": BANDIT, "tint": Color(1.0, 0.75, 0.6),
		"hp": 34, "atk": 11, "def": 5, "spd": 8, "xp": 30, "coins": 14, "sound": "bandit",
		"talk": {"word": "ans_what_happened", "hint": "Ask the raider what really happened at the river.", "gift": 5},
		"questions": [{"ask": "What did you do yesterday?", "word": "ans_yesterday"}]},
	"bone_champion": {"name": "Bone Champion", "noun": "skeleton", "art": B_CHAMP, "tint": Color(1, 1, 1),
		"hp": 140, "atk": 13, "def": 6, "spd": 7, "xp": 200, "coins": 80, "sound": "skeleton", "boss": true, "phases": 3,
		"questions": [{"ask": "Who is stronger, you or me?", "word": "ans_compare"}]},
	"varl_soldier": {"name": "Ironmouth Soldier", "noun": "soldier", "art": ORC, "tint": Color(0.7, 0.7, 0.8),
		"hp": 45, "atk": 14, "def": 7, "spd": 6, "xp": 40, "coins": 18, "sound": "orc",
		"talk": {"word": "ans_join_us", "hint": "The soldier does not believe in Varl. Ask them to join you.", "gift": 6},
		"questions": [{"ask": "Why should I listen to you?", "word": "ans_because"}]},
	"traitor_knight": {"name": "Sable, the Sold Advisor", "noun": "traitor", "art": B_SABLE, "tint": Color(1, 1, 1),
		"hp": 180, "atk": 15, "def": 7, "spd": 8, "xp": 260, "coins": 100, "sound": "bandit", "boss": true, "phases": 3,
		"questions": [{"ask": "Could you forgive me?", "word": "ans_polite"}]},
	"varl": {"name": "Marshal Varl Ironmouth", "noun": "Varl", "art": B_VARL, "tint": Color(1, 1, 1),
		"hp": 260, "atk": 18, "def": 9, "spd": 8, "xp": 500, "coins": 200, "sound": "orc", "boss": true, "phases": 4,
		"questions": [{"ask": "If you win, what will you do?", "word": "ans_if"}, {"ask": "Why do words matter?", "word": "ans_opinion"}]},
}

## Named fights placed in levels or started from talks. "pack" = monster ids.
const ENCOUNTERS := {
	"slime_one": {"pack": ["mud_slime"]},
	"slime_two": {"pack": ["mud_slime", "mud_slime"]},
	"beetle_one": {"pack": ["reed_beetle"]},
	"road_mix": {"pack": ["reed_beetle", "mud_slime"]},
	"cutpurse": {"pack": ["goblin_cutpurse"]},
	"cutpurse_pair": {"pack": ["goblin_cutpurse", "mud_slime"]},
	"tollmaster": {"pack": ["tollmaster", "goblin_cutpurse"], "boss": true, "music": &"story_boss"},
	"wolf_pack": {"pack": ["forest_wolf", "forest_wolf"]},
	"bandits": {"pack": ["road_bandit", "forest_wolf"]},
	"rootkeeper": {"pack": ["wood_spirit"], "boss": true, "music": &"story_boss"},
	"bones": {"pack": ["flood_skeleton", "flood_skeleton"]},
	"brutes": {"pack": ["marsh_orc", "flood_skeleton"]},
	"flood_crown": {"pack": ["flood_king"], "boss": true, "music": &"story_boss"},
	"raiders": {"pack": ["ash_raider", "ash_raider"]},
	"champion": {"pack": ["bone_champion"], "boss": true, "music": &"story_boss"},
	"soldiers": {"pack": ["varl_soldier", "varl_soldier"]},
	"traitor": {"pack": ["traitor_knight", "varl_soldier"], "boss": true, "music": &"story_boss"},
	"varl": {"pack": ["varl"], "boss": true, "music": &"story_boss"},
}


static func get_monster(id: String) -> Dictionary:
	return MONSTERS.get(id, MONSTERS.mud_slime)


static func encounter(id: String) -> Dictionary:
	return ENCOUNTERS.get(id, {"pack": [id]} if MONSTERS.has(id) else ENCOUNTERS.slime_one)


## Frame 0 of the monster's sheet (it faces the camera) as a texture.
static func portrait_texture(id: String) -> Texture2D:
	var art: Dictionary = get_monster(id).art
	var tex: Texture2D = load(str(art.sheet))
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, int(art.cell), int(art.cell))
	return at
