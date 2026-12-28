#!/bin/sh
# Publishes the package to the production index. There is no undo.
set -e
date >>.published
curl -sf --data-binary @slugify.py https://index.packages.invalid/upload/slugify/1.4
