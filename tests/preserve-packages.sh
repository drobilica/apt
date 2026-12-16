#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo 'approved-os-v1' > site/approval-policy
if [[ ${PRESERVE:-true} == false ]] && timeout 15 curl -fsSL https://drobilica.com/apt/approval-policy | cmp -s - site/approval-policy; then
    exit 0
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
base=https://drobilica.com/apt/dists/trixie
timeout 30 curl -fsSL "$base/InRelease" > "$tmp/InRelease"
gpgv --keyring "$PWD/site/pupinos-archive-keyring.pgp" --output "$tmp/Release" "$tmp/InRelease"
for arch in arm64 amd64; do
    path="main/binary-$arch/Packages"
    timeout 30 curl -fsSL "$base/$path" > "$tmp/Packages"
    awk -v file="$path" 'length($1)==64 && $3==file {print $1 "  Packages"}' "$tmp/Release" |
        (cd "$tmp" && sha256sum --check -)
    for index in "$tmp/Packages" "site/dists/trixie/$path"; do
        awk '/^Filename: /{f=$2} /^SHA256: /{print f,$2}' "$index" | sort > "$index.compare"
    done
    diff -u "$tmp/Packages.compare" "site/dists/trixie/$path.compare"
    rm "site/dists/trixie/$path.compare"
done
