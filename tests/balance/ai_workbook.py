"""python3 tests/balance/ai_workbook.py FOLDER OUT.xlsx [VERSION]
One spreadsheet about the whole balance that another AI model can read: rules in plain words, formulas, every number of
the game and the runs of the test bot. FOLDER holds what ai_measure.py wrote. The texts are in docs/ai_balance_text.json,
the assignment for the models in docs/ai_balance_prompt.md. Every sheet is a flat table with its header in row 1.
Recalculate the file afterwards (LibreOffice), so the formulas of ENEMY_CURVE have values."""
import json
import os
import re
import statistics
import subprocess
import sys
import tempfile
from collections import defaultdict
from glob import glob

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT = os.path.abspath(os.path.dirname(__file__) + "/../..")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ai_measure import TESTS  # noqa: E402

ELEMENTS = ["", "Water", "Earth", "Fire", "Dark", "Light", "Lightning"]
KINDS = ["Normal", "Elite", "Boss"]
PLAYERS = ["warrior", "mage"]
HIDDEN = ("art", "icon", "flavor_text", "fx", "figure", "portrait", "big_art", "setup_background", "card_look", "sort_order")


def export_content():
    folder = tempfile.mkdtemp()
    subprocess.run(["godot", "--headless", "--path", ROOT, "-s", "scripts/dev/content_json_cli.gd", "--", "export", folder],
                   check=True, capture_output=True, timeout=120)
    with open(folder + "/wisphalo_content.json") as file:
        return json.load(file)


def tidy(value):
    """Floats of 32 bits (1.20000004768372) as they were written, however deep."""
    if isinstance(value, float):
        return round(value, 5)
    if isinstance(value, list):
        return [tidy(v) for v in value]
    return {k: tidy(v) for k, v in value.items()} if isinstance(value, dict) else value


def text(value):
    """A cell: lists of plain values become "a | b", anything deeper compact JSON."""
    value = tidy(value)
    if isinstance(value, list) and all(not isinstance(v, (list, dict)) for v in value):
        return " | ".join(str(v) for v in value)
    if isinstance(value, (list, dict)):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    return value


def quartile(values, share):
    ordered = sorted(values)
    return ordered[min(int(len(ordered) * share), len(ordered) - 1)]


def error(share, count):
    return round((share * (1 - share) / count) ** 0.5, 3) if count else None


class Book:
    def __init__(self):
        self.book = Workbook()
        self.book.remove(self.book.active)
        self.index = []

    def sheet(self, name, about, header, rows, widths=None):
        sheet = self.book.create_sheet(name)
        sheet.append(header)
        for row in rows:
            sheet.append([text(v) for v in row])
        for cell in sheet[1]:
            cell.font = Font(name="Arial", size=10, bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor="2F3E5C")
        for line in sheet.iter_rows(min_row=2):
            for cell in line:
                cell.font = Font(name="Arial", size=10)
                if isinstance(cell.value, str) and len(cell.value) > 60:
                    cell.alignment = Alignment(wrap_text=True, vertical="top")
                else:
                    cell.alignment = Alignment(vertical="top")
                if isinstance(cell.value, (float, int)) and re.search(r"share|rate|error", str(header[cell.column - 1])):
                    cell.number_format = "0.0%"
        for i, title in enumerate(header):
            longest = max([len(str(title))] + [len(str(text(r[i]))) for r in rows[:200] if r[i] is not None])
            sheet.column_dimensions[get_column_letter(i + 1)].width = min(max(longest + 2, 9), 70)
        sheet.freeze_panes = "B2"
        if rows:
            sheet.auto_filter.ref = sheet.dimensions
        self.index.append([name, len(rows), about])
        return sheet


