"""Draw story mode's picture-word icons (docs/story_mode/PLAN.md §2): one 24x24
picture per word, so a player who knows no English sees what a phrase means.
Every speech panel, word tile and command chip shows one.

Each icon is a few drawing operations (shapes in the hero sheet's palette);
an outline (150918) is added round every shape automatically, like the job
icons and weapons. Outputs are GENERATED: edit this script, never the PNGs.

    py tools/art/make_word_icons.py                    # writes story/icons/words/<id>.png
    py tools/art/make_word_icons.py --preview out.png  # labelled contact sheet, 4x
    py tools/art/make_word_icons.py --check            # exit 1 if an output is stale

An icon id is referenced from sentence_data/story_words.json ("icon"); the
loader falls back to "speech" for a missing one.
"""
import argparse
import io
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "story/icons/words"
SIZE = 24
OUTLINE = (0x15, 0x09, 0x18, 255)

C = {
	"wood_d": "663931", "wood": "8f563b", "wood_l": "d9a066",
	"steel_d": "515454", "steel": "9badb7", "steel_l": "c7d1d7",
	"white": "ffffff", "gold": "eeb52f", "gold_l": "fbf236",
	"red": "ac3232", "red_d": "6e2632", "red_l": "d95763",
	"blue": "5b6ee1", "blue_d": "3f3f74", "blue_l": "639bff", "sky": "cbdbfc",
	"green": "6abe30", "green_d": "37946e", "green_l": "99e550",
	"skin": "eec39a", "skin_d": "d9a066", "purple": "9b6ad6", "purple_d": "5f3b8f",
	"grey": "847e87", "grey_d": "595652", "black": "222034", "orange": "df7126",
	"brown": "8a6f30", "pink": "f4b4c4", "cream": "f6e7c1", "mud": "76523a",
}


def rgb(name):
	h = C.get(name, name)
	return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


class Pen:
	def __init__(self):
		self.img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
		self.d = ImageDraw.Draw(self.img)

	def rect(self, x0, y0, x1, y1, c):
		self.d.rectangle([x0, y0, x1, y1], fill=rgb(c))
		return self

	def oval(self, x0, y0, x1, y1, c):
		self.d.ellipse([x0, y0, x1, y1], fill=rgb(c))
		return self

	def poly(self, pts, c):
		self.d.polygon(pts, fill=rgb(c))
		return self

	def line(self, pts, c, w=1):
		self.d.line(pts, fill=rgb(c), width=w)
		return self

	def px(self, pts, c):
		for p in pts:
			self.d.point(p, fill=rgb(c))
		return self

	def text(self, glyphs, x, y, c, scale=1, gap=None):
		"""3x5 pixel digits / letters (see FONT); `gap` px between glyphs."""
		cx = x
		for g in glyphs:
			rows = FONT[g]
			for j, row in enumerate(rows):
				for i, ch in enumerate(row):
					if ch == "#":
						self.d.rectangle([cx + i * scale, y + j * scale,
							cx + i * scale + scale - 1, y + j * scale + scale - 1], fill=rgb(c))
			cx += len(rows[0]) * scale + (scale if gap is None else gap)
		return self

	def done(self):
		"""Adds the outline round every filled pixel (4-neighbour)."""
		src = self.img.load()
		out = self.img.copy()
		o = out.load()
		for y in range(SIZE):
			for x in range(SIZE):
				if src[x, y][3] != 0:
					continue
				for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					nx, ny = x + dx, y + dy
					if 0 <= nx < SIZE and 0 <= ny < SIZE and src[nx, ny][3] != 0 and src[nx, ny] != OUTLINE:
						o[x, y] = OUTLINE
						break
		return out


FONT = {
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["###", "..#", "###", "#..", "###"], "3": ["###", "..#", ".##", "..#", "###"],
	"4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"],
	"6": ["###", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "###"],
	"?": ["###", "..#", ".##", "...", ".#."], "!": [".#.", ".#.", ".#.", "...", ".#."],
	"+": ["...", ".#.", "###", ".#.", "..."], "N": ["#.#", "###", "###", "###", "#.#"],
	"S": ["###", "#..", "###", "..#", "###"], "E": ["###", "#..", "###", "#..", "###"],
	"W": ["#.#", "#.#", "###", "###", "#.#"], "Z": ["###", "..#", ".#.", "#..", "###"],
}


# --- reusable parts ----------------------------------------------------------

def person(p, x, y, shirt="blue", hair="wood_d"):
	"""A small person, head at (x, y) top-left of a 6-wide head."""
	p.oval(x, y, x + 5, y + 5, "skin").rect(x, y, x + 5, y + 1, hair)
	p.rect(x - 1, y + 6, x + 6, y + 12, shirt)
	p.rect(x, y + 13, x + 1, y + 16, "wood_d").rect(x + 4, y + 13, x + 5, y + 16, "wood_d")
	return p


