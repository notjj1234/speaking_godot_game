## Chapters 2-6 talks (same format as StoryLines.SCRIPTS / NAMES).
## The through-line is water (story bible): Ashvale's dam, paid for with
## Varl's gold, keeps Dunmire dry; it bursts in chapter 3, the river is
## disputed in 4, shared by treaty in 5, and Varl's march is stopped in 6.
## Chapter 2 (A1): directions, there is/are, imperatives.
## Chapter 3 (A2-low): present simple, can, needs, jobs; the kingdom begins.
## Chapter 4 (A2): past simple, comparatives, feelings; the hearings.
## Chapter 5 (B1): polite requests, will, reasons; the council and a betrayal.
## Chapter 6 (B1/B2): conditionals, opinions, persuasion; Varl and the speech.
class_name StoryLinesLater
extends RefCounted

const NAMES := {
	"wren": "Wren the Scout", "hermit": "Forest Hermit", "caravan": "Caravan Leader Sol",
	"oda": "Oda Reedhand", "builder": "Builder Tam", "kingdom_board": "Kingdom Board",
	"judge": "Judge Orla", "witness": "Miller Kip", "corrin": "Corrin Ashvale",
	"elder": "Elder Brenna", "envoy": "Envoy Rask", "sable": "Sable", "soldier": "Ironmouth Soldier",
	"podium": "The Podium", "hamlet_ada": "Farmer Ada", "hamlet_baker": "Baker Joss",
}

