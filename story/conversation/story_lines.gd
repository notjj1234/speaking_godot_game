## Story mode's talks, as data (docs/story_mode/PLAN.md §1). ASCII only (the
## pixel font). Prologue and chapter 1 lines stay <= 8 words; villagers of
## Dunmire speak "Vale-talk" (pictures only), the Common Word is English.
## The hero is never named or gendered: "you", "friend", or {title}.
##
## SCRIPTS[id] = [{"if": cond, "beats": [...]}, ..., {"beats": [...]}]: the
## first variant whose condition holds runs (beats: see StoryConversation).
## NAMES[id] = the speaker shown on the dialog bar.
## Later chapters live in StoryLinesLater (same format), merged in here.
class_name StoryLines
extends RefCounted

const NAMES := {
	"hesk": "Grandma Hesk", "lyra": "Lyra", "tobin": "Tobin the Trader", "fenn": "Old Fenn",
	"pell": "Pell", "goat": "Goat", "rest": "Campfire", "well": "Dry Well",
	"marla": "Marla", "sign_dunmire": "Signpost", "sign_reedway": "Signpost", "inn_rest": "Inn", "bram": "Bram the Cartwright", "clerk": "Town Clerk", "baker": "Baker Joss",
	"ada": "Farmer Ada", "dyer": "Dyer Wynn", "guard": "Gate Guard",
}

