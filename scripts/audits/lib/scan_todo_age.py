#!/usr/bin/env python3
"""TODO/FIXME/HACK age: fail on stale undated markers; warn on dated > 60d."""
from __future__ import annotations

import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

MARKER = re.compile(r"\b(TODO|FIXME|HACK)\b", re.IGNORECASE)
DATE_PAT = re.compile(r"(20\d{2})-(\d{2})-(\d{2})")

SKIP_DIRS = {"node_modules", ".next", "dist", "build", "DerivedData", ".git", "Carthage", "Pods"}


def git_author_time(repo: Path, rel_file: Path, line_no: int) -> int | None:
    try:
        p = subprocess.run(
            [
                "git",
                "-C",
                str(repo),
                "blame",
                "-L",
                f"{line_no},{line_no}",
                "--porcelain",
                "--",
                str(rel_file),
            ],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if p.returncode != 0:
        return None
    for ln in p.stdout.splitlines():
        if ln.startswith("author-time "):
            try:
                return int(ln.split()[1])
            except (IndexError, ValueError):
                return None
    return None


def scan_repo(root: Path) -> tuple[list[str], list[str]]:
    fails: list[str] = []
    warns: list[str] = []
    now = datetime.now(timezone.utc)
    dated_cutoff = now.date()
    epoch_now = int(now.timestamp())
    undated_cutoff = epoch_now - 30 * 86400
    has_git = (root / ".git").is_dir()

    exts = {".swift", ".ts", ".tsx", ".js", ".m", ".mm", ".jsx", ".cjs", ".mjs"}
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        if path.suffix.lower() not in exts:
            continue
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if "/Tests/" in str(path) or path.name.endswith(".test.ts") or path.name.endswith(".test.tsx"):
            continue
        if "scripts/audits/" in str(path):
            continue
        try:
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        for i, line in enumerate(lines, start=1):
            m = MARKER.search(line)
            if not m:
                continue
            word = m.group(1)
            if "audit:ignore-todo-age" in line:
                continue
            mdate = DATE_PAT.search(line)
            if mdate:
                try:
                    d = datetime(
                        int(mdate.group(1)),
                        int(mdate.group(2)),
                        int(mdate.group(3)),
                        tzinfo=timezone.utc,
                    ).date()
                except ValueError:
                    fails.append(f"{path}:{i}: invalid date in marker: {line.strip()}")
                    continue
                if (dated_cutoff - d).days > 60:
                    warns.append(f"{path}:{i}: dated marker older than 60d ({d}): {line.strip()}")
                continue
            if has_git:
                rel = path.relative_to(root)
                ts = git_author_time(root, rel, i)
                if ts is None:
                    fails.append(f"{path}:{i}: undated {word} (no git blame): {line.strip()}")
                    continue
                if ts < undated_cutoff:
                    fails.append(f"{path}:{i}: undated {word} (line last touched >30d ago): {line.strip()}")
            else:
                ts = int(path.stat().st_mtime)
                if ts < undated_cutoff:
                    fails.append(
                        f"{path}:{i}: undated {word} (file mtime >30d; not a git repo): {line.strip()}"
                    )
    return fails, warns


def main() -> int:
    root = Path(sys.argv[1]).resolve()
    fails, warns = scan_repo(root)
    for w in warns:
        print(f"WARNING {w}", file=sys.stderr)
    if fails:
        for f in fails:
            print(f)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
