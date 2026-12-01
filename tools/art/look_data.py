"""Colour options for the hero's looks (see make_looks.py).

Each ramp runs dark -> light and has as many steps as the part's ramp in
PlayerSprite03, so the sheet's shading lands on the same pixels. The first
entry of every category is today's colour (the default look).
"""

# id, display name, ramp (hex, dark -> light)
HAIR = [
	("red", "Red", "3b0404 730e1d a30a0a ac3232 d95763 eb8e97"),
	("brown", "Brown", "24120c 4a2617 6b3a1f 8a5230 b07848 d6a374"),
	("chestnut", "Chestnut", "2a0e08 5a2010 803418 a64c24 c8723a e49a5c"),
	("black", "Black", "0c0a14 1b1a2a 2a2a40 3b3d58 575c7c 7f87a8"),
	("blonde", "Blonde", "4a2f0a 8a5a14 b8861e dcae32 f2d35a fff2a0"),
	("orange", "Orange", "4a1a04 8a3408 c45210 e8761c f8a040 ffd080"),
	("blue", "Blue", "0b1240 1a2a78 2a3fa8 3f5fd0 6a8cf0 a8c4ff"),
	("teal", "Teal", "062a2e 0c4e54 13767a 1fa0a0 4ccac4 9cf0e4"),
	("purple", "Purple", "20083a 3e1470 5e22a0 8038c8 a866e8 d4a8ff"),
	("pink", "Pink", "4a0a2e 85195a b02a7c d8479c f07cc0 ffb8e2"),
	("green", "Green", "0a2a14 144a24 1f6b34 2f9147 57bd6a 9ae6a2"),
	("silver", "Silver", "3a3a48 626274 8a8a9c b0b0c0 d4d4e0 f4f4fa"),
	("snow", "Snow", "6a7088 9aa0b8 c0c6da dde2f0 eef1f8 ffffff"),
	("fire", "Fire", "3b0404 8a1408 d03a10 f07a1c f8b83a fff07a"),
]

# 3 tones (dark -> light), then the face shade and the blush / mouth colour.
SKIN = [
	("light", "Light", "ffa88d ffcc9f ffe6c4 a30a0a d95763"),
	("fair", "Fair", "f0a890 fcc8b0 fff0e4 a83a2a e07070"),
	("peach", "Peach", "e08a5e f0ad7a fcd2a4 8a2a14 c9473f"),
	("olive", "Olive", "c08a58 d8a870 ecc890 6e3a14 b0503a"),
	("tan", "Tan", "b86e45 d18d5c e8b07e 6e2614 a83c32"),
	("brown", "Brown", "8a4b2c a8653e c48558 4a1a0c 8a3028"),
	("deep", "Deep", "5c2e1c 78412a 96583a 2e0e08 6e2420"),
	("orc", "Orc Green", "4e8a3a 6eaa4e 98cc6e 2a4a1a 3e6e2a"),
	("frost", "Frost Blue", "5a7cc8 82a2e4 b4ccf8 2a3a7a 4a5aa8"),
	("lavender", "Lavender", "9a72c0 b894dc dcbef4 4e2a6e 7a4aa0"),
]

EYES = [
	("green", "Green", "37946e"),
	("blue", "Blue", "3b6fd8"),
	("brown", "Brown", "7a4a24"),
	("hazel", "Hazel", "8a7a2a"),
	("grey", "Grey", "6e7a88"),
	("violet", "Violet", "8a4ad0"),
	("red", "Red", "c8303a"),
	("gold", "Gold", "e0a020"),
]

CAPE = [
	("green", "Green", "323c39 356c56 37946e"),
	("red", "Red", "3c1e22 7a1f2a b8313a"),
	("blue", "Blue", "232a3c 2a4478 3b6fb8"),
	("sky", "Sky", "2a3a4c 3e6a94 5ea0d8"),
	("purple", "Purple", "2e2238 553173 8350a8"),
	("pink", "Pink", "3c2230 8a3a68 d06aa0"),
	("gold", "Gold", "3c3220 8a6420 c99a2e"),
	("orange", "Orange", "3c2418 8a4418 d0742a"),
	("brown", "Brown", "2e2420 5a3a28 84583a"),
	("black", "Black", "141418 26262e 3c3c48"),
	("white", "White", "5e6470 a8b0bc e4e8ee"),
	("teal", "Teal", "1e3436 22605e 2f9a92"),
]

