"""build_story_maps.py — story mode regions from ASCII maps (docs/story_mode/PLAN.md §5).

    py tools/story_build/build_story_maps.py            # write every region
    py tools/story_build/build_story_maps.py --check    # exit 1 if a scene is stale or a map is invalid
    py tools/story_build/build_story_maps.py dunmire    # one region

Reads tools/story_build/maps/<id>.txt and writes story/levels/<id>.tscn plus
story/npcs/<conversation>.tres for every NPC it places. Both are GENERATED:
edit the map, never the outputs.

It reuses the arena builder's tileset knowledge (tools/arena_build/build_arenas.py:
the grass-01 "Path" terrain, plain grass variants, the cliff ring) but with
story rules: any size, the cliff ring on the border, exits, NPCs, monsters,
interactables, spawn markers, and a check that every placed thing is
reachable from the spawn. Arena outputs are untouched.

Map file:
    name: Dunmire                 root node name (never EndlessHorde / Training)
    region: Dunmire               HUD title
    music: story_village          StoryLevel.level_music
    enter: dunmire_enter          StoryLines script run on arrival ("" = none)
    tint: 0.95 0.82 0.6           ground modulate
    look: true                    offer the look screen on first visit
    panel: dunmire                talk picture (story/panels/bg_<panel>.png, build_story_panels.py)
    backdrop: meadow              battle backdrop (story/panels/battle_<backdrop>.png)
    legend:
    H = reed_hut                  a prop from Props.png or StoryProps.png
    p = stones on_dirt            "on_dirt": the cell underneath is dirt
    entities:
    spawn 10 8
    npc Hesk 6 5 hesk hesk [wander]                name x y conversation sheet
    npc Smith 6 5 smith @res://npc/sprites/npc_sprite.png   (old 40x64 sheet)
    monster 12 6 slime_one [persist=id] [flag=f] [after=script]
    interact RestFire 8 9 rest Rest [prop=campfire] [badge=fire:Rest] [block=24x14]
    exit ExitEast 29 7 1 3 res://story/levels/reedway.tscn WestGate [gate=flag] [hint=Not_yet]
    marker WestGate 2 8
    building well 12 6                             a kingdom plot (StoryBuilding)
  Any entity can take if=flag / ifnot=flag: it is only there while that
  story flag is (not) set (StoryLevel.apply_conditionals).
    map:
    ####...
"""
from __future__ import annotations

import base64
import os
import struct
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "arena_build"))
sys.path.insert(0, HERE)
import build_arenas as BA  # noqa: E402  (tileset tables only; its main() is not run)
from build_props import PROPS  # noqa: E402
from build_story_props import STORY_PROPS  # noqa: E402

MAPS_DIR = os.path.join(HERE, "maps")
LEVELS_DIR = os.path.join(ROOT, "story", "levels")
NPCS_DIR = os.path.join(ROOT, "story", "npcs")
TILE = 32
FORBIDDEN_ROOTS = {"EndlessHorde", "Training", "Camp"}


def fmt(v):
    s = f"{float(v):.4f}".rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def parse(path):
    m = {"id": os.path.splitext(os.path.basename(path))[0], "legend": {}, "grid": [], "entities": [],
         "music": "meadow", "enter": "", "region": "", "tint": "1 1 1", "look": "false",
         "panel": "", "backdrop": ""}
    mode = None
    for raw in open(path, encoding="utf-8"):
        line = raw.rstrip("\n")
        if mode == "map":
            if line.strip():
                m["grid"].append(line)
            continue
        if line.startswith("//") or not line.strip():
            continue
        s = line.strip()
        if s in ("legend:", "entities:", "map:"):
            mode = s[:-1]
            continue
        if mode == "legend" and "=" in s:
            ch, rest = s.split("=", 1)
            parts = rest.split()
            m["legend"][ch.strip()] = (parts[0], "on_dirt" in parts[1:])
            continue
        if mode == "entities":
            m["entities"].append(s.split())
            continue
        if ":" in s:
            k, v = s.split(":", 1)
            m[k.strip()] = v.strip()
    m["tint"] = tuple(float(v) for v in m["tint"].split())
    return m


def prop_info(name):
    if name in STORY_PROPS:
        f, solid, w, flat = STORY_PROPS[name]
        return "story", f, solid, w, flat
    if name in PROPS:
        f, solid, w, flat = PROPS[name]
        return "arena", f, solid, w, flat
    return None