const SCRIPTS := {
	# ===================================================================
	# PROLOGUE - Dunmire
	# ===================================================================
	"dunmire_enter": [
		{"if": {"not": "intro_done"}, "beats": [
			{"card": "Prologue: Nothing but a Dream"},
			{"pics": ["home", "water", "no"], "say": "(Dunmire. A mud village on a dry river.)"},
			{"pics": ["sun", "rain", "no"], "say": "(No rain. No water. No seed.)"},
			{"pics": ["crown", "home"], "say": "(But you dream of a kingdom.)"},
			{"set": "intro_done"}, {"quest": "p_dream"},
			{"say": "(Talk to Grandma Hesk. Walk up and press Talk.)"},
		]},
		{"beats": []},
	],
	"hesk": [
		{"if": {"quest": ["p_dream", 0]}, "beats": [
			{"pics": ["well", "water", "no"]},
			{"pics": ["seed", "coin", "no"]},
			{"pics": ["road", "friend"], "say": "(Hesk points to the well. Someone is there.)"},
			{"step": ["p_dream", 1]},
		]},
		{"if": {"quest": ["p_dream", 4]}, "beats": [
			{"pics": ["seed", "happy"], "say": "(Hesk smiles at the seeds.)"},
			{"say": "Lyra: Tell her what you want. Your dream."},
			{"ask": "dream", "heading": "Your dream", "min": 0,
				"pass": [{"pics": ["crown", "road", "happy"], "say": "(Hesk laughs, then nods. She believes you.)"}],
				"fail": [{"pics": ["crown", "happy"], "say": "(Hesk understands anyway. She hugs you.)"}]},
			{"say": "Lyra: Rest now. Tomorrow, the road to market."},
			{"step": ["p_dream", 5]},
		]},
		{"if": {"done": "p_dream"}, "beats": [
			{"pics": ["road", "coin", "happy"], "say": "(Hesk waves. Good luck on the road!)"},
			{"ask": "bye", "heading": "Say goodbye", "pass": [{"pics": ["happy"]}], "fail": [{"pics": ["happy"]}]},
		]},
		{"beats": [{"pics": ["home", "happy"], "say": "(Hesk pats your head.)"}]},
	],
	"lyra": [
		{"if": {"quest": ["p_dream", 0]}, "beats": [
			{"say": "Hello! Go home first. Your grandma waits."},
		]},
		{"if": {"quest": ["p_dream", 1]}, "beats": [
			{"say": "Hello! I am Lyra. I sing for coins."},
			{"say": "You don't speak the Common Word? I will teach you."},
			{"say": "Listen, then say it. Hello!"},
			{"ask": "hello", "place": true, "heading": "Say hello",
				"tier2": [{"say": "Oh! You already speak well! Good."}],
				"pass": [{"say": "Yes! Hello! You learn fast."}],
				"fail": [{"say": "Good try. Words take time. Hello!"}]},
			{"step": ["p_dream", 2]},
			{"say": "This is water. Say it: water."},
			{"ask": "water", "heading": "What is this?",
				"pass": [{"say": "Water! Yes!"}], "fail": [{"say": "Water. You will learn it."}]},
			{"say": "Do you want to learn more? Say yes!"},
			{"ask": "yes", "heading": "Answer Lyra",
				"pass": [{"say": "Yes! Then I come with you."}], "fail": [{"say": "I will come with you anyway."}]},
			{"join": "lyra"},
			{"say": "Words open doors. Words win friends."},
			{"say": "A trader, Tobin, sits by the road. Sell baskets."},
			{"step": ["p_dream", 3]}, {"save": true},
		]},
		{"if": {"chapter": 1}, "beats": [
			{"say": "Need practice? Say a word you know!"},
			{"goto": "practice"},
		]},
		{"beats": [{"say": "Go on, {title}. Talk to people!"}]},
	],
	"practice": [{"beats": [
		{"choose": [
			{"label": "Food words", "icon": "bread", "then": [{"ask": "bread", "pass": [{"say": "Good!"}], "fail": [{"say": "Almost!"}]}]},
			{"label": "Battle words", "icon": "attack", "then": [{"ask": "cmd_attack", "pass": [{"say": "Strong!"}], "fail": [{"say": "Again later!"}]}]},
			{"label": "Market words", "icon": "how_much", "if": {"chapter": 1}, "then": [{"ask": "how_much", "pass": [{"say": "Now you can shop!"}], "fail": [{"say": "Keep trying!"}]}]},
			{"label": "No thanks", "icon": "no", "then": [{"say": "Later, then!"}]},
		], "say": "What shall we practise?"},
	]}],
	"tobin": [
		{"if": {"quest": ["p_dream", 3], "not": "sold_baskets"}, "beats": [
			{"say": "Hello! Hello! What do you have?"},
			{"say": "Lyra: Show your baskets. Say: basket."},
			{"ask": "basket", "heading": "What do you sell?",
				"pass": [{"say": "Baskets! Good baskets. Six coins."}],
				"fail": [{"say": "Ah, baskets? Fine. Six coins."}]},
			{"coins": 6}, {"set": "sold_baskets"},
			{"say": "Now, do you want to buy?"},
			{"shop": "tobin"},
			{"if": {"flag": "has_seed"}, "then": [{"step": ["p_dream", 4]}, {"say": "Lyra: Seeds! Take them to Grandma Hesk."}],
				"else": [{"say": "Lyra: We need seeds. Ask him for seeds."}]},
		]},
		{"if": {"quest": ["p_dream", 3]}, "beats": [
			{"shop": "tobin"},
			{"if": {"flag": "has_seed"}, "then": [{"step": ["p_dream", 4]}, {"say": "Lyra: Seeds! Take them to Grandma Hesk."}]},
		]},
		{"beats": [{"say": "Hello again! Buy something?"}, {"shop": "tobin"}]},
	],
	"fenn": [
		{"if": {"not": "met_fenn"}, "beats": [
			{"pics": ["slime", "tree", "angry"], "say": "(Fenn shakes a fist at the reed bed.)"},
			{"say": "Lyra: Slimes eat his reeds. Help him?"},
			{"ask": "yes", "heading": "Help Fenn?", "pass": [{"pics": ["happy"]}], "fail": [{"pics": ["happy"]}]},
			{"set": "met_fenn"}, {"quest": "p_slimes"},
		]},
		{"if": {"quest": ["p_slimes", 1]}, "beats": [
			{"pics": ["slime", "no", "happy"], "say": "(Fenn dances with joy!)"},
			{"say": "Lyra: Say thank you back. Be polite!"},
			{"ask": "thanks", "pass": [{"pics": ["potion", "happy"]}], "fail": [{"pics": ["potion"]}]},
			{"item": "res://items/potion.tres"}, {"coins": 3}, {"done": "p_slimes"},
		]},
		{"if": {"quest": ["p_slimes", 0]}, "beats": [{"pics": ["slime", "slime"], "say": "(Two slimes still in the reeds.)"}]},
		{"beats": [{"pics": ["fish", "happy"]}]},
	],
	"pell": [
		{"if": {"not": "met_pell"}, "beats": [
			{"pics": ["goat", "lost", "sad"], "say": "(Pell is crying. The goat is gone.)"},
			{"say": "Lyra: Find the goat. Call it: goat!"},
			{"set": "met_pell"}, {"quest": "p_goat"},
		]},
		{"if": {"quest": ["p_goat", 1]}, "beats": [
			{"pics": ["goat", "home", "happy"], "say": "(Pell hugs the goat.)"},
			{"pics": ["milk", "apple"]}, {"item": "res://items/apple.tres", "n": 2}, {"coins": 2},
			{"done": "p_goat"},
		]},
		{"beats": [{"pics": ["goat", "happy"]}]},
	],
	"goat": [
		{"if": {"quest": ["p_goat", 0]}, "beats": [
			{"say": "(The goat chews a stick. It ignores you.)"},
			{"ask": "goat", "heading": "Call the goat",
				"pass": [{"say": "(The goat looks up!)"}, {"ask": "home", "heading": "Tell it: go home",
					"pass": [{"say": "(The goat trots home.)"}, {"step": ["p_goat", 1]}, {"set": "goat_home"}],
					"fail": [{"say": "(The goat stays. Try again.)"}]}],
				"fail": [{"say": "(The goat does not care.)"}]},
		]},
		{"beats": [{"say": "(Maaa.)"}]},
	],
	"well": [{"beats": [
		{"say": "(The well is dry. Lyra peeks in.)"},
		{"say": "Lyra: Can you say it? The well..."},
		{"ask": "well", "heading": "Talk about the well",
			"tier2": [{"say": "Lyra: A whole sentence! Wonderful."}],
			"pass": [{"say": "Lyra: Yes. One day it will have water."}],
			"fail": [{"say": "Lyra: Well. Dry well. Next time!"}]},
	]}],
	"rest": [
		{"if": {"quest": ["p_dream", 5]}, "beats": [
			{"ask": "rest", "heading": "Good night", "pass": [], "fail": []},
			{"rest": true},
			{"done": "p_dream"}, {"chapter": 1}, {"set": "road_open"},
			{"card": "Chapter 1: The Road to Market"},
			{"quest": "c1_market"},
			{"say": "Lyra: The road east goes to Cobbleford!"},
		]},
		{"beats": [
			{"say": "A warm fire. Rest here?"},
			{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]},
		]},
	],
	"sign_dunmire": [{"beats": [
		{"pics": ["road", "right", "town"], "say": "The sign says: Road to Cobbleford."},
		{"ask": "road", "heading": "Read the sign", "pass": [{"say": "Lyra: Yes! You can read signs now."}], "fail": [{"say": "Lyra: Road. It says road."}]},
	]}],
	# ===================================================================
	# CHAPTER 1 - Reedway and Cobbleford
	# ===================================================================
	"reedway_enter": [
		{"if": {"flag": "robbery_pending"}, "beats": [
			{"unset": "robbery_pending"},
			{"say": "Goblins! They jump from the reeds!"},
			{"say": "Goblin: Coins! Give coins!"},
			{"pics": ["goblin", "coin", "bandit"], "say": "(They grab your purse and run east.)"},
			{"coins": -999}, {"set": "robbed"},
			{"say": "Lyra: After them! Their hideout is east."},
			{"step": ["c1_market", 4]}, {"save": true},
		]},
		{"if": {"quest": ["c1_market", 0], "not": "reedway_seen"}, "beats": [
			{"set": "reedway_seen"},
			{"say": "Lyra: The Reedway. Monsters live here."},
			{"say": "Lyra: Touch a monster to fight. Or walk around."},
			{"say": "Lyra: In a fight, say what you do!"},
		]},
		{"beats": []},
	],
	"sign_reedway": [{"beats": [
		{"pics": ["town", "right"], "say": "The sign: Cobbleford, this way."},
		{"ask": "shop", "heading": "What is in town?", "pass": [{"say": "Lyra: A market! Right."}], "fail": [{"say": "Lyra: Market. Shops. Food!"}]},
	]}],
	"cobbleford_enter": [
		{"if": {"quest": ["c1_market", 0]}, "beats": [
			{"say": "Lyra: Cobbleford! So many people."},
			{"say": "Lyra: Sell baskets to Marla first."},
			{"step": ["c1_market", 1]},
		]},
		{"beats": []},
	],
	"guard": [{"beats": [
		{"say": "Halt! Who goes there?"},
		{"ask": "hello", "heading": "Greet the guard",
			"tier2": [{"say": "Well spoken, traveller. Welcome."}],
			"pass": [{"say": "Hm. Welcome to Cobbleford."}], "fail": [{"say": "Another traveller. Go on."}]},
	]}],
	"marla": [
		{"if": {"quest": ["c1_market", 1]}, "beats": [
			{"say": "Baskets? Let me see. How many?"},
			{"ask": "three", "heading": "How many baskets?", "pass": [{"say": "Three! Nice work."}], "fail": [{"say": "I count three."}]},
			{"say": "What price do you want?"},
			{"choose": [
				{"label": "Five coins", "icon": "5", "word": "five", "then": [{"say": "Five each? Fair. Fifteen coins!"}, {"coins": 15}]},
				{"label": "Ten coins", "icon": "10", "word": "ten", "then": [{"say": "Ten? Too much! I give eight."}, {"coins": 8}]},
			], "say": "Name your price!"},
			{"step": ["c1_market", 2]},
			{"say": "Now Bram sells carts. And I sell food."},
			{"shop": "marla_food"},
		]},
		{"beats": [{"say": "Hungry? Ask me nicely!"}, {"shop": "marla_food"}]},
	],
	"bram": [
		{"if": {"quest": ["c1_market", 2]}, "beats": [
			{"say": "A cart, is it? Ten coins."},
			{"say": "Lyra: Ask the price first. How much?"},
			{"ask": "how_much", "heading": "Ask the price", "pass": [{"say": "Ten coins. A good cart."}], "fail": [{"say": "Ten coins, friend."}]},
			{"shop": "bram_cart"},
			{"if": {"flag": "has_cart"}, "then": [{"step": ["c1_market", 3]}, {"say": "Lyra: A cart! Now ask the clerk about land."}],
				"else": [{"say": "Come back with ten coins."}]},
		]},
		{"beats": [{"say": "Fine carts! Fine wheels!"}, {"shop": "bram_cart"}]},
	],
	"clerk": [
		{"if": {"quest": ["c1_market", 3]}, "beats": [
			{"say": "Yes? What do you want?"},
			{"ask": "deed", "heading": "Ask about land", "pass": [{"say": "Land? There is a plot of mud, east."}], "fail": [{"say": "You want land? A plot of mud, east."}]},
			{"say": "Twenty coins for the deed. Say the price."},
			{"ask": "twenty", "heading": "How much?", "pass": [{"say": "Twenty. Come back with twenty coins."}], "fail": [{"say": "Twenty. Twenty coins."}]},
			{"say": "Lyra: Let's go home and save coins."},
			{"set": "robbery_pending"}, {"step": ["c1_market", 4]},
		]},
		{"if": {"quest": ["c1_market", 5]}, "beats": [
			{"say": "Back again? Twenty coins for the deed."},
			{"if": {"coins": 20}, "then": [
				{"ask": "deed", "heading": "Buy the land", "min": 1,
					"pass": [{"say": "Sold! The plot is yours."}], "fail": [{"say": "Fine, fine. Sold."}]},
				{"coins": -20}, {"set": "has_deed"}, {"done": "c1_market"},
				{"say": "Lyra: Your own land! The kingdom begins!"},
				{"chapter": 2}, {"card": "Chapter 2: The Scout's Debt"}, {"quest": "c2_scout"},
				{"say": "Lyra: First, a caravan needs help. Through Whisperwood."},
				{"set": "forest_open"}, {"save": true},
			], "else": [{"say": "You need twenty coins."}]},
		]},
		{"beats": [{"say": "Next, please."}]},
	],
	"baker": [
		{"if": {"not": "met_baker"}, "beats": [
			{"say": "No eggs, no bread! I need three eggs."},
			{"say": "Farmer Ada has eggs. Please ask her!"},
			{"set": "met_baker"}, {"quest": "c1_bread"},
		]},
		{"if": {"quest": ["c1_bread", 1]}, "beats": [
			{"say": "Eggs! Thank you, thank you!"},
			{"ask": "thanks", "heading": "Be polite", "pass": [{"say": "Such good manners. Take bread!"}], "fail": [{"say": "Take some bread!"}]},
			{"item": "res://items/apple.tres", "n": 3}, {"done": "c1_bread"},
		]},
		{"beats": [{"say": "Fresh bread! Well, soon."}]},
	],
	"ada": [
		{"if": {"quest": ["c1_bread", 0]}, "beats": [
			{"say": "Eggs for the baker? How many?"},
			{"ask": "three", "heading": "How many eggs?", "pass": [{"say": "Three eggs. Here you go."}], "fail": [{"say": "Three, I think. Here."}]},
			{"step": ["c1_bread", 1]},
		]},
		{"beats": [{"say": "Cows, hens, carrots. Busy day!"}, {"ask": "carrot", "heading": "What does Ada grow?", "pass": [{"say": "Yes! Carrots!"}], "fail": [{"say": "Carrots! Orange carrots."}]}]},
	],
	"dyer": [
		{"if": {"not": "dyer_done"}, "beats": [
			{"say": "My colours! I forgot their names!"},
			{"say": "What colour is this cloth?"},
			{"ask": "red", "heading": "Name the colour", "pass": [{"say": "Red! Yes!"}], "fail": [{"say": "Red, it is red."}]},
			{"ask": "blue", "heading": "And this one?", "pass": [{"say": "Blue! Like the sky."}], "fail": [{"say": "Blue. Of course."}]},
			{"ask": "green", "heading": "And this?", "pass": [{"say": "Green! Like slimes."}], "fail": [{"say": "Green."}]},
			{"ask": "yellow", "heading": "The last one?", "pass": [{"say": "Yellow! Thank you!"}], "fail": [{"say": "Yellow. Thank you!"}]},
			{"coins": 5}, {"set": "dyer_done"}, {"quest": "c1_colors"}, {"done": "c1_colors"},
		]},
		{"beats": [{"say": "Red, blue, green, yellow. Lovely!"}]},
	],
	"inn_rest": [{"beats": [
		{"say": "The inn. A bed for the night?"},
		{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]},
	]}],
	"hideout_enter": [
		{"if": {"flag": "robbed", "not": "beat_tollmaster"}, "beats": [
			{"say": "Tollmaster Grubb: Ha! My coins now!"},
			{"say": "Lyra: Tell him to give them back!"},
			{"ask": "thief", "heading": "Stand up to him", "pass": [{"say": "Grubb: Make me!"}], "fail": [{"say": "Grubb: What? Make me!"}]},
		]},
		{"beats": []},
	],
	"tollmaster_after": [{"beats": [
		{"say": "Your purse! And Grubb's coins too!"},
		{"coins": 30}, {"unset": "robbed"},
		{"say": "Lyra: Now buy that land!"},
		{"step": ["c1_market", 5]}, {"save": true},
	]}],
}


