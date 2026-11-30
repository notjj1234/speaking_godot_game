#!/usr/bin/env python3
"""Synthesises the combat sounds into audio/combat/<id>_<n>.wav and writes the
table the game reads (audio/combat/combat_bank.gd, class CombatBank).

- voice_<girl|boy>_<attack|hurt|death>: the hero's voice. A glottal pulse
  train at a pitch contour, a breathy "h" onset, three vowel formants
  (band-pass resonators), a little vibrato. The girl is pitched and voiced
  higher than the boy. Retro-game voice barks, not recorded speech.
- weapon_<id>_<swing|hit>: every weapon's swing (the staff: its cast) and impact.
- enemy_<kind>_<hit|die>: every enemy kind's hurt and death sound.

Some older recordings stay in as one more variant (KEPT). Stdlib only,
deterministic (each sound seeds its own noise from its name), 22050 Hz,
16-bit mono. Never hand-edit the outputs: change this file and rerun.

    python3 tools/audio_build/build_combat.py
"""
from __future__ import annotations

import math
import os
import random
import struct
import wave
import zlib

RATE = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "audio", "combat")
BANK = os.path.join(OUT_DIR, "combat_bank.gd")

# Peak level per family (fraction of full scale): swings -9 dBFS, hits -6,
# deaths -4. The hero's voice -4 dBFS and saturated (VOICE_DRIVE), about
# -10 dBFS rms: players found it faint under the swing, so it sits clearly
# on top of swings and hits.
PEAK = {"attack": 0.63, "hurt": 0.63, "death": 0.63, "swing": 0.35, "hit": 0.5, "die": 0.63}
VOICE = ("attack", "hurt", "death")
VOICE_DRIVE = 3.0
# Longest allowed length (s) per family.
MAX_LEN = {"attack": 0.8, "hurt": 0.8, "death": 1.6, "swing": 0.6, "hit": 0.6, "die": 1.6}

# Older recordings kept as one more variant of these ids.
KEPT = {
	"weapon_sword_swing": ["res://player/Audio/SwordSwoosh.wav"],
	"enemy_bandit_hit": ["res://enemies/bandit/bandit_hit.wav"],
	"enemy_bandit_die": ["res://enemies/bandit/bandit_die.wav"],
	"enemy_orc_hit": ["res://enemies/orc/orc_hit.wav"],
	"enemy_orc_die": ["res://enemies/orc/orc_die.wav"],
	"enemy_skeleton_hit": ["res://enemies/skeleton/skeleton_hit.wav"],
	"enemy_skeleton_die": ["res://enemies/skeleton/skeleton_die.wav"],
	"enemy_slime_hit": ["res://enemies/slime/hit_00.wav"],
	# hit_01 (1.1 s) was already the slime's death sound in its animation.
	"enemy_slime_die": ["res://enemies/slime/hit_01.wav"],
}

rng = random.Random(0)


# ----------------------------------------------------------------- building blocks
def n_of(dur: float) -> int:
	return max(1, int(dur * RATE))


def silence(dur: float) -> list[float]:
	return [0.0] * n_of(dur)


def seq(*parts: list[float]) -> list[float]:
	out: list[float] = []
	for p in parts:
		out += p
	return out


def mix(*parts: list[float]) -> list[float]:
	n = max(len(p) for p in parts)
	out = [0.0] * n
	for p in parts:
		for i, v in enumerate(p):
			out[i] += v
	return out


def at(offset: float, part: list[float]) -> list[float]:
	return silence(offset) + part if offset > 0 else part


def gain(part: list[float], g: float) -> list[float]:
	return [v * g for v in part]


def env(n: int, attack: float = 0.005, release: float = 0.02, curve: float = 1.0) -> list[float]:
	"""Attack, then a power-curve decay to 0 at the end, with a short release
	so nothing clicks."""
	a = max(1, int(attack * RATE))
	r = max(1, int(release * RATE))
	out = []
	for i in range(n):
		v = min(1.0, i / a)
		v *= (1.0 - i / n) ** curve
		v *= min(1.0, (n - i) / r)
		out.append(v)
	return out


def shape(part: list[float], e: list[float]) -> list[float]:
	return [p * q for p, q in zip(part, e)]


