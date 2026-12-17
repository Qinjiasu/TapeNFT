"""Cross-check the symbol references this project can verify without Xcode.

Swift needs a compiler for real type checking; this script covers the part that can be
checked from the sources alone and that breaks most often when files are renamed:

  * every `Theme.*`, `Fmt.*` and `Haptics.*` member used anywhere is declared;
  * every type declared in `Sources/` is unique;
  * every `.strings` key used in Swift exists in both `en.lproj` and `zh-Hans.lproj`,
    and the two files carry the same key set.

Usage:  python3 scripts/symbol_check.py        (exit 0 = clean)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = sorted(ROOT.glob("Sources/**/*.swift"))
RES = ROOT / "Resources"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def main() -> int:
    problems: list[str] = []
    text = {path: read(path) for path in SOURCES}

    # 1. enum member references vs declarations
    for name in ("Theme", "Fmt", "Haptics"):
        declared = set()
        for body in text.values():
            for block in re.findall(r"enum %s\b.*?\n\}\n" % name, body, re.S):
                declared |= set(re.findall(r"(?:static\s+)?(?:var|let|func)\s+([A-Za-z_][A-Za-z0-9_]*)", block))
        for path, body in text.items():
            for used in set(re.findall(r"\b%s\.([A-Za-z_][A-Za-z0-9_]*)" % name, body)):
                if used not in declared:
                    problems.append(f"{path.relative_to(ROOT)}: {name}.{used} is not declared")

    # 2. duplicate type declarations
    seen: dict[str, Path] = {}
    for path, body in text.items():
        for name in re.findall(r"^(?:final\s+class|class|-?\s*actor|struct|enum)\s+([A-Za-z_][A-Za-z0-9_]*)",
                               body, re.M):
            name = name.strip()
            if name in seen and seen[name] != path:
                problems.append(f"type {name} declared twice: {seen[name].relative_to(ROOT)} / {path.relative_to(ROOT)}")
            seen[name] = path

    # 3. localisation keys
    def strings_keys(path: Path) -> set[str]:
        keys = set()
        if not path.exists():
            return keys
        for line in read(path).splitlines():
            match = re.match(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"(?:[^"\\]|\\.)*";\s*$', line)
            if match:
                keys.add(match.group(1))
        return keys

    en = strings_keys(RES / "en.lproj" / "Localizable.strings")
    zh = strings_keys(RES / "zh-Hans.lproj" / "Localizable.strings")
    for missing in sorted(en ^ zh):
        problems.append(f"localisation key only on one side: {missing!r}")

    # Brand names, units and symbols read the same in every language.
    untranslated = {"0x…", "@Qgg1688", "OKB", "READ-ONLY ATLAS", "TAPE NFT", "Tape NFT",
                    "TapeCode-Test1", "x.com/Qgg1688", "𝕏"}

    used_keys = set()
    pattern = re.compile(r'(?:String\(localized:\s*"|Text\("|Label\("|Button\("|TextField\("|navigationTitle\(")((?:[^"\\]|\\.)*)"')
    for body in text.values():
        for match in pattern.finditer(body):
            key = match.group(1)
            if "\\(" in key or key.startswith("＃") or key in untranslated:
                continue
            used_keys.add(key)
    for key in sorted(used_keys - zh):
        problems.append(f"key used in Swift but not localised: {key!r}")

    if problems:
        print("\n".join(problems))
        print(f"\n{len(problems)} problem(s)")
        return 1
    print(f"OK: {len(text)} swift files, {len(used_keys)} localisation keys, {len(seen)} types")
    return 0


if __name__ == "__main__":
    sys.exit(main())