def rule_rows(rules):
    """Every number of GameRules, lists split per entry, with the comment from the script."""
    about, comment, last = {}, [], ""
    for line in open(ROOT + "/scripts/data/game_rules.gd"):
        found = re.match(r"@export var (\w+)", line)
        if line.startswith("## "):
            comment.append(line[3:].strip())
        elif found:
            about[found[1]] = " ".join(comment) or f"Goes with {last}."
            last = found[1] if comment else last
            comment = []
        else:
            comment = []
    rows = []
    for key, value in rules.items():
        if key.startswith("_") or key.startswith("charm") or key in ("act_names", "eternal_bosses", "victory_gems", "mult_hp_eternal", "eternal_scaling"):
            continue
        if isinstance(value, list) and value and not isinstance(value[0], (list, dict)):
            for i, entry in enumerate(value):
                rows.append([f"{key}[{i + 1}]", entry, about.get(key, "")])
        else:
            rows.append([key, value, about.get(key, "")])
    return rows


def add_curve(out, rows, classes):
    """Enemy growth per world and floor as live formulas on RULES."""
    at = {row[0]: f"RULES!$B${i + 2}" for i, row in enumerate(rows)}
    mage = next(c for c in classes if c["id"] == "mage")
    mage_hp, mage_attack = mage["enemy_hp_per_act"], mage["enemy_attack_per_act"]
    header = ["world", "floor", "enemy_scaling", "early_hp", "hp_x_normal_warrior", "hp_x_elite_warrior", "hp_x_boss_warrior",
              "hp_x_normal_mage", "hp_x_elite_mage", "hp_x_boss_mage", "attack_x_normal_warrior", "attack_x_elite_warrior", "attack_x_boss_warrior",
              "attack_x_normal_mage", "attack_x_elite_mage", "attack_x_boss_mage"]
    lines = []
    for world in (1, 2, 3):
        for floor in range(1, 11):
            row = len(lines) + 2
            early = at.get(f"early_hp[{floor}]", "1") if world == 1 else "1"
            hp = (f"$C{row}*{at[f'mult_hp_per_act[{world}]']}*(1+{at['enemy_hp_per_floor']})^($B{row}-1)*$D{row}")
            line = [world, floor, f"=1+{at['enemy_scaling_per_floor']}*(B{row}-1)+{at['enemy_scaling_per_act']}*(A{row}-1)", f"={early}"]
            kinds = [at["enemy_hp_factor"], at["elite_hp_factor"], at["boss_hp_factor"]]
            line += [f"={hp}*{kind}" for kind in kinds]
            line += [f"={hp}*{kind}*{mage_hp[world - 1]}" for kind in kinds]
            attack = f"$C{row}*{at[f'enemy_attack_per_act[{world}]']}*(1+{at['enemy_attack_per_floor']})^($B{row}-1)"
            kinds = [at["enemy_attack_factor"], at["elite_attack_factor"], at["boss_attack_factor"]]
            line += [f"={attack}*{kind}" for kind in kinds]
            line += [f"={attack}*{kind}*{mage_attack[world - 1]}" for kind in kinds]
            lines.append(line)
    sheet = out.sheet("ENEMY_CURVE", "What the base HP and attack of an enemy (ENEMIES) is multiplied by per world and floor, before its level (level_multipliers). "
                      "Live formulas: change a number in RULES and this follows. Bosses also x their hp_factor / attack_factor in BOSSES.", header, lines)
    for line in sheet.iter_rows(min_row=2, min_col=3):
        for cell in line:
            cell.number_format = "0.00"


