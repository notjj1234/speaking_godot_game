"""Draw the gold coin (the currency pickup) as a 16 px pixel-art disc in a 32x32 cell,
the same scale and placement as the icons in items/Sprites/items.png.

Coins replaced the green gem because players read the gem as a slime ball (the
gem art lives on as the Slime Ball item). So the coin is a flat disc: a dark
outline, a lit rim (light top-left, shadowed bottom-right), an embossed inner
ring and a sparkle, in the yellow golds of the hero palette. The slime is an
orange round blob with none of those edges.

    /usr/local/bin/python3 tools/art/make_coin.py                 # writes items/Sprites/coin.png
    /usr/local/bin/python3 tools/art/make_coin.py --preview out.png  # coin beside slime ball, slime, hero (4x)
"""
import argparse
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "items/Sprites/coin.png"
CELL = 32

PALETTE = {
	".": None,
	"O": "150918",  # outline (the hero sheet's)
	"b": "a86a18",  # gold shadow
	"g": "eeb52f",  # gold
	"y": "fbf236",  # gold light
	"W": "ffffff",  # glint
}

def coin_pixels() -> list[list[str]]:
	"""The disc is built from its rows (a 16 px circle) rather than typed by
	hand, so the rim and the inner ring stay symmetric."""
	spans = {0: (5, 10), 1: (3, 12), 2: (2, 13), 3: (1, 14), 4: (1, 14), 5: (0, 15), 6: (0, 15), 7: (0, 15),
		8: (0, 15), 9: (0, 15), 10: (0, 15), 11: (1, 14), 12: (1, 14), 13: (2, 13), 14: (3, 12), 15: (5, 10)}
	inside = [[False] * 16 for _ in range(16)]
	for y, (x0, x1) in spans.items():
		for x in range(x0, x1 + 1):
			inside[y][x] = True

	def is_in(x: int, y: int) -> bool:
		return 0 <= x < 16 and 0 <= y < 16 and inside[y][x]

	grid = [["."] * 16 for _ in range(16)]
	for y in range(16):
		for x in range(16):
			if not inside[y][x]:
				continue
			edge = any(not is_in(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
			if edge:
				grid[y][x] = "O"
	# Rim: the ring just inside the outline, lit from the top-left.
	for y in range(16):
		for x in range(16):
			if not inside[y][x] or grid[y][x] == "O":
				continue
			near = any(grid[y + dy][x + dx] == "O" for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
			if near:
				grid[y][x] = "y" if (x + y) <= 15 else "b"
			else:
				grid[y][x] = "g"
	# Embossed inner ring: shadow on its top-left edge, light on its bottom-right.
	cx = cy = 7.5
	for y in range(16):
		for x in range(16):
			if grid[y][x] != "g":
				continue
			d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
			if 4.0 <= d < 5.0:
				grid[y][x] = "b" if (x + y) < 15 else "y"
	# A four-point sparkle in the middle.
	for x, y in ((7, 6), (8, 6), (6, 7), (7, 7), (8, 7), (9, 7), (6, 8), (7, 8), (8, 8), (9, 8), (7, 9), (8, 9)):
		grid[y][x] = "y"
	grid[7][7] = "W"
	# Glint on the upper-left rim.
	grid[2][4] = "W"
	grid[3][3] = "W"
	grid[4][2] = "W"
	return grid


def render() -> Image.Image:
	img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
	off = (CELL - 16) // 2
	for y, row in enumerate(coin_pixels()):
		for x, ch in enumerate(row):
			hexc = PALETTE[ch]
			if hexc:
				img.putpixel((off + x, off + y), tuple(int(hexc[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
	return img


def preview(path: Path, coin: Image.Image) -> None:
	"""Coin, Slime Ball (the old gem), a slime and the hero, at 4x on grass."""
	items = Image.open(ROOT / "items/Sprites/items.png").convert("RGBA")
	slime_ball = items.crop((0, 0, 32, 32))
	slime = Image.open(ROOT / "enemies/slime/Slime.png").convert("RGBA").crop((0, 0, 64, 64))
	hero = Image.open(ROOT / "player/Sprites/PlayerSprite03.png").convert("RGBA").crop((0, 0, 64, 64))
	tiles = [coin, slime_ball, slime, hero]
	scale = 4
	pad = 8
	w = sum(t.width * scale + pad for t in tiles) + pad
	h = 64 * scale + 2 * pad
	sheet = Image.new("RGBA", (w, h), (99, 155, 72, 255))
	x = pad
	for t in tiles:
		big = t.resize((t.width * scale, t.height * scale), Image.NEAREST)
		sheet.alpha_composite(big, (x, pad + (64 * scale - big.height) // 2))
		x += big.width + pad
	sheet.save(path)
	print("✅", path)


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--preview", type=Path, help="also write a 4x comparison sheet here")
	args = parser.parse_args()
	coin = render()
	coin.save(OUT)
	print("✅", OUT)
	if args.preview:
		preview(args.preview, coin)


if __name__ == "__main__":
	main()
