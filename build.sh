#!/bin/bash
# Builds the signed apt repository in site/ from the assets of the `pool` release.
# Keeps the newest KEEP versions of each package and deletes older assets.
# Needs: gh (GH_TOKEN), dpkg-deb, apt-ftparchive, gpg with the signing key imported.
set -euo pipefail
cd "$(dirname "$0")"
repo=${GITHUB_REPOSITORY:-drobilica/apt}
keep=${KEEP:-3}
suite=trixie

rm -rf dl site
mkdir -p dl site/dists/$suite/main/binary-arm64
gh release download pool -R "$repo" -D dl --pattern '*.deb' --pattern '*.json' 2>/dev/null || true

declare -A versions
for f in dl/*.deb; do
  [ -e "$f" ] || continue
  p=$(dpkg-deb -f "$f" Package)
  versions[$p]+="$(dpkg-deb -f "$f" Version) $(basename "$f")"$'\n'
done
for p in "${!versions[@]}"; do
  sorted=$(printf '%s' "${versions[$p]}" | sort -V -r -k1,1)
  n=0
  while read -r v f; do
    [ -n "$f" ] || continue
    n=$((n + 1))
    if [ "$n" -le "$keep" ]; then
      d=site/pool/main/${p:0:1}/$p
      mkdir -p "$d"
      mv "dl/$f" "$d/"
    elif [ -n "${GITHUB_ACTIONS:-}" ]; then
      echo "dropping $f"
      gh release delete-asset pool "$f" -R "$repo" -y
    fi
  done <<< "$sorted"
done
cp dl/*.json site/ 2>/dev/null || true

(cd site && apt-ftparchive packages pool > dists/$suite/main/binary-arm64/Packages)
gzip -9kn site/dists/$suite/main/binary-arm64/Packages
xz -9k site/dists/$suite/main/binary-arm64/Packages
apt-ftparchive \
  -o APT::FTPArchive::Release::Origin=pupinOS \
  -o APT::FTPArchive::Release::Label=pupinOS \
  -o APT::FTPArchive::Release::Suite=$suite \
  -o APT::FTPArchive::Release::Codename=$suite \
  -o APT::FTPArchive::Release::Architectures=arm64 \
  -o APT::FTPArchive::Release::Components=main \
  -o APT::FTPArchive::Release::Description="pupinOS packages" \
  release site/dists/$suite > site/dists/$suite/Release
gpg --batch --yes --clearsign -o site/dists/$suite/InRelease site/dists/$suite/Release
gpg --batch --yes -abs -o site/dists/$suite/Release.gpg site/dists/$suite/Release

cp pupinos-archive-keyring.asc site/
gpg --dearmor < pupinos-archive-keyring.asc > site/pupinos-archive-keyring.pgp
{
  echo '<!DOCTYPE html><meta charset="utf-8"><title>pupinOS apt repository</title>'
  echo '<pre>pupinOS apt repository (Debian trixie, arm64)'
  echo
  echo 'Source: https://github.com/drobilica/apt'
  echo 'Key:    <a href="pupinos-archive-keyring.asc">pupinos-archive-keyring.asc</a>'
  echo
  echo 'Packages:'
  (cd site && find pool -name '*.deb' | sort | sed 's|.*|  <a href="&">&</a>|')
  echo '</pre>'
} > site/index.html
touch site/.nojekyll
find site -type f | sort