def add_content(out, data):
    active = [h for h in data["heroes"] if not h["shelved"]]
    rows = []
    for hero in active:
        unit = hero["unit"]
        stats = [re.findall(r"\d+", line) for line in unit["_stats_per_level"]]
        merge = hero.get("merge_skill", {})
        rows.append([hero["id"], hero["display_name"], hero["rarity"], hero["element"], unit["hero_type"], unit["hero_class"], unit["_role"]]
                    + [int(s[0]) for s in stats] + [int(s[1]) for s in stats]
                    + [merge.get("display_name"), merge.get("_text_at_level_2")])
    out.sheet("HEROES", "The heroes in the game, HP and attack per level.", ["id", "name", "rarity", "element", "type", "class", "role"]
              + [f"hp_lv{i}" for i in range(1, 5)] + [f"attack_lv{i}" for i in range(1, 5)] + ["merge_skill", "merge_skill_text"], rows)
    rows = [[h["id"], h["element"], h["unit"]["hero_class"], s["_slot"], s["_level"], slot_type(s["_slot"]), 2 if s["_slot"] in (6, 10, 11, 14) else 1, s["name"], s["_text"]]
            for h in active for s in h["unit"]["skills"]]
    out.sheet("HERO_SKILLS", "The 16 skills of each hero. A hero uses 3 of the skills of its current level. Amounts are without Mult and Power.",
              ["hero", "element", "class", "slot", "hero_level", "card_type", "charge_turns", "name", "text"], rows)
    plain(out, "HERO_CLASSES", "The six classes the hero numbers come from. Changing a class changes all its heroes.", data["hero_classes"])
    rows = []
    for card in data["spells"] + data["player_cards"]:
        if card.get("shelved"):
            continue
        texts = card["_text_per_level"]
        rows.append([card["id"], card["display_name"], card.get("for_class", "both"), card["rarity"], card["element"], card.get("combo_type", "Chain"),
                     card.get("spell_group", ""), card["cost"], card["max_uses"], card.get("aim_shape", "Circle") if card.get("aim_radius") else "",
                     card.get("aim_radius", 0)] + texts + [card["effects"]])
    out.sheet("SPELLS", "All cards you can draw. max_uses 0 = no limit. aim_radius in cells: 0 = not aimed, 0.8 = one unit, 1.6 = 3x3, 3.7 = the whole side.",
              ["id", "name", "player", "rarity", "element", "card_type", "group", "energy", "max_uses", "aim_shape", "aim_radius",
               "text_lv1", "text_lv2", "text_lv3", "text_lv4", "effects_json"], rows)
    rows = [[c["id"], c["display_name"], c["rarity"], c["element"], "active" if c.get("effects") else "passive"] + c["_text_per_level"] for c in data["skill_cards"]]
    out.sheet("SKILL_CARDS", "Skills that go into the slots of a hero or of the player. They cost no energy.",
              ["id", "name", "rarity", "element", "kind", "text_lv1", "text_lv2", "text_lv3", "text_lv4"], rows)
    pools = {s: c["id"] for c in data["player_classes"] for s in c["skill_pool"]}
    rows = [[c["id"], c["display_name"], pools.get(c["id"], ""), c["element"], c.get("combo_type", "Chain")] + c["_text_per_level"][:3] for c in data["player_skills"]]
    out.sheet("PLAYER_SKILLS", "Own skills of the player (2 per run). Their level is the number of the world.",
              ["id", "name", "player", "element", "card_type", "text_world1", "text_world2", "text_world3"], rows)
    units = {u["id"]: u for u in data["totem_units"]}
    rows = [[c["id"], c["display_name"], c["rarity"], c["element"], c["cost"], c["min_act"], units[c["id"]]["max_hp"], units[c["id"]]["attack"],
             re.sub(r"\{(\w+)\}", lambda m: str(units[c["id"]].get("totem_values", {}).get(m[1], m[0])), units[c["id"]].get("totem_text", "")), units[c["id"]].get("totem_values", {})] for c in data["totems"] if not c["shelved"]]
    out.sheet("TOTEMS", "Pieces the Mage places on the board. HP and damage grow by totem_hp_per_act per world.",
              ["id", "name", "rarity", "element", "energy", "from_world", "hp", "attack", "text", "values_json"], rows)
    out.sheet("PERKS", "Choose 1 of 3 when something levels up.", ["id", "name", "heroes", "skill_cards", "spells", "text"],
              [[p["id"], p["display_name"], p["for_heroes"], p["for_items"], p["for_spells"], p["_text"]] for p in data["perks"]])
    out.sheet("RECIPES", "Secret recipes: four elements in the recipe slot. power = share of the four cards together that each target takes, before Mult.",
              ["id", "name", "player", "perfect_order", "hits_all", "power", "text", "other_fields_json"], recipe_rows())
    rows = [["combo", c["id"], c["display_name"], c["element_a"], c["element_b"], c["_text"]] for c in data["skill_combos"]]
    rows += [["bridge", c["id"], c["display_name"], c["element_a"], c["element_b"], c["_text"]] for c in data["bridges"]]
    out.sheet("COMBOS", "What two elements do together. combo = when a combo breaks and as a reaction; bridge = when a Bridge links them.",
              ["kind", "id", "name", "element_a", "element_b", "text"], rows)
    out.sheet("RELICS", "values_json holds the numbers to tune; names that start with cost_ are the drawback.",
              ["id", "name", "rarity", "warrior_only", "text", "values_json"],
              [[r["id"], r["display_name"], r["rarity"], r.get("needs_heroes", False), r["_text"], [e["values"] for e in r["effects"] if e.get("values")]] for r in data["relics"]])
    out.sheet("BUFF_TILES", "A tile on your half that helps the hero on it. The Warrior chooses 1 of 3 after a boss, tier = number of the boss.",
              ["id", "name", "zone", "tier", "text", "values_json"], [[t["id"], t["display_name"], t["zone"], t["tier"], t["_text"], t.get("values", {})] for t in data["buff_tiles"]])
    rows = []
    for enemy in data["enemies"]:
        mana = enemy.get("ability_mana", 0)
        rows.append([enemy["id"], enemy["display_name"], enemy["element"], enemy["max_hp"], enemy["attack"], enemy["attack_interval"], enemy["attack_range"],
                     enemy.get("crit_chance", 0), enemy.get("armor", 0), enemy.get("magic_resist", 0), enemy.get("magic_power", 0),
                     (2 if mana >= data["rules"]["heavy_ability_mana"] else 1) if mana else None, enemy.get("_ability_text", ""), enemy.get("on_hit_effects", [])])
    out.sheet("ENEMIES", "Base stats of the enemies. Multiply with ENEMY_CURVE and level_multipliers for a real fight.",
              ["id", "name", "element", "max_hp", "attack", "attack_interval", "attack_range", "crit", "armor", "magic_resist", "magic_power",
               "ability_turns", "ability", "on_hit_json"], rows)
    rows = []
    for fight in data["encounters"]:
        rule = fight.get("rule")
        rule = rule if isinstance(rule, str) else (rule or {}).get("id", "")
        rows.append([fight["id"], fight["display_name"], fight["kind"], fight["_main_element"], fight["min_act"], fight["min_floor"], fight["_text"], fight["gold_min"], fight["gold_max"], rule])
    out.sheet("ENCOUNTERS", "Which enemies stand together. Extra enemies come on top from world 2 on.",
              ["id", "name", "kind", "main_element", "from_world", "from_floor", "enemies", "gold_min", "gold_max", "boss_rule"], rows)
    rows = [[r["id"], r["display_name"], world + 1, r["hp_factors"][world], r["attack_factors"][world], fill(r["texts"][world], r["values"], world)]
            for r in data["boss_rules"] for world in range(3)]
    out.sheet("BOSSES", "The rule of each boss per world and what its HP and attack are multiplied by. ENCOUNTERS.boss_rule names the rule.",
              ["rule", "name", "world", "hp_factor", "attack_factor", "text"], rows)
    out.sheet("CURSES", "Bad cards that enemies add to your deck.", ["id", "name", "element", "text"],
              [[c["id"], c["display_name"], c["element"], c["_text"]] for c in data["curses"]])


