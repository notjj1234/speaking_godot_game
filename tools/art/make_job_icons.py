"""Draw the camp job icons: the small 16x16 pictures in the badge over each camp
NPC's head (JobBadge), so a new player sees at a glance who does what.

    hammer  Smith (weapons)        heart   Trainer (get stronger)
    apple   Cook (food and heals)  shirt   Mira and the mirror (new look)
    satchel Pip (bigger bag)       chat    Wren and Lyra (tips)
    sword   the campfire (fight on)

Colours are the hero sheet's (outline 150918), like make_weapons.py. The apple
is cropped from items/Sprites/items.png so it matches the pickup.

    /usr/local/bin/python3 tools/art/make_job_icons.py                   # writes npc/sprites/job_icons/<id>.png
    /usr/local/bin/python3 tools/art/make_job_icons.py --preview out.png # every badge over its NPC, 4x
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "npc/sprites/job_icons"
SIZE = 16

PALETTE = {
	".": None,
	"O": "150918",  # outline
	"d": "663931",  # wood dark
	"w": "8f563b",  # wood
	"h": "d9a066",  # wood light
	"k": "515454",  # steel dark
	"s": "9badb7",  # steel
	"l": "c7d1d7",  # steel light
	"W": "ffffff",  # shine / bubble
	"g": "eeb52f",  # gold
	"y": "fbf236",  # gold light
	"r": "ac3232",  # red
	"R": "6e2632",  # red dark
	"P": "d95763",  # red light
	"p": "9b6ad6",  # shirt
	"q": "5f3b8f",  # shirt shade
}

ICONS = {
	"hammer": """
................
..OOOOOOOOO.....
.OllllllllsOO...
.OlssssssssskO..
.OsssssssssskO..
.OkkkkkkkkkOO...
..OOOOwdOOO.....
.....OwdO.......
.....OwdO.......
.....OhdO.......
.....OwdO.......
.....OwdO.......
.....OwdO.......
.....OddO.......
......OO........
................
""",
	"heart": """
................
................
...OOO....OOO...
..OPrrO..OrrrO..
.OPWrrrOOrrrrrO.
.OPWrrrrrrrrrrO.
.OrrrrrrrrrrrRO.
.OrrrrrrrrrrrRO.
..OrrrrrrrrrRO..
...OrrrrrrrRO...
....OrrrrrRO....
.....OrrrRO.....
......OrRO......
.......OO.......
................
................
""",
	"shirt": """
................
...OOO....OOO...
...OppOOOOppqO..
..OpppppppppqO..
.OppppppppppqqO.
OpppOpppppqOqqqO
OOOOOpppppqOOOOO
....OpppppqO....
....OpppppqO....
....OpppppqO....
....OpppppqO....
....OpppppqO....
....OqqqqqqO....
.....OOOOOO.....
................
................
""",
	"satchel": """
................
.....OOOOOO.....
....OdO..OdO....
....OdO..OdO....
..OOOOOOOOOOOO..
.OhhhhhhhhhhhwO.
.OhwwwwwwwwwwdO.
.OwwwwwOgOwwwdO.
.OwwwwwOOOwwwdO.
.OwwwwwwwwwwwdO.
.OwwwwwwwwwwwdO.
.OddddddddddddO.
..OOOOOOOOOOOO..
................
................
................
""",
	"chat": """
................
..OOOOOOOOOOOO..
.OWWWWWWWWWWWWO.
.OWWWWOOOWWWWWO.
.OWWWOWWWOWWWWO.
.OWWWWWWWOWWWWO.
.OWWWWWWOWWWWWO.
.OWWWWWOWWWWWWO.
.OWWWWWWWWWWWWO.
.OWWWWWOWWWWWWO.
..OOOWWOOOOOOO..
....OWO.........
....OO..........
................
................
................
""",
	"sword": """
.......OO.......
......OlsO......
......OlsO......
......OlsO......
......OlsO......
......OlsO......
......OlsO......
......OlsO......
......OlsO......
...OOOOlsOOOO...
...OyyyyyyggO...
...OOOOwdOOOO...
......OwdO......
......OhdO......
......OggO......
.......OO.......
""",
}

# Who wears which badge (the preview, and a reminder of the camp mapping).
WHO = [
	("hammer", "npc/sprites/npc_sprite.png", 40), ("heart", "npc/sprites/npc_sprite_02.png", 40),
	("apple", "npc/sprites/npc_sprite_03.png", 40), ("satchel", "npc/sprites/hero_style/collector.png", 64),
	("shirt", "npc/sprites/hero_style/tailor.png", 64), ("chat", "npc/sprites/hero_style/scout.png", 64),
	("chat", "npc/sprites/hero_style/bard.png", 64),
]


def render(art: str) -> Image.Image:
	rows = art.strip("\n").split("\n")
	assert len(rows) == SIZE, f"{len(rows)} rows"
	img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	for y, row in enumerate(rows):
		assert len(row) == SIZE, f"row {y} is {len(row)} wide: {row!r}"
		for x, ch in enumerate(row):
			hexc = PALETTE[ch]
			if hexc:
				img.putpixel((x, y), tuple(int(hexc[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
	return img


def apple() -> Image.Image:
	"""The pickup apple (items.png cell 6), trimmed and centred in 16x16."""
	cell = Image.open(ROOT / "items/Sprites/items.png").convert("RGBA").crop((192, 0, 224, 32))
	art = cell.crop(cell.getbbox())
	assert art.width <= SIZE and art.height <= SIZE, art.size
	img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	img.alpha_composite(art, ((SIZE - art.width) // 2, (SIZE - art.height) // 2))
	return img


def icons() -> dict:
	out = {name: render(art) for name, art in ICONS.items()}
	out["apple"] = apple()
	return out


def preview(path: Path, made: dict) -> None:
	"""Each NPC's idle frame with its badge (parchment disc + icon) above, 4x."""
	scale, pad = 4, 6
	tiles = []
	for icon, sheet, frame in WHO:
		body = Image.open(ROOT / sheet).convert("RGBA").crop((0, 0, frame, 64))
		tile = Image.new("RGBA", (64, 96), (99, 155, 72, 255))
		tile.alpha_composite(body, ((64 - frame) // 2, 32))
		disc = ImageDraw.Draw(tile)
		disc.ellipse((20, 4, 44, 28), fill=(21, 9, 24, 255))
		disc.ellipse((21, 5, 43, 27), fill=(250, 245, 230, 255))
		tile.alpha_composite(made[icon], (24, 8))
		tiles.append(tile.resize((64 * scale, 96 * scale), Image.NEAREST))
	sheet = Image.new("RGBA", (sum(t.width + pad for t in tiles) + pad, 96 * scale + 2 * pad), (40, 60, 40, 255))
	x = pad
	for t in tiles:
		sheet.alpha_composite(t, (x, pad))
		x += t.width + pad
	sheet.save(path)
	print("✅", path)


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--preview", type=Path, help="also write a 4x sheet of every badge over its NPC")
	args = parser.parse_args()
	OUT.mkdir(parents=True, exist_ok=True)
	made = icons()
	for name, img in made.items():
		img.save(OUT / f"{name}.png")
		print("✅", OUT / f"{name}.png")
	if args.preview:
		preview(args.preview, made)


if __name__ == "__main__":
	main()