SHIRT = [
	("white", "White", "88949a 9badb7 c7d1d7 ffffff"),
	("sky", "Sky", "4a6c8c 6a90b4 98bcdc d4ecff"),
	("rose", "Rose", "8c4a5c b4697c dc98a8 ffd4dc"),
	("mint", "Mint", "4a7c64 68a484 98d0b0 d4f4e0"),
	("sun", "Sun", "9c7c34 c4a048 e8cc74 fff4b4"),
	("lilac", "Lilac", "6a548c 8a70b0 b49cd8 e4d4ff"),
	("red", "Red", "6a1c22 962a32 c8444a f07a7a"),
	("navy", "Navy", "1c2440 2a3660 3e5088 6078b4"),
	("green", "Green", "24482c 34683c 4c9454 7cc47c"),
	("orange", "Orange", "8a4418 b8622a e08a44 ffc07c"),
	("black", "Black", "141418 22222a 33333e 4a4a58"),
	("charcoal", "Charcoal", "26262e 383844 4e4e5e 6a6a7c"),
]

PANTS = [
	("grey", "Grey", "383d3d 515454 696a6a"),
	("navy", "Navy", "1e2440 2c365c 3e4c7c"),
	("brown", "Brown", "3a2418 553624 714a32"),
	("olive", "Olive", "2e3420 454e2c 5e6a3a"),
	("plum", "Plum", "2e1c30 462a48 5e3a60"),
	("sand", "Sand", "6e5a3c 8e7650 ae9468"),
	("black", "Black", "141418 22222a 34343e"),
	("denim", "Denim", "2a3a5c 3c5280 5470a4"),
	("red", "Red", "4a1418 6e2026 923038"),
	("white", "White", "7a808a a4aab4 ccd2da"),
]

LEATHER = [
	("brown", "Brown", "663931 8f563b d9a066"),
	("black", "Black", "1c1a22 2e2c38 5a5868"),
	("red", "Red", "5a1414 8a2222 c84a3a"),
	("blue", "Blue", "1c2a4a 2c4474 5a7cb0"),
	("green", "Green", "1e3a24 2e5a36 5a9a5e"),
	("grey", "Grey", "3c3c44 5c5c68 9a9aa8"),
	("white", "White", "8a909a b8bec8 eef2f6"),
	("purple", "Purple", "2e1c44 4a2c6e 7a52a8"),
	("tan", "Tan", "6e4a2a a0703e dcae74"),
	("pink", "Pink", "6e2448 a03a6e e07aa8"),
]

METAL = [
	("gold", "Gold", "df7126 eeb52f fbf236"),
	("silver", "Silver", "6e7a88 a8b4c0 eef4fa"),
	("copper", "Copper", "7a3418 b85a2a e8925a"),
	("emerald", "Emerald", "1e6e3e 34a05a 7ae09a"),
	("ruby", "Ruby", "7a1428 b82a44 f06a80"),
]

# category -> (options, slot base, ramp length)
COLOR_CATEGORIES = {
	"hair": (HAIR, 2, 6),
	"skin": (SKIN, 11, 5),
	"eyes": (EYES, 29, 1),
	"cape": (CAPE, 8, 3),
	"shirt": (SHIRT, 16, 4),
	"pants": (PANTS, 20, 3),
	"boots": (LEATHER, 23, 3),
	"gloves": (LEATHER, 26, 3),
	"metal": (METAL, 31, 3),
}

