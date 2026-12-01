## Story mode's talks, as data (docs/story_mode/PLAN.md §1, story bible in
## docs/superpowers/specs/2026-12-01-story-overhaul-design.md). ASCII only
## (the pixel font). Prologue and chapter 1 lines stay <= 8 words; villagers
## of Dunmire speak "Vale-talk" (pictures only), the Common Word is English.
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
	# PROLOGUE - Dunmire. Goal: seed for Grandma Hesk's field.
	# Before Lyra is met nobody speaks the Common Word with you: narration
	# and Vale-talk pictures only (flag met_lyra).
	# ===================================================================
	"dunmire_enter": [
		{"if": {"not": "intro_done"}, "beats": [
			{"card": "Prologue: Nothing but a Dream", "card_panel": "dunmire_dawn"},
			{"panel": "p_dawn"},
			{"say": "(Dunmire. A reed village on a dry river.)"},
			{"say": "(No rain for a year. The well is dust.)"},
			{"pics": ["seed", "no"], "by": "hesk", "say": "(Grandma Hesk waves you over. Something is wrong.)"},
			{"set": "intro_done"}, {"set": "story_v2"}, {"quest": "p_dream"},
			{"say": "(Walk to Hesk and press Talk.)"},
		]},
		{"beats": []},
	],
	"hesk": [
		{"if": {"quest": ["p_dream", 0]}, "beats": [
			{"panel": "p_hesk"},
			{"pics": ["seed", "no"], "by": "hesk", "say": "(Hesk shows you the seed jar. Empty.)"},
			{"pics": ["farm", "sad"], "by": "hesk", "say": "(No seed, no field. No food this winter.)"},
			{"pics": ["basket", "basket", "basket"], "by": "hesk", "say": "(She gives you her reed baskets.)"},
			{"setv": {"baskets": 3}}, {"note": "Got: 3 reed baskets"},
			{"pics": ["merchant", "seed"], "by": "hesk", "say": "(A trader's caravan stopped on the east road.)"},
			{"say": "(Trade the baskets for seed!)"},
			{"step": ["p_dream", 1]},
		]},
		{"if": {"quest": ["p_dream", 7]}, "beats": [
			{"panel": "p_dry"},
			{"pics": ["seed", "happy"], "by": "hesk", "say": "(Hesk holds the seed like gold.)"},
			{"say": "(She plants it. The soil is only dust.)"},
			{"pics": ["river", "wall", "no"], "by": "hesk", "say": "(She points upstream. The river has a wall.)"},
			{"say": "Lyra: A wall? Someone dammed your river."},
			{"say": "Lyra: That's not fair. Not fair at all."},
			{"say": "(You look at the dry field. You have a dream.)"},
			{"say": "Lyra: Tell her your dream."},
			{"ask": "dream", "heading": "Your dream", "min": 0,
				"pass": [{"pics": ["crown", "road", "happy"], "by": "hesk", "say": "(Hesk laughs, then nods. She believes you.)"}],
				"fail": [{"pics": ["crown", "happy"], "by": "hesk", "say": "(Hesk hugs you. She understands.)"}]},
			{"say": "Lyra: A home needs land, people and words."},
			{"say": "Lyra: Tonight, rest at the fire."},
			{"step": ["p_dream", 8]}, {"save": true},
		]},
		{"if": {"done": "p_dream"}, "beats": [
			{"pics": ["road", "coin", "happy"], "by": "hesk", "say": "(Hesk waves. Good luck on the road!)"},
			{"ask": "bye", "heading": "Say goodbye", "pass": [{"pics": ["happy"], "by": "hesk"}], "fail": [{"pics": ["happy"], "by": "hesk"}]},
		]},
		{"if": {"active": "p_dream"}, "beats": [{"pics": ["merchant", "seed"], "by": "hesk", "say": "(Hesk points east, to the caravan.)"}]},
		{"beats": [{"pics": ["home", "happy"], "by": "hesk", "say": "(Hesk pats your head.)"}]},
	],
	"tobin": [
		{"if": {"quest": ["p_dream", 0]}, "beats": [
			{"panel": "p_caravan"},
			{"say": "Hello! Baskets? Seeds? Coins?"},
			{"say": "(A trader. You don't know his words.)"},
		]},
		{"if": {"quest": ["p_dream", 1]}, "beats": [
			{"panel": "p_caravan"},
			{"say": "Hello! Baskets? Good. How many? How much?"},
			{"pics": ["basket", "seed"], "by": "hero", "say": "(You don't know these words. You point.)"},
			{"panel": "p_laugh"},
			{"say": "Ha! No words, no deal!"},
			{"say": "(Tobin laughs. People stare. Your face burns.)"},
			{"say": "(By the caravan fire, a bard puts down her lute.)"},
			{"step": ["p_dream", 2]},
		]},
		{"if": {"quest": ["p_dream", 6]}, "beats": [
			{"panel": "p_trade"},
			{"say": "You again? Ha. Can you talk now?"},
			{"say": "Lyra: Greet him first. Hello!"},
			{"ask": "hello", "heading": "Greet Tobin",
				"pass": [{"say": "Hello to you too! What do you sell?"}],
				"fail": [{"say": "Hello, hello. What do you sell?"}]},
			{"ask": "basket", "heading": "What do you sell?",
				"pass": [{"say": "Baskets! Good reed baskets. How many?"}],
				"fail": [{"say": "Baskets, yes. How many?"}]},
			{"ask": "five", "heading": "How many baskets?",
				"pass": [{"say": "Five baskets. One coin each. Five coins!"}],
				"fail": [{"say": "I count five. Five coins."}]},
			{"coins": 5}, {"setv": {"baskets": 0}}, {"set": "sold_baskets"},
			{"say": "Now, what do you want?"},
			{"shop": "tobin"},
			{"if": {"flag": "has_seed"}, "then": [
				{"step": ["p_dream", 7]},
				{"say": "Careful on the roads, friend."},
				{"say": "Varl's men closed the north road."},
				{"say": "Lyra: Seed! Take it to Grandma Hesk."},
			], "else": [{"say": "Lyra: We need seed. Ask him for seed."}]},
		]},
		{"if": {"quest": ["p_dream", 7], "not": "has_seed"}, "beats": [
			{"panel": "p_trade"}, {"shop": "tobin"},
			{"if": {"flag": "has_seed"}, "then": [{"say": "Lyra: Seed! Take it to Grandma Hesk."}]},
		]},
		{"if": {"flag": "sold_baskets"}, "beats": [{"say": "Hello again! Buy something?"}, {"shop": "tobin"}]},
		{"beats": [{"say": "Ha! Come back with words!"}]},
	],
	"lyra": [
		{"if": {"not": "met_lyra", "quest": ["p_dream", 2]}, "beats": [
			{"panel": "p_bard"},
			{"say": "Hello. I am Lyra. I sing for coins."},
			{"say": "I saw Tobin laugh. That was cruel."},
			{"say": "He only trades in the Common Word."},
			{"say": "I can teach you. Listen, then say it."},
			{"set": "met_lyra"},
			{"panel": "p_lesson"},
			{"say": "This word is for meeting people: hello!"},
			{"ask": "hello", "place": true, "heading": "Say hello",
				"tier2": [{"say": "Oh! You already speak well!"}],
				"pass": [{"say": "Yes! Hello! You learn fast."}],
				"fail": [{"say": "Good try. Words take time."}]},
			{"say": "Do you want to learn more? Say yes!"},
			{"ask": "yes", "heading": "Answer Lyra",
				"pass": [{"say": "Yes! Good."}], "fail": [{"say": "I think that means yes."}]},
			{"say": "And this is a basket. Say it."},
			{"ask": "basket", "heading": "What is this?",
				"pass": [{"say": "Basket! Now Tobin can't laugh."}], "fail": [{"say": "Basket. You will get it."}]},
			{"join": "lyra"}, {"set": "lyra_joined"},
			{"say": "I'll come with you. Words win friends."},
			{"say": "But words need practice. Old Fenn needs help."},
			{"step": ["p_dream", 3]}, {"save": true},
		]},
		{"if": {"not": "met_lyra"}, "beats": [
			{"panel": "p_bard"},
			{"say": "(A bard tunes her lute. She smiles at you.)"},
		]},
		{"beats": [{"say": "Go on, {title}. Talk to people!"}]},
	],
	"practice": [{"beats": [
		{"choose": [
			{"label": "Food words", "icon": "bread", "then": [{"ask": "bread", "pass": [{"say": "Lyra: Good!"}], "fail": [{"say": "Lyra: Almost!"}]}]},
			{"label": "Battle words", "icon": "attack", "then": [{"ask": "cmd_attack", "pass": [{"say": "Lyra: Strong!"}], "fail": [{"say": "Lyra: Again later!"}]}]},
			{"label": "Market words", "icon": "how_much", "if": {"chapter": 1}, "then": [{"ask": "how_much", "pass": [{"say": "Lyra: Now you can shop!"}], "fail": [{"say": "Lyra: Keep trying!"}]}]},
			{"label": "No thanks", "icon": "no", "then": [{"say": "Lyra: Later, then!"}]},
		], "say": "Lyra: What shall we practise?"},
	]}],
	"fenn": [
		{"if": {"quest": ["p_dream", 3]}, "beats": [
			{"panel": "p_reeds"},
			{"pics": ["slime", "basket", "angry"], "by": "fenn", "say": "(Fenn shakes a fist at the reed bed.)"},
			{"say": "Lyra: Slimes eat the reeds. No reeds, no baskets!"},
			{"say": "Lyra: In a fight, say what you do."},
			{"say": "Lyra: Try it now. Attack!"},
			{"ask": "cmd_attack", "heading": "Practise: attack",
				"pass": [{"say": "Lyra: Strong! Now, the slimes."}], "fail": [{"say": "Lyra: You'll get it. The slimes!"}]},
			{"set": "met_fenn"}, {"quest": "p_slimes"}, {"step": ["p_dream", 4]},
			{"say": "(Two slimes hide in the reeds, south-west.)"},
		]},
		{"if": {"quest": ["p_slimes", 1]}, "beats": [
			{"panel": "p_reeds_safe"},
			{"pics": ["slime", "no", "happy"], "by": "fenn", "say": "(Fenn dances with joy!)"},
			{"say": "Lyra: Say thank you back. Be polite!"},
			{"ask": "thanks", "pass": [{"pics": ["basket", "happy"], "by": "fenn"}], "fail": [{"pics": ["basket"], "by": "fenn"}]},
			{"say": "(Fenn gives you two more baskets. And a potion.)"},
			{"setv": {"baskets": 5}}, {"note": "Got: 2 reed baskets"},
			{"item": "res://items/potion.tres"}, {"done": "p_slimes"},
			{"if": {"quest": ["p_dream", 5]}, "then": [{"step": ["p_dream", 6]}]},
			{"say": "Lyra: Five baskets! Now, back to Tobin."},
		]},
		{"if": {"quest": ["p_slimes", 0]}, "beats": [{"pics": ["slime", "slime"], "by": "fenn", "say": "(Two slimes still in the reeds.)"}]},
		{"if": {"not": "met_lyra"}, "beats": [
			{"pics": ["slime", "angry"], "by": "fenn", "say": "(Old Fenn glares at the reed bed. He mutters.)"},
		]},
		{"beats": [{"pics": ["basket", "happy"], "by": "fenn", "say": "(Fenn weaves a new basket.)"}]},
	],
	"pell": [
		{"if": {"not": "met_pell"}, "beats": [
			{"panel": "p_goat"},
			{"pics": ["goat", "lost", "sad"], "by": "pell", "say": "(Pell is crying. The goat is gone.)"},
			{"say": "(Find the goat. Call it home.)"},
			{"set": "met_pell"}, {"quest": "p_goat"},
		]},
		{"if": {"quest": ["p_goat", 1]}, "beats": [
			{"pics": ["goat", "home", "happy"], "by": "pell", "say": "(Pell hugs the goat.)"},
			{"pics": ["milk", "apple"], "by": "pell"}, {"item": "res://items/apple.tres", "n": 2}, {"coins": 2},
			{"done": "p_goat"},
		]},
		{"beats": [{"pics": ["goat", "happy"], "by": "pell"}]},
	],
	"goat": [
		{"if": {"quest": ["p_goat", 0], "not": "met_lyra"}, "beats": [
			{"say": "(The goat chews a stick. It ignores you.)"},
			{"say": "(Maybe with the right words...)"},
		]},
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
	"well": [
		{"if": {"not": "met_lyra"}, "beats": [
			{"panel": "p_well"},
			{"say": "(The village well. Only dust at the bottom.)"},
		]},
		{"beats": [
			{"panel": "p_well"},
			{"say": "Lyra: A dry well. Can you say it?"},
			{"ask": "well", "heading": "Talk about the well",
				"tier2": [{"say": "Lyra: A whole sentence! Wonderful."}],
				"pass": [{"say": "Lyra: Yes. One day it will have water."}],
				"fail": [{"say": "Lyra: Well. Dry well. Next time!"}]},
		]},
	],
	"rest": [
		{"if": {"quest": ["p_dream", 8]}, "beats": [
			{"panel": "p_night"},
			{"say": "(At night, the whole village comes to the fire.)"},
			{"pics": ["basket", "basket", "basket"], "by": "fenn", "say": "(Everyone brings baskets. Every basket in Dunmire.)"},
			{"pics": ["town", "coin", "farm"], "by": "hesk", "say": "(Sell them in town. Buy land. A new start.)"},
			{"setv": {"baskets": 10}}, {"set": "baskets_pooled"}, {"note": "Got: the village's 10 baskets"},
			{"say": "Lyra: Cobbleford market is east. We leave at dawn."},
			{"ask": "rest", "heading": "Good night", "pass": [], "fail": []},
			{"rest": true},
			{"done": "p_dream"}, {"chapter": 1}, {"set": "road_open"},
			{"card": "Chapter 1: The Road to Market", "card_panel": "reedway"},
			{"quest": "c1_market"},
			{"say": "Lyra: The road east goes to Cobbleford!"},
		]},
		{"beats": [
			{"panel": "p_rest"},
			{"choose": [
				{"label": "Rest", "icon": "rest", "then": [
					{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]}]},
				{"label": "Practise with Lyra", "icon": "bard", "if": {"member": "lyra"}, "then": [{"goto": "practice"}]},
				{"label": "Wren's supplies", "icon": "scout", "if": {"member": "wren"}, "then": [
					{"say": "Wren: Arrows? Potions? Ask."}, {"shop": "wren_supply"}]},
				{"label": "Not now", "icon": "no", "then": []},
			], "say": "A warm fire. What will you do?"},
		]},
	],
	"sign_dunmire": [
		{"if": {"not": "met_lyra"}, "beats": [
			{"panel": "p_sign"},
			{"say": "(A signpost east. And a torn notice.)"},
			{"pics": ["speak", "no"], "say": "(A mouth, crossed out in red.)"},
		]},
		{"beats": [
			{"panel": "p_sign"},
			{"pics": ["road", "right", "town"], "say": "The sign says: Road to Cobbleford."},
			{"ask": "road", "heading": "Read the sign", "pass": [{"say": "Lyra: Yes! You can read signs now."}], "fail": [{"say": "Lyra: Road. It says road."}]},
			{"say": "Lyra: And that notice? Marshal Varl's."},
			{"say": "Lyra: He bans the Common Word."},
			{"say": "Lyra: Fear works best on the silent."},
		]},
	],
	# ===================================================================
	# CHAPTER 1 - Reedway and Cobbleford. Goal: a land deed.
	# ===================================================================
	"reedway_enter": [
		{"if": {"flag": "robbery_pending"}, "beats": [
			{"unset": "robbery_pending"}, {"set": "robbed"}, {"steal": true}, {"unset": "has_deed"},
			{"step": ["c1_market", 4]},
			{"panel": "c1_ambush"},
			{"say": "Goblins! They jump from the reeds!"},
			{"say": "Goblin: Toll! Varl's toll! Give it!"},
			{"pics": ["paper", "coin", "goblin"], "by": "m:goblin_cutpurse", "say": "(They grab your purse and your deed!)"},
			{"say": "(They run south, into the thick reeds.)"},
			{"say": "Lyra: After them! Their hideout is in the reeds."},
			{"save": true},
		]},
		{"if": {"quest": ["c1_market", 0], "not": "reedway_seen"}, "beats": [
			{"set": "reedway_seen"},
			{"panel": "c1_road"},
			{"say": "Lyra: The Reedway. Monsters live here."},
			{"say": "Lyra: Touch a monster to fight. Or walk around."},
			{"say": "Lyra: In a fight, say what you do!"},
		]},
		{"beats": []},
	],
	"sign_reedway": [{"beats": [
		{"pics": ["town", "right"], "say": "The sign: Cobbleford market, this way."},
		{"ask": "road", "heading": "Read the sign", "pass": [{"say": "Lyra: The road to market. Right!"}], "fail": [{"say": "Lyra: Road. The market road."}]},
	]}],
	"cobbleford_enter": [
		{"if": {"quest": ["c1_market", 0]}, "beats": [
			{"panel": "c1_town"},
			{"say": "Lyra: Cobbleford! So many people."},
			{"say": "Lyra: Sell the village baskets to Marla."},
			{"step": ["c1_market", 1]},
		]},
		{"beats": []},
	],
	"guard": [{"beats": [
		{"say": "Halt! Who goes there?"},
		{"ask": "hello", "heading": "Greet the guard",
			"tier2": [{"say": "Well spoken, traveller. Welcome."}],
			"pass": [{"say": "Hm. Welcome to Cobbleford."}], "fail": [{"say": "Another traveller. Go on."}]},
		{"say": "Watch your purse. Goblins on the roads."},
	]}],
	"marla": [
		{"if": {"quest": ["c1_market", 1]}, "beats": [
			{"panel": "c1_market"},
			{"say": "Baskets from Dunmire? How many?"},
			{"ask": "ten", "heading": "How many baskets?", "pass": [{"say": "Ten! Good work."}], "fail": [{"say": "I count ten."}]},
			{"say": "What price do you want?"},
			{"choose": [
				{"label": "Two coins each", "icon": "2", "word": "two", "then": [{"say": "Two each? Fair. Twenty coins!"}, {"coins": 20}]},
				{"label": "Five coins each", "icon": "5", "word": "five", "then": [{"say": "Five?! Too much! I give fifteen."}, {"coins": 15}]},
			], "say": "Name your price!"},
			{"setv": {"baskets": 0}},
			{"step": ["c1_market", 2]},
			{"say": "Bram sells carts. And I sell food."},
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
			{"panel": "c1_clerk"},
			{"say": "Yes? What do you want?"},
			{"ask": "deed", "heading": "Ask about land",
				"pass": [{"say": "Land? A plot of mud, past Whisperwood."}], "fail": [{"say": "Land? A plot of mud, past Whisperwood."}]},
			{"say": "Twenty coins for the deed."},
			{"if": {"coins": 20}, "then": [
				{"ask": "twenty", "heading": "Pay the price",
					"pass": [{"say": "Twenty. Sold! Sign here."}], "fail": [{"say": "Twenty coins. Sold!"}]},
				{"coins": -20}, {"set": "has_deed"}, {"note": "Got: the land deed"},
				{"say": "Lyra: Your own land! Let's tell Dunmire!"},
				{"set": "robbery_pending"}, {"step": ["c1_market", 4]}, {"save": true},
			], "else": [
				{"say": "Come back with twenty coins."},
				{"say": "Lyra: Help people in town. Or fight on the road."},
			]},
		]},
		# Saves from before the overhaul: robbed first, deed after.
		{"if": {"quest": ["c1_market", 5]}, "beats": [
			{"say": "Back again? Twenty coins for the deed."},
			{"if": {"coins": 20}, "then": [
				{"ask": "deed", "heading": "Buy the land", "min": 1,
					"pass": [{"say": "Sold! The plot is yours."}], "fail": [{"say": "Fine, fine. Sold."}]},
				{"coins": -20}, {"set": "has_deed"}, {"goto": "chapter_two"},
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
			{"item": "res://story/items/bread.tres", "n": 3}, {"coins": 4}, {"done": "c1_bread"},
		]},
		{"beats": [{"say": "Fresh bread every morning!"}]},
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
			{"say": "Help me? I'll pay you."},
			{"quest": "c1_colors"},
			{"ask": "red", "heading": "Name the colour", "pass": [{"say": "Red! Yes!"}], "fail": [{"say": "Red, it is red."}]},
			{"ask": "blue", "heading": "And this one?", "pass": [{"say": "Blue! Like the sky."}], "fail": [{"say": "Blue. Of course."}]},
			{"ask": "green", "heading": "And this?", "pass": [{"say": "Green! Like slimes."}], "fail": [{"say": "Green."}]},
			{"ask": "yellow", "heading": "The last one?", "pass": [{"say": "Yellow! Thank you!"}], "fail": [{"say": "Yellow. Thank you!"}]},
			{"coins": 5}, {"set": "dyer_done"}, {"done": "c1_colors"},
		]},
		{"beats": [{"say": "Red, blue, green, yellow. Lovely!"}]},
	],
	"inn_rest": [{"beats": [
		{"choose": [
			{"label": "Rest", "icon": "rest", "then": [
				{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]}]},
			{"label": "Practise with Lyra", "icon": "bard", "if": {"member": "lyra"}, "then": [{"goto": "practice"}]},
			{"label": "Not now", "icon": "no", "then": []},
		], "say": "The inn. A bed for the night?"},
	]}],
	"hideout_enter": [
		{"if": {"flag": "robbed", "not": "beat_tollmaster"}, "beats": [
			{"panel": "c1_hideout"},
			{"say": "Tollmaster Grubb: Ha! Varl's toll! Mine now!"},
			{"say": "Lyra: Tell him what he is!"},
			{"ask": "thief", "heading": "Stand up to him", "pass": [{"say": "Grubb: Thief? Make me pay!"}], "fail": [{"say": "Grubb: What? Make me!"}]},
		]},
		{"beats": []},
	],
	"tollmaster_after": [{"beats": [
		{"panel": "c1_won"},
		{"say": "Your purse! And your deed!"},
		{"if": {"flag": "stolen"}, "then": [{"refund": 10}], "else": [{"coins": 30}]},
		{"unset": "robbed"}, {"set": "has_deed"},
		{"goto": "chapter_two"},
	]}],
	"chapter_two": [{"beats": [
		{"done": "c1_market"}, {"chapter": 2}, {"set": "forest_open"},
		{"say": "Lyra: The land is yours. It lies past Whisperwood."},
		{"say": "Lyra: Sol's caravan carries tools that way."},
		{"say": "Lyra: And my old friend Wren lives there."},
		{"say": "Lyra: She owes me her life. She'll guide us."},
		{"card": "Chapter 2: The Scout's Debt", "card_panel": "whisperwood"},
		{"quest": "c2_scout"},
		{"say": "Lyra: Back to Cobbleford, then east!"},
		{"save": true},
	]}],
}


static func _all() -> Dictionary:
	var d := SCRIPTS.duplicate()
	d.merge(StoryLinesLater.SCRIPTS)
	return d


static func npc(id: String) -> Dictionary:
	var n := NAMES.duplicate()
	n.merge(StoryLinesLater.NAMES)
	# You don't know Lyra's name until she tells you.
	if id == "lyra" and not bool(StoryState.flags.get("met_lyra", false)):
		return {"name": "The Bard"}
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