def wall_tile(x, y, W, H):
    mid = 11 + (x % 3)
    if y == 0:
        return (10, 4) if x == 0 else (14, 4) if x == W - 1 else (mid, 4)
    if y == H - 2:
        return (10, 6) if x == 0 else (14, 6) if x == W - 1 else (mid, 6)
    if y == H - 1:
        return (10, 7) if x == 0 else (14, 7) if x == W - 1 else (mid, 7)
    return (10, 5) if x == 0 else (14, 5)


def layout(m):
    errors = []
    g = m["grid"]
    H = len(g)
    W = max((len(r) for r in g), default=0)
    if H < 8 or W < 10:
        return None, [f"map too small: {W}x{H}"]
    if any(len(r) != W for r in g):
        errors.append(f"ragged rows: widths {sorted({len(r) for r in g})}")
        return None, errors
    is_perim = lambda x, y: x in (0, W - 1) or y in (0, H - 2, H - 1)
    ch = lambda x, y: g[y][x]
    for y in range(H):
        for x in range(W):
            c = ch(x, y)
            if c not in "#.:" and c not in m["legend"]:
                errors.append(f"unknown character {c!r} at {x},{y}")
            if is_perim(x, y) and c != "#":
                errors.append(f"border not sealed at {x},{y}")
            if not is_perim(x, y) and c == "#":
                errors.append(f"stray wall at {x},{y} (use props inside)")
    if errors:
        return None, errors

    def is_dirt(x, y):
        if not (0 <= x < W and 0 <= y < H):
            return False
        c = ch(x, y)
        return c == ":" or (c in m["legend"] and m["legend"][c][1])

    props, seen = [], set()
    for y in range(H):
        for x in range(W):
            c = ch(x, y)
            if c in m["legend"] and (x, y) not in seen:
                name = m["legend"][c][0]
                info = prop_info(name)
                if info is None:
                    errors.append(f"legend {c!r}: unknown prop {name!r}")
                    continue
                sheet, frame, solid, w, flat = info
                span = [(x + k, y) for k in range(w)]
                if any(not (0 <= sx < W) or ch(sx, sy) != c for sx, sy in span):
                    errors.append(f"{name} at {x},{y} needs {w} cells of {c!r}")
                    continue
                seen.update(span)
                props.append({"name": name, "x": x, "y": y, "w": w, "frame": frame, "solid": solid,
                              "flat": flat, "sheet": sheet})
    cells = []
    for y in range(H):
        for x in range(W):
            if is_perim(x, y):
                ax, ay = wall_tile(x, y, W, H)
            elif is_dirt(x, y):
                n = lambda dx, dy: is_dirt(x + dx, y + dy)
                bits = {d for d, (dx, dy) in {"N": (0, -1), "E": (1, 0), "S": (0, 1), "W": (-1, 0)}.items() if n(dx, dy)}
                for d, (dx, dy), a, b in (("NE", (1, -1), "N", "E"), ("NW", (-1, -1), "N", "W"),
                                          ("SE", (1, 1), "S", "E"), ("SW", (-1, 1), "S", "W")):
                    if a in bits and b in bits and n(dx, dy):
                        bits.add(d)
                ax, ay = BA.blob_tile(bits, (x, y))
            else:
                h = (x * 73856093 ^ y * 19349663 ^ len(m["id"]) * 83492791) & 0xFFFF
                pool = BA.PLAIN
                ax, ay = pool[(h >> 4) % len(pool)]
            cells.append((x, y, ax, ay))
    blocked = {(x, y) for x, y, ax, ay in cells if (ax, ay) in BA.PHYS}
    for p in props:
        if p["solid"]:
            blocked.update((p["x"] + k, p["y"]) for k in range(p["w"]))
    return {"W": W, "H": H, "cells": cells, "props": props, "blocked": blocked}, errors


