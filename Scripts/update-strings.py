#!/usr/bin/env python3
"""Checks the string catalogs against the strings the compiler found, and adds translations.

Usage: update-strings.py <derived data built with SWIFT_EMIT_LOC_STRINGS=YES> [translations.json]
translations.json maps each Korean key to {"en": ..., "ja": ...}.
"""
import glob
import json
import re
import sys

CATALOGS = {name: f"Sources/Resources/{name}.xcstrings" for name in ("Localizable", "Core")}
LANGUAGES = ("en", "ja")
SPECIFIER = re.compile(r"%(?:\d+\$)?(lld|ld|d|lf|f|@)")


def used_keys(derived_data):
    keys = {name: set() for name in CATALOGS}
    for path in glob.glob(f"{derived_data}/**/*.stringsdata", recursive=True):
        with open(path, encoding="utf-8") as file:
            for table, items in json.load(file).get("tables", {}).items():
                keys.setdefault(table, set()).update(item["key"] for item in items)
    return keys


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def main():
    derived_data = sys.argv[1]
    translations = {}
    if len(sys.argv) > 2:
        with open(sys.argv[2], encoding="utf-8") as file:
            translations = json.load(file)
    keys = used_keys(derived_data)
    problems = 0
    for name, path in CATALOGS.items():
        with open(path, encoding="utf-8") as file:
            catalog = json.load(file)
        strings = catalog["strings"]
        for key in sorted(keys[name] - strings.keys()):
            entry = translations.get(key)
            if key in ("", "%@") or entry and entry["en"] == entry["ja"] == key:
                strings[key] = {"shouldTranslate": False}
                continue
            if not entry:
                problems += 1
                print(f"missing: {key}")
                continue
            for language in LANGUAGES:
                if sorted(SPECIFIER.findall(entry[language])) != sorted(SPECIFIER.findall(key)):
                    problems += 1
                    print(f"specifiers differ ({language}): {key} -> {entry[language]}")
            strings[key] = {"localizations": {language: unit(entry[language]) for language in LANGUAGES}}
        for key in sorted(strings.keys() - keys[name]):
            del strings[key]
            print(f"removed: {key}")
        catalog["strings"] = dict(sorted(strings.items()))
        with open(path, "w", encoding="utf-8") as file:
            json.dump(catalog, file, ensure_ascii=False, indent=2, separators=(",", " : "))
            file.write("\n")
    print(f"{sum(map(len, keys.values()))} keys, {problems} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
