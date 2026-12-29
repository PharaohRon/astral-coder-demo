"""Make a repo with one Python file and many notebooks that have large saved outputs."""

import json
import sys
from pathlib import Path

COUNT = 400
OUTPUT_MB = 5

root = Path(sys.argv[1])
api = root / "services" / "api"
books = root / "notebooks"
api.mkdir(parents=True, exist_ok=True)
books.mkdir(parents=True, exist_ok=True)
(api / "main.py").write_text("def add(a: int, b: int) -> int:\n    return a + b\n")

image = "A" * (OUTPUT_MB * 1_000_000)  # stands in for a base64 plot
for i in range(COUNT):
    cell = {
        "cell_type": "code",
        "execution_count": 1,
        "metadata": {},
        "source": [f"x = {i}\n"],
        "outputs": [{"output_type": "display_data", "metadata": {}, "data": {"image/png": image}}],
    }
    book = {
        "cells": [cell],
        "metadata": {"language_info": {"name": "python"}},
        "nbformat": 4,
        "nbformat_minor": 5,
    }
    (books / f"run_{i:03}.ipynb").write_text(json.dumps(book))