# Hero-style camp NPCs (tools/art/make_npcs.py): id, name, look, portrait card colour.
NPC_LOOKS = [
	("tailor", "Mira", {"body": "girl", "style": "bob", "hair": "purple", "bottom": "long_skirt", "hat": "clip",
		"cape": "pink", "shirt": "lilac", "pants": "plum", "boots": "purple", "gloves": "white", "metal": "silver",
		"neck": "pearls", "skin": "tan", "eyes": "violet"}, "8a5aa8"),
	("collector", "Pip", {"body": "girl", "style": "pigtails", "hair": "orange", "bottom": "shorts", "hat": "beanie",
		"cape": "brown", "shirt": "sun", "pants": "denim", "boots": "brown", "gloves": "tan", "face": "freckles",
		"back": "backpack", "skin": "fair", "eyes": "brown"}, "c8964a"),
	("scout", "Wren", {"body": "girl", "style": "high_tail", "hair": "brown", "bottom": "shorts", "hat": "headband",
		"cape": "teal", "shirt": "mint", "pants": "olive", "boots": "black", "gloves": "black", "back": "quiver",
		"skin": "brown", "eyes": "hazel"}, "4a8a6a"),
	("bard", "Lyra", {"body": "girl", "style": "waves", "hair": "blonde", "bottom": "skirt", "hat": "flower_crown",
		"cape": "sky", "shirt": "white", "pants": "navy", "boots": "white", "gloves": "white", "metal": "gold",
		"neck": "necklace", "face": "rosy", "skin": "peach", "eyes": "blue"}, "5a8ac8"),
	# --- Story mode cast (docs/story_mode/PLAN.md section 1) ------------------
	("hesk", "Grandma Hesk", {"body": "girl", "style": "buns", "hair": "snow", "bottom": "long_skirt", "cape": "brown",
		"shirt": "white", "pants": "brown", "boots": "brown", "gloves": "tan", "face": "glasses", "neck": "scarf",
		"skin": "tan", "eyes": "grey"}, "8a6a4a"),
	("tobin", "Tobin", {"body": "boy", "style": "short", "hair": "chestnut", "hat": "cowboy", "cape": "orange",
		"shirt": "sun", "pants": "sand", "boots": "brown", "gloves": "tan", "face": "moustache", "back": "backpack",
		"skin": "olive", "eyes": "brown"}, "c87a3a"),
	("fenn", "Old Fenn", {"body": "boy", "style": "bald", "hair": "silver", "hat": "bandana", "cape": "teal",
		"shirt": "navy", "pants": "grey", "boots": "grey", "gloves": "grey", "face": "moustache",
		"skin": "brown", "eyes": "grey"}, "4a7a8a"),
	("pell", "Pell", {"body": "girl", "style": "pigtails", "hair": "red", "bottom": "shorts", "cape": "green",
		"shirt": "rose", "pants": "denim", "boots": "red", "gloves": "pink", "face": "freckles",
		"skin": "peach", "eyes": "green"}, "c86a6a"),
	("marla", "Marla", {"body": "girl", "style": "ponytail", "hair": "brown", "bottom": "long_skirt", "cape": "green",
		"shirt": "white", "pants": "olive", "boots": "brown", "gloves": "white", "neck": "scarf",
		"skin": "deep", "eyes": "brown"}, "5a9a5a"),
	("bram", "Bram", {"body": "boy", "style": "buzz", "hair": "black", "cape": "brown", "shirt": "charcoal",
		"pants": "brown", "boots": "black", "gloves": "brown", "face": "goggles", "skin": "tan", "eyes": "hazel"}, "7a5a3a"),
	("clerk", "Town Clerk", {"body": "boy", "style": "quiff", "hair": "silver", "hat": "tophat", "cape": "black",
		"shirt": "white", "pants": "black", "boots": "black", "gloves": "white", "face": "monocle", "neck": "tie",
		"skin": "light", "eyes": "blue"}, "4a4a6a"),
	("baker", "Baker Joss", {"body": "boy", "style": "curly", "hair": "blonde", "hat": "bandana", "cape": "white",
		"shirt": "white", "pants": "white", "boots": "tan", "gloves": "white", "neck": "bowtie",
		"skin": "fair", "eyes": "blue"}, "c8a87a"),
	("ada", "Farmer Ada", {"body": "girl", "style": "braids", "hair": "blonde", "hat": "cowboy", "bottom": "rolled",
		"cape": "brown", "shirt": "green", "pants": "denim", "boots": "brown", "gloves": "tan", "skin": "tan",
		"eyes": "green"}, "8aaa4a"),
	("dyer", "Dyer Wynn", {"body": "girl", "style": "side_braid", "hair": "blue", "bottom": "skirt", "cape": "purple",
		"shirt": "lilac", "pants": "plum", "boots": "purple", "gloves": "blue", "neck": "pearls",
		"skin": "olive", "eyes": "violet"}, "6a5aa8"),
	("guard", "Gate Guard", {"body": "boy", "style": "short", "hair": "brown", "hat": "knight", "cape": "blue",
		"shirt": "charcoal", "pants": "grey", "boots": "grey", "gloves": "grey", "metal": "silver", "back": "shield",
		"skin": "light", "eyes": "brown"}, "4a6aa8"),
	("oda", "Oda Reedhand", {"body": "girl", "style": "afro", "hair": "black", "hat": "headscarf", "bottom": "cargo",
		"cape": "green", "shirt": "sun", "pants": "olive", "boots": "brown", "gloves": "brown",
		"skin": "deep", "eyes": "brown"}, "6a8a3a"),
	("corrin", "Corrin Ashvale", {"body": "boy", "style": "quiff", "hair": "silver", "cape": "purple", "shirt": "navy",
		"pants": "plum", "boots": "black", "gloves": "purple", "metal": "gold", "neck": "medal",
		"skin": "fair", "eyes": "violet"}, "6a4a8a"),
	("hermit", "Forest Hermit", {"body": "boy", "style": "bald", "hair": "snow", "cape": "brown", "shirt": "green",
		"pants": "brown", "boots": "brown", "gloves": "green", "face": "moustache", "skin": "light", "eyes": "green"}, "5a7a4a"),
	("caravan", "Caravan Leader Sol", {"body": "girl", "style": "long", "hair": "fire", "hat": "cowboy",
		"bottom": "pants", "cape": "red", "shirt": "sun", "pants": "sand", "boots": "brown", "gloves": "tan",
		"neck": "scarf", "skin": "brown", "eyes": "gold"}, "b85a3a"),
	("builder", "Builder Tam", {"body": "boy", "style": "buzz", "hair": "orange", "hat": "backcap", "cape": "orange",
		"shirt": "orange", "pants": "denim", "boots": "brown", "gloves": "brown", "face": "plaster",
		"skin": "peach", "eyes": "blue"}, "c8783a"),
	("judge", "Judge Orla", {"body": "girl", "style": "bob", "hair": "silver", "bottom": "long_skirt", "cape": "black",
		"shirt": "white", "pants": "black", "boots": "black", "gloves": "white", "face": "glasses", "neck": "pearls",
		"skin": "deep", "eyes": "grey"}, "3a3a4a"),
	("witness", "Miller Kip", {"body": "boy", "style": "mop", "hair": "brown", "cape": "sky", "shirt": "sky",
		"pants": "brown", "boots": "brown", "gloves": "tan", "face": "freckles", "skin": "fair", "eyes": "blue"}, "5a8ab8"),
	("elder", "Elder Brenna", {"body": "girl", "style": "bob", "hair": "snow", "bottom": "long_skirt", "cape": "white",
		"shirt": "lilac", "pants": "white", "boots": "white", "gloves": "white", "neck": "necklace",
		"skin": "brown", "eyes": "brown"}, "a89ac8"),
	("envoy", "Envoy Rask", {"body": "boy", "style": "ponytail", "hair": "black", "cape": "gold", "shirt": "white",
		"pants": "navy", "boots": "black", "gloves": "white", "metal": "gold", "neck": "medal",
		"skin": "olive", "eyes": "brown"}, "c8a83a"),
	("sable", "Sable", {"body": "girl", "style": "hime", "hair": "black", "bottom": "long_skirt", "cape": "black",
		"shirt": "charcoal", "pants": "black", "boots": "black", "gloves": "black", "metal": "ruby", "neck": "choker",
		"skin": "light", "eyes": "red"}, "4a2a3a"),
]

