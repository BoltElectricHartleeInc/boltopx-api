#!/usr/bin/env python3
"""Parse Vitest coverage-summary.json for overall + critical-module floors."""
from __future__ import annotations

import json
import sys
from pathlib import Path

OVERALL_MIN = 50.0


def match_key(path: str, pattern: str) -> bool:
    """Coverage JSON keys may be absolute; match by repo-relative suffix."""
    p = path.replace("\\", "/")
    pat = pattern.replace("\\", "/")
    # BoltOPX auth helpers live as `src/lib/auth-*.ts` (no `auth/` subdir).
    if pat == "src/lib/auth/**":
        return "/src/lib/auth" in p and (p.endswith(".ts") or p.endswith(".tsx"))
    if pat.endswith("/**"):
        needle = pat[:-2]  # keep trailing /
        return needle in p
    if pat.endswith(".ts") or pat.endswith(".tsx"):
        return p.endswith("/" + pat) or p.endswith(pat)
    return pat in p


def load_summary(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def file_pct(summary: dict, key: str) -> float | None:
    ent = summary.get(key)
    if not isinstance(ent, dict):
        return None
    lines = ent.get("lines")
    if not isinstance(lines, dict):
        return None
    pct = lines.get("pct")
    if pct is None:
        return None
    return float(pct)


def critical_table(profile: str) -> list[tuple[str, float]]:
    if profile == "boltopx":
        return [
            ("src/lib/auth/**", 70.0),
            # No `src/lib/cron/` tree — cron routes live under `src/app/api/cron/`
            # plus `src/lib/cron-monitor.ts`.
            ("src/lib/cron-monitor.ts", 60.0),
            ("src/app/api/cron/**", 60.0),
            ("src/app/api/**", 40.0),
            ("src/app/book/**", 50.0),
        ]
    if profile == "boltopx-api":
        return [
            ("src/auth.ts", 70.0),
            ("src/routes/**", 50.0),
        ]
    if profile == "boltopx-web":
        return [
            ("src/app/(dashboard)/**", 40.0),
        ]
    return []


def main() -> int:
    summary_path = Path(sys.argv[1])
    profile = sys.argv[2] if len(sys.argv) > 2 else "boltopx"
    summary = load_summary(summary_path)
    critical = critical_table(profile)

    total = summary.get("total") or {}
    lines = total.get("lines") if isinstance(total, dict) else None
    if isinstance(lines, dict) and "pct" in lines:
        overall = float(lines["pct"])
    else:
        keys = [k for k in summary if k != "total"]
        pcts = [file_pct(summary, k) for k in keys]
        pcts = [p for p in pcts if p is not None]
        overall = sum(pcts) / len(pcts) if pcts else 0.0

    print(f"Overall line coverage: {overall:.1f}% (floor {OVERALL_MIN}%)")

    fails: list[str] = []
    if overall < OVERALL_MIN:
        fails.append(f"overall {overall:.1f}% < {OVERALL_MIN}%")

    keys = [k for k in summary if k != "total"]
    for glob_pat, floor in critical:
        matched = [k for k in keys if match_key(k, glob_pat)]
        if not matched:
            print(f"CRITICAL {glob_pat}: no files in coverage report")
            fails.append(f"{glob_pat}: no coverage data < floor {floor}%")
            continue
        pcts_m = [file_pct(summary, k) for k in matched]
        pcts_m = [p for p in pcts_m if p is not None]
        if not pcts_m:
            fails.append(f"{glob_pat}: no line pct")
            continue
        agg = sum(pcts_m) / len(pcts_m)
        print(f"CRITICAL {glob_pat}: {len(matched)} files, mean line cov {agg:.1f}% (floor {floor}%)")
        if agg < floor:
            fails.append(f"{glob_pat}: {agg:.1f}% < {floor}%")

    if fails:
        print("FAILURES:")
        for f in fails:
            print(f"  - {f}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