def slot_type(slot):
    return "Bridge" if slot in (2, 4, 12) else "Detonate" if slot in (6, 11, 14) else "Chain"


def fill(line, values, world):
    return re.sub(r"\{(\w+)\}", lambda m: str(values[m[1]][world]) if m[1] in values else m[0], line)


def plain(out, name, about, entries):
    header = []
    for entry in entries:
        header += [key for key in entry if key not in header and key not in HIDDEN and key != "unlocked_by"]
    out.sheet(name, about, header, [[entry.get(key) for key in header] for entry in entries])


def recipe_rows():
    rows = []
    for path in sorted(glob(ROOT + "/data/recipes/*.tres")):
        fields = dict(re.findall(r'^(\w+) = (.*)$', open(path).read().split("[resource]")[1], re.M))
        order = [ELEMENTS[int(n)] for n in re.findall(r"\d", fields.pop("order").split("(")[1])]
        name = {key: fields.pop(key).strip('&"') for key in ("id", "display_name", "for_class", "text") if key in fields}
        rest = {k: v for k, v in fields.items() if k not in ("script", "combo", "fx", "power", "hits_all", "dummy")}
        rows.append([name["id"], name["display_name"], name.get("for_class", "warrior"), " > ".join(order), fields.get("hits_all", "true") == "true",
                     float(fields.get("power", 0.4)), name.get("text", ""), rest])
    return rows