# "Who is your hero?" -> Girl wears this (LookScreen.GIRL_STARTER matches it).
GIRL_STARTER = {"body": "girl", "style": "long", "bottom": "skirt"}

# Ready-made outfits: only the parts listed change.
OUTFITS = [
	("knight", "Knight", {"hat": "knight", "cape": "blue", "shirt": "white", "pants": "grey", "boots": "grey",
		"gloves": "grey", "metal": "silver", "neck": "none", "face": "none", "back": "none"}),
	("wizard", "Wizard", {"hat": "wizard", "cape": "purple", "shirt": "lilac", "pants": "plum", "boots": "purple",
		"gloves": "purple", "metal": "gold", "face": "round", "neck": "none", "back": "none"}),
	("pirate", "Pirate", {"hat": "pirate", "face": "eyepatch", "cape": "red", "shirt": "white", "pants": "black",
		"boots": "black", "gloves": "brown", "metal": "gold", "neck": "none", "back": "none"}),
	("ninja", "Ninja", {"hat": "headband", "face": "ninja", "cape": "black", "shirt": "black", "pants": "black",
		"boots": "black", "gloves": "black", "metal": "silver", "neck": "none", "back": "none"}),
	("royal", "Royal", {"hat": "crown", "cape": "red", "shirt": "sun", "pants": "white", "boots": "white",
		"gloves": "white", "metal": "gold", "neck": "necklace", "face": "none", "back": "none"}),
	("explorer", "Explorer", {"hat": "cowboy", "cape": "brown", "shirt": "sun", "pants": "sand", "boots": "brown",
		"gloves": "tan", "neck": "scarf", "back": "backpack", "face": "none"}),
	("kitty", "Kitty", {"hat": "cat", "neck": "bell", "cape": "pink", "shirt": "rose", "pants": "plum",
		"boots": "pink", "gloves": "pink", "face": "freckles", "back": "none"}),
	("fairy", "Fairy", {"hat": "flower", "back": "fairy", "cape": "sky", "shirt": "mint", "pants": "white",
		"boots": "green", "gloves": "white", "face": "none", "neck": "none"}),
	("angel", "Angel", {"hat": "none", "back": "angel", "cape": "white", "shirt": "white", "pants": "white",
		"boots": "white", "gloves": "white", "metal": "gold", "neck": "none", "face": "none"}),
	("vampire", "Vampire", {"hat": "none", "back": "bat", "cape": "black", "shirt": "red", "pants": "black",
		"boots": "black", "gloves": "black", "hair": "black", "neck": "medal", "face": "none"}),
	("viking", "Viking", {"hat": "viking", "cape": "brown", "shirt": "charcoal", "pants": "brown", "boots": "brown",
		"gloves": "brown", "metal": "silver", "back": "shell", "neck": "none", "face": "none"}),
	# Girl outfits (any hero can wear them; Body can be changed back afterwards).
	("princess", "Princess", {"body": "girl", "style": "waves", "bottom": "long_skirt", "hat": "tiara", "cape": "pink",
		"shirt": "rose", "pants": "plum", "boots": "pink", "gloves": "white", "metal": "gold", "neck": "pearls",
		"face": "rosy", "back": "none", "hair": "blonde"}),
	("sorceress", "Sorceress", {"body": "girl", "style": "hime", "bottom": "long_skirt", "hat": "witch", "cape": "purple",
		"shirt": "lilac", "pants": "plum", "boots": "black", "gloves": "purple", "metal": "emerald", "neck": "choker",
		"face": "star", "back": "none"}),
	("ranger", "Ranger", {"body": "girl", "style": "side_braid", "bottom": "shorts", "hat": "none", "cape": "green",
		"shirt": "mint", "pants": "olive", "boots": "brown", "gloves": "tan", "metal": "copper", "neck": "scarf",
		"face": "freckles", "back": "quiver"}),
	("idol", "Idol", {"body": "girl", "style": "twin_long", "bottom": "tutu", "hat": "bow", "cape": "pink",
		"shirt": "white", "pants": "plum", "boots": "white", "gloves": "white", "metal": "ruby",
		"neck": "choker", "face": "hearts", "back": "bigbow"}),
	("valkyrie", "Valkyrie", {"body": "girl", "style": "braids", "bottom": "skirt", "hat": "viking", "cape": "sky",
		"shirt": "white", "pants": "navy", "boots": "grey", "gloves": "grey", "metal": "silver", "neck": "medal",
		"face": "none", "back": "angel"}),
	("pirate_queen", "Pirate Queen", {"body": "girl", "style": "waves", "bottom": "skirt", "hat": "pirate",
		"face": "eyepatch", "cape": "red", "shirt": "white", "pants": "black", "boots": "black", "gloves": "brown",
		"metal": "gold", "neck": "necklace", "back": "none"}),
	# Boy outfits (set body boy, as the girl outfits set body girl).
	("prince", "Prince", {"body": "boy", "style": "quiff", "bottom": "pants", "hat": "crown", "cape": "sky",
		"shirt": "white", "pants": "navy", "boots": "white", "gloves": "white", "metal": "gold", "neck": "bowtie",
		"face": "none", "back": "none", "hair": "blonde"}),
	("gentleman", "Gentleman", {"body": "boy", "style": "short", "bottom": "pants", "hat": "tophat", "face": "moustache",
		"neck": "tie", "cape": "black", "shirt": "white", "pants": "black", "boots": "black", "gloves": "white",
		"metal": "silver", "back": "none", "hair": "brown"}),
	("sporty", "Sporty", {"body": "boy", "style": "short", "bottom": "cargo", "hat": "backcap", "face": "plaster",
		"cape": "orange", "shirt": "white", "pants": "sand", "boots": "white", "gloves": "white", "metal": "silver",
		"neck": "none", "back": "backpack"}),
	("barbarian", "Barbarian", {"body": "boy", "style": "buzz", "bottom": "rolled", "hat": "viking", "face": "warpaint",
		"cape": "brown", "shirt": "charcoal", "pants": "brown", "boots": "brown", "gloves": "brown", "metal": "copper",
		"neck": "none", "back": "shield"}),
	("captain", "Captain", {"body": "boy", "style": "mop", "bottom": "rolled", "hat": "newsboy", "face": "none",
		"cape": "blue", "shirt": "white", "pants": "navy", "boots": "black", "gloves": "brown",
		"metal": "gold", "neck": "scarf", "back": "dragon"}),
]

