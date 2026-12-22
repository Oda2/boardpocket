#!/usr/bin/env python3
"""Generate per-locale Google Play release notes from CHANGELOG.md (P1-45).

Convention: inside the version section, optional `### pt-BR`, `### en-US`
and `### es-ES` subsections carry the notes for that locale. Without
them, the whole section is the pt-BR text (the changelog is written in
Portuguese) and en-US/es-ES get a short localized generic line instead
of Portuguese text in every locale, which is what shipped before.

Usage: python3 tool/play_release_notes.py [output_dir]
Writes whatsnew-pt-BR, whatsnew-en-US, whatsnew-es-ES (<=500 chars each,
Play's per-locale limit) into output_dir (default distribution/whatsnew).
"""

import pathlib
import re
import sys

LOCALES = ("pt-BR", "en-US", "es-ES")
GENERIC = {
    "en-US": "Bug fixes and improvements. Thanks for playing with BoardPocket!",
    "es-ES": "Correcciones y mejoras. ¡Gracias por jugar con BoardPocket!",
}


def clean(text: str) -> str:
    text = re.sub(r"^#{1,6}\s*", "", text, flags=re.M)  # headings
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)  # links
    text = text.replace("**", "").replace("`", "")
    text = re.sub(r"\n{3,}", "\n\n", text).strip()
    if len(text) > 500:
        text = text[:497].rsplit(" ", 1)[0].rstrip(" ,.;:") + "..."
    return text


def notes_for(changelog: str, version: str) -> dict:
    section_match = re.search(
        rf"^##\s*\[?{re.escape(version)}\]?[^\n]*\n(.*?)(?=^##\s|\Z)",
        changelog,
        re.M | re.S,
    )
    section = section_match.group(1) if section_match else changelog

    per_locale = {}
    for locale in LOCALES:
        match = re.search(
            rf"^###\s*{re.escape(locale)}\s*\n(.*?)(?=^###\s|\Z)",
            section,
            re.M | re.S,
        )
        if match:
            per_locale[locale] = clean(match.group(1))

    if per_locale:
        # A locale without its own subsection falls back to pt-BR text
        # only when that text was written for it; otherwise generic.
        base = per_locale.get("pt-BR", "")
        return {
            locale: per_locale.get(locale) or GENERIC.get(locale) or base
            for locale in LOCALES
        }

    pt_text = clean(section) or f"BoardPocket {version}"
    return {"pt-BR": pt_text, **GENERIC}


def main() -> int:
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "distribution/whatsnew")
    pubspec = pathlib.Path("pubspec.yaml").read_text(encoding="utf-8")
    version = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)", pubspec, re.M).group(1)
    changelog = pathlib.Path("CHANGELOG.md").read_text(encoding="utf-8")

    out_dir.mkdir(parents=True, exist_ok=True)
    for locale, text in notes_for(changelog, version).items():
        if not text:
            text = f"BoardPocket {version}"
        (out_dir / f"whatsnew-{locale}").write_text(text + "\n", encoding="utf-8")
        print(f"{locale} ({len(text)} chars): {text[:80]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