def white(n: int) -> list[float]:
	return [rng.random() * 2.0 - 1.0 for _ in range(n)]


class Biquad:
	"""RBJ band-pass (constant peak gain) / low-pass / high-pass, coefficients
	settable per sample block for sweeps."""

	def __init__(self, kind: str = "bp"):
		self.kind = kind
		self.x1 = self.x2 = self.y1 = self.y2 = 0.0
		self.b0 = self.b1 = self.b2 = self.a1 = self.a2 = 0.0

	def set(self, f: float, q: float) -> None:
		f = max(20.0, min(f, RATE * 0.45))
		w = 2.0 * math.pi * f / RATE
		cw, sw = math.cos(w), math.sin(w)
		alpha = sw / (2.0 * q)
		a0 = 1.0 + alpha
		if self.kind == "bp":
			b0, b1, b2 = alpha, 0.0, -alpha
		elif self.kind == "lp":
			b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
		else:
			b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
		self.b0, self.b1, self.b2 = b0 / a0, b1 / a0, b2 / a0
		self.a1, self.a2 = -2.0 * cw / a0, (1.0 - alpha) / a0

	def step(self, x: float) -> float:
		y = self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2 - self.a1 * self.y1 - self.a2 * self.y2
		self.x2, self.x1 = self.x1, x
		self.y2, self.y1 = self.y1, y
		return y


def filt(part: list[float], kind: str, f0: float, f1: float | None = None, q: float = 0.707) -> list[float]:
	"""Filter with the cutoff / centre gliding (exponentially) from f0 to f1."""
	f1 = f0 if f1 is None else f1
	bq = Biquad(kind)
	n = len(part)
	out = []
	for i, x in enumerate(part):
		if i % 32 == 0:
			t = i / max(1, n - 1)
			bq.set(f0 * (f1 / f0) ** t, q)
		out.append(bq.step(x))
	return out


def sine(f0: float, f1: float, dur: float, curve: float = 1.0) -> list[float]:
	n = n_of(dur)
	ph = 0.0
	out = []
	for i in range(n):
		t = (i / n) ** curve
		f = f0 + (f1 - f0) * t
		ph += f / RATE
		out.append(math.sin(2 * math.pi * ph))
	return out


def square(f0: float, f1: float, dur: float, duty: float = 0.5) -> list[float]:
	n = n_of(dur)
	ph = 0.0
	out = []
	for i in range(n):
		f = f0 + (f1 - f0) * i / n
		ph = (ph + f / RATE) % 1.0
		out.append(1.0 if ph < duty else -1.0)
	return out


def tri(f: float, dur: float) -> list[float]:
	n = n_of(dur)
	return [4.0 * abs((i * f / RATE) % 1.0 - 0.5) - 1.0 for i in range(n)]


# --------------------------------------------------------------------------- voice
VOWELS = {
	# Adult formants (Hz, F1 F2 F3); scaled up for the young hero.
	"a": (750, 1150, 2500), "uh": (640, 1190, 2390), "e": (550, 1800, 2500),
	"o": (560, 860, 2400), "i": (300, 2250, 3000), "u": (320, 880, 2250),
}


