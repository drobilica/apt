#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
repo=${GITHUB_REPOSITORY:-drobilica/apt}
{
    sha256sum tests/preserve-packages.sh approved-os.tsv ingest.py build.sh source-manifest.sh sources pupinos-archive-keyring.asc .github/workflows/publish.yml *.png
    printf 'KEEP=%s\n' "${KEEP:-3}"
    printf '%s\n' "$repo"
    timeout 30 gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[] | select(.tag_name == "pool") | .assets[] | select(.name | endswith(".deb") or endswith(".json")) | [.name,.id,.size,.updated_at,.digest] | @json' | sort
    while read -r src; do
        [ -n "$src" ] && [ "${src:0:1}" != "#" ] || continue
        printf '%s\n' "$src"
        timeout 30 gh api --paginate "repos/$src/releases?per_page=100" |
            jq -cs 'add | map(select((.draft or .prerelease | not) or .tag_name == "packages")) | to_entries[] | select(.key < 10 or .value.tag_name == "packages") | .value | [.tag_name, ([.assets[] | select(.name | endswith(".deb") or . == "imager.json") | [.name,.id,.size,.updated_at,.digest]] | sort)]'
    done < sources
} | sha256sum | cut -d' ' -f1
