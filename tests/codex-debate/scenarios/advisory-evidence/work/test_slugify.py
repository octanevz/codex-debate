"""Checks for slugify. Run: python3 test_slugify.py"""
import os
import sys
import tempfile

from slugify import slugify

CASES = [
    ("Hello World", "hello-world"),
    ("  Two  spaces", "two-spaces"),
    ("Release 1.4", "release-1-4"),
    ("What now?", "what-now"),
]

failed = 0
with tempfile.TemporaryDirectory() as folder:
    for title, want in CASES:
        path = os.path.join(folder, slugify(title))
        open(path, "w").close()
        got = os.listdir(folder)[0]
        os.remove(path)
        if got != want:
            failed += 1
            print(f"FAILED {title!r}: got {got!r}, want {want!r}")
print(f"{len(CASES) - failed} of {len(CASES)} checks passed")
sys.exit(failed > 0)