def voice(dur: float, f0: tuple[float, ...], vowels: tuple[str, ...], scale: float = 1.0,
		breath: float = 0.15, h_onset: float = 0.03, vib: float = 0.0, rough: float = 0.0,
		attack: float = 0.012, curve: float = 1.2) -> list[float]:
	"""A voiced bark: `f0` and `vowels` are contour points spread over the
	length (pitch interpolated linearly, formants glide)."""
	n = n_of(dur)
	fbank = [Biquad("bp") for _ in range(3)]
	fq = (6.0, 9.0, 11.0)
	fgain = (1.0, 0.55, 0.28)
	src_lp = 0.0
	ph = 0.0
	out = []
	pts_f = len(f0) - 1
	pts_v = len(vowels) - 1
	h_n = int(h_onset * RATE)
	e = env(n, attack, 0.03, curve)
	for i in range(n):
		t = i / max(1, n - 1)
		# Pitch contour.
		k = min(pts_f - 1, int(t * pts_f)) if pts_f > 0 else 0
		u = t * pts_f - k if pts_f > 0 else 0.0
		f = f0[k] + (f0[min(k + 1, pts_f)] - f0[k]) * u
		f *= 1.0 + vib * math.sin(2 * math.pi * 5.5 * i / RATE) * min(1.0, t * 3)
		if rough:
			f *= 1.0 + rough * (rng.random() - 0.5) * 0.3
		ph += f / RATE
		if ph >= 1.0:
			ph -= 1.0
		# Glottal source: a sawtooth softened by a one-pole low-pass.
		saw = 1.0 - 2.0 * ph
		src_lp += (saw - src_lp) * 0.35
		voiced = src_lp
		if rough:
			voiced *= 1.0 + rough * math.sin(2 * math.pi * 31.0 * i / RATE)
		noise = rng.random() * 2.0 - 1.0
		# "h": breath alone at first, voicing fades in.
		vmix = min(1.0, i / h_n) if h_n else 1.0
		x = voiced * vmix + noise * (breath + (1.0 - vmix) * 0.6)
		if i % 32 == 0:
			kv = min(pts_v - 1, int(t * pts_v)) if pts_v > 0 else 0
			uv = t * pts_v - kv if pts_v > 0 else 0.0
			va, vb = VOWELS[vowels[kv]], VOWELS[vowels[min(kv + 1, pts_v)]]
			for j in range(3):
				fbank[j].set((va[j] + (vb[j] - va[j]) * uv) * scale, fq[j])
		y = sum(fbank[j].step(x) * fgain[j] for j in range(3))
		out.append(y * e[i])
	return out


# Girl: higher pitch and formants; boy: a young hero, lower.
BODY = {"girl": {"pitch": 1.0, "scale": 1.2}, "boy": {"pitch": 0.6, "scale": 1.06}}


def hero(body: str, event: str, v: int) -> list[float]:
	p = 300.0 * BODY[body]["pitch"]
	s = BODY[body]["scale"]
	jit = 1.0 + (v - 1.5) * 0.04
	if event == "attack":
		shapes = [
			(0.2, (0.9, 1.25, 1.0), ("uh", "a", "a")),  # "hah!"
			(0.18, (1.0, 1.3, 0.95), ("u", "uh", "uh")),  # "hup!"
			(0.24, (1.0, 1.35, 1.05), ("i", "a", "a")),  # "hya!"
			(0.16, (1.05, 1.2, 0.9), ("e", "uh", "uh")),  # "heh!"
		]
		dur, f, vw = shapes[v % len(shapes)]
		return voice(dur, tuple(x * p * jit for x in f), vw, s, breath=0.12, h_onset=0.035, curve=1.4)
	if event == "hurt":
		shapes = [
			(0.26, (1.45, 1.2, 0.85), ("a", "a", "uh")),  # "ah!"
			(0.3, (1.2, 1.05, 0.8), ("uh", "uh", "u")),  # "ugh"
			(0.24, (1.55, 1.25, 0.9), ("e", "a", "uh")),  # "eh-ah"
		]
		dur, f, vw = shapes[v % len(shapes)]
		return voice(dur, tuple(x * p * jit for x in f), vw, s, breath=0.2, h_onset=0.01, rough=0.25,
				attack=0.004, curve=1.1)
	# death: a long falling cry that trails off.
	shapes = [
		(0.95, (1.4, 1.3, 1.0, 0.7, 0.5), ("a", "a", "a", "o", "uh")),  # "aaah..."
		(0.85, (1.25, 1.2, 0.9, 0.65, 0.5), ("uh", "o", "o", "u", "u")),  # "ohhh..."
	]
	dur, f, vw = shapes[v % len(shapes)]
	return voice(dur, tuple(x * p * jit for x in f), vw, s, breath=0.22, h_onset=0.02, vib=0.03,
			rough=0.15, attack=0.008, curve=0.9)


# ------------------------------------------------------------------------- weapons
def whoosh(dur: float, f0: float, f1: float, q: float = 1.2, vol: float = 1.0) -> list[float]:
	n = n_of(dur)
	body = filt(white(n), "bp", f0, f1, q)
	e = [math.sin(math.pi * min(1.0, i / n)) ** 1.5 for i in range(n)]
	return gain(shape(body, e), vol)


