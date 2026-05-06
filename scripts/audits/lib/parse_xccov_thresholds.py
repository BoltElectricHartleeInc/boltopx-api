#!/usr/bin/env python3
"""Parse `xcrun xccov view --report --json` for line coverage % (files + overall)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

CRITICAL: list[tuple[str, float]] = [
    ("AppStore.swift", 70.0),
    ("AgentEngine.swift", 60.0),
    ("ToolCallSystem.swift", 70.0),
    ("ClaudeClient.swift", 60.0),
    ("BridgeClient.swift", 60.0),
    ("ChatBubble.swift", 70.0),
]

OVERALL_MIN = 50.0


def walk(obj, files: list[tuple[str, float]]):
    if isinstance(obj, dict):
        name = obj.get("name")
        lc = obj.get("lineCoverage")
        if isinstance(name, str) and lc is not None:
            try:
                pct = float(lc) * 100.0
                files.append((name, pct))
            except (TypeError, ValueError):
                pass
        for v in obj.values():
            walk(v, files)
    elif isinstance(obj, list):
        for x in obj:
            walk(x, files)


def main() -> int:
    data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    files: list[tuple[str, float]] = []
    walk(data, files)
    if not files:
        print("No lineCoverage entries in xccov JSON.")
        return 1

    overall = sum(p for _n, p in files) / len(files)
    print(f"Overall (mean of instrumented files): {overall:.1f}% (floor {OVERALL_MIN}%)")

    fails: list[str] = []
    if overall < OVERALL_MIN:
        fails.append(f"overall {overall:.1f}% < {OVERALL_MIN}%")

    for frag, floor in CRITICAL:
        matches = [(n, p) for n, p in files if frag in n.replace("\\", "/")]
        if not matches:
            print(f"CRITICAL {frag}: no matching entry")
            fails.append(f"{frag}: no data < floor {floor}%")
            continue
        worst = min(matches, key=lambda x: x[1])
        print(f"CRITICAL {frag}: {worst[0]} @ {worst[1]:.1f}% (floor {floor}%)")
        if worst[1] < floor:
            fails.append(f"{frag}: {worst[1]:.1f}% < {floor}%")

    if fails:
        print("FAILURES:")
        for f in fails:
            print(f"  - {f}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