def entities(m, lay):
    """Parsed entity dicts + validation errors (reachability from spawn)."""
    errors, out = [], []
    spawn = None
    for parts in m["entities"]:
        kind = parts[0]
        opts = {}
        pos = []
        for p in parts[1:]:
            if "=" in p:
                k, v = p.split("=", 1)
                opts[k] = v
            else:
                pos.append(p)
        e = {"kind": kind, "opts": opts, "args": pos}
        try:
            if kind == "spawn":
                e["x"], e["y"] = int(pos[0]), int(pos[1])
                spawn = (e["x"], e["y"])
            elif kind == "building":
                e["name"] = pos[0]
                e["x"], e["y"] = int(pos[1]), int(pos[2])
            elif kind in ("npc", "interact", "marker"):
                e["name"] = pos[0]
                e["x"], e["y"] = int(pos[1]), int(pos[2])
            elif kind == "monster":
                e["x"], e["y"] = int(pos[0]), int(pos[1])
                e["encounter"] = pos[2]
            elif kind == "exit":
                e["name"] = pos[0]
                e["x"], e["y"], e["w"], e["h"] = (int(v) for v in pos[1:5])
                e["target"], e["marker"] = pos[5], pos[6] if len(pos) > 6 else ""
            else:
                errors.append(f"unknown entity {kind!r}")
                continue
        except (IndexError, ValueError):
            errors.append(f"bad entity line: {' '.join(parts)}")
            continue
        out.append(e)
    if spawn is None:
        errors.append("no spawn")
        return out, errors
    W, H, blocked = lay["W"], lay["H"], set(lay["blocked"])
    # NPC / interactable cells block movement too.
    solid_entities = {(e["x"], e["y"]) for e in out if e["kind"] in ("npc",)}
    if spawn in blocked:
        errors.append(f"spawn {spawn} is blocked")
    seen = {spawn}
    q = deque([spawn])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 < n[0] < W - 1 and 0 < n[1] < H - 2 and n not in blocked and n not in seen:
                seen.add(n)
                q.append(n)
    for e in out:
        if e["kind"] == "exit":
            cells = [(e["x"] + i, e["y"] + j) for i in range(e["w"]) for j in range(e["h"])]
            near = {(cx + dx, cy + dy) for cx, cy in cells for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))}
            if not (near & seen):
                errors.append(f"exit {e['name']} not reachable")
        elif e["kind"] in ("npc", "interact", "monster", "marker", "building"):
            p = (e["x"], e["y"])
            near = {(p[0] + dx, p[1] + dy) for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))}
            if not (near & seen):
                errors.append(f"{e['kind']} {e.get('name', e.get('encounter'))} at {p} not reachable")
    _ = solid_entities
    return out, errors


def tile_data(cells):
    out = bytearray(b"\x00\x00")
    for x, y, ax, ay in cells:
        out += struct.pack("<HHHHHH", x, y, 0, ax, ay, 0)
    return base64.b64encode(bytes(out)).decode()


def npc_resource(conv, name, sheet):
    """story/npcs/<conv>.tres text (NPCResource)."""
    old_style = sheet.startswith("@")
    sprite = sheet[1:] if old_style else f"res://npc/sprites/hero_style/{sheet}.png"
    portrait = "" if old_style else f"res://npc/sprites/portraits/{sheet}_portrait.png"
    lines = ['[gd_resource type="Resource" script_class="NPCResource" load_steps=4 format=3]', "",
             '[ext_resource type="Script" path="res://npc/scripts/npc_resource.gd" id="1_res"]',
             f'[ext_resource type="Texture2D" path="{sprite}" id="2_sprite"]']
    if portrait:
        lines.append(f'[ext_resource type="Texture2D" path="{portrait}" id="3_portrait"]')
    lines += ["", "[resource]", 'script = ExtResource("1_res")', f'npc_name = "{name}"',
              'sprite = ExtResource("2_sprite")']
    if portrait:
        lines.append('portrait = ExtResource("3_portrait")')
    lines += [f'conversation_id = "{conv}"',
              'metadata/generated_from = "tools/story_build/build_story_maps.py - edit the map, not this file"', ""]
    return "\n".join(lines)