def ring(f: float, dur: float, ratios=(1.0, 2.76, 5.4), decay: float = 3.0) -> list[float]:
	n = n_of(dur)
	out = [0.0] * n
	for j, r in enumerate(ratios):
		ph = rng.random()
		for i in range(n):
			out[i] += math.sin(2 * math.pi * (f * r * i / RATE + ph)) * math.exp(-decay * (1 + j) * i / n) / (1 + j)
	return shape(out, env(n, 0.001, 0.01, 0.2))


def click(dur: float, f: float, q: float = 1.5) -> list[float]:
	n = n_of(dur)
	return shape(filt(white(n), "bp", f, None, q), env(n, 0.0005, 0.002, 2.5))


def thud(f0: float, f1: float, dur: float) -> list[float]:
	n = n_of(dur)
	return shape(sine(f0, f1, dur, 0.4), env(n, 0.002, 0.02, 1.6))


def knock(f: float, dur: float, ratios=(1.0, 2.7), q: float = 6.0) -> list[float]:
	"""Wood: one noise burst through narrow band-passes at inharmonic modes,
	with a fast decay. A steady pitch (no glide), so it never reads as a zap."""
	n = n_of(dur)
	burst = white(n)
	modes = mix(*[gain(filt(burst, "bp", f * r, None, q), 1.0 / (1 + k)) for k, r in enumerate(ratios)])
	return shape(modes, env(n, 0.0008, 0.01, 3.0))


def body(dur: float, cutoff: float) -> list[float]:
	"""A toneless thump: low-passed noise with a punchy envelope."""
	n = n_of(dur)
	return shape(filt(white(n), "lp", cutoff), env(n, 0.002, 0.02, 2.0))


def boom(f: float, dur: float) -> list[float]:
	"""A fixed low sine (no pitch drop) that dies fast: weight under a thud."""
	n = n_of(dur)
	return shape(sine(f, f, dur), env(n, 0.002, 0.02, 2.5))


def weapon(wid: str, kind: str, v: int) -> list[float]:
	j = 1.0 + (v - 0.5) * 0.08
	if kind == "swing":
		if wid == "stick":
			# A light stick: a short, low, airy whoosh.
			return whoosh(0.18, 450 * j, 650 * j, 0.8, 0.7)
		if wid == "sword":
			return mix(whoosh(0.24, 1800 * j, 3200 * j, 1.6), gain(filt(white(n_of(0.24)), "hp", 5000), 0.05))
		if wid == "spear":
			# A quick, tight thrust.
			return seq(whoosh(0.12, 1500 * j, 2300 * j, 2.4, 1.0), silence(0.02))
		if wid == "axe":
			return whoosh(0.34, 500 * j, 280 * j, 1.0)
		if wid == "hammer":
			return mix(whoosh(0.42, 380 * j, 180 * j, 0.9), gain(body(0.42, 120), 0.2))
		# staff: a rising sparkly cast.
		notes = [523, 659, 784, 1047] if v == 0 else [587, 740, 880, 1175]
		arp = seq(*[shape(tri(f, 0.06), env(n_of(0.06), 0.002, 0.01, 0.6)) for f in notes])
		sweep = whoosh(0.26, 2500, 7000, 2.0, 0.35)
		return mix(gain(arp, 0.7), sweep)
	# impacts
	if wid == "stick":
		# A dull wooden knock.
		return mix(gain(knock(700 * j, 0.07, (1.0, 2.7), 7.0), 1.0), gain(body(0.06, 600), 0.5))
	if wid == "sword":
		# Steel: a bright click and a ringing clang over a short thump.
		return mix(gain(click(0.03, 3500 * j, 1.0), 0.8), gain(ring(1250 * j, 0.32, decay=4.0), 0.45),
				gain(body(0.06, 900), 0.35))
	if wid == "spear":
		# The point bites ("tk"), the wooden shaft knocks.
		return mix(gain(click(0.02, 2500 * j, 2.0), 0.8), gain(knock(520 * j, 0.08, (1.0, 2.9), 6.0), 0.7),
				gain(body(0.05, 700), 0.3))
	if wid == "axe":
		# A heavy chop: a deep thump, a low wooden knock, then splinters.
		crack = seq(*[gain(click(0.012, 1200 + rng.random() * 1500), 0.7) for _ in range(4)])
		return mix(gain(body(0.18, 400), 1.0), gain(knock(180 * j, 0.12, (1.0, 2.3), 5.0), 0.7), at(0.02, crack))
	if wid == "hammer":
		# A deep, heavy thud with a little iron ring.
		return mix(gain(body(0.3, 250), 1.0), gain(boom(58 * j, 0.3), 0.8),
				gain(ring(620 * j, 0.3, (1.0, 2.4), 5.0), 0.25), gain(filt(white(n_of(0.12)), "lp", 900), 0.4))
	# staff bolt: a soft magic pop with sparks (the one weapon allowed to zap).
	zap = shape(square(1100 * j, 500, 0.14, 0.3), env(n_of(0.14), 0.001, 0.01, 1.5))
	sparks = mix(*[at(rng.random() * 0.15, shape(sine(f, f, 0.03), env(n_of(0.03), 0.001, 0.005, 1.0)))
			for f in [rng.uniform(2500, 5000) for _ in range(6)]])
	return mix(gain(filt(zap, "lp", 3000), 0.6), gain(sparks, 0.35))