def load(path):
    fights, runs = [], []
    for line in open(path):
        entry = json.loads(line)
        (fights if entry["line"] == "FIGHT" else runs).append(entry)
    return fights, runs


def clear_rate(runs, player):
    own = [r["cleared"] for r in runs if r["player"] == player]
    return (sum(own) / len(own), len(own)) if own else (0.0, 0)


def add_results(out, folder, tiers):
    fights, runs = load(folder + "/base.jsonl")
    rows = []
    for player in PLAYERS:
        own = [r for r in runs if r["player"] == player]
        rate, count = clear_rate(runs, player)
        rows.append([player, "clear_rate", rate, f"{count} runs, standard error {error(rate, count):.1%}"])
        for world in (1, 2, 3):
            alive = [r for r in own if r["world"] >= world]
            if alive:
                rows.append([player, f"world_{world}_cleared_rate", sum(r["world"] > world for r in alive) / len(alive), f"of the {len(alive)} runs that reached world {world}"])
    out.sheet("RESULTS_RUNS", "How often the test bot clears a run and each world.", ["player", "measure", "rate", "note"], rows)

    groups = defaultdict(list)
    for fight in fights:
        groups[(PLAYERS.index(fight["player"]), fight["world"], fight["floor"], fight["kind"])].append(fight)
    out.sheet("RESULTS_FLOORS", "The fights per floor. big_hit_share = biggest hit / HP of an average enemy in that fight. hp_lost is player HP. 0 turns = won with cards before the first End turn.",
              ["player", "world", "floor", "kind", "fights", "win_rate", "turns_median", "turns_p90", "enemies_total_hp_median", "biggest_hit_median",
               "big_hit_share_median", "best_mult_median", "power_median", "player_hp_lost_mean", "heroes_lost_mean", "one_turn_fights_share"],
              [[PLAYERS[p], world, floor, KINDS[kind], len(g)] + fight_stats(g) for (p, world, floor, kind), g in sorted(groups.items())])

    groups = defaultdict(list)
    for fight in fights:
        groups[(fight["kind"], fight["encounter"], fight["world"], fight["player"])].append(fight)
    out.sheet("RESULTS_ENCOUNTERS", "The same per encounter: which enemies are too hard or too easy. Few fights = little certainty.",
              ["kind", "encounter", "world", "player", "fights", "win_rate", "turns_median", "turns_p90", "enemies_total_hp_median", "biggest_hit_median",
               "big_hit_share_median", "best_mult_median", "power_median", "player_hp_lost_mean", "heroes_lost_mean", "one_turn_fights_share"],
              [[KINDS[key[0]], *key[1:], len(g)] + fight_stats(g) for key, g in sorted(groups.items())])

    add_damage(out, fights)
    add_items(out, runs, tiers)
    add_tests(out, folder, runs, fights)
    out.sheet("RUNS", "Every run of the bot, with what it had at the end (id:level).",
              ["player", "seed", "cleared", "world", "floors", "power", "gold", "heroes", "spells", "skill_cards", "relics", "buff_tiles"],
              [[r["player"], r["seed"], r["cleared"], r["world"], r["floors"], r["power"], r["gold"]] + [", ".join(f"{k}:{v}" for k, v in r[key].items())
               for key in ("heroes", "spells", "skill_cards")] + [", ".join(r["relics"]), ", ".join(r["buff_tiles"])] for r in runs])
    keys = ["player", "seed", "world", "floor", "kind", "encounter", "won", "turns", "power", "best_mult", "biggest_hit", "enemies", "enemy_hp",
            "hp_before", "hp_after", "heroes", "hero_levels", "heroes_lost", "cards_played", "recipes"]
    kinds = sorted({kind for f in fights for kind in f["damage"]})
    out.sheet("FIGHTS", "Every fight of the bot. damage_* = damage to enemies per kind of source, Mult and Power included.", keys + ["damage_" + k for k in kinds],
              [[KINDS[f[k]] if k == "kind" else f[k] for k in keys] + [f["damage"].get(k, 0) for k in kinds] for f in fights])
    return fights, runs


