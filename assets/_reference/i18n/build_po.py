"""Builds locale/<lang>.po from assets/_reference/i18n/translations.json and checks that every
German text of the game has a translation.

Usage (from the project folder):  py assets/_reference/i18n/build_po.py
Exit code 1 if a text is missing in translations.json or a language is missing for a text.

Texts it finds by itself:
  - "text" and "title" of Labels/Buttons in .tscn files (only those with auto translate on)
  - Language.translate("..."), message.emit("...") and show_message("...") in .gd files
  - "name" and "desc" in data/items.json, data/synergies.json, data/enemies.json, data/characters.json, materials in data/loot.json, theme "name" in floors.json,
    "name"/"region"/"desc" in data/dungeons.json, gear, slot and Bauart names in data/gear.json,
    every line in data/story.json, skill names in data/skills.json, potions in data/potions.json,
    quests and Egon's places in data/quests.json, backpacks in data/backpacks.json, containers in data/containers.json,
    achievements in data/achievements.json, "name"/"text" of Egon's notes in data/contracts.json, the notes in data/notes.json,
    the endless dungeon in data/endless.json
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
TRANSLATIONS = os.path.join(ROOT, "assets", "_reference", "i18n", "translations.json")
LANGUAGES = ["en", "es", "fr", "pt", "ru", "ja", "zh", "fa"]
# Texts in scenes that are not meant to be translated (names, numbers).
IGNORE = {"Smithy", "00"}


def find_texts():
    texts = set()
    for folder in ("scenes", "scripts"):
        for base, _dirs, files in os.walk(os.path.join(ROOT, folder)):
            for name in files:
                path = os.path.join(base, name)
                content = open(path, encoding="utf-8").read()
                if name.endswith(".tscn"):
                    for block in content.split("\n[node "):
                        if "auto_translate_mode = 2" in block:
                            continue
                        for match in re.finditer(r'^(?:text|title) = "((?:[^"\\]|\\.)*)"', block, re.M):
                            texts.add(match.group(1))
                elif name.endswith(".gd"):
                    for match in re.finditer(r'Language\.translate\("((?:[^"\\]|\\.)*)"', content):
                        texts.add(match.group(1))
                    # Messages the HUD translates itself (Dungeon.message, Hud.show_message).
                    for match in re.finditer(r'(?:message\.emit|show_message)\("((?:[^"\\]|\\.)*)"', content):
                        texts.add(match.group(1))
    data = os.path.join(ROOT, "data")
    for file, key in (("items.json", "items"), ("synergies.json", "synergies"), ("enemies.json", "enemies"), ("characters.json", "characters")):
        entries = json.load(open(os.path.join(data, file), encoding="utf-8"))[key]
        for entry in entries.values():
            for field in ("name", "desc"):
                if entry.get(field):
                    texts.add(entry[field])
    loot = json.load(open(os.path.join(data, "loot.json"), encoding="utf-8"))
    for entry in loot["materials"].values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    dungeons = json.load(open(os.path.join(data, "dungeons.json"), encoding="utf-8"))
    for entry in dungeons["dungeons"].values():
        for field in ("name", "region", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    potions = json.load(open(os.path.join(data, "potions.json"), encoding="utf-8"))
    for entry in potions["potions"].values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    endless = json.load(open(os.path.join(data, "endless.json"), encoding="utf-8"))
    for field in ("name", "region", "desc"):
        texts.add(endless["dungeon"][field])
    for kind in ("dangers", "rewards"):
        for entry in endless[kind].values():
            texts.add(entry["text"])
    contracts = json.load(open(os.path.join(data, "contracts.json"), encoding="utf-8"))
    for entry in contracts["contracts"].values():
        for field in ("name", "text"):
            texts.add(entry[field])
    notes = json.load(open(os.path.join(data, "notes.json"), encoding="utf-8"))
    for entry in notes["notes"]:
        texts.add(entry["text"])
    for paper in notes["papers"].values():
        texts.add(paper["title"])
    texts.update(notes["egon"].values())
    achievements = json.load(open(os.path.join(data, "achievements.json"), encoding="utf-8"))
    for name in achievements.get("groups", {}).values():
        texts.add(name)
    for tier in achievements.get("tiers", {}).values():
        texts.add(tier["name"])
    for entry in achievements["achievements"].values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    gear = json.load(open(os.path.join(data, "gear.json"), encoding="utf-8"))
    for group in ("gear", "slots"):
        for entry in gear[group].values():
            for field in ("name", "desc"):
                if entry.get(field):
                    texts.add(entry[field])
    # Bauarten (types per slot): their names.
    for slot_types in gear.get("types", {}).values():
        for entry in slot_types.values():
            if entry.get("name"):
                texts.add(entry["name"])
    skills = json.load(open(os.path.join(data, "skills.json"), encoding="utf-8"))
    for entry in skills.get("groups", {}).values():
        texts.add(entry["name"])
    for entry in skills["skills"].values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    story = json.load(open(os.path.join(data, "story.json"), encoding="utf-8"))
    for key, value in story.items():
        if key.startswith("_") or key in ("speaker", "portrait"):
            continue
        for line in (value.values() if isinstance(value, dict) else value):
            texts.add(line)
    quests = json.load(open(os.path.join(data, "quests.json"), encoding="utf-8"))
    for entry in list(quests.get("quests", {}).values()) + list(quests.get("locations", {}).values()):
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    backpacks = json.load(open(os.path.join(data, "backpacks.json"), encoding="utf-8"))
    for entry in backpacks.get("backpacks", {}).values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    containers = json.load(open(os.path.join(data, "containers.json"), encoding="utf-8"))
    for entry in containers.get("containers", {}).values():
        for field in ("name", "desc"):
            if entry.get(field):
                texts.add(entry[field])
    for kind in containers.get("kinds", {}).values():
        texts.add(kind)
    floors = json.load(open(os.path.join(data, "floors.json"), encoding="utf-8"))
    for theme in floors.get("themes", {}).values():
        texts.add(theme["name"])
    for floor in floors["floors"]:
        if floor.get("name"):
            texts.add(floor["name"])
    return {t for t in texts if t and t not in IGNORE}


def escape(text):
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def main():
    table = json.load(open(TRANSLATIONS, encoding="utf-8"))
    table.pop("_info", None)
    problems = []
    for text in sorted(find_texts()):
        if text not in table:
            problems.append("missing in translations.json: " + text)
            continue
        for lang in LANGUAGES:
            if not table[text].get(lang):
                problems.append("missing %s: %s" % (lang, text))
    for lang in LANGUAGES:
        lines = ['msgid ""', 'msgstr ""', '"Content-Type: text/plain; charset=UTF-8\\n"', '"Language: %s\\n"' % lang, ""]
        for text in sorted(table):
            translation = table[text].get(lang, "")
            lines += ['msgid "%s"' % escape(text), 'msgstr "%s"' % escape(translation), ""]
        with open(os.path.join(ROOT, "locale", lang + ".po"), "w", encoding="utf-8", newline="\n") as out:
            out.write("\n".join(lines))
    for problem in problems:
        print(problem)
    print("%d texts, %d languages written, %d problems" % (len(table), len(LANGUAGES), len(problems)))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