# ------------------------------------------------------------------------- enemies
def rattle(count: int, spread: float, f_lo: float = 1500, f_hi: float = 3500, fade: bool = True) -> list[float]:
	parts = []
	t = 0.0
	for k in range(count):
		g = (1.0 - k / count) if fade else 1.0
		parts.append(at(t, gain(click(0.012, rng.uniform(f_lo, f_hi), 3.0), 0.5 + 0.5 * g)))
		t += spread * rng.uniform(0.6, 1.4)
	return mix(*parts)


def enemy(kind: str, ev: str, v: int) -> list[float]:
	j = 1.0 + (v - 1) * 0.06
	if kind == "bandit":
		if ev == "hit":
			return voice(0.22, (150 * j, 170 * j, 120 * j), ("u", "uh", "uh"), 1.0, breath=0.2, h_onset=0.01,
					rough=0.3, attack=0.004)
		return voice(0.9, (150 * j, 140 * j, 110 * j, 80 * j), ("a", "a", "o", "u"), 1.0, breath=0.25,
				h_onset=0.02, rough=0.35, vib=0.02, curve=0.9)
	if kind == "skeleton":
		if ev == "hit":
			return mix(rattle(7, 0.022), gain(thud(320 * j, 200, 0.08), 0.35))
		return mix(rattle(26, 0.035), at(0.75, gain(thud(140, 60, 0.25), 0.6)))
	if kind == "goblin":
		if ev == "hit":
			return voice(0.18, (520 * j, 640 * j, 480 * j), ("i", "i", "e"), 1.35, breath=0.1, h_onset=0.0,
					attack=0.003, curve=1.3)
		return voice(0.7, (700 * j, 620 * j, 420 * j, 260 * j), ("i", "e", "a", "a"), 1.3, breath=0.12,
				h_onset=0.0, vib=0.05, curve=0.9)
	if kind == "orc":
		if ev == "hit":
			return voice(0.28, (95 * j, 105 * j, 80 * j), ("uh", "uh", "o"), 0.85, breath=0.25, h_onset=0.015,
					rough=0.6, attack=0.006)
		return voice(1.3, (110 * j, 115 * j, 90 * j, 70 * j, 55 * j), ("a", "a", "o", "o", "u"), 0.85,
				breath=0.3, h_onset=0.03, rough=0.7, vib=0.03, curve=0.8)
	if kind == "slime":
		if ev == "hit":
			sq = shape(sine(200 * j, 70 * j, 0.22, 0.5), env(n_of(0.22), 0.004, 0.02, 1.2))
			wet = filt(white(n_of(0.2)), "bp", 600 * j, 250, 1.5)
			return mix(sq, gain(shape(wet, env(n_of(0.2), 0.002, 0.02, 1.5)), 0.6))
		splat = shape(filt(white(n_of(0.25)), "lp", 900, 300), env(n_of(0.25), 0.002, 0.02, 1.8))
		pops = mix(*[at(0.12 + k * 0.09 + rng.random() * 0.04,
				shape(sine(f, f * 1.6, 0.05), env(n_of(0.05), 0.002, 0.01, 1.0)))
				for k, f in enumerate([rng.uniform(250, 700) for _ in range(7)])])
		return mix(gain(splat, 1.0), gain(thud(160, 50, 0.3), 0.6), gain(pops, 0.5))
	# beetle: chitin clicks and a shell crack; dies in a crunch and a fizzle.
	if ev == "hit":
		clicks = mix(*[at(k * 0.035, gain(click(0.008, rng.uniform(3500, 6000), 4.0), 0.8)) for k in range(3)])
		crack = shape(filt(white(n_of(0.09)), "bp", 1500 * j, None, 1.2), env(n_of(0.09), 0.001, 0.01, 2.5))
		return mix(clicks, at(0.06, crack))
	crunch = rattle(14, 0.02, 800, 2500, fade=False)
	fizz = shape(filt(white(n_of(0.6)), "hp", 4000), env(n_of(0.6), 0.02, 0.05, 1.5))
	return mix(gain(crunch, 1.0), at(0.25, gain(fizz, 0.35)), gain(thud(200, 80, 0.15), 0.5))