# Girl / boy clothing. Anything not listed is neutral (both see it). The
# editor shows the hero's own items plus neutral ones ("Show all" lists all).
GENDER = {
	"style": {
		**{k: "girl" for k in ("long", "ponytail", "buns", "pigtails", "braids", "waves", "hime", "side_braid",
			"high_tail", "twin_long", "side_bun")},
		**{k: "boy" for k in ("mop", "short", "spiky", "mohawk", "bald", "quiff", "buzz")},
	},
	"bottom": {"skirt": "girl", "long_skirt": "girl", "tutu": "girl", "cargo": "boy", "rolled": "boy"},
	"hat": {
		**{k: "girl" for k in ("tiara", "bow", "ribbon", "clip", "flower_crown", "headscarf", "flower", "witch")},
		**{k: "boy" for k in ("tophat", "backcap", "newsboy")},
	},
	"face": {"rosy": "girl", "hearts": "girl", "star": "girl", "moustache": "boy", "warpaint": "boy", "plaster": "boy"},
	"neck": {"pearls": "girl", "choker": "girl", "bowtie": "boy", "tie": "boy"},
	"back": {"bigbow": "girl", "butterfly": "girl", "fairy": "girl", "shield": "boy", "dragon": "boy"},
	"body": {"girl": "girl", "boy": "boy"},
}

# Switching Girl / Boy: a body-specific item becomes this (missing = the
# category's first item that suits the new body). Neutral items never change.
BODY_SWAP = {
	"style": {"long": "mop", "ponytail": "short", "buns": "spiky", "pigtails": "mop", "braids": "mop", "waves": "mop",
		"hime": "short", "side_braid": "short", "high_tail": "spiky", "twin_long": "mop", "side_bun": "short",
		"mop": "long", "short": "ponytail", "spiky": "high_tail", "mohawk": "side_braid", "bald": "pixie",
		"quiff": "hime", "buzz": "pixie"},
	"bottom": {"skirt": "pants", "long_skirt": "pants", "tutu": "shorts", "cargo": "shorts", "rolled": "pants"},
	"hat": {"tiara": "crown", "headscarf": "bandana", "witch": "wizard", "backcap": "cap", "newsboy": "beanie"},
	"neck": {"pearls": "necklace", "choker": "necklace", "bowtie": "choker", "tie": "scarf"},
	"back": {"fairy": "angel", "dragon": "bat"},
}
