#!/usr/bin/env python3
"""Builds the clickable overview of every merge (heroes and spells) from the game itself.

    python3 tools/merge_overview/build.py <output.html>

Needs godot and xvfb-run on the PATH, and Pillow. Run it again after a change to the heroes, spells or
art: everything on the page, the to-do list included, is read from data/ and art/. The result is a
single file with the pictures inside, which opens in any browser.
"""
import base64, json, os, shutil, subprocess, sys, tempfile
from datetime import date
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
DIRECTIONS = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
SHEETS = ["walk", "attack", "cast"]
FILM_FRAMES = 12
ICON = 96
## Effects that were made with PixelLab: ids of merge skills (hero id) and of element pairs (fx name,
## or the element for two equal ones). Every other effect is a dummy that still has to be made.
PIXELLAB_FX: set[str] = set()
PIXELLAB_CARDS: set[str] = set()
## A merged look that shares more than this part of its pixels with the normal look hardly shows the merge.
ALIKE = 0.6


def godot(*args, display=False):
    command = ["godot", "--path", GAME, *args]
    command = ["xvfb-run", "-a", *command] if display else [*command[:1], "--headless", *command[1:]]
    done = subprocess.run(command, capture_output=True, text=True)
    if done.returncode or "SCRIPT ERROR" in done.stderr:
        sys.exit(done.stdout + done.stderr)


def picture(*path):
    file = os.path.join(GAME, *path)
    return Image.open(file).convert("RGBA") if os.path.exists(file) else None


def alike(a, b):
    """Part of the pixels of the merged look `b` that are the same in the normal look, at the best fit."""
    size = max(a.width, a.height, b.width, b.height)
    def padded(image):
        out = Image.new("RGBA", (size + 12, size + 12))
        out.paste(image, ((out.width - image.width) // 2, (out.height - image.height) // 2))
        return out
    a, b = padded(a).load(), padded(b)
    solid = [(x, y, b.getpixel((x, y))) for y in range(6, size + 6) for x in range(6, size + 6) if b.getpixel((x, y))[3] > 128]
    best = 0
    for dx in range(-4, 5):
        for dy in range(-4, 5):
            same = 0
            for x, y, p in solid:
                q = a[x + dx, y + dy]
                same += q[3] > 128 and abs(p[0] - q[0]) + abs(p[1] - q[1]) + abs(p[2] - q[2]) < 60
            best = max(best, same)
    return best / max(1, len(solid))


def hero_sheet(base, look, out):
    """One picture per look: row 0 = normal and merged, then walk, attack and cast facing the viewer."""
    rows = [[picture(base, "south.png"), picture(look, "south.png")]]
    for name in SHEETS:
        sheet = picture(look, name + ".png")
        size = sheet.width // 8 if sheet else 0
        rows.append([sheet.crop((i * size, 0, (i + 1) * size, size)) for i in range(8)] if sheet else [])
    cell = max(p.width for row in rows for p in row if p)
    page = Image.new("RGBA", (cell * 8, cell * len(rows)))
    for y, row in enumerate(rows):
        for x, frame in enumerate(row):
            if frame:
                page.paste(frame, (x * cell + (cell - frame.width) // 2, y * cell + (cell - frame.height) // 2))
    page.save(out, lossless=True)
    return cell


def main(out):
    with tempfile.TemporaryDirectory() as tmp:
        art = tmp + "/art"
        os.mkdir(art)
        build(out, tmp, art)


def build(out, tmp, art):
    godot("-s", "tools/merge_overview/export.gd", "--", tmp + "/data.json")
    with open(tmp + "/data.json") as file:
        data = json.load(file)
    godot("--fixed-fps", "60", "-s", "tools/merge_overview/film_fx.gd", "--", tmp + "/fx", display=True)
    for combo in data["combos"]:
        strip = Image.new("RGB", (140 * FILM_FRAMES, 150))
        for n in range(FILM_FRAMES):
            strip.paste(Image.open(f"{tmp}/fx/{combo['fx']}_{n:02d}.png").convert("RGB").resize((140, 150)), (n * 140, 0))
        strip.save(f"{art}/fx_{combo['fx']}.webp", quality=82)
        combo["done"] = combo["fx"] in PIXELLAB_FX

    for hero in data["heroes"]:
        base = hero.pop("dir")
        look = base + "/hybrid"
        full = os.path.join(GAME, look)
        have = set(os.listdir(full)) if os.path.isdir(full) else set()
        hero["have"] = {"look": all(d + ".png" in have for d in DIRECTIONS), **{s: s + ".png" in have for s in SHEETS},
            "portrait": "portrait.png" in have, "fx": hero["id"] in PIXELLAB_FX}
        hero["cell"] = hero_sheet(base, look, f"{art}/{hero['id']}.webp")
        # A look of its own per hero it merges with: hybrid/<id of that hero>/.
        hero["looks"] = {}
        for part in sorted(have):
            if os.path.isdir(os.path.join(full, part)):
                hero["looks"][part] = hero_sheet(base, f"{look}/{part}", f"{art}/{hero['id']}__{part}.webp")
        normal, merged = picture(base, "south.png"), picture(look, "south.png")
        hero["alike"] = round(alike(normal, merged), 2) if merged else 1
        hero["weak"] = hero["alike"] > ALIKE
        picture(base, "portrait.png").save(f"{art}/{hero['id']}_face.webp", quality=88)
        if hero["have"]["portrait"]:
            picture(look, "portrait.png").save(f"{art}/{hero['id']}_merged.webp", quality=88)

    columns = 12
    atlas = Image.new("RGBA", (columns * ICON, -(-len(data["spells"]) // columns) * ICON))
    for i, spell in enumerate(data["spells"]):
        image = picture(spell.pop("art"))
        if image:
            image.thumbnail((ICON, ICON))
            atlas.paste(image, (i % columns * ICON + (ICON - image.width) // 2, i // columns * ICON + (ICON - image.height) // 2))
    atlas.save(art + "/spells.webp", quality=85)
    for element in ["fire", "water", "earth", "lightning", "light", "dark"]:
        shutil.copy(f"{GAME}/art/cards/icon_{element}.png", f"{art}/icon_{element}.png")
    data["fx_done"], data["cards_done"] = sorted(PIXELLAB_FX), sorted(PIXELLAB_CARDS)
    commit = subprocess.run(["git", "-C", GAME, "log", "-1", "--format=%h"], capture_output=True, text=True).stdout.strip()
    data["made"] = f"{date.today():%d-%m-%Y}, versie {commit}"
    pictures = {}
    for name in sorted(os.listdir(art)):
        with open(f"{art}/{name}", "rb") as file:
            stem, kind = os.path.splitext(name)
            pictures[stem] = f"data:image/{kind[1:]};base64," + base64.b64encode(file.read()).decode()
    script = "".join(f"const {name} = {json.dumps(value, ensure_ascii=False, indent=1).replace('</', '<' + chr(92) + '/')};\n"
        for name, value in [("DATA", data), ("ART", pictures)])
    with open(HERE + "/page.html") as file:
        page = file.read()
    with open(out, "w") as file:
        file.write(page.replace("/*DATA*/", script))
    for hero in data["heroes"]:
        print(f"{hero['name']:18} alike {hero['alike']:.2f}  missing: {[k for k, v in hero['have'].items() if not v]}")


if __name__ == "__main__":
    main(os.path.abspath(sys.argv[1])) if len(sys.argv) == 2 else sys.exit(__doc__)
