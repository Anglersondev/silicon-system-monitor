#!/usr/bin/env python3
"""Generate the macOS icon catalog and website icon from the product artwork."""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "docs/images/silicon-system-monitor-app-icon.png"
CATALOG = ROOT / "App/OptiStats/Resources/Assets.xcassets/AppIcon.appiconset"

def render(size, destination):
    subprocess.run(
        ["sips", "-z", str(size), str(size), str(MASTER), "--out", str(destination)],
        check=True,
        stdout=subprocess.DEVNULL,
    )

for image in json.loads((CATALOG / "Contents.json").read_text())["images"]:
    size = int(image["size"].split("x")[0]) * int(image["scale"].rstrip("x"))
    render(size, CATALOG / image["filename"])

render(256, ROOT / "site/assets/icon.png")