def scene_text(m, lay, ents):
    W, H = lay["W"], lay["H"]
    root = m.get("name", m["id"].capitalize()).replace(" ", "")
    ext = [("Script", "res://story/levels/story_level.gd", "1_level"),
           ("PackedScene", "res://tile_maps/grass_background.tscn", "2_bg"),
           ("PackedScene", "res://tile_maps/grass-01.tscn", "3_ground"),
           ("Texture2D", "res://props/Sprites/Props.png", "4_props"),
           ("Texture2D", "res://story/props/StoryProps.png", "5_story_props"),
           ("PackedScene", "res://levels/player_spawn.tscn", "6_spawn"),
           ("PackedScene", "res://touch_controls/Scene/touch_controls.tscn", "7_touch"),
           ("PackedScene", "res://touch_controls/Scene/pause_button.tscn", "8_pause"),
           ("Script", "res://story/world/story_monster.gd", "9_monster"),
           ("Script", "res://story/world/story_interactable.gd", "10_interact"),
           ("Script", "res://story/world/story_exit.gd", "11_exit"),
           ("Script", "res://story/kingdom/story_building.gd", "15_building"),
           ("PackedScene", "res://npc/npc_hero_style.tscn", "12_npc_hero"),
           ("PackedScene", "res://npc/npc.tscn", "13_npc_old"),
           ("PackedScene", "res://npc/npc_behavior_wander.tscn", "14_wander")]
    npc_res = {}
    for e in ents:
        if e["kind"] == "npc":
            conv = e["args"][3]
            rid = f"n_{conv}"
            npc_res[conv] = rid
            ext.append(("Resource", f"res://story/npcs/{conv}.tres", rid))
    tint = ", ".join(fmt(v) for v in m["tint"])
    lines = [f"[gd_scene load_steps={len(ext) + 2} format=3]", ""]
    for t, p, i in ext:
        lines.append(f'[ext_resource type="{t}" path="{p}" id="{i}"]')
    lines += ["", '[sub_resource type="RectangleShape2D" id="Rect_w1"]', "size = Vector2(28, 24)", "",
              '[sub_resource type="RectangleShape2D" id="Rect_w2"]', "size = Vector2(60, 24)", "",
              f'[node name="{root}" type="Node2D"]', "y_sort_enabled = true", 'script = ExtResource("1_level")',
              f'offer_look_screen = {"true" if m["look"] == "true" else "false"}',
              f'level_music = &"{m["music"]}"', f'enter_script = "{m["enter"]}"',
              f'region_name = "{m.get("region", root)}"',
              *([f'default_panel = "{m["panel"]}"'] if m["panel"] else []),
              *([f'battle_backdrop = "{m["backdrop"]}"'] if m["backdrop"] else []),
              f'metadata/generated_from = "tools/story_build/maps/{m["id"]}.txt (build_story_maps.py) - edit the map, not this file"', "",
              '[node name="GrassBackground" parent="." instance=ExtResource("2_bg")]', f"modulate = Color({tint}, 1)", "",
              '[node name="Ground" parent="." instance=ExtResource("3_ground")]', f"modulate = Color({tint}, 1)",
              f'tile_map_data = PackedByteArray("{tile_data(lay["cells"])}")', "",
              '[node name="Blockers" type="StaticBody2D" parent="."]', "collision_layer = 16", "collision_mask = 0", ""]
    for p in lay["props"]:
        if not p["solid"]:
            continue
        cx = p["x"] * TILE + p["w"] * TILE / 2
        cy = p["y"] * TILE + 18
        lines += [f'[node name="{p["name"]}_{p["x"]:02d}_{p["y"]:02d}" type="CollisionShape2D" parent="Blockers"]',
                  f"position = Vector2({fmt(cx)}, {fmt(cy)})", f'shape = SubResource("Rect_w{p["w"]}")', ""]
    lines += ['[node name="Decor" type="Node2D" parent="."]', "y_sort_enabled = true", ""]
    for p in lay["props"]:
        cx = p["x"] * TILE + p["w"] * TILE / 2
        tex = "5_story_props" if p["sheet"] == "story" else "4_props"
        if p["flat"]:
            pos, off = (cx, p["y"] * TILE), None
        else:
            pos, off = (cx, p["y"] * TILE + 16), (0, -16)
        lines += [f'[node name="{p["name"]}_{p["x"]:02d}_{p["y"]:02d}" type="Sprite2D" parent="Decor"]',
                  f"position = Vector2({fmt(pos[0])}, {fmt(pos[1])})", f'texture = ExtResource("{tex}")']
        if off:
            lines.append(f"offset = Vector2({fmt(off[0])}, {fmt(off[1])})")
        lines += ["hframes = 16", "vframes = 3", f"frame = {p['frame']}", ""]
    centre = lambda e: (e["x"] * TILE + TILE / 2, e["y"] * TILE + TILE / 2)
    for e in ents:
        k, o = e["kind"], e["opts"]
        start = len(lines)
        if k == "spawn":
            x, y = centre(e)
            lines += ['[node name="PlayerSpawn" parent="." instance=ExtResource("6_spawn")]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", ""]
        elif k == "marker":
            x, y = centre(e)
            lines += [f'[node name="{e["name"]}" type="Marker2D" parent="." groups=["story_spawn"]]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", ""]
        elif k == "npc":
            x, y = centre(e)
            conv, sheet = e["args"][3], e["args"][4]
            scene = "13_npc_old" if sheet.startswith("@") else "12_npc_hero"
            lines += [f'[node name="{e["name"]}" parent="." instance=ExtResource("{scene}")]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", f'npc_resource = ExtResource("{npc_res[conv]}")', ""]
            if "wander" in e["args"][5:]:
                lines += [f'[node name="NpcWanderBehavior" parent="{e["name"]}" instance=ExtResource("14_wander")]', ""]
        elif k == "monster":
            x, y = centre(e)
            name = o.get("persist", "") or f"Monster_{e['x']:02d}_{e['y']:02d}"
            lines += [f'[node name="{name[0].upper() + name[1:]}" type="CharacterBody2D" parent="."]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", 'script = ExtResource("9_monster")',
                      f'encounter = "{e["encounter"]}"']
            if "persist" in o:
                lines.append(f'persist_id = "{o["persist"]}"')
            if "flag" in o:
                lines.append(f'requires_flag = "{o["flag"]}"')
            if "after" in o:
                lines.append(f'after_script = "{o["after"]}"')
            lines.append("")
        elif k == "interact":
            x, y = centre(e)
            script_id, verb = e["args"][3], e["args"][4].replace("_", " ")
            lines += [f'[node name="{e["name"]}" type="Node2D" parent="."]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", 'script = ExtResource("10_interact")',
                      f'script_id = "{script_id}"', f'verb = "{verb}"']
            if "prop" in o:
                sheet, frame, *_r = prop_info(o["prop"])
                path = "res://story/props/StoryProps.png" if sheet == "story" else "res://props/Sprites/Props.png"
                lines += [f'sheet = "{path}"', f"frame = {frame}"]
            if "block" in o:
                bw, bh = o["block"].split("x")
                lines.append(f"block_size = Vector2({bw}, {bh})")
            if "badge" in o:
                icon, word = o["badge"].split(":", 1)
                lines += [f'badge_icon = "{icon}"', f'badge_word = "{word.replace("_", " ")}"']
            lines.append("")
        elif k == "building":
            x, y = centre(e)
            lines += [f'[node name="Plot_{e["name"]}" type="Node2D" parent="."]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", 'script = ExtResource("15_building")',
                      f'building = "{e["name"]}"', ""]
        elif k == "exit":
            x = e["x"] * TILE + e["w"] * TILE / 2
            y = e["y"] * TILE + e["h"] * TILE / 2
            lines += [f'[node name="{e["name"]}" type="Area2D" parent="."]',
                      f"position = Vector2({fmt(x)}, {fmt(y)})", 'script = ExtResource("11_exit")',
                      f'target = "{e["target"]}"', f'marker = "{e["marker"]}"',
                      f"size = Vector2({e['w'] * TILE}, {e['h'] * TILE})"]
            if "gate" in o:
                lines.append(f'gate_flag = "{o["gate"]}"')
            if "hint" in o:
                lines.append(f'gate_hint = "{o["hint"].replace("_", " ")}"')
            lines.append("")
        if ("if" in o or "ifnot" in o) and len(lines) > start:
            meta = []
            if "if" in o:
                meta.append(f'metadata/story_if = "{o["if"]}"')
            if "ifnot" in o:
                meta.append(f'metadata/story_ifnot = "{o["ifnot"]}"')
            blank = lines.index("", start)
            lines[blank:blank] = meta
    lines += ['[node name="TouchControls" parent="." instance=ExtResource("7_touch")]', "",
              '[node name="PauseButton" parent="." instance=ExtResource("8_pause")]', ""]
    return "\n".join(lines)


def build(map_id, check):
    m = parse(os.path.join(MAPS_DIR, map_id + ".txt"))
    root = m.get("name", "").replace(" ", "")
    lay, errors = layout(m)
    if lay is None:
        return [f"{map_id}: {e}" for e in errors]
    ents, e2 = entities(m, lay)
    errors += e2
    if root in FORBIDDEN_ROOTS:
        errors.append(f"root name {root!r} is reserved")
    if errors:
        return [f"{map_id}: {e}" for e in errors]
    outputs = {os.path.join(LEVELS_DIR, map_id + ".tscn"): scene_text(m, lay, ents)}
    for e in ents:
        if e["kind"] == "npc":
            conv, sheet = e["args"][3], e["args"][4]
            outputs[os.path.join(NPCS_DIR, conv + ".tres")] = npc_resource(conv, e["name"], sheet)
    problems = []
    for path, text in outputs.items():
        if check:
            if not os.path.exists(path) or open(path, encoding="utf-8").read() != text:
                problems.append(f"{map_id}: stale {os.path.relpath(path, ROOT)}")
        else:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
    if not check:
        print(f"wrote {map_id} ({lay['W']}x{lay['H']}, {len(lay['props'])} props, {len(ents)} entities)")
    return problems


def main():
    check = "--check" in sys.argv
    ids = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not ids:
        ids = sorted(os.path.splitext(f)[0] for f in os.listdir(MAPS_DIR) if f.endswith(".txt"))
    problems = []
    for i in ids:
        problems += build(i, check)
    for p in problems:
        print("STALE" if "stale" in p else "ERROR", p)
    if check and not problems:
        print(f"ok: {len(ids)} story maps up to date")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
