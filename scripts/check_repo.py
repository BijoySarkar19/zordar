#!/usr/bin/env python3
"""Check for broken local links, damaged SVG files and files that are too large."""

import re
import sys
import xml.etree.ElementTree as ElementTree
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_BYTES = 2 * 1024 * 1024
SKIP = {".git", ".gradle", "build", ".dart_tool", "node_modules", "Pods"}
LINK = re.compile(r"\]\(([^)\s]+)\)|(?:src|href)=\"([^\"]+)\"")
EXTERNAL = ("http://", "https://", "mailto:", "#")


def project_files():
    for path in sorted(ROOT.rglob("*")):
        if path.is_file() and not SKIP.intersection(path.relative_to(ROOT).parts):
            yield path


def main():
    problems = []
    for path in project_files():
        name = path.relative_to(ROOT)
        if path.stat().st_size > MAX_BYTES:
            problems.append(f"{name}: larger than 2 MB")
        if path.suffix == ".svg":
            try:
                ElementTree.parse(path)
            except ElementTree.ParseError as error:
                problems.append(f"{name}: damaged SVG ({error})")
        if path.suffix == ".md" or name.parts[0] == "website" and path.suffix == ".html":
            for match in LINK.finditer(path.read_text(encoding="utf-8")):
                target = match.group(1) or match.group(2)
                if target.startswith(EXTERNAL) or target.startswith("data:"):
                    continue
                if not (path.parent / target.split("#")[0]).exists():
                    problems.append(f"{name}: broken link to {target}")
    for problem in problems:
        print(problem)
    print(f"{len(problems)} problem(s) found")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