def fight_stats(group):
    middle = statistics.median
    return [sum(f["won"] for f in group) / len(group), middle(f["turns"] for f in group), quartile([f["turns"] for f in group], 0.9),
            middle(f["enemy_hp"] for f in group), middle(f["biggest_hit"] for f in group),
            round(middle(f["biggest_hit"] / (f["enemy_hp"] / f["enemies"]) for f in group), 3), round(middle(f["best_mult"] for f in group), 2),
            round(middle(f["power"] for f in group), 2), round(statistics.mean(f["hp_before"] - f["hp_after"] for f in group), 1),
            round(statistics.mean(f["heroes_lost"] for f in group), 2), sum(f["turns"] <= 1 for f in group) / len(group)]


def add_damage(out, fights):
    totals = defaultdict(lambda: [0, 0, 0.0, 0.0, 0, 0])
    kinds, everything = defaultdict(float), defaultdict(float)
    for fight in fights:
        done = max(sum(fight["damage"].values()), 1)
        everything[(fight["player"], fight["world"])] += 1
        for kind, damage in fight["damage"].items():
            kinds[(fight["player"], fight["world"], kind)] += damage / done
        for kind, name, damage, healing, shield, uses in fight["sources"]:
            row = totals[(fight["player"], fight["world"], kind, name)]
            row[0] += 1
            row[1] += uses
            row[2] += damage / fight["enemy_hp"]
            row[3] += damage / done
            row[4] += healing
            row[5] += shield
    out.sheet("DAMAGE_BY_KIND", "Which part of all damage comes from basic attacks, spells, hero skills, reactions and so on (average over the fights).",
              ["player", "world", "source_kind", "damage_share"], [[*key, round(value / everything[key[:2]], 4)] for key, value in sorted(kinds.items()) if value > 0])
    rows = []
    for key, (count, uses, of_hp, of_done, healing, shield) in sorted(totals.items()):
        if count >= 5 and uses > 0:
            rows.append([*key, count, uses, round(of_hp / uses, 4), round(of_done / count, 4), round(healing / uses, 1), round(shield / uses, 1)])
    out.sheet("DAMAGE_BY_SOURCE", "What each card, skill, reaction, recipe, relic and basic attack does per use, at least 5 fights. enemy_hp_share_per_use = part of the "
              "total HP of all enemies it takes per use, so it can be compared between worlds. source for attack = who attacks. a+b = a merged spell. hero_skill = hero_slot.",
              ["player", "world", "source_kind", "source", "fights", "uses", "enemy_hp_share_per_use", "damage_share_in_its_fights", "healing_per_use", "shield_per_use"], rows)


def add_items(out, runs, tiers):
    """The reward of the last boss comes after the win, so it says nothing: no tier 3 tiles and not the last relic."""
    rows = []
    for player in PLAYERS:
        for group in ("heroes", "spells", "skill_cards", "relics", "buff_tiles"):
            owned = {id(r): r[group][:-1] if group == "relics" and r["cleared"] else r[group] for r in runs}
            for name in sorted({i for r in runs if r["player"] == player for i in owned[id(r)]}):
                tier = tiers.get(name, 1) if group == "buff_tiles" else 1
                own = [r for r in runs if r["player"] == player and r["world"] > tier]
                having = [r for r in own if name in owned[id(r)]]
                if len(having) < 5 or tier > 2:
                    continue
                base = sum(r["cleared"] for r in own) / len(own)
                rate = sum(r["cleared"] for r in having) / len(having)
                level = round(statistics.mean(r[group][name] for r in having), 2) if isinstance(having[0][group], dict) else None
                rows.append([player, group, name, len(having), rate, error(rate, len(having)), base, rate - base, level])
    out.sheet("RESULTS_ITEMS", "Clear rate of the runs that ended with this hero, card, relic or tile, only runs that reached world 2 (world 3 for tier 2 tiles), at least 5 runs. "
              "Read with care: runs that live longer collect more, so most items look a little better than they are. Compare items with each other, not with the base.",
              ["player", "group", "id", "runs", "clear_rate", "standard_error", "base_clear_rate", "difference_rate", "mean_level"], rows)


