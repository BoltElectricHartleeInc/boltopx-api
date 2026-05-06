#!/usr/bin/env python3
"""Flag likely Swift force-unwraps outside allow-listed contexts."""
from __future__ import annotations

import re
import sys
from pathlib import Path

SKIP_SUBSTR = (
    "audit:allow-force-unwrap",
    "@IBOutlet",
    "@IBAction",
)

# Optional force-unwrap: identifier or ) or ] before `!`, then . [ (
# Excludes boolean `if !x`, `as!`, `!=`, etc.
FORCE_PAT = re.compile(r"(?<=[\w\)\]])!(?=[.\[\(])")


def should_skip_line(line: str) -> bool:
    if "audit:allow-force-unwrap" in line:
        return True
    if any(x in line for x in SKIP_SUBSTR):
        return True
    if "try!" in line or " as!" in line:
        return True
    if re.search(r"!\s*=", line) or " !== " in line:
        return True
    if line.strip().startswith("*") and "!" in line:
        return True
    return False


def scan_file(path: Path, root: Path) -> list[str]:
    hits: list[str] = []
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return hits
    rel = path.relative_to(root)
    if "Tests" in rel.parts or rel.name.endswith("Tests.swift"):
        return hits
    for i, line in enumerate(text.splitlines(), start=1):
        if should_skip_line(line):
            continue
        if "!" not in line:
            continue
        if not FORCE_PAT.search(line):
            continue
        hits.append(f"{path}:{i}:{line.strip()}")
    return hits


def swift_roots(root: Path) -> list[Path]:
    if (root / "BoltOPX").is_dir() and not (root / "Shared").is_dir():
        return [root / "BoltOPX"]
    out: list[Path] = []
    for name in ("Shared", "iOS", "macOS", "Widgets", "watchOS", "visionOS"):
        d = root / name
        if d.is_dir():
            out.append(d)
    return out


def main() -> int:
    root = Path(sys.argv[1]).resolve()
    out: list[str] = []
    for base in swift_roots(root):
        for p in base.rglob("*.swift"):
            if "Tests" in p.parts:
                continue
            out.extend(scan_file(p, root))
    for line in out:
        print(line)
    return 1 if out else 0


if __name__ == "__main__":
    raise SystemExit(main())
