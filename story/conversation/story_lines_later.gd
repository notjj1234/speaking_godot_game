## Chapters 2-6 talks (same format as StoryLines.SCRIPTS / NAMES).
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
	# CHAPTER 2 - Whisperwood
	# ===================================================================
	"whisperwood_enter": [
		{"if": {"quest": ["c2_scout", 0], "not": "wood_seen"}, "beats": [
			{"set": "wood_seen"},
			{"say": "Lyra: Whisperwood. People get lost here."},
			{"say": "Lyra: The caravan went in this morning. Let's find Wren first."},
		]},
		{"beats": []},
	],
	"wren": [
		{"if": {"quest": ["c2_scout", 0]}, "beats": [
			{"say": "Lyra? You found me. I still owe you, I know."},
			{"say": "And who is this? Where are you going?"},
			{"ask": "ans_going", "heading": "Answer Wren",
				"pass": [{"say": "To the river? Then you need the caravan."}],
				"fail": [{"say": "The river, I guess. Everyone wants the river."}]},
			{"say": "The caravan is lost. I can lead, but you must talk to the forest folk."},
			{"say": "Can you give directions? Left, right, north..."},
			{"ask": "left", "heading": "Show Wren: left", "pass": [{"say": "Good."}], "fail": [{"say": "That way. Left."}]},
			{"ask": "right", "heading": "And right", "pass": [{"say": "Good. I'm coming with you."}], "fail": [{"say": "Right. Fine, I'm coming."}]},
			{"join": "wren"}, {"step": ["c2_scout", 1]},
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
			{"say": "You know the way? Tell us. Which way?"},
			{"ask": "ans_direction", "heading": "Give directions", "min": 1,
				"tier2": [{"say": "Clear as day! Thank you."}],
				"pass": [{"say": "North, then left. Got it."}], "fail": [{"say": "North... and left? We'll try."}]},
			{"say": "Lead us, then!"},
			{"ask": "follow", "heading": "Lead the caravan", "pass": [{"say": "Everyone, follow!"}], "fail": [{"say": "Come on, everyone!"}]},
			{"set": "caravan_safe"}, {"step": ["c2_scout", 3]},
			{"say": "Wren: Wait. Something big is in the roots. East."},
		]},
		{"if": {"done": "c2_scout"}, "beats": [{"say": "Safe and sound, thanks to you!"}]},
		{"beats": [{"say": "Almost there. Clear the road ahead!"}]},
	],
	"rootkeeper_after": [{"beats": [
		{"say": "The Old Rootkeeper sinks back into the earth."},
		{"say": "Sol: The road is open! Here, for your trouble."},
		{"coins": 25},
		{"say": "Wren: My debt is paid. But... I'll stay. I like this."},
		{"done": "c2_scout"}, {"chapter": 3},
		{"card": "Chapter 3: A Plot of Mud"},
		{"quest": "c3_plot"}, {"set": "hamlet_open"},
		{"say": "Lyra: Your land is just east. Let's go home!"},
		{"save": true},
	]}],
	"forest_sign": [{"beats": [
		{"pics": ["north", "river"], "say": "An old sign: River, north."},
		{"ask": "north", "heading": "Read the sign", "pass": [{"say": "North!"}], "fail": [{"say": "It says north."}]},
	]}],
	# ===================================================================
	# CHAPTER 3 - the hamlet (New Dunmire)
	# ===================================================================
	"hamlet_enter": [
		{"if": {"quest": ["c3_plot", 0], "not": "plot_seen"}, "beats": [
			{"set": "plot_seen"},
			{"say": "(A plot of mud. Your plot of mud.)"},
			{"say": "Lyra: It's not much. But it's yours."},
			{"say": "Lyra: What will you do here?"},
			{"ask": "build", "heading": "Your plan", "pass": [{"say": "Build! Yes!"}], "fail": [{"say": "We will build. Together."}]},
			{"kingdom": "found", "name": "New Dunmire"},
			{"say": "Lyra: Every kingdom needs people. Invite settlers."},
			{"set": "oda_here"},
			{"say": "Someone is coming up the road... from Dunmire?"},
		]},
		{"if": {"quest": ["c5_council", 0], "not": "council_seen"}, "beats": [
			{"set": "council_seen"},
			{"say": "Lyra: Your town grows. It needs a council now."},
			{"say": "Lyra: Ask the elder and the envoy to join. Politely!"},
			{"set": "sable_here"},
		]},
		{"if": {"flag": "speech_time", "not": "story_complete"}, "beats": [
			{"say": "Everyone has come. Every valley. They wait at the podium."},
		]},
		{"beats": []},
	],
	"oda": [
		{"if": {"quest": ["c3_plot", 0], "not": "settler_oda"}, "beats": [
			{"say": "There you are! I walked three days!"},
			{"say": "Dunmire is still dry. I want to help you build."},
			{"say": "Ask me properly. Will I join you?"},
			{"ask": "join", "heading": "Invite Oda", "min": 1,
				"pass": [{"say": "Yes! Of course I'll join!"}], "fail": [{"say": "I'll join anyway, silly."}]},
			{"join": "oda"}, {"kingdom": "settler", "id": "oda"}, {"set": "settler_oda"},
			{"say": "A builder named Tam came with me. Talk to Tam!"},
			{"set": "builder_here"},
		]},
		{"if": {"quest": ["c3_plot", 3]}, "beats": [
			{"say": "The flood took the houses. But not us."},
			{"say": "Where do we build again? Tell everyone."},
			{"ask": "high", "heading": "Where to rebuild?", "min": 1,
				"pass": [{"say": "Higher ground! Smart."}], "fail": [{"say": "Up the hill. Yes."}]},
			{"done": "c3_plot"}, {"chapter": 4},
			{"say": "Ada and Joss from Cobbleford came to help!"},
			{"kingdom": "settler", "id": "ada"}, {"kingdom": "settler", "id": "baker"},
			{"set": "settler_ada"}, {"set": "settler_baker"},
			{"card": "Chapter 4: Neighbours"},
			{"quest": "c4_neighbours"}, {"set": "ashvale_open"},
			{"say": "Wren: Bad news. Ashvale says the river is theirs."},
			{"say": "Wren: There will be a hearing. North, in Ashvale."},
			{"save": true},
		]},
		{"beats": [{"say": "Build something today?"}, {"review": true}]},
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
			{"say": "Rain... a lot of rain. The river is rising!"},
			{"say": "Oda: The flood! Something is in the water!"},
			{"set": "flood_coming"}, {"step": ["c3_plot", 2]},
		]},
		{"if": {"built": "hall", "quest": ["c5_council", 0], "flag": "council_elder"}, "then": [
			{"say": "The hall is ready for the council."},
		]},
	]}],
	"floodcrown_after": [{"beats": [
		{"say": "The Flood Crown breaks into rain and is gone."},
		{"say": "But the water took the new houses."},
		{"unset": "flood_coming"}, {"step": ["c3_plot", 3]},
		{"say": "Lyra: Talk to Oda. We start again."},
	]}],
	"hamlet_ada": [{"beats": [
		{"say": "Our own farm one day! What grows best here?"},
		{"ask": "carrot", "heading": "Answer Ada", "pass": [{"say": "Carrots! Yes!"}], "fail": [{"say": "Carrots, I think."}]},
	]}],
	"hamlet_baker": [{"beats": [
		{"say": "Bread for everyone, every morning!"},
		{"shop": "hamlet_store"},
	]}],
	"hamlet_rest": [{"beats": [
		{"say": "Your own fire, in your own town."},
		{"ask": "rest", "heading": "Say: rest", "pass": [{"rest": true}], "fail": [{"rest": true}]},
		{"if": {"built": "farm"}, "then": [{"item": "res://items/apple.tres", "n": 2}, {"say": "Ada leaves you two apples."}]},
	]}],
	# ===================================================================
	# CHAPTER 4 - Ashvale
	# ===================================================================
	"ashvale_enter": [
		{"if": {"quest": ["c4_neighbours", 0], "not": "ashvale_seen"}, "beats": [
			{"set": "ashvale_seen"},
			{"say": "Corrin: A mud farmer wants our river? Ha!"},
			{"say": "Lyra: Ignore him. The judge is waiting."},
		]},
		{"beats": []},
	],
	"judge": [
		{"if": {"quest": ["c4_neighbours", 0]}, "beats": [
			{"say": "The hearing begins. You say Ashvale took your water."},
			{"say": "Tell the court. What did they do?"},
			{"ask": "took", "heading": "Tell the judge", "min": 1, "pass": [], "fail": []},
			{"say": "Corrin: Lies! Where is the proof?"},
			{"say": "No witness, no proof. Ashvale keeps the river."},
			{"say": "Lyra: We lost... this time. Find someone who saw it."},
			{"step": ["c4_neighbours", 1]},
		]},
		{"if": {"quest": ["c4_neighbours", 2]}, "beats": [
			{"say": "The second hearing. You have a witness?"},
			{"say": "Miller Kip: I saw them close the river!"},
			{"say": "When did this happen?"},
			{"ask": "yesterday", "heading": "Answer the judge", "min": 1,
				"pass": [{"say": "Yesterday. I see."}], "fail": [{"say": "Recently, then."}]},
			{"say": "And why should the river be shared?"},
			{"ask": "better", "heading": "Your reason", "min": 1,
				"tier2": [{"say": "A fine answer. The court agrees."}],
				"pass": [{"say": "Sharing is better. Yes."}], "fail": [{"say": "I understand your meaning."}]},
			{"say": "The river will be shared by both valleys!"},
			{"say": "Corrin: Never! My champion will fight for Ashvale!"},
			{"set": "champion_called"}, {"step": ["c4_neighbours", 3]},
		]},
		{"beats": [{"say": "The court is closed."}]},
	],
	"witness": [
		{"if": {"quest": ["c4_neighbours", 1]}, "beats": [
			{"say": "You look worried. Can I help?"},
			{"ask": "what_happened", "heading": "Ask Kip", "min": 1,
				"pass": [{"say": "At the river? I'll tell you."}], "fail": [{"say": "The river? I'll tell you."}]},
			{"pics": ["stone", "river", "no"], "say": "I saw workers. They put stones in the river."},
			{"say": "Say it back, so you can tell the judge."},
			{"ask": "saw", "heading": "Repeat it", "pass": [{"say": "Yes. That is what I saw."}], "fail": [{"say": "Close enough."}]},
			{"say": "Will you tell the judge with me?"},
			{"ask": "yes", "heading": "Answer Kip", "pass": [], "fail": []},
			{"kingdom": "settler", "id": "witness"}, {"set": "witness_found"},
			{"step": ["c4_neighbours", 2]},
			{"say": "After this, can I live in your town? Ashvale is cruel."},
		]},
		{"beats": [{"say": "The mill wheel turns again. Thank you."}]},
	],
	"corrin": [
		{"if": {"not": "champion_beaten"}, "beats": [
			{"say": "You talk too much, mud farmer."},
			{"ask": "disagree", "heading": "Answer Corrin", "min": 0, "pass": [{"say": "Hmph."}], "fail": [{"say": "Hmph."}]},
		]},
		{"beats": [{"say": "Go on. I'll catch up."}]},
	],
	"champion_after": [{"beats": [
		{"set": "champion_beaten"},
		{"say": "Corrin: You won... with words, mostly."},
		{"say": "Corrin: I was wrong about you. Who is stronger now?"},
		{"ask": "stronger", "heading": "Answer Corrin", "min": 1,
			"pass": [{"say": "Together. Yes. I see it now."}], "fail": [{"say": "Together, you mean? Maybe."}]},
		{"join": "corrin"},
		{"done": "c4_neighbours"}, {"chapter": 5},
		{"card": "Chapter 5: The Council"},
		{"quest": "c5_council"}, {"set": "council_time"},
		{"kingdom": "settler", "id": "elder"},
		{"say": "Lyra: Home! Your town needs a council."},
		{"save": true},
	]}],
	# ===================================================================
	# CHAPTER 5 - the council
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
			{"say": "Sable sold the treaty to Varl. The valleys are afraid."},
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
		{"say": "Wait. Where is the treaty? Where is Sable?"},
		{"say": "Wren: Sable took it! She sold it to Varl!"},
		{"say": "Lyra: And the storehouse is empty. Famine..."},
		{"set": "sable_betrayed"}, {"unset": "sable_here"},
		{"step": ["c5_council", 1]},
		{"say": "Lyra: Talk to Envoy Rask. Win the valleys back."},
		{"save": true},
	]}],
	"sable": [
		{"if": {"not": "sable_betrayed"}, "beats": [
			{"say": "Sable, your humble advisor. I will hold the treaty. Safely."},
		]},
		{"beats": [{"say": "..."}]},
	],
	"sable_after": [{"beats": [
		{"say": "Sable: Varl promised me gold. I was afraid."},
		{"say": "Sable: Could you forgive me?"},
		{"ask": "forgive", "heading": "Answer Sable", "min": 2,
			"tier2": [{"say": "Sable: ...Thank you. I will make it right."}],
			"pass": [{"say": "Sable: Thank you. Here, the treaty."}], "fail": [{"say": "Sable: I understand. Take the treaty."}]},
		{"done": "c5_council"}, {"chapter": 6},
		{"card": "Chapter 6: Crown of Words"},
		{"quest": "c6_crown"}, {"set": "pass_open"},
		{"say": "Lyra: Varl is coming. His army waits in the east pass."},
		{"save": true},
	]}],
	# ===================================================================
	# CHAPTER 6 - the pass and the speech
	# ===================================================================
	"pass_enter": [
		{"if": {"quest": ["c6_crown", 0], "not": "pass_seen"}, "beats": [
			{"set": "pass_seen"},
			{"say": "Corrin: Varl's soldiers. Too many to fight."},
			{"say": "Lyra: Then don't fight them all. Talk to them."},
		]},
		{"beats": []},
	],
	"soldier": [
		{"if": {"quest": ["c6_crown", 0]}, "beats": [
			{"say": "Halt! Varl says your words are poison."},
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
			{"say": "Varl is at the end of the pass. Alone, now."},
		]},
		{"beats": [{"say": "Go. End this."}]},
	],
	"varl_after": [{"beats": [
		{"say": "Varl: You... won. With words."},
		{"say": "Varl: I only knew fear. I am tired."},
		{"say": "Lyra: Come to the podium. Everyone is waiting."},
		{"set": "speech_time"}, {"step": ["c6_crown", 2]},
		{"save": true},
		{"travel": ["res://story/levels/hamlet.tscn", "Square"]},
	]}],
	"podium": [
		{"if": {"flag": "speech_time", "not": "story_complete"}, "beats": [
			{"say": "(Every valley is here. They are quiet. Waiting for you.)"},
			{"say": "Lyra: Speak from your heart. They will listen."},
			{"ask": "speech_thanks", "heading": "Your speech (1/4)", "min": 2, "pass": [], "fail": []},
			{"ask": "speech_together", "heading": "Your speech (2/4)", "min": 2, "pass": [], "fail": []},
			{"ask": "speech_future", "heading": "Your speech (3/4)", "min": 2, "pass": [], "fail": []},
			{"say": "Elder Brenna: What shall we call you?"},
			{"ask": "title_founder", "heading": "Your speech (4/4)", "min": 1, "set_title": true, "pass": [], "fail": []},
			{"say": "Everyone: Long live the {title}! Long live New Dunmire!"},
			{"done": "c6_crown"}, {"set": "story_complete"},
			{"card": "The End. Long live New Dunmire!"},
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
