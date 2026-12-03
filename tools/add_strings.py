"""Add or update UI strings in DaiynBol/Resources/Localizable.xcstrings.

Usage:  python3 tools/add_strings.py strings.json
where strings.json is {"key": {"en": "...", "ru": "...", "kk": "..."}, ...}

Kazakh strings are marked "needs_review" so Xcode's String Catalog editor
shows which translations still need a check by a native speaker.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "DaiynBol" / "Resources" / "Localizable.xcstrings"


def main(path: str) -> None:
    new = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    cat = json.loads(CATALOG.read_text()) if CATALOG.exists() else {
        "sourceLanguage": "en", "strings": {}, "version": "1.0"}
    for key, tr in new.items():
        entry = {"extractionState": "manual", "localizations": {}}
        for lang in ("en", "ru", "kk"):
            state = "needs_review" if lang == "kk" else "translated"
            entry["localizations"][lang] = {"stringUnit": {"state": state, "value": tr[lang]}}
        cat["strings"][key] = entry
    cat["strings"] = dict(sorted(cat["strings"].items()))
    CATALOG.parent.mkdir(parents=True, exist_ok=True)
    CATALOG.write_text(json.dumps(cat, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(new)} strings written, catalog has {len(cat['strings'])}")


if __name__ == "__main__":
    main(sys.argv[1])
