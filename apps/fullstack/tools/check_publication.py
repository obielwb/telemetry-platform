"""Check the publishable Git tree for private material and broken Markdown links.

This is a regression guard, not a substitute for reviewing data provenance.
Only filenames and finding categories are printed; matched values stay private.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[3]
FORBIDDEN_SUFFIXES = {
    ".csv",
    ".parquet",
    ".dump",
    ".ipynb",
    ".pdf",
    ".pptx",
    ".zip",
    ".xlsx",
    ".xls",
    ".jsonl",
    ".ndjson",
    ".gz",
    ".tar",
    ".bak",
}
PATTERNS = {
    "cloud access key": re.compile(r"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"),
    "private key": re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    "personal filesystem path": re.compile(r"/(?:Users|home)/[a-zA-Z][^/\s]+/"),
    "institutional or partner reference": re.compile(r"glo[b]o|inte[l]i", re.I),
    "original project artifact reference": re.compile(
        r"(?:\.\./|^)(?:artefatos|slides)/"
    ),
}


def findings(path: Path, content: str) -> list[str]:
    """Return finding categories without exposing the matched source values."""
    result = []
    if path.suffix.lower() in FORBIDDEN_SUFFIXES:
        result.append("data, notebook, or captured deliverable")
    private_env = path.name == ".env" or (
        path.name.startswith(".env.") and path.name != ".env.example"
    )
    if private_env or path.suffix == ".tfvars" or ".tfstate" in path.name:
        result.append("private environment or infrastructure state")
    for label, pattern in PATTERNS.items():
        if pattern.search(content):
            result.append(label)
    for term in filter(None, os.getenv("PUBLICATION_FORBIDDEN_TERMS", "").split(",")):
        if term.strip().lower() in content.lower():
            result.append("additional forbidden term")
    return result


def broken_links(path: Path, content: str) -> list[str]:
    """Resolve local Markdown file links, excluding URLs and fragment-only links."""
    result = []
    for target in re.findall(r"!?\[[^\]]*\]\(([^)]+)\)", content):
        target = target.split("#", 1)[0].split(' "', 1)[0].strip("<>")
        if not target or re.match(r"[a-zA-Z]+:", target):
            continue
        candidate = path.parent / unquote(target)
        if not candidate.exists():
            result.append(target)
    return result


def main() -> int:
    """Check staged and publishable untracked files, then return an exit status."""
    output = subprocess.check_output(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
        cwd=ROOT,
    )
    paths = sorted(set(filter(None, output.decode().split("\0"))))
    errors = 0
    for name in paths:
        path = ROOT / name
        if path.is_symlink():
            print(f"{name}: symbolic link requires manual provenance review")
            errors += 1
            continue
        if not path.is_file():
            continue
        try:
            content = path.read_text(encoding="utf-8")
        except UnicodeError:
            print(f"{name}: binary file requires manual provenance review")
            errors += 1
            continue
        for category in findings(path, content):
            print(f"{name}: {category}")
            errors += 1
        if path.suffix == ".md":
            for link in broken_links(path, content):
                print(f"{name}: missing local link {link}")
                errors += 1
    print(f"Publication check: {len(paths)} files reviewed, {errors} findings.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
