#!/usr/bin/env python3
"""Warn-only: fix: commits in last 90d vs test file churn."""
from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

DAYS = 90
FOLLOW_SEC = 7 * 86400


def run_git(cwd: Path, *args: str) -> str:
    p = subprocess.run(["git", "-C", str(cwd), *args], capture_output=True, text=True, check=False)
    return p.stdout


def is_test_path(p: str) -> bool:
    pl = p.lower().replace("\\", "/")
    if "/tests/" in pl or pl.startswith("tests/"):
        return True
    if "__tests__" in pl:
        return True
    if re.search(r"\.(test|spec)\.(tsx?|jsx?|mjs|cjs)$", pl):
        return True
    if "tests.swift" in pl or "/uitests/" in pl:
        return True
    return False


@dataclass
class Commit:
    sha: str
    ct: int
    subj: str
    files: frozenset[str]


def load_commits_since(cwd: Path, since: str) -> list[Commit]:
    """Single git log — avoids O(fixes × history) subprocess churn on large repos."""
    out = run_git(
        cwd,
        "log",
        f"--since={since}",
        "--reverse",
        "--pretty=format:BEGIN %H %ct %s",
        "--name-only",
        "HEAD",
    )
    commits: list[Commit] = []
    cur: Commit | None = None
    file_acc: list[str] = []
    for line in out.splitlines():
        if line.startswith("BEGIN "):
            if cur is not None:
                commits.append(Commit(cur.sha, cur.ct, cur.subj, frozenset(file_acc)))
            rest = line[len("BEGIN ") :]
            sha, rest = rest.split(" ", 1)
            ct_s, subj = rest.split(" ", 1)
            cur = Commit(sha, int(ct_s), subj, frozenset())
            file_acc = []
        elif cur is not None and line.strip():
            file_acc.append(line.strip())
    if cur is not None:
        commits.append(Commit(cur.sha, cur.ct, cur.subj, frozenset(file_acc)))
    return commits


def main() -> int:
    cwd = Path(sys.argv[1]).resolve()
    since = (datetime.now(timezone.utc) - timedelta(days=DAYS)).strftime("%Y-%m-%d")
    commits = load_commits_since(cwd, since)
    warns: list[str] = []

    # Oldest-first index for scanning "commits after sha within 7d"
    by_sha = {c.sha: i for i, c in enumerate(commits)}

    for c in commits:
        if not re.match(r"^fix(\([^)]+\))?:", c.subj, re.I):
            continue

        has_test = any(is_test_path(f) for f in c.files)

        if c.sha.startswith("b0cd676"):
            if any("chatbubbletoolcallmappingtests" in f.lower() for f in c.files):
                continue
            if has_test:
                continue
            warns.append(f"{c.sha[:7]} ChatBubble fix: expected ChatBubbleToolCallMappingTests (verify).")
            continue

        if has_test:
            continue

        t0 = c.ct
        later = False
        start = by_sha.get(c.sha)
        if start is not None:
            for nxt in commits[start + 1 :]:
                if nxt.ct - t0 > FOLLOW_SEC:
                    break
                if any(is_test_path(f) for f in nxt.files):
                    later = True
                    break

        if c.sha.startswith("771f6e0"):
            if later:
                continue
            warns.append(
                f"{c.sha[:7]} book CDN fix: add regression test for <video>/<img> URLs in "
                f"src/app/book/* and src/app/site/* (countyCommercialVideoSrc / allowlisted CDN; not /commercials/)."
            )
            continue

        if not later:
            warns.append(
                f"WARNING fix {c.sha[:7]} {c.subj!r}: no test paths in commit or within 7d — "
                f"confirm existing suite already covers it."
            )

    for w in warns:
        print(w, file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