const SCRIPTS := {
	# ===================================================================
	# CHAPTER 2 - Whisperwood. Goal: reach your land with Sol's caravan.
	# ===================================================================
	"whisperwood_enter": [
		{"if": {"quest": ["c2_scout", 0], "not": "wood_seen"}, "beats": [
			{"set": "wood_seen"},
			{"panel": "c2_lost"},
			{"say": "(You catch up with Sol's caravan in the trees.)"},
			{"say": "Sol: You know the way? Lead us, then!"},
			{"say": "(You choose a path. Then another. Then another.)"},
			{"say": "Sol: Where are we? We are lost!"},
			{"say": "Lyra: Whisperwood eats travellers. We need Wren."},
			{"say": "Lyra: She lives by the forest gate."},
		]},
		{"beats": []},
	],
	"wren": [
		{"if": {"quest": ["c2_scout", 0]}, "beats": [
			{"panel": "c2_wren"},
			{"say": "Lyra? You found me. I still owe you, I know."},
			{"say": "Lyra pulled me from a river once. I owe her."},
			{"say": "And who is this? Where are you going?"},
			{"ask": "ans_going", "heading": "Answer Wren",
				"pass": [{"say": "Past the forest? Then you need a guide."}],
				"fail": [{"say": "Somewhere east, I guess. You need a guide."}]},
			{"say": "I can lead, but you must talk to the forest folk."},
			{"say": "Can you give directions? Left, right, north..."},
			{"ask": "left", "heading": "Show Wren: left", "pass": [{"say": "Good."}], "fail": [{"say": "That way. Left."}]},
			{"ask": "right", "heading": "And right", "pass": [{"say": "Good. I'm coming with you."}], "fail": [{"say": "Right. Fine, I'm coming."}]},
			{"join": "wren"}, {"set": "wren_joined"}, {"step": ["c2_scout", 1]},
			{"say": "There is a hermit in the clearing. Ask where the river is."},
			{"save": true},
		]},
		{"beats": [{"say": "Arrows? Potions? Ask."}, {"shop": "wren_supply"}]},
	],
	"hermit": [
		{"if": {"quest": ["c2_scout", 1]}, "beats": [
			{"say": "Visitors! Nobody visits. What do you want?"},
			{"ask": "where", "heading": "Ask the way", "min": 1,
				"pass": [{"say": "The river? Easy. Listen well."}], "fail": [{"say": "The river, yes? Listen."}]},
			{"pics": ["north", "tree", "left", "river"], "say": "Go north. At the old tree, turn left. Then the river."},
			{"say": "Say it back to me, so you remember."},
			{"ask": "north", "heading": "Which way first?", "pass": [{"say": "North. Yes."}], "fail": [{"say": "North first."}]},
			{"ask": "left", "heading": "At the old tree?", "pass": [{"say": "Left! You will be fine."}], "fail": [{"say": "Left. Remember: left."}]},
			{"set": "knows_way"}, {"step": ["c2_scout", 2]},
		]},
		{"beats": [{"say": "North, old tree, left. Don't forget!"}, {"review": true}]},
	],
	"caravan": [
		{"if": {"quest": ["c2_scout", 0]}, "beats": [{"say": "We are lost! Find the scout, please!"}]},
		{"if": {"quest": ["c2_scout", 1]}, "beats": [{"say": "Do you know the way? Ask the hermit!"}]},
		{"if": {"quest": ["c2_scout", 2]}, "beats": [
			{"panel": "c2_road"},
			{"say": "You know the way now? Tell us. Which way?"},
			{"ask": "ans_direction", "heading": "Give directions", "min": 1,
				"tier2": [{"say": "Clear as day! Thank you."}],
				"pass": [{"say": "North, then left. Got it."}], "fail": [{"say": "North... and left? We'll try."}]},
			{"say": "Lead us, then! Properly, this time."},
			{"ask": "follow", "heading": "Lead the caravan", "pass": [{"say": "Everyone, follow!"}], "fail": [{"say": "Come on, everyone!"}]},
			{"set": "caravan_safe"}, {"step": ["c2_scout", 3]},
			{"say": "Wren: Wait. Something big is in the roots. East."},
		]},
		{"if": {"done": "c2_scout"}, "beats": [{"say": "Safe and sound, thanks to you!"}]},
		{"beats": [{"say": "Almost there. Clear the road ahead!"}]},
	],
	"rootkeeper_after": [{"beats": [
		{"panel": "c2_road"},
		{"say": "The Old Rootkeeper sinks back into the earth."},
		{"say": "Sol: The road is open! Here, for your trouble."},
		{"coins": 25},
		{"say": "Sol: And Tam, my builder, wants to stay with you."},
		{"say": "Wren: My debt is paid. But... I'll stay. I like this."},
		{"done": "c2_scout"}, {"chapter": 3},
		{"card": "Chapter 3: A Plot of Mud", "card_panel": "hamlet"},
		{"quest": "c3_plot"}, {"set": "hamlet_open"}, {"set": "builder_here"},
		{"say": "Lyra: Your land is just east!"},
		{"save": true},
	]}],
	"forest_sign": [{"beats": [
		{"pics": ["north", "river"], "say": "An old sign: River, north."},
		{"ask": "north", "heading": "Read the sign", "pass": [{"say": "North!"}], "fail": [{"say": "It says north."}]},
	]}],
	# ===================================================================
	# CHAPTER 3 - the hamlet (New Dunmire). Goal: found the hamlet.
	# ===================================================================
	"hamlet_enter": [
		{"if": {"quest": ["c3_plot", 0], "not": "plot_seen"}, "beats": [
			{"set": "plot_seen"},
			{"panel": "c3_plot"},
			{"say": "(A plot of mud. Your plot of mud.)"},
			{"say": "Lyra: It's not much. But it's yours."},
			{"say": "Lyra: What will you do here?"},
			{"ask": "build", "heading": "Your plan", "pass": [{"say": "Build! Yes!"}], "fail": [{"say": "We will build. Together."}]},
			{"kingdom": "found", "name": "New Dunmire"},
			{"kingdom": "settler", "id": "wren"},
			{"say": "Wren: I'm staying. Count me as your first settler."},
			{"say": "Lyra: And Tam the builder came with us. Talk to Tam."},
		]},
		{"if": {"quest": ["c5_council", 0], "not": "council_seen"}, "beats": [
			{"set": "council_seen"},
			{"panel": "c5_council"},
			{"say": "Lyra: Your town grows. It needs a council now."},
			{"say": "Lyra: Elder Brenna came from Dunmire. Everyone trusts her."},
			{"say": "Lyra: Envoy Rask speaks for the three valleys."},
			{"say": "Lyra: And Sable, an advisor, offers to help."},
			{"say": "Lyra: Ask the elder and the envoy to join. Politely!"},
			{"set": "sable_here"},
		]},
		{"if": {"flag": "speech_time", "not": "story_complete"}, "beats": [
			{"panel": "c6_speech"},
			{"say": "Everyone has come. Every valley. They wait at the podium."},
		]},
		{"beats": []},
	],
	"builder": [
		{"if": {"quest": ["c3_plot", 0]}, "beats": [
			{"say": "Tam, builder. I can build anything. Almost."},
			{"say": "So, boss. What do we need?"},
			{"ask": "ans_we_need", "heading": "Tell Tam", "min": 1,
				"pass": [{"say": "Wood and stone, food and work. Right."}], "fail": [{"say": "Wood and stone. Always."}]},
			{"say": "And what can you do?"},
			{"ask": "ans_can", "heading": "Your skills", "pass": [{"say": "Good. We work together."}], "fail": [{"say": "You can learn. Good."}]},
			{"kingdom": "settler", "id": "builder"}, {"set": "settler_builder"},
			{"step": ["c3_plot", 1]},
			{"say": "Use the Kingdom board. Order a well, then houses."},
		]},
		{"beats": [{"say": "Order buildings at the board, boss."}]},
	],
	"kingdom_board": [{"beats": [
		{"kingdom_screen": true},
		{"if": {"built": "houses", "quest": ["c3_plot", 1]}, "then": [
			{"set": "flood_coming"}, {"step": ["c3_plot", 2]},
			{"panel": "c3_flood"},
			{"say": "Rain... days of rain. Then a roar from upstream."},
			{"say": "Tam: The Ashvale dam! It burst!"},
			{"say": "(The flood comes. Something lives in the water.)"},
		]},
		{"if": {"built": "hall", "quest": ["c5_council", 0], "flag": "council_elder"}, "then": [
			{"say": "The hall is ready for the council."},
		]},
	]}],
	"floodcrown_after": [{"beats": [
		{"unset": "flood_coming"}, {"set": "oda_here"}, {"step": ["c3_plot", 3]},
		{"panel": "c3_flood"},
		{"say": "The Flood Crown breaks into rain and is gone."},
		{"say": "But the water took the new houses."},
		{"panel": "c3_people"},
		{"say": "(People come up the road. Wet, tired... from Dunmire!)"},
		{"say": "Lyra: Oda leads them. Go and meet her."},
	]}],
	"oda": [
		{"if": {"quest": ["c3_plot", 3]}, "beats": [
			{"panel": "c3_people"},
			{"say": "There you are! The flood hit Dunmire too."},
			{"say": "Hesk sent us. She said: go to the dreamer."},
			{"say": "We want to live here. Ask us properly."},
			{"ask": "join", "heading": "Invite them", "min": 1,
				"pass": [{"say": "Yes! We join you!"}], "fail": [{"say": "We join anyway, silly."}]},
			{"join": "oda"}, {"kingdom": "settler", "id": "oda"}, {"set": "settler_oda"},
			{"panel": "c3_rebuild"},
			{"say": "Where do we build again? Tell everyone."},
			{"ask": "high", "heading": "Where to rebuild?", "min": 1,
				"pass": [{"say": "Higher ground! Smart."}], "fail": [{"say": "Up the hill. Yes."}]},
			{"done": "c3_plot"}, {"chapter": 4},
			{"say": "Ada and Joss heard. They came from Cobbleford!"},
			{"kingdom": "settler", "id": "ada"}, {"kingdom": "settler", "id": "baker"},
			{"set": "settler_ada"}, {"set": "settler_baker"},
			{"card": "Chapter 4: Neighbours", "card_panel": "the_dam"},
			{"quest": "c4_neighbours"}, {"set": "ashvale_open"},
			{"panel": "c4_dam"},
			{"say": "Wren: Bad news. Ashvale is building the dam again."},
			{"say": "Wren: And they say the river is theirs."},
			{"say": "Wren: There will be a hearing. North, in Ashvale."},
			{"save": true},
		]},
		{"beats": [{"say": "Build something today?"}, {"review": true}]},
	],
	"hamlet_ada": [{"beats": [
		{"say": "Our own farm one day! What grows best here?"},
		{"ask": "carrot", "heading": "Answer Ada", "pass": [{"say": "Carrots! Yes!"}], "fail": [{"say": "Carrots, I think."}]},
	]}],
	"hamlet_baker": [{"beats": [
		{"say": "Bread for everyone, every morning!"},
		{"shop": "hamlet_store"},
	]}],
	"hamlet_rest": [{"beats": [
		{"choose": [
			{"label": "Rest", "icon": "rest", "then": [
				{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]},
				{"if": {"built": "farm"}, "then": [{"item": "res://items/apple.tres", "n": 2}, {"say": "Ada leaves you two apples."}]}]},
			{"label": "Practise with Lyra", "icon": "bard", "if": {"member": "lyra"}, "then": [{"goto": "practice"}]},
			{"label": "Wren's supplies", "icon": "scout", "if": {"member": "wren"}, "then": [
				{"say": "Wren: Arrows? Potions? Ask."}, {"shop": "wren_supply"}]},
			{"label": "Not now", "icon": "no", "then": []},
		], "say": "Your own fire, in your own town."},
	]}],
	# ===================================================================
	# CHAPTER 4 - Ashvale. Goal: make Ashvale share the river.
	# ===================================================================
	"ashvale_enter": [
		{"if": {"quest": ["c4_neighbours", 0], "not": "ashvale_seen"}, "beats": [
			{"set": "ashvale_seen"},
			{"panel": "c4_corrin"},
			{"say": "Corrin: A mud farmer wants our river? Ha!"},
			{"say": "Corrin: My father built that dam. It's ours."},
			{"say": "Lyra: Ignore him. The judge is waiting."},
		]},
		{"beats": []},
	],
	"judge": [
		{"if": {"quest": ["c4_neighbours", 0]}, "beats": [
			{"panel": "c4_hearing"},
			{"say": "The hearing begins. You say Ashvale took your river."},
			{"say": "Tell the court. What did they do?"},
			{"ask": "took", "heading": "Tell the judge", "min": 1, "pass": [], "fail": []},
			{"say": "Corrin: Lies! Where is the proof?"},
			{"say": "No witness, no proof. Ashvale keeps the river."},
			{"say": "Lyra: We lost... this time. Find someone who saw it."},
			{"step": ["c4_neighbours", 1]},
		]},
		{"if": {"quest": ["c4_neighbours", 2]}, "beats": [
			{"panel": "c4_hearing"},
			{"say": "The second hearing. You have a witness?"},
			{"say": "Miller Kip: I saw them close the new dam!"},
			{"say": "When did this happen?"},
			{"ask": "yesterday", "heading": "Answer the judge", "min": 1,
				"pass": [{"say": "Yesterday. I see."}], "fail": [{"say": "Recently, then."}]},
			{"say": "And why should the river be shared?"},
			{"ask": "better", "heading": "Your reason", "min": 1,
				"tier2": [{"say": "A fine answer. The court agrees."}],
				"pass": [{"say": "Sharing is better. Yes."}], "fail": [{"say": "I understand your meaning."}]},
			{"say": "The river will be shared by both valleys!"},
			{"say": "Corrin: Never! My champion will fight for Ashvale!"},
			{"say": "Lyra: That champion... It's one of Varl's."},
			{"set": "champion_called"}, {"step": ["c4_neighbours", 3]},
		]},
		{"beats": [{"say": "The court is closed."}]},
	],
	"witness": [
		{"if": {"quest": ["c4_neighbours", 1]}, "beats": [
			{"say": "You look worried. Can I help?"},
			{"ask": "what_happened", "heading": "Ask Kip", "min": 1,
				"pass": [{"say": "At the river? I'll tell you."}], "fail": [{"say": "The river? I'll tell you."}]},
			{"pics": ["stone", "river", "no"], "say": "Workers rebuilt the dam. They closed it yesterday."},
			{"say": "My mill stopped. Your valley went dry again."},
			{"say": "Say it back, so you can tell the judge."},
			{"ask": "saw", "heading": "Repeat it", "pass": [{"say": "Yes. That is what I saw."}], "fail": [{"say": "Close enough."}]},
			{"say": "I'll tell the judge. Then can I live in your town?"},
			{"ask": "yes", "heading": "Answer Kip", "pass": [{"say": "Thank you! Ashvale is cruel to millers."}], "fail": [{"say": "I'll take that as a yes!"}]},
			{"kingdom": "settler", "id": "witness"}, {"set": "witness_found"},
			{"step": ["c4_neighbours", 2]},
		]},
		{"beats": [{"say": "..."}]},
	],
	"corrin": [
		{"beats": [
			{"say": "You talk too much, mud farmer. Go home."},
			{"ask": "no", "heading": "Answer Corrin", "min": 0, "pass": [{"say": "Hmph. Stubborn."}], "fail": [{"say": "Hmph."}]},
		]},
	],
	"champion_after": [{"beats": [
		{"set": "champion_beaten"},
		{"panel": "c4_won"},
		{"say": "Corrin: You won... with words, mostly."},
		{"say": "Corrin: Varl gave my father gold for that dam."},
		{"say": "Corrin: Gold to keep the valleys thirsty. And weak."},
		{"say": "Corrin: I was wrong about you. Who is stronger now?"},
		{"ask": "stronger", "heading": "Answer Corrin", "min": 1,
			"pass": [{"say": "Together. Yes. I see it now."}], "fail": [{"say": "Together, you mean? Maybe."}]},
		{"join": "corrin"},
		{"done": "c4_neighbours"}, {"chapter": 5},
		{"card": "Chapter 5: The Council", "card_panel": "council"},
		{"quest": "c5_council"}, {"set": "council_time"},
		{"kingdom": "settler", "id": "elder"},
		{"say": "Lyra: Home! A river treaty needs a council."},
		{"save": true},
	]}],
	# ===================================================================
	# CHAPTER 5 - the council. Goal: a treaty that shares the river.
	# ===================================================================
	"elder": [
		{"if": {"quest": ["c5_council", 0], "not": "council_elder"}, "beats": [
			{"say": "I am old, but I listen. What do you want?"},
			{"ask": "council", "heading": "Ask her politely", "min": 2,
				"tier2": [{"say": "So polite! Yes, I will join."}],
				"pass": [{"say": "Yes. I will join your council."}], "fail": [{"say": "Very well. I will join."}]},
			{"set": "council_elder"},
			{"if": {"flag": "council_envoy"}, "then": [{"goto": "betrayal"}]},
		]},
		{"beats": [{"say": "A council listens before it speaks."}, {"review": true}]},
	],
	"envoy": [
		{"if": {"quest": ["c5_council", 0], "not": "council_envoy"}, "beats": [
			{"say": "Rask, envoy of the three valleys. You want a treaty?"},
			{"ask": "treaty", "heading": "Ask about the treaty", "min": 2,
				"pass": [{"say": "Then I will join your council."}], "fail": [{"say": "Fine. I will join."}]},
			{"kingdom": "settler", "id": "envoy"}, {"set": "council_envoy"},
			{"if": {"flag": "council_elder"}, "then": [{"goto": "betrayal"}]},
		]},
		{"if": {"quest": ["c5_council", 1]}, "beats": [
			{"panel": "c5_council"},
			{"say": "Sable gave the treaty to Varl. The valleys are afraid."},
			{"say": "Why should they trust you now?"},
			{"ask": "promise", "heading": "Make a promise", "min": 2,
				"pass": [{"say": "A promise... and?"}], "fail": [{"say": "A promise. Hm."}]},
			{"ask": "will", "heading": "Say what you will do", "min": 2,
				"tier2": [{"say": "That, they will believe."}],
				"pass": [{"say": "Good. I will carry your words."}], "fail": [{"say": "I will try."}]},
			{"step": ["c5_council", 2]}, {"set": "bridge_open"},
			{"say": "Sable ran to the old bridge, south. Stop her!"},
		]},
		{"beats": [{"say": "The valleys are listening."}]},
	],
	"betrayal": [{"beats": [
		{"set": "sable_betrayed"}, {"unset": "sable_here"}, {"step": ["c5_council", 1]},
		{"panel": "c5_treaty"},
		{"say": "(The council meets by the river. Everyone signs.)"},
		{"say": "Elder Brenna: The river is shared. For everyone."},
		{"say": "Sable: I will keep the treaty safe tonight."},
		{"panel": "c5_betrayal"},
		{"say": "(Morning. The treaty is gone. So is Sable.)"},
		{"say": "Wren: Sable took it to Varl! And look - the river!"},
		{"say": "Lyra: Varl's men closed it again. The fields will die."},
		{"say": "Lyra: Talk to Envoy Rask. Win the valleys back."},
		{"save": true},
	]}],
	"sable": [
		{"if": {"not": "sable_betrayed"}, "beats": [
			{"say": "Sable, your humble advisor. I will hold the treaty. Safely."},
		]},
		{"beats": [{"say": "..."}]},
	],
	"bridge_enter": [
		{"if": {"quest": ["c5_council", 2], "not": "bridge_seen"}, "beats": [
			{"set": "bridge_seen"},
			{"panel": "c5_bridge"},
			{"say": "Wren: There! Sable, on the bridge."},
			{"say": "Lyra: Varl's soldiers guard her. Be careful."},
		]},
		{"beats": []},
	],
	"sable_after": [{"beats": [
		{"panel": "c5_forgive"},
		{"say": "Sable: Varl promised me gold. I was afraid."},
		{"say": "Sable: Could you forgive me?"},
		{"ask": "forgive", "heading": "Answer Sable", "min": 2,
			"tier2": [{"say": "Sable: ...Thank you. I will make it right."}],
			"pass": [{"say": "Sable: Thank you. Here, the treaty."}], "fail": [{"say": "Sable: I understand. Take the treaty."}]},
		{"say": "(The valleys sign again. Varl's men leave the river.)"},
		{"say": "(The water comes back to the fields.)"},
		{"done": "c5_council"}, {"chapter": 6},
		{"card": "Chapter 6: Crown of Words", "card_panel": "varl_pass"},
		{"quest": "c6_crown"}, {"set": "pass_open"},
		{"say": "Lyra: Varl is angry. His army comes through the east pass."},
		{"save": true},
	]}],
	# ===================================================================
	# CHAPTER 6 - the pass and the speech. Goal: stop Varl's march.
	# ===================================================================
	"pass_enter": [
		{"if": {"quest": ["c6_crown", 0], "not": "pass_seen"}, "beats": [
			{"set": "pass_seen"},
			{"panel": "c6_pass"},
			{"say": "Corrin: Varl's soldiers. Too many to fight."},
			{"say": "(Soldiers! They surround you. They tie your hands.)"},
			{"panel": "c6_capture"},
			{"say": "Varl: Words are poison. Sit and be silent."},
			{"say": "(Night. A young soldier guards you.)"},
			{"say": "Lyra: Don't fight them all. Talk to them."},
		]},
		{"beats": []},
	],
	"soldier": [
		{"if": {"quest": ["c6_crown", 0]}, "beats": [
			{"panel": "c6_capture"},
			{"say": "Quiet! Varl says your words are poison."},
			{"say": "Why should I listen to you?"},
			{"ask": "ans_because", "heading": "Persuade the soldier", "min": 2,
				"tier2": [{"say": "...Nobody ever said that to me."}],
				"pass": [{"say": "Hm. Maybe."}], "fail": [{"say": "Words. Just words."}]},
			{"say": "And if Varl loses? What then?"},
			{"ask": "ans_if", "heading": "Answer", "min": 2,
				"pass": [{"say": "Free... and heard."}], "fail": [{"say": "I want to believe you."}]},
			{"ask": "ans_join_us", "heading": "Ask them to join", "min": 1,
				"pass": [{"say": "Soldiers! Put down your swords!"}], "fail": [{"say": "...Fine. We will stand aside."}]},
			{"set": "soldiers_won"}, {"step": ["c6_crown", 1]},
			{"say": "(The soldier cuts your ropes.)"},
			{"say": "Varl is at the end of the pass. Alone, now."},
		]},
		{"beats": [{"say": "Go. End this."}]},
	],
	"varl_after": [{"beats": [
		{"set": "speech_time"}, {"step": ["c6_crown", 2]},
		{"panel": "c6_varl"},
		{"say": "Varl: My own soldiers... listened to you."},
		{"say": "Varl: I only knew fear. I am tired of it."},
		{"say": "Varl: I will stand down."},
		{"say": "Lyra: Then come and listen. Everyone is waiting."},
		{"save": true},
		{"travel": ["res://story/levels/hamlet.tscn", "Square"]},
	]}],
	"podium": [
		{"if": {"flag": "speech_time", "not": "story_complete"}, "beats": [
			{"panel": "c6_speech"},
			{"say": "(Every valley is here. Even Varl, at the back.)"},
			{"say": "Lyra: Speak from your heart. They will listen."},
			{"ask": "speech_thanks", "heading": "Your speech (1/4)", "min": 2, "pass": [], "fail": []},
			{"ask": "speech_together", "heading": "Your speech (2/4)", "min": 2, "pass": [], "fail": []},
			{"ask": "speech_future", "heading": "Your speech (3/4)", "min": 2, "pass": [], "fail": []},
			{"say": "Elder Brenna: What shall we call you?"},
			{"ask": "title_founder", "heading": "Your speech (4/4)", "min": 1, "set_title": true, "pass": [], "fail": []},
			{"say": "Everyone: Long live the {title}! Long live New Dunmire!"},
			{"done": "c6_crown"}, {"set": "story_complete"},
			{"card": "The End. Long live New Dunmire!", "card_panel": "coronation"},
			{"say": "Lyra: From a dry well to a kingdom. With words."},
			{"say": "Lyra: You can keep exploring. There is always more to say!"},
			{"save": true},
		]},
		{"if": {"flag": "story_complete"}, "beats": [
			{"say": "The podium where you spoke. People still talk about it."},
			{"review": true},
		]},
		{"beats": [{"say": "A podium. One day, a speech."}]},
	],
}
