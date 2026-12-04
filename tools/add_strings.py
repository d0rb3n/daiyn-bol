"""Add or update UI strings in DaiynBol/Resources/Localizable.xcstrings.

Usage:  python3 tools/add_strings.py strings.json
where strings.json is {"key": {"en": "...", "ru": "...", "kk": "..."}, ...}

Kazakh strings are marked "needs_review" so Xcode's String Catalog editor
shows which translations still need a check by a native speaker.
"""
import json
import re
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "DaiynBol" / "Resources" / "Localizable.xcstrings"


def _sorted(o):
    if isinstance(o, dict):
        return {k: _sorted(v) for k, v in sorted(o.items())}
    if isinstance(o, list):
        return [_sorted(x) for x in o]
    return o


def xcode_json(cat):
    """The same layout Xcode writes, so diffs stay small: keys sorted (string keys
    case-insensitively), " : " separators, empty objects as an empty line."""
    out = {k: v for k, v in sorted(cat.items())}
    out["strings"] = {k: _sorted(v) for k, v in
                      sorted(cat["strings"].items(), key=lambda kv: kv[0].lower())}
    text = json.dumps(out, ensure_ascii=False, indent=2, separators=(",", " : "))
    text = re.sub(r"^( *)(.*): \{\}", lambda m: f"{m[1]}{m[2]}: {{\n\n{m[1]}}}", text, flags=re.M)
    return text  # Xcode writes no newline at the end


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
    CATALOG.parent.mkdir(parents=True, exist_ok=True)
    CATALOG.write_text(xcode_json(cat))
    print(f"{len(new)} strings written, catalog has {len(cat['strings'])}")


if __name__ == "__main__":
    main(sys.argv[1])