def add_tests(out, folder, runs, all_fights):
    rows = []
    for name, rules in TESTS.items():
        path = f"{folder}/test_{name}.jsonl"
        if not os.path.exists(path):
            continue
        fights, changed = load(path)
        for player in PLAYERS:
            seeds = {r["seed"] for r in changed if r["player"] == player}
            rate, count = clear_rate(changed, player)
            base, _ = clear_rate([r for r in runs if r["seed"] in seeds], player)
            row = [name, rules, player, count, rate, base, rate - base, round((error(rate, count) ** 2 + error(base, count) ** 2) ** 0.5, 3)]
            for played in (fights, [f for f in all_fights if f["seed"] in seeds]):
                row += [statistics.median(f["turns"] for f in played if f["player"] == player and (f["kind"] == 2) == boss) for boss in (False, True)]
            rows.append(row)
    out.sheet("RESULTS_TESTS", "The same runs with one group of rules changed: how sensitive the game is. A difference smaller than twice the error means nothing.",
              ["test", "changed_rules", "player", "runs", "clear_rate", "clear_rate_unchanged", "difference_rate", "error_of_difference", "turns_median", "boss_turns_median", "turns_median_unchanged", "boss_turns_median_unchanged"], rows)


def build(folder, path, version):
    data = export_content()
    with open(ROOT + "/docs/ai_balance_text.json") as file:
        words = json.load(file)
    out = Book()
    out.sheet("RULES_TEXT", "The rules of the game in plain words. Read this first.", ["topic", "rule"], words["rules_text"])
    out.sheet("FORMULAS", "How the numbers work together, with checked examples.", ["id", "formula", "example"], words["formulas"])
    out.sheet("DESIGN_GOALS", "What good balance means here. designer = asked for by the maker, assumption = a target we chose ourselves.", ["id", "source", "goal"], words["design_goals"])
    rules = rule_rows(data["rules"])
    out.sheet("RULES", "Every global number. name[2] = the entry for world, floor or level 2.", ["key", "value", "meaning"], rules)
    add_curve(out, rules, data["player_classes"])
    plain(out, "PLAYERS", "The two playable characters. enemy_hp_per_act = enemies have this much more HP against this player, per world.",
          [{"enemy_hp_per_act": [1, 1, 1], **{k: v for k, v in c.items() if k != "passive"}} for c in data["player_classes"]])
    add_content(out, data)
    fights, runs = add_results(out, folder, {t["id"]: t["tier"] for t in data["buff_tiles"]})
    first = [["game", "", "WispHalo, roguelite deckbuilder autobattler"], ["version", "", version], ["game_commit", "", data["_about"]["commit"]],
             ["test_data", "", f"{len(runs)} complete runs and {len(fights)} fights played by a test bot in the real game code"],
             ["bot", "", "The bot plays a near perfect card order and knows every recipe, but it chooses rewards, positions and routes by simple rules. People play the order worse and build better."],
             ["how_to_read", "", "Every sheet is a flat table with its header in row 1. ids are the same in all sheets. _json columns hold compact JSON."],
             ["your_task", "", "See the assignment you got with this file (prompt)."]]
    sheet = out.sheet("README", "", ["item", "rows", "about"], first + [["sheet " + n, count, about] for n, count, about in out.index])
    out.book.move_sheet(sheet, -(len(out.book.sheetnames) - 1))
    out.book.active = 0
    out.book.save(path)
    print(path, len(runs), "runs", len(fights), "fights", len(out.index), "sheets")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "")
