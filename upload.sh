#!/bin/bash
# Adds packages to drobilica.com/apt: uploads them to the `pool` release and starts a publish.
#   GH_TOKEN=<token with Contents: write on drobilica/apt> ./upload.sh <file.deb>...
set -euo pipefail
repo=${APT_REPO:-drobilica/apt}
[ $# -gt 0 ] || { echo "usage: upload.sh <file.deb>..." >&2; exit 2; }
for f in "$@"; do
  case $f in *.deb | *.json) ;; *) echo "not a .deb or .json: $f" >&2; exit 2 ;; esac
  [ -f "$f" ] || { echo "missing: $f" >&2; exit 2; }
done
gh release view pool -R "$repo" >/dev/null 2>&1 ||
  gh release create pool -R "$repo" --title pool --latest=false \
    --notes "Package files behind drobilica.com/apt. Install them with apt; see the README."
gh release upload pool -R "$repo" --clobber "$@"
gh api -X POST "repos/$repo/dispatches" -f event_type=publish >/dev/null
echo "uploaded $#, publish started"
