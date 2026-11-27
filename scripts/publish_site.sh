#!/bin/bash
# Publishes the versioned static site using GitHub Pages Actions.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
VERSION=$(python3 -c 'import json; print(json.load(open("scripts/release-version.json"))["version"])')
TAG="v$VERSION"
ASSET=$(python3 -c 'import json; r=json.load(open("scripts/release-version.json")); print(r["artifact_name"] + "-" + r["version"] + ".dmg")')
python3 scripts/check_site.py
if [[ ${1:-} == "--check" ]]; then exit 0; fi
if [[ $# != 0 ]]; then
  echo "Usage: $0 [--check]" >&2
  exit 2
fi
# Keep the Pages download aligned with the repository's latest stable release.
if [[ "$(gh release view --json tagName --jq .tagName)" != "$TAG" ]]; then
  echo "Publish $TAG as the latest release before deploying the site." >&2
  exit 1
fi
gh release view "$TAG" --json isDraft,isPrerelease,assets | python3 -c '
import json, sys
release = json.load(sys.stdin)
uploaded = {asset["name"] for asset in release["assets"]}
asset = sys.argv[1]
if release["isDraft"] or release["isPrerelease"] or {asset, asset + ".sha256"} - uploaded:
    sys.exit("Publish the stable release with its DMG and checksum before deploying the site.")
' "$ASSET"
gh workflow run pages.yml --ref main
