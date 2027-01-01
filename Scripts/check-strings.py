#!/usr/bin/env python3
"""Fails when a Korean string in the sources is missing from the string catalogs."""
import glob
import json
import re
import sys

CATALOGS = ("Sources/Resources/Localizable.xcstrings", "Sources/Resources/Core.xcstrings")
SOURCES = ("Sources/**/*.swift", "Packages/*/Sources/**/*.swift")
SKIPPED = ("UsageSelfTest", "UsageStatusLine", "DemoMode.swift", "InterfaceLanguage.swift", "/Preview/")
HANGUL = re.compile("[\uac00-\ud7a3]")
SPECIFIER = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|lf|f|@)")
PLACEHOLDER = "\0"


def skip_string(text, index):
    index += 1
    while text[index] != '"':
        index += 2 if text[index] == "\\" else 1
    return index + 1


def skip_interpolation(text, index):
    depth = 1
    while depth:
        if text[index] == '"':
            index = skip_string(text, index)
            continue
        depth += {"(": 1, ")": -1}.get(text[index], 0)
        index += 1
    return index


def literals(text):
    index = 0
    while index < len(text):
        if text.startswith("//", index):
            index = text.find("\n", index) if "\n" in text[index:] else len(text)
        elif text.startswith('"""', index):
            index = text.find('"""', index + 3) + 3
        elif text[index] == '"':
            start, value = index, ""
            index += 1
            while text[index] != '"':
                if text.startswith("\\(", index):
                    index = skip_interpolation(text, index + 2)
                    value += PLACEHOLDER
                elif text[index] == "\\":
                    value += {"n": "\n"}.get(text[index + 1], text[index + 1])
                    index += 2
                else:
                    value += text[index]
                    index += 1
            index += 1
            yield start, value
        else:
            index += 1


def main():
    known = set()
    for path in CATALOGS:
        with open(path, encoding="utf-8") as file:
            known.update(SPECIFIER.sub(PLACEHOLDER, key) for key in json.load(file)["strings"])
    missing = 0
    for path in sorted({path for pattern in SOURCES for path in glob.glob(pattern, recursive=True)}):
        if any(part in path for part in SKIPPED):
            continue
        with open(path, encoding="utf-8") as file:
            text = file.read()
        for start, value in literals(text):
            if HANGUL.search(value) and value not in known:
                missing += 1
                print(f"{path}:{text.count(chr(10), 0, start) + 1}: {value.replace(PLACEHOLDER, '…')}")
    print(f"{missing} strings without a translation")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