static func _all() -> Dictionary:
	var d := SCRIPTS.duplicate()
	d.merge(StoryLinesLater.SCRIPTS)
	return d


static func npc(id: String) -> Dictionary:
	var n := NAMES.duplicate()
	n.merge(StoryLinesLater.NAMES)
	# Arrival scripts, signs and cutscenes have no speaker name.
	return {"name": n.get(id, "")}


static func has_script(id: String) -> bool:
	return SCRIPTS.has(id) or StoryLinesLater.SCRIPTS.has(id)


static func beats_for(id: String) -> Array:
	var variants: Array = SCRIPTS.get(id, StoryLinesLater.SCRIPTS.get(id, []))
	for v in variants:
		if not v.has("if") or check(v["if"]):
			return v.get("beats", [])
	return [{"say": "..."}]


## Conditions: a dict (all keys must hold) or a list of dicts (all).
static func check(cond) -> bool:
	if cond is Array:
		return cond.all(func(c): return check(c))
	if not (cond is Dictionary):
		return true
	for k in cond:
		var v = cond[k]
		match str(k):
			"flag":
				if not bool(StoryState.flags.get(str(v), false)):
					return false
			"not":
				if bool(StoryState.flags.get(str(v), false)):
					return false
			"coins":
				if PlayerManager.bonfire_points < int(v):
					return false
			"quest":
				if StoryQuests.step(str(v[0])) != int(v[1]):
					return false
			"done":
				if not StoryQuests.is_done(str(v)):
					return false
			"active":
				if not StoryQuests.is_active(str(v)):
					return false
			"member":
				if not StoryParty.has_member(str(v)):
					return false
			"chapter":
				if StoryState.chapter < int(v):
					return false
			"built":
				if not StoryKingdom.has_building(str(v)):
					return false
			"settlers":
				if StoryKingdom.settlers().size() < int(v):
					return false
	return true
