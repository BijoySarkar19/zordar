#!/usr/bin/env python3
"""Fail if the APK is over the 50 MB budget in docs/TECH_SPEC.md."""

import sys
from pathlib import Path

LIMIT_MB = 50


def main():
    size = Path(sys.argv[1]).stat().st_size / 1_000_000
    print(f"APK size: {size:.1f} MB. Limit: {LIMIT_MB} MB")
    return 1 if size >= LIMIT_MB else 0


if __name__ == "__main__":
    sys.exit(main())