def bubble(p, x0, y0, x1, y1, c="white"):
	p.oval(x0, y0, x1, y1, c).poly([(x0 + 3, y1 - 2), (x0 + 1, y1 + 3), (x0 + 7, y1 - 1)], c)
	return p


def coin(p, x, y, r=4):
	p.oval(x - r, y - r, x + r, y + r, "gold").oval(x - r + 2, y - r + 2, x + r - 2, y + r - 2, "gold_l")
	return p


def house(p, roof="red", wall="wood_l"):
	p.poly([(2, 11), (12, 3), (22, 11)], roof)
	p.rect(5, 11, 19, 21, wall).rect(10, 15, 14, 21, "wood_d").rect(15, 13, 17, 15, "sky")
	return p


def number(n):
	def draw(p):
		s = str(n)
		if len(s) > 2:
			p.rect(0, 4, 23, 19, "cream").rect(0, 4, 23, 5, "wood_l")
			p.text(s, 2, 7, "wood_d", 2, 1)
			return
		p.rect(3, 4, 20, 19, "cream").rect(3, 4, 20, 5, "wood_l")
		w = len(s) * 4 * 2 - 2
		p.text(s, 12 - w // 2, 7, "wood_d", 2)
	return draw


def swatch(c, shade=None):
	def draw(p):
		p.oval(3, 3, 20, 20, c)
		if shade:
			p.oval(10, 10, 19, 19, shade)
		p.oval(6, 6, 9, 9, "white")
	return draw


# --- icons ---------------------------------------------------------------------

def _speech(p): bubble(p, 2, 3, 21, 16).rect(6, 9, 7, 10, "black").rect(11, 9, 12, 10, "black").rect(16, 9, 17, 10, "black")
def _wave(p): p.oval(6, 9, 17, 21, "skin").rect(6, 3, 7, 12, "skin").rect(9, 1, 10, 11, "skin").rect(12, 2, 13, 11, "skin").rect(15, 4, 16, 12, "skin").rect(17, 11, 20, 13, "skin").px([(8, 9), (8, 10), (11, 9), (11, 10), (14, 9), (14, 10)], "skin_d").line([(1, 7), (3, 5)], "gold_l").line([(19, 4), (21, 2)], "gold_l").line([(0, 12), (3, 12)], "gold_l")
def _yes(p): p.oval(2, 2, 21, 21, "green").line([(6, 12), (10, 16), (17, 7)], "white", 3)
def _no(p): p.oval(2, 2, 21, 21, "red").line([(7, 7), (16, 16)], "white", 3).line([(16, 7), (7, 16)], "white", 3)
def _thanks(p): p.poly([(12, 21), (2, 10), (2, 6), (6, 2), (12, 7), (18, 2), (22, 6), (22, 10)], "red_l").px([(6, 5), (7, 5), (5, 6)], "white")
def _bye(p): _wave(p); p.line([(18, 18), (22, 22)], "gold_l")
def _help(p): person(p, 4, 3, "purple"); bubble(p, 13, 1, 22, 9); p.text("!", 16, 3, "red")
def _please(p): p.oval(4, 9, 19, 21, "skin").rect(6, 3, 10, 14, "skin").rect(13, 3, 17, 14, "skin").line([(12, 4), (12, 16)], "skin_d")
def _water(p): p.poly([(12, 1), (4, 13), (20, 13)], "blue_l").oval(4, 7, 20, 22, "blue_l").oval(7, 12, 11, 17, "sky")
def _bread(p): p.oval(2, 7, 21, 20, "wood_l").oval(4, 8, 19, 15, "gold").line([(7, 9), (9, 13)], "wood").line([(11, 9), (13, 13)], "wood").line([(15, 9), (17, 13)], "wood")
def _home(p): house(p)
def _well(p): p.rect(5, 12, 18, 21, "grey").rect(5, 12, 18, 13, "steel").rect(4, 3, 5, 12, "wood").rect(18, 3, 19, 12, "wood").poly([(2, 4), (12, 0), (21, 4)], "red").line([(12, 4), (12, 10)], "wood_d").rect(10, 9, 14, 12, "wood_l")
def _goat(p): p.oval(4, 8, 18, 17, "white").oval(14, 4, 21, 11, "white").rect(5, 16, 6, 21, "grey").rect(15, 16, 16, 21, "grey").line([(16, 4), (14, 0)], "grey_d").line([(19, 4), (20, 0)], "grey_d").px([(18, 7)], "black").rect(19, 11, 20, 13, "cream")
def _seed(p): p.rect(4, 15, 19, 21, "mud").oval(8, 9, 15, 17, "wood_l").line([(12, 9), (12, 3)], "green").oval(12, 2, 18, 6, "green_l").oval(6, 3, 12, 7, "green")
def _coin(p): coin(p, 12, 12, 9); p.text("+", 10, 9, "wood", 1)
def _basket(p): p.poly([(3, 10), (21, 10), (18, 21), (6, 21)], "wood_l").line([(4, 14), (20, 14)], "wood").line([(5, 18), (19, 18)], "wood").line([(6, 10), (9, 3), (15, 3), (18, 10)], "wood", 2)
def _tree(p): p.rect(10, 13, 13, 22, "wood").oval(3, 2, 20, 16, "green").oval(6, 4, 12, 9, "green_l")
def _sun(p): p.oval(6, 6, 17, 17, "gold_l").line([(12, 0), (12, 3)], "gold").line([(12, 20), (12, 23)], "gold").line([(0, 12), (3, 12)], "gold").line([(20, 12), (23, 12)], "gold").line([(3, 3), (5, 5)], "gold").line([(18, 18), (20, 20)], "gold").line([(20, 3), (18, 5)], "gold").line([(3, 20), (5, 18)], "gold")
def _rain(p): p.oval(2, 2, 14, 11, "steel_l").oval(8, 1, 21, 12, "steel_l").line([(5, 14), (4, 17)], "blue_l").line([(11, 14), (10, 17)], "blue_l").line([(17, 14), (16, 17)], "blue_l").line([(8, 18), (7, 21)], "blue_l").line([(14, 18), (13, 21)], "blue_l")
def _fire(p): p.poly([(12, 1), (20, 13), (18, 20), (6, 20), (4, 13), (8, 8)], "orange").poly([(12, 8), (16, 15), (14, 20), (10, 20), (8, 15)], "gold_l").rect(4, 20, 19, 22, "wood")
def _friend(p): person(p, 3, 4, "blue"); person(p, 14, 4, "green", "wood_l"); p.rect(9, 11, 14, 12, "skin")
def _road(p): p.poly([(9, 1), (14, 1), (22, 22), (1, 22)], "wood_l").line([(11, 4), (11, 6)], "white").line([(11, 10), (11, 13)], "white").line([(11, 17), (11, 21)], "white")
def _apple(p): p.oval(3, 6, 20, 22, "red").oval(6, 9, 9, 12, "red_l").line([(12, 6), (13, 1)], "wood_d").oval(13, 1, 19, 5, "green")
def _fish(p): p.oval(2, 7, 17, 16, "steel").poly([(16, 11), (22, 5), (22, 18)], "steel_d").px([(6, 10)], "black").line([(9, 9), (9, 14)], "steel_l")
def _milk(p): p.rect(6, 6, 17, 21, "white").poly([(6, 6), (9, 2), (14, 2), (17, 6)], "steel_l").rect(6, 11, 17, 15, "blue_l")
def _egg(p): p.oval(6, 2, 18, 21, "cream").oval(8, 5, 11, 9, "white")
def _cart(p): p.rect(2, 7, 18, 15, "wood").rect(2, 7, 18, 8, "wood_l").line([(18, 10), (23, 6)], "wood_d", 2).oval(3, 13, 10, 20, "grey_d").oval(11, 13, 18, 20, "grey_d").oval(5, 15, 8, 18, "steel").oval(13, 15, 16, 18, "steel")
def _map(p): p.poly([(2, 4), (8, 2), (15, 4), (21, 2), (21, 20), (15, 22), (8, 20), (2, 22)], "cream").line([(5, 16), (9, 11), (13, 13), (18, 7)], "red").text("N", 15, 14, "wood_d")
def _attack(p): p.line([(4, 19), (18, 5)], "steel_l", 3).line([(17, 4), (20, 3), (19, 6)], "steel_l").line([(3, 15), (8, 20)], "wood_d", 2).rect(2, 19, 4, 21, "wood")
def _defend(p): p.poly([(4, 3), (20, 3), (20, 11), (12, 21), (4, 11)], "steel").poly([(7, 6), (17, 6), (17, 11), (12, 17), (7, 11)], "blue_l").line([(12, 6), (12, 16)], "gold")
def _heal(p): p.oval(3, 3, 20, 20, "green_l").rect(10, 6, 13, 17, "white").rect(6, 10, 17, 13, "white")
def _run(p): person(p, 8, 2, "orange"); p.line([(1, 9), (5, 9)], "steel_l").line([(0, 13), (4, 13)], "steel_l").line([(2, 17), (6, 17)], "steel_l")
def _item(p): p.oval(4, 7, 19, 22, "wood").rect(8, 3, 15, 8, "wood_l").line([(7, 7), (16, 7)], "wood_d", 2).oval(10, 12, 13, 15, "gold")
def _talk(p): bubble(p, 1, 2, 14, 12); bubble(p, 9, 9, 22, 19, "gold_l")
def _sing(p): p.oval(3, 14, 9, 19, "purple").rect(8, 3, 9, 16, "purple").oval(13, 12, 19, 17, "purple").rect(18, 3, 19, 14, "purple").rect(8, 3, 19, 5, "purple")
def _magic(p): p.rect(4, 12, 6, 22, "wood").line([(5, 12), (5, 10)], "wood").poly([(14, 1), (16, 7), (22, 8), (17, 12), (19, 18), (14, 14), (9, 18), (11, 12), (6, 8), (12, 7)], "gold_l")
def _star(p): p.poly([(12, 1), (15, 8), (22, 9), (17, 14), (18, 22), (12, 18), (6, 22), (7, 14), (2, 9), (9, 8)], "gold_l")
def _monster(p): p.oval(3, 6, 20, 21, "green").oval(6, 9, 10, 13, "white").oval(13, 9, 17, 13, "white").px([(8, 11), (15, 11)], "black").line([(8, 17), (15, 17)], "green_d")
def _slime(p): p.poly([(3, 20), (5, 10), (12, 4), (19, 10), (21, 20)], "green_l").oval(7, 10, 10, 14, "white").oval(14, 10, 17, 14, "white").px([(9, 12), (15, 12)], "black")
def _beetle(p): p.oval(4, 6, 19, 21, "blue_d").line([(12, 7), (12, 20)], "black").oval(8, 2, 15, 8, "black").line([(3, 10), (0, 8)], "black").line([(20, 10), (23, 8)], "black").line([(3, 16), (0, 18)], "black").line([(20, 16), (23, 18)], "black")
def _goblin(p): p.oval(5, 4, 18, 18, "green_d").poly([(5, 8), (0, 5), (5, 12)], "green_d").poly([(18, 8), (23, 5), (18, 12)], "green_d").rect(8, 9, 9, 10, "gold_l").rect(14, 9, 15, 10, "gold_l").line([(9, 14), (14, 14)], "black").rect(6, 18, 17, 22, "wood")
def _wolf(p): p.oval(3, 8, 17, 17, "grey").oval(12, 4, 21, 12, "grey").poly([(13, 4), (14, 0), (16, 4)], "grey_d").poly([(17, 4), (19, 0), (20, 5)], "grey_d").px([(17, 7)], "gold_l").rect(4, 16, 5, 21, "grey_d").rect(14, 16, 15, 21, "grey_d")
def _orc(p): p.oval(4, 3, 19, 19, "green").rect(7, 8, 9, 10, "red").rect(14, 8, 16, 10, "red").rect(8, 15, 9, 18, "white").rect(14, 15, 15, 18, "white").rect(4, 3, 19, 5, "grey_d")
def _skeleton(p): p.oval(5, 2, 18, 15, "white").oval(7, 6, 10, 10, "black").oval(13, 6, 16, 10, "black").rect(8, 15, 15, 20, "white").line([(9, 15), (9, 20)], "grey").line([(12, 15), (12, 20)], "grey")
def _bandit(p): person(p, 9, 3, "grey_d", "black"); p.rect(8, 6, 16, 7, "black")
def _king(p): p.poly([(3, 18), (3, 6), (8, 12), (12, 3), (16, 12), (21, 6), (21, 18)], "gold").rect(3, 18, 21, 21, "gold").oval(11, 13, 13, 15, "red")
def _boss(p): _goblin(p); p.poly([(6, 4), (8, 0), (12, 3), (16, 0), (18, 4)], "gold")
def _crown(p): _king(p)
def _shop(p): p.rect(3, 10, 20, 21, "wood_l").poly([(1, 10), (4, 3), (19, 3), (22, 10)], "red").line([(7, 3), (6, 10)], "white").line([(12, 3), (12, 10)], "white").line([(17, 3), (18, 10)], "white").rect(6, 14, 17, 15, "wood")
def _buy(p): coin(p, 7, 14, 5); p.line([(12, 12), (17, 12)], "black").poly([(16, 9), (20, 12), (16, 15)], "black"); p.oval(17, 5, 22, 10, "red")
def _sell(p): p.oval(2, 3, 8, 9, "red").line([(8, 12), (13, 12)], "black").poly([(12, 9), (16, 12), (12, 15)], "black"); coin(p, 18, 15, 5)
def _how_much(p): coin(p, 9, 13, 7); p.text("?", 16, 1, "red", 2)
def _want(p): p.oval(2, 10, 12, 21, "skin").rect(10, 13, 21, 16, "skin").oval(16, 3, 22, 9, "red")
def _this(p): p.rect(2, 9, 14, 16, "skin").rect(12, 10, 21, 12, "skin").oval(16, 15, 22, 21, "gold")
def _that(p): p.rect(2, 9, 10, 16, "skin").rect(9, 10, 15, 12, "skin").line([(16, 11), (19, 11)], "grey").oval(19, 3, 23, 7, "gold")
def _cheese(p): p.poly([(2, 18), (21, 18), (21, 8), (2, 14)], "gold_l").poly([(2, 14), (21, 8), (14, 4)], "gold").oval(6, 14, 8, 16, "gold").oval(15, 12, 17, 14, "gold")
def _meat(p): p.oval(2, 5, 17, 19, "red_l").oval(5, 8, 13, 16, "red").rect(15, 15, 21, 17, "white").oval(19, 13, 23, 19, "white")
def _carrot(p): p.poly([(4, 21), (16, 7), (19, 10)], "orange").line([(16, 7), (20, 1)], "green").line([(17, 8), (23, 4)], "green")
def _soup(p): p.poly([(2, 10), (21, 10), (17, 20), (6, 20)], "wood_l").rect(3, 10, 20, 12, "orange").line([(8, 2), (9, 7)], "steel_l").line([(14, 2), (13, 7)], "steel_l")
def _cake(p): p.rect(3, 10, 20, 20, "pink").rect(3, 10, 20, 12, "white").rect(11, 3, 12, 9, "red_l").oval(10, 1, 13, 4, "gold_l")
def _onion(p): p.oval(4, 7, 19, 21, "purple").line([(12, 7), (12, 1)], "green").line([(9, 9), (9, 19)], "purple_d").line([(15, 9), (15, 19)], "purple_d")
def _potion(p): p.rect(9, 2, 14, 6, "wood").oval(4, 6, 19, 22, "red").oval(7, 9, 10, 12, "red_l")
def _price(p): p.poly([(2, 12), (11, 3), (21, 3), (21, 13), (12, 21)], "cream").oval(15, 6, 18, 9, "wood_d"); p.text("9", 8, 10, "red")
def _many(p): coin(p, 7, 15, 4); coin(p, 16, 15, 4); coin(p, 12, 8, 4)
def _hungry(p): p.oval(3, 3, 20, 20, "gold_l").px([(8, 9), (15, 9)], "black").oval(9, 13, 14, 18, "red_d")
def _happy(p): p.oval(3, 3, 20, 20, "gold_l").px([(8, 9), (15, 9)], "black").line([(7, 14), (9, 16), (14, 16), (16, 14)], "black")
def _sad(p): p.oval(3, 3, 20, 20, "sky").px([(8, 9), (15, 9)], "black").line([(7, 17), (9, 15), (14, 15), (16, 17)], "black").px([(8, 11), (8, 12)], "blue")
def _angry(p): p.oval(3, 3, 20, 20, "red_l").line([(6, 7), (10, 9)], "black").line([(17, 7), (13, 9)], "black").line([(8, 16), (15, 16)], "black")
def _tired(p): p.oval(3, 3, 20, 20, "steel_l").line([(6, 10), (10, 10)], "black").line([(13, 10), (17, 10)], "black").oval(10, 14, 13, 17, "black").text("Z", 17, 0, "blue")
def _scared(p): p.oval(3, 3, 20, 20, "white").oval(6, 7, 10, 11, "black").oval(13, 7, 17, 11, "black").oval(9, 13, 14, 19, "black")
def _left(p): p.poly([(2, 12), (11, 3), (11, 8), (21, 8), (21, 16), (11, 16), (11, 21)], "gold_l")
def _right(p): p.poly([(21, 12), (12, 3), (12, 8), (2, 8), (2, 16), (12, 16), (12, 21)], "gold_l")
def _up(p): p.poly([(12, 2), (21, 11), (16, 11), (16, 21), (8, 21), (8, 11), (3, 11)], "gold_l")
def _down(p): p.poly([(12, 21), (21, 12), (16, 12), (16, 2), (8, 2), (8, 12), (3, 12)], "gold_l")
def _north(p): p.oval(2, 2, 21, 21, "cream").poly([(12, 3), (15, 12), (9, 12)], "red").poly([(12, 20), (15, 12), (9, 12)], "steel").text("N", 3, 3, "wood_d")
def _bridge(p): p.rect(0, 15, 23, 22, "blue_l").poly([(0, 14), (6, 9), (17, 9), (23, 14)], "wood").rect(0, 12, 23, 14, "wood_l").line([(4, 6), (4, 12)], "wood_d").line([(19, 6), (19, 12)], "wood_d")
def _forest(p): p.poly([(6, 2), (12, 16), (0, 16)], "green_d").poly([(16, 4), (23, 18), (9, 18)], "green").rect(5, 16, 7, 21, "wood").rect(15, 18, 17, 22, "wood")
def _river(p): p.poly([(0, 6), (8, 4), (16, 9), (23, 7), (23, 15), (16, 17), (8, 12), (0, 14)], "blue_l").line([(3, 9), (7, 8)], "white").line([(14, 12), (19, 12)], "white")
def _mountain(p): p.poly([(0, 21), (9, 4), (14, 12), (17, 8), (23, 21)], "grey").poly([(7, 8), (9, 4), (12, 8)], "white")
def _cave(p): p.poly([(0, 21), (5, 6), (12, 2), (19, 6), (23, 21)], "grey_d").oval(6, 9, 17, 25, "black")
def _flower(p): p.line([(12, 12), (12, 22)], "green").oval(9, 3, 15, 9, "gold_l").oval(5, 6, 10, 11, "red_l").oval(14, 6, 19, 11, "red_l").oval(9, 0, 15, 5, "red_l").oval(9, 9, 15, 14, "red_l").oval(10, 5, 14, 9, "gold")
def _stone(p): p.oval(3, 8, 20, 20, "grey").oval(6, 9, 11, 13, "steel_l")
def _wood(p): p.rect(2, 8, 21, 15, "wood").oval(18, 8, 23, 15, "wood_l").oval(19, 10, 22, 13, "wood")
def _hammer(p): p.rect(4, 3, 19, 9, "steel").rect(10, 9, 13, 22, "wood")
def _farmer(p): person(p, 9, 6, "green", "gold"); p.poly([(5, 6), (19, 6), (14, 2), (10, 2)], "gold_l")
def _builder(p): person(p, 9, 6, "orange"); p.rect(8, 3, 15, 6, "gold")
def _guard(p): person(p, 9, 6, "steel"); p.rect(8, 3, 15, 6, "steel_d").line([(19, 1), (19, 22)], "wood").poly([(18, 1), (19, 0), (21, 3)], "steel_l")
def _teacher(p): person(p, 11, 6, "purple"); p.rect(1, 3, 9, 11, "green_d").line([(3, 6), (7, 6)], "white").line([(3, 9), (6, 9)], "white")
def _cook(p): person(p, 9, 7, "white"); p.oval(7, 1, 16, 7, "white")
def _doctor(p): person(p, 9, 6, "white"); p.rect(11, 9, 12, 14, "red").rect(9, 11, 14, 12, "red")
def _soldier(p): _guard(p)
def _child(p): p.oval(8, 7, 15, 14, "skin").rect(8, 7, 15, 9, "gold").rect(8, 15, 15, 20, "red_l")
def _family(p): person(p, 2, 3, "blue"); person(p, 15, 3, "red"); p.oval(9, 11, 14, 16, "skin").rect(9, 17, 14, 21, "green")
def _people(p): person(p, 1, 5, "blue"); person(p, 9, 2, "green"); person(p, 17, 5, "red")
def _flag(p): p.rect(4, 2, 5, 22, "wood_d").poly([(6, 3), (21, 6), (6, 11)], "red")
def _castle(p): p.rect(3, 9, 20, 21, "steel").rect(3, 5, 6, 9, "steel").rect(10, 5, 13, 9, "steel").rect(17, 5, 20, 9, "steel").oval(9, 14, 14, 22, "wood_d")
def _town(p): house(p, "blue"); p.rect(0, 14, 4, 21, "wood_l").poly([(0, 14), (2, 10), (5, 14)], "red")
def _farm(p): p.rect(0, 12, 23, 22, "green").line([(0, 15), (23, 15)], "green_d").line([(0, 19), (23, 19)], "green_d").poly([(13, 12), (18, 5), (23, 12)], "red").rect(14, 9, 22, 13, "red_l")
def _school(p): house(p, "purple", "cream"); p.rect(11, 0, 12, 4, "wood_d").poly([(13, 0), (17, 1), (13, 3)], "red")
def _wall(p): p.rect(1, 6, 22, 20, "grey").line([(1, 10), (22, 10)], "grey_d").line([(1, 15), (22, 15)], "grey_d").line([(7, 6), (7, 10)], "grey_d").line([(15, 10), (15, 15)], "grey_d").line([(9, 15), (9, 20)], "grey_d")
def _gold(p): p.poly([(2, 18), (6, 10), (17, 10), (21, 18)], "gold").poly([(6, 10), (8, 6), (15, 6), (17, 10)], "gold_l")
def _food(p): _bread(p); p.oval(14, 2, 21, 9, "red")
def _paper(p): p.rect(4, 2, 19, 21, "cream").line([(7, 6), (16, 6)], "grey").line([(7, 10), (16, 10)], "grey").line([(7, 14), (13, 14)], "grey")
def _deal(p): p.rect(1, 10, 12, 15, "skin").rect(11, 10, 22, 15, "skin_d").line([(12, 9), (12, 16)], "wood_d")
def _ask(p): bubble(p, 2, 2, 21, 17); p.text("?", 9, 5, "blue", 2)
def _answer(p): bubble(p, 2, 2, 21, 17); p.text("!", 9, 5, "green_d", 2)
def _think(p): p.oval(5, 2, 21, 13, "white").oval(3, 15, 6, 18, "white").oval(1, 20, 3, 22, "white").text("?", 11, 4, "purple")
def _time(p): p.oval(2, 2, 21, 21, "cream").line([(12, 5), (12, 12)], "black").line([(12, 12), (17, 14)], "black")
def _day(p): _sun(p)
def _night(p): p.rect(0, 0, 23, 23, "blue_d").oval(5, 4, 17, 16, "gold_l").oval(10, 2, 21, 13, "blue_d").px([(3, 20), (20, 19), (19, 4)], "white")
def _moon(p): p.oval(4, 3, 19, 18, "gold_l").oval(10, 1, 23, 14, "blue_d")
def _yesterday(p): _time(p); p.poly([(1, 4), (6, 1), (6, 7)], "red")
def _tomorrow(p): _time(p); p.poly([(22, 4), (17, 1), (17, 7)], "green")
def _because(p): p.oval(2, 6, 9, 13, "gold").line([(10, 9), (14, 9)], "black").poly([(13, 6), (17, 9), (13, 12)], "black").oval(16, 6, 23, 13, "green")
def _if(p): p.line([(12, 22), (12, 12)], "wood", 2).line([(12, 12), (4, 4)], "wood", 2).line([(12, 12), (20, 4)], "wood", 2).text("?", 10, 0, "blue")
def _good(p): p.rect(4, 11, 9, 21, "skin").oval(8, 10, 19, 21, "skin").rect(11, 2, 15, 12, "skin")
def _bad(p): p.rect(4, 2, 9, 12, "skin").oval(8, 2, 19, 13, "skin").rect(11, 11, 15, 21, "skin")
def _big(p): p.oval(1, 1, 22, 22, "green").text("+", 9, 9, "white")
def _small(p): p.oval(8, 8, 15, 15, "green")
def _strong(p): p.oval(3, 7, 15, 17, "skin").rect(12, 10, 21, 15, "skin").oval(5, 3, 12, 10, "skin")
def _fast(p): _run(p)
def _rest(p): p.rect(2, 13, 21, 18, "wood").rect(2, 10, 8, 13, "white").rect(8, 11, 21, 13, "blue").text("Z", 14, 1, "blue")
def _sleep(p): _rest(p)
def _eat(p): p.oval(2, 13, 21, 21, "white").oval(6, 10, 17, 17, "orange").line([(20, 2), (20, 12)], "steel")
def _drink(p): p.rect(6, 5, 17, 21, "steel_l").rect(7, 9, 16, 20, "blue_l")
def _build(p): _hammer(p); p.rect(14, 15, 22, 21, "wood_l")
def _go(p): _right(p)
def _come(p): _left(p)
def _look(p): p.oval(2, 6, 21, 17, "white").oval(8, 7, 15, 16, "blue").oval(10, 9, 13, 14, "black")
def _listen(p): p.oval(5, 2, 18, 21, "skin").oval(8, 5, 15, 17, "skin_d").oval(10, 8, 13, 14, "skin")
def _speak(p): p.oval(3, 3, 14, 14, "skin").line([(13, 8), (21, 4)], "gold_l").line([(14, 10), (22, 10)], "gold_l").line([(13, 12), (21, 16)], "gold_l")
def _open(p): p.rect(4, 2, 19, 21, "wood_d").poly([(4, 2), (14, 5), (14, 23), (4, 21)], "wood_l").oval(11, 12, 12, 13, "gold")
def _close(p): p.rect(5, 2, 18, 21, "wood").oval(14, 11, 16, 13, "gold")
def _give(p): p.rect(1, 13, 14, 18, "skin").oval(14, 7, 22, 15, "red")
def _take(p): p.rect(9, 13, 22, 18, "skin").oval(2, 7, 10, 15, "red")
def _find(p): p.oval(3, 3, 15, 15, "steel_l").oval(5, 5, 13, 13, "sky").line([(14, 14), (21, 21)], "wood_d", 3)
def _lost(p): _find(p); p.text("?", 6, 5, "red")
def _wait(p): p.poly([(5, 2), (18, 2), (12, 11)], "gold_l").poly([(5, 21), (18, 21), (12, 12)], "gold").rect(4, 1, 19, 2, "wood").rect(4, 21, 19, 22, "wood")
def _stop(p): p.poly([(8, 2), (15, 2), (21, 8), (21, 15), (15, 21), (8, 21), (2, 15), (2, 8)], "red").rect(6, 10, 17, 13, "white")
def _work(p): _hammer(p)
def _learn(p): p.rect(2, 5, 11, 19, "cream").rect(12, 5, 21, 19, "cream").line([(11, 5), (11, 19)], "wood").line([(4, 9), (9, 9)], "grey").line([(14, 9), (19, 9)], "grey")
def _book(p): _learn(p)
def _peace(p): p.oval(2, 2, 21, 21, "sky").poly([(6, 12), (12, 6), (18, 12), (12, 15)], "white").line([(12, 15), (12, 19)], "green")
def _war(p): p.line([(3, 3), (20, 20)], "steel_l", 2).line([(20, 3), (3, 20)], "steel_l", 2).rect(2, 18, 6, 21, "wood").rect(17, 18, 21, 21, "wood")
def _promise(p): p.rect(4, 4, 19, 20, "cream").line([(7, 8), (16, 8)], "grey").poly([(12, 13), (16, 17), (12, 21), (8, 17)], "red")
def _vote(p): p.rect(4, 11, 19, 21, "wood_l").rect(9, 3, 14, 13, "white").rect(8, 11, 15, 12, "wood_d")
def _law(p): p.line([(12, 3), (12, 20)], "gold").line([(4, 6), (20, 6)], "gold").poly([(2, 13), (4, 6), (7, 13)], "gold_l").poly([(17, 13), (20, 6), (22, 13)], "gold_l").rect(8, 20, 16, 22, "gold")
def _opinion(p): _think(p)
def _agree(p): _yes(p)
def _disagree(p): _no(p)
def _sorry(p): _sad(p)
def _name(p): p.rect(2, 6, 21, 17, "cream").line([(5, 10), (18, 10)], "black").line([(5, 13), (13, 13)], "grey")
def _where(p): p.oval(5, 1, 18, 14, "red").oval(9, 5, 14, 10, "white").poly([(6, 10), (17, 10), (12, 21)], "red")
def _who(p): p.oval(6, 2, 17, 13, "grey").rect(4, 14, 19, 21, "grey").text("?", 10, 5, "white")
def _what(p): _ask(p)
def _when(p): _time(p); p.text("?", 17, 0, "red")
def _why(p): _think(p)
def _together(p): _people(p)
def _alone(p): person(p, 9, 3, "grey")
def _hero(p): person(p, 9, 4, "red"); p.poly([(5, 10), (8, 10), (5, 21)], "red_d").poly([(15, 10), (18, 10), (18, 21)], "red_d")
def _bard(p): person(p, 4, 4, "purple"); _sing_small(p)
def _sing_small(p): p.oval(15, 10, 18, 13, "purple").rect(17, 3, 18, 12, "purple").rect(17, 3, 21, 4, "purple")
def _scout(p): person(p, 7, 4, "green_d"); p.line([(18, 2), (18, 20)], "wood").line([(18, 2), (21, 11), (18, 20)], "steel_l")
def _merchant(p): person(p, 4, 4, "gold"); coin(p, 18, 14, 4)
def _settler(p): person(p, 7, 4, "wood"); p.rect(15, 12, 21, 19, "wood_l")


ICONS = {name[1:]: fn for name, fn in sorted(globals().items())
	if name.startswith("_") and not name.startswith("__") and callable(fn)
	and name not in ("_sing_small",)}
ICONS.update({str(n): number(n) for n in list(range(1, 21)) + [30, 50, 100]})
ICONS.update({
	"red_c": swatch("red", "red_d"), "blue_c": swatch("blue", "blue_d"), "green_c": swatch("green", "green_d"),
	"yellow_c": swatch("gold_l", "gold"), "white_c": swatch("white", "steel_l"),
	"black_c": swatch("black", "grey_d"), "brown_c": swatch("wood", "wood_d"), "orange_c": swatch("orange", "red"),
	"purple_c": swatch("purple", "purple_d"), "pink_c": swatch("pink", "red_l"),
})


def render(name):
	p = Pen()
	ICONS[name](p)
	return p.done()


def png_bytes(img):
	buf = io.BytesIO()
	img.save(buf, "PNG", optimize=False)
	return buf.getvalue()


def write_all(check=False):
	OUT.mkdir(parents=True, exist_ok=True)
	stale = []
	for name in sorted(ICONS):
		data = png_bytes(render(name))
		path = OUT / f"{name}.png"
		if check:
			if not path.exists() or path.read_bytes() != data:
				stale.append(name)
			continue
		if not path.exists() or path.read_bytes() != data:
			path.write_bytes(data)
	if check:
		if stale:
			print("stale icons:", ", ".join(stale))
			return 1
		print(f"ok: {len(ICONS)} icons up to date")
		return 0
	print(f"wrote {len(ICONS)} icons to {OUT.relative_to(ROOT)}")
	return 0


def preview(path):
	names = sorted(ICONS)
	cols = 12
	cell = SIZE * 4 + 16
	rows = (len(names) + cols - 1) // cols
	sheet = Image.new("RGBA", (cols * cell, rows * cell), (60, 70, 60, 255))
	d = ImageDraw.Draw(sheet)
	for i, n in enumerate(names):
		x, y = (i % cols) * cell, (i // cols) * cell
		sheet.paste(render(n).resize((SIZE * 4, SIZE * 4), Image.NEAREST), (x + 8, y + 2), render(n).resize((SIZE * 4, SIZE * 4), Image.NEAREST))
		d.text((x + 4, y + SIZE * 4 + 3), n[:16], fill=(255, 255, 255, 255))
	sheet.save(path)
	print("preview:", path)


if __name__ == "__main__":
	ap = argparse.ArgumentParser()
	ap.add_argument("--preview")
	ap.add_argument("--check", action="store_true")
	a = ap.parse_args()
	if a.preview:
		preview(a.preview)
	else:
		sys.exit(write_all(a.check))