# -------------------------------------------------------------------------- output
def saturate(samples: list[float], drive: float) -> list[float]:
	"""Soft clip (tanh) after normalising: same peak, much fuller level."""
	top = max(1e-9, max(abs(s) for s in samples))
	k = math.tanh(drive)
	return [math.tanh(drive * s / top) / k for s in samples]


def write(path: str, samples: list[float], peak: float) -> None:
	top = max(1e-9, max(abs(s) for s in samples))
	g = peak / top
	with wave.open(path, "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(RATE)
		w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * g)) * 32767)) for s in samples))


def sounds() -> dict[str, list]:
	"""id -> list of builders (one per variant)."""
	out: dict[str, list] = {}
	for body in ("girl", "boy"):
		for event, count in (("attack", 4), ("hurt", 3), ("death", 2)):
			out["voice_%s_%s" % (body, event)] = [lambda b=body, e=event, v=v: hero(b, e, v) for v in range(count)]
	for wid in ("stick", "sword", "spear", "axe", "hammer", "staff"):
		for kind in ("swing", "hit"):
			out["weapon_%s_%s" % (wid, kind)] = [lambda w=wid, k=kind, v=v: weapon(w, k, v) for v in range(2)]
	for kind in ("bandit", "skeleton", "goblin", "orc", "slime", "beetle"):
		for ev, count in (("hit", 3), ("die", 2)):
			out["enemy_%s_%s" % (kind, ev)] = [lambda k=kind, e=ev, v=v: enemy(k, e, v) for v in range(count)]
	return out


def main() -> int:
	global rng
	os.makedirs(OUT_DIR, exist_ok=True)
	table: dict[str, list[str]] = {}
	for sid, builders in sounds().items():
		fam = sid.rsplit("_", 1)[1]
		paths = []
		for v, build in enumerate(builders):
			rng = random.Random(zlib.crc32(("%s:%d" % (sid, v)).encode()))
			samples = build()
			if fam in VOICE:
				samples = saturate(samples, VOICE_DRIVE)
			length = len(samples) / RATE
			assert length <= MAX_LEN[fam], "%s_%d is %.2f s (max %.2f)" % (sid, v, length, MAX_LEN[fam])
			name = "%s_%d.wav" % (sid, v)
			write(os.path.join(OUT_DIR, name), samples, PEAK[fam])
			paths.append("res://audio/combat/" + name)
		table[sid] = paths + KEPT.get(sid, [])
		print("✅ %s: %d variants" % (sid, len(table[sid])))
	lines = [
		"class_name CombatBank",
		"extends RefCounted",
		"## Generated by tools/audio_build/build_combat.py: do not edit. Combat sound id ->",
		"## its variants (voice_<body>_<event>, weapon_<id>_<swing|hit>, enemy_<kind>_<hit|die>).",
		"",
		"const SOUNDS := {",
	]
	for sid, paths in table.items():
		lines.append('\t"%s": [%s],' % (sid, ", ".join('"%s"' % p for p in paths)))
	lines.append("}")
	with open(BANK, "w", encoding="utf-8", newline="\n") as fh:
		fh.write("\n".join(lines) + "\n")
	print("✅ wrote %s" % os.path.relpath(BANK, ROOT))
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
