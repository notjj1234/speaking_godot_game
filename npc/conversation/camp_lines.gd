class_name CampLines
extends RefCounted
## Conversation copy and phrase lists for the camp NPCs and the fire.
## ASCII only: the pixel font has no glyphs for curly quotes or dashes.
## Shop chips are plain words a young player understands ("Hit harder");
## "say" is the phrase spoken to confirm it, and the price is added by
## CampConversation ("Hit harder - 2 coins").
## No stat names in the talk ("vitality", "haste"). Offer lines are formatted
## with the price, so a literal percent sign is written %%.
## Offers with "action": true skip the offer and practice steps.

const YES := ["yes", "yeah", "yep", "sure", "deal", "okay", "ok", "of course"]
const NO := ["no", "nope", "not now", "nah", "never mind"]
const BYE := ["bye", "goodbye", "nothing", "no thanks", "see you", "im done", "leave"]

const NPCS := {
	"smith": {
		"name": "Smith",
		"greet": ["Back from the dead? What'll it be?", "Still breathing. Need steel?"],
		"greet_first": ["Welcome, recruit! Need steel?", "New face! Want a sharper blade?"],
		"anything_else": "Anything else?",
		"clarify": [
			"Hit harder, or land more big hits?",
			"Speak up. Hit harder, lucky hits, or a new weapon?",
		],
		"armory_line": "Pick your weapon.",
		"holding": "You're already holding that one.",
		"switch": "Good choice. Swing it well.",
		"farewell": "Now get out there.",
		"practice_intro": "Swear the smith's oath: '%s'",
		"praise_first": "Clean as steel! One coin off.",
		"praise": "Good enough. Done.",
		"retry": "Again. Like you mean it.",
		"refuse": {
			"broke": "Come back with more coins.",
			"maxed": "Can't sharpen that any further.",
			"full": "",
		},
		"offers": {
			"might": {
				"label": "Hit harder",
				"say": "Hit harder",
				"offer": "A sharper blade, so you hit harder. %d coins. Deal?",
				"done": "There. Swing it.",
				"phrases": ["hit harder", "stronger", "more damage", "damage", "attack", "might",
					"sharper blade", "strength"],
			},
			"crit": {
				"label": "Lucky hits",
				"say": "Lucky hits",
				"offer": "I'll show you the weak spots - more lucky big hits. %d coins. Deal?",
				"done": "You'll see the weak spots now.",
				"phrases": ["big hits", "big hit", "crit", "crits", "critical", "critical hits", "sharper eye", "lucky hits",
					"weak spots", "precision"],
			},
			"weapons": {
				"label": "Weapons",
				"say": "Weapons",
				# Opens the weapon list (CampConversation Step.ARMORY); the
				# weapons themselves come from WeaponCatalog.
				"menu": "armory",
				"phrases": ["weapons", "weapon", "new weapon", "switch weapon", "change weapon", "armory"],
			},
		},
		"small_talk": [
			{"expect": ["good morning", "morning", "hello", "hi", "hey"], "reply": "Morning. Fire's warm."},
			{"expect": ["how are you", "how is it going"], "reply": "Busy. Blades don't sharpen themselves."},
		],
	},
	"trainer": {
		"name": "Trainer",
		"greet": ["Up and at 'em, champ! What are we training?", "Great to see you! Ready to get stronger?"],
		"anything_else": "What else can we work on?",
		"clarify": [
			"Want to last longer, or move faster?",
			"Tell me: health or speed?",
		],
		"farewell": "Go get 'em, champ!",
		"practice_intro": "Say the trainer's chant: '%s'",
		"praise_first": "Perfect form! One coin off.",
		"praise": "There you go! Done.",
		"retry": "Shake it off and try again!",
		"refuse": {
			"broke": "Bring a few more coins and we'll train.",
			"maxed": "You're already as quick as they come!",
			"full": "",
		},
		"offers": {
			"vitality": {
				"label": "More hearts",
				"say": "More hearts",
				"offer": "Toughen up - one more heart. %d coins. Deal?",
				"done": "Feel that? One more heart.",
				"phrases": ["tougher", "more health", "health", "hp", "vitality", "more hearts", "hearts",
					"last longer", "survive", "endurance"],
			},
			"haste": {
				"label": "Run faster",
				"say": "Run faster",
				"offer": "Running drills, so you run faster. %d coins. Deal?",
				"done": "Look at those feet go!",
				"phrases": ["run faster", "faster", "speed", "haste", "quicker", "move faster", "quick",
					"sprint"],
			},
		},
		"small_talk": [
			{"expect": ["good morning", "morning", "hello", "hi", "hey"], "reply": "Good morning! Big day ahead!"},
			{"expect": ["i am tired", "im tired", "tired"], "reply": "Rest by the fire. Then we go again!"},
		],
	},
	"cook": {
		"name": "Cook",
		"greet": ["Hungry? You look hungry. What can I get you?", "Pull up a log! Something to eat?"],
		"anything_else": "Anything else for the road?",
		"clarify": [
			"Something small, or something strong? An apple, or a potion?",
			"I've got apples and potions, dear. Which one?",
		],
		"farewell": "Eat well out there!",
		"practice_intro": "Name the dish for me: '%s'",
		"praise_first": "Delicious! One coin off.",
		"praise": "Lovely. Here you go.",
		"retry": "Hm? Say it again, dear.",
		"refuse": {
			"broke": "No coins, no grub, I'm afraid.",
			"maxed": "",
			"full": "Your pack's full of my stew already!",
		},
		"offers": {
			"apple": {
				"label": "Apple (small heal)",
				"say": "Apple",
				"offer": "A crisp apple. Heals 4 HP. %d coins. Deal?",
				"done": "Fresh from the tree.",
				"phrases": ["apple", "apples", "fruit", "snack", "something small"],
			},
			"potion": {
				"label": "Potion (big heal)",
				"say": "Potion",
				"offer": "A strong potion. Heals 10 HP. %d coins. Deal?",
				"done": "Drink it when it hurts.",
				"phrases": ["potion", "potions", "drink", "bottle", "something strong", "medicine", "heal"],
			},
		},
		"small_talk": [
			{"expect": ["good morning", "morning", "hello", "hi", "hey"], "reply": "Morning, dear! Stew's almost ready."},
			{"expect": ["smells good", "that smells good", "what are you cooking"], "reply": "Secret recipe. Mostly mushrooms."},
		],
	},
	"fire": {
		"name": "Campfire",
		"greet": ["Rest and fight on? Say fight on, journal, or main menu."],
		"anything_else": "The fire crackles.",
		"clarify": ["The fire crackles. Say fight on, journal, or main menu."],
		"farewell": "You stay by the fire a while.",
		"practice_intro": "'%s'",
		"praise_first": "",
		"praise": "",
		"retry": "",
		"refuse": {"broke": "", "maxed": "", "full": ""},
		"offers": {
			"fight": {
				"label": "Fight on",
				"action": true,
				"phrases": ["fight on", "fight", "continue", "keep going", "go back", "resume", "battle"],
			},
			"journal": {
				"label": "Journal",
				"action": true,
				"phrases": ["journal", "progress", "notes", "book"],
			},
			"title": {
				"label": "Main menu",
				"action": true,
				"phrases": ["title", "title screen", "main menu", "menu", "quit"],
			},
		},
		"small_talk": [
			{"expect": ["warm", "so warm", "nice fire"], "reply": "The fire is warm. Rest a moment."},
		],
	},
	# Mira the Tailor: "New look" opens the look screen (camp.gd action "look").
	"tailor": {
		"name": "Mira",
		"greet": ["Back again? Want a new look?", "Ooh, that outfit has seen battle. New look?"],
		"greet_first": ["Hello, hero! I'm Mira. Want a new look?"],
		"anything_else": "Anything else, dear?",
		"clarify": ["Say new look, and I'll fix you up."],
		"farewell": "You look wonderful. Off you go!",
		"practice_intro": "'%s'",
		"praise_first": "",
		"praise": "",
		"retry": "",
		"refuse": {"broke": "", "maxed": "", "full": ""},
		"offers": {
			"look": {
				"label": "New look",
				"say": "New look",
				"action": true,
				"phrases": ["new look", "look", "change", "clothes", "outfit", "hair", "dress", "style", "makeover"],
			},
		},
		"small_talk": [
			{"expect": ["pretty", "beautiful", "nice dress", "nice clothes"], "reply": "Thank you! I sewed it myself."},
		],
	},
	# Pip the Collector: sews bigger satchels (more apples and potions carried).
	"collector": {
		"name": "Pip",
		"greet": ["Hi! I collect shiny things - and I sew satchels. Want a bigger one?",
			"Open chests for rare stickers! Need a bigger satchel?"],
		"greet_first": ["Hi, I'm Pip! I sew satchels. A bigger one holds more apples and potions!"],
		"anything_else": "Anything else?",
		"clarify": ["Say bigger satchel, and I'll sew you one!"],
		"farewell": "Bye! Find me something shiny!",
		"practice_intro": "Say the magic sewing words: '%s'",
		"praise_first": "Perfect! One coin off.",
		"praise": "Yay! All done.",
		"retry": "Hm? One more time!",
		"refuse": {
			"broke": "Come back with more coins!",
			"maxed": "That's the biggest satchel I can sew!",
			"full": "",
		},
		"offers": {
			"satchel": {
				"label": "Bigger satchel",
				"say": "Bigger satchel",
				"offer": "A bigger satchel - carry one more apple and one more potion. %d coins. Deal?",
				"done": "There! Room for one more of each.",
				"phrases": ["bigger satchel", "satchel", "bigger bag", "bag", "backpack", "pack", "carry more",
					"more room", "more space", "pouch"],
			},
		},
		"small_talk": [
			{"expect": ["stickers", "sticker", "decorate"], "reply": "Rare stickers hide in chests! Tap Decorate on the main menu."},
			{"expect": ["hello", "hi", "hey", "good morning"], "reply": "Hi hi! Found anything shiny?"},
		],
	},
}


static func npc(id: String) -> Dictionary:
	return NPCS.get(id, {})
