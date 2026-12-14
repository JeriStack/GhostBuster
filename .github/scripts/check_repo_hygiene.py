#!/usr/bin/env python3
"""Repository hygiene & documentation link check for GhostBuster CI.

Verifies:
1. All relative Markdown links resolve to existing files or directories.
2. No committed secrets, private voice samples, or stray build artifacts exist.
3. No unresolved Git merge conflict markers remain in source files.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent

LINK_PATTERN = re.compile(r"\]\(([^)#\s]+)")
CONFLICT_MARKERS = ("<<<<<<< ", ">>>>>>> ")
SOURCE_EXTENSIONS = {
    ".dart",
    ".py",
    ".yaml",
    ".yml",
    ".arb",
    ".gradle",
    ".kt",
    ".swift",
    ".json",
    ".xml",
}
FORBIDDEN_TRACKED_PATTERNS = (
    re.compile(r"(^|/)\.env(\.[^/]+)?$"),
    re.compile(r"\.(keystore|jks|pem|key)$", re.IGNORECASE),
    re.compile(r"(^|/)key\.properties$", re.IGNORECASE),
    re.compile(r"(^|/)buildapk\.txt$", re.IGNORECASE),
    re.compile(r"^backend-tools/voice_samples/(?!\.gitkeep$).+"),
    re.compile(r"^backend-tools/output_assets/(?!\.gitkeep$).+"),
)
ALLOWED_TRACKED_ENV_EXAMPLES = re.compile(r"(^|/)\.env\.example$")


def tracked_files() -> list[str]:
    result = subprocess.run(
        ["git", "ls-files"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=True,
    )
    return [line.strip() for line in result.stdout.splitlines() if line.strip()]


def check_markdown_links(files: list[str]) -> list[str]:
    errors: list[str] = []
    for rel_path in files:
        if not rel_path.endswith(".md"):
            continue
        md_file = REPO_ROOT / rel_path
        if not md_file.is_file():
            continue
        content = md_file.read_text(encoding="utf-8", errors="ignore")
        # Strip fenced code blocks so example snippets are not checked as links.
        stripped = re.sub(r"```.*?```", "", content, flags=re.DOTALL)
        for match in LINK_PATTERN.finditer(stripped):
            target = match.group(1)
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            resolved = (md_file.parent / target).resolve()
            if not resolved.exists():
                errors.append(f"Broken link in {rel_path}: '{target}'")
    return errors


def check_forbidden_files(files: list[str]) -> list[str]:
    errors: list[str] = []
    for rel_path in files:
        if ALLOWED_TRACKED_ENV_EXAMPLES.search(rel_path):
            continue
        for pattern in FORBIDDEN_TRACKED_PATTERNS:
            if pattern.search(rel_path):
                errors.append(f"Forbidden tracked file: {rel_path}")
                break
    return errors


def check_conflict_markers(files: list[str]) -> list[str]:
    errors: list[str] = []
    for rel_path in files:
        path = REPO_ROOT / rel_path
        if path.suffix.lower() not in SOURCE_EXTENSIONS or not path.is_file():
            continue
        try:
            lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
        except OSError:
            continue
        for idx, line in enumerate(lines, start=1):
            if any(line.startswith(marker) for marker in CONFLICT_MARKERS):
                errors.append(f"Unresolved conflict marker in {rel_path}:{idx}")
    return errors


def main() -> int:
    files = tracked_files()
    errors: list[str] = []
    errors.extend(check_markdown_links(files))
    errors.extend(check_forbidden_files(files))
    errors.extend(check_conflict_markers(files))

    if errors:
        sys.stderr.write("Repository hygiene check FAILED:\n")
        for err in errors:
            sys.stderr.write(f"  - {err}\n")
        return 1

    print(f"Repository hygiene check PASSED ({len(files)} tracked files verified).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
