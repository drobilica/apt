#!/bin/bash
# Builds the signed apt repository in site/ from the .deb assets of the `pool` release (filled
# by upload.sh from private repos) and of the published releases of the repos in `sources`.
# Keeps the newest KEEP versions of each package and architecture.
# Needs: gh (GH_TOKEN), dpkg-deb, apt-ftparchive, gpg with the signing key imported.
set -euo pipefail
cd "$(dirname "$0")"
repo=${GITHUB_REPOSITORY:-drobilica/apt}
keep=${KEEP:-3}
suite=trixie
architectures=(arm64 amd64)

rm -rf dl site
mkdir -p dl site/pool
release_tags() {
  gh api --paginate "repos/$1/releases?per_page=100" --jq "$2"
}

tags=$(release_tags "$repo" '.[].tag_name')
if grep -qxF pool <<< "$tags"; then
  gh release download pool -R "$repo" -D dl --pattern '*.deb' --pattern '*.json'
fi
declare -A pooled
for f in dl/*; do [ -e "$f" ] && pooled[$(basename "$f")]=1; done
while read -r src; do
  [ -n "$src" ] && [ "${src:0:1}" != "#" ] || continue
  tags=$(release_tags "$src" '.[] | select((.draft or .prerelease | not) or .tag_name == "packages") | .tag_name' |
    awk 'NR <= 10 || $0 == "packages"') || {
    echo "cannot list releases of $src" >&2
    exit 1
  }
  for tag in $tags; do
    assets=$(gh release view "$tag" -R "$src" --json assets --jq '.assets[].name')
    if grep -q '\.deb$' <<< "$assets"; then
      gh release download "$tag" -R "$src" -D dl --pattern '*.deb' --skip-existing
    fi
    if [ ! -e dl/imager.json ] && grep -qx 'imager.json' <<< "$assets"; then
      gh release download "$tag" -R "$src" -D dl --pattern imager.json
    fi
  done
done < sources

newest_first() {
  local out=() v f i
  while read -r v f; do
    [ -n "$f" ] || continue
    for ((i = 0; i < ${#out[@]}; i++)); do
      dpkg --compare-versions "$v" gt "${out[i]%% *}" && break
    done
    out=("${out[@]:0:i}" "$v $f" "${out[@]:i}")
  done <<< "$1"
  printf '%s\n' "${out[@]}"
}

declare -A versions
for f in dl/*.deb; do
  [ -e "$f" ] || continue
  p=$(dpkg-deb -f "$f" Package)
  arch=$(dpkg-deb -f "$f" Architecture)
  case "$arch" in
    arm64|amd64|all) ;;
    *) echo "unsupported architecture for $f: $arch" >&2; exit 1 ;;
  esac
  [[ "$f" == *"_$arch.deb" ]] || { echo "architecture suffix mismatch: $f" >&2; exit 1; }
  versions["$p/$arch"]+="$(dpkg-deb -f "$f" Version) $(basename "$f")"$'\n'
done
for key in "${!versions[@]}"; do
  p=${key%/*}
  sorted=$(newest_first "${versions[$key]}")
  n=0
  while read -r v f; do
    [ -n "$f" ] || continue
    n=$((n + 1))
    if [ "$n" -le "$keep" ]; then
      d=site/pool/main/${p:0:1}/$p
      mkdir -p "$d"
      mv "dl/$f" "$d/"
    elif [ -n "${GITHUB_ACTIONS:-}" ] && [ -n "${pooled[$f]:-}" ]; then
      echo "dropping $f"
      gh release delete-asset pool "$f" -R "$repo" -y
    fi
  done <<< "$sorted"
done
cp dl/*.json site/ 2>/dev/null || true

indexes=()
for arch in "${architectures[@]}"; do
  index=dists/$suite/main/binary-$arch/Packages
  mkdir -p "site/${index%/*}"
  (cd site && apt-ftparchive -a "$arch" packages pool > "$index")
  gzip -9kn "site/$index"
  xz -9k "site/$index"
  indexes+=("$index")
done
apt-ftparchive \
  -o APT::FTPArchive::Release::Origin=pupinOS \
  -o APT::FTPArchive::Release::Label=pupinOS \
  -o APT::FTPArchive::Release::Suite=$suite \
  -o APT::FTPArchive::Release::Codename=$suite \
  -o "APT::FTPArchive::Release::Architectures=${architectures[*]}" \
  -o APT::FTPArchive::Release::Components=main \
  -o APT::FTPArchive::Release::Description="pupinOS packages" \
  release site/dists/$suite > Release.tmp
mv Release.tmp site/dists/$suite/Release
gpg --batch --yes --clearsign -o site/dists/$suite/InRelease site/dists/$suite/Release
gpg --batch --yes -abs -o site/dists/$suite/Release.gpg site/dists/$suite/Release

cp pupinos-archive-keyring.asc *.png site/
gpg --dearmor < pupinos-archive-keyring.asc > site/pupinos-archive-keyring.pgp
gpgv --keyring "$PWD/site/pupinos-archive-keyring.pgp" site/dists/$suite/InRelease
gpgv --keyring "$PWD/site/pupinos-archive-keyring.pgp" site/dists/$suite/Release.gpg site/dists/$suite/Release
{
  echo '<!DOCTYPE html><meta charset="utf-8"><title>pupinOS apt repository</title>'
  echo '<pre>Pupin apt repository (trixie, arm64 and amd64)'
  echo
  echo 'Source: https://github.com/drobilica/apt'
  echo 'Key:    <a href="pupinos-archive-keyring.asc">pupinos-archive-keyring.asc</a>'
  echo 'Pupin Desktop: <a href="https://github.com/drobilica/pupin-sdk/releases">amd64 releases and corresponding source</a>'
  echo
  echo 'Packages:'
  (cd site && find pool -name '*.deb' | sort | sed 's|.*|  <a href="&">&</a>|')
  echo '</pre>'
} > site/index.html
touch site/.nojekyll
(cd site && sha256sum "${indexes[@]}" $(ls *.json 2>/dev/null)) > site/manifest
find site -type f | sort
