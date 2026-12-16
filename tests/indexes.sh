#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
export GNUPGHOME="$tmp/gnupg"
trap 'gpgconf --kill gpg-agent; rm -rf "$tmp"' EXIT
mkdir -m 700 "$GNUPGHOME"
mkdir -p "$tmp/repo" "$tmp/bin" "$tmp/packages" "$tmp/package/DEBIAN"
cp build.sh ingest.py *.png "$tmp/repo/"
touch "$tmp/repo/sources" "$tmp/repo/approved-os.tsv"
gpg --batch --passphrase '' --quick-generate-key 'APT fixture <fixture@example.invalid>' ed25519 sign 1d
gpg --armor --export > "$tmp/repo/pupinos-archive-keyring.asc"

package() {
    local name=$1 version=$2 arch=$3
    cat > "$tmp/package/DEBIAN/control" <<CTL
Package: $name
Version: $version
Architecture: $arch
Maintainer: Fixture <fixture@example.invalid>
Description: APT index test package
CTL
    dpkg-deb --build "$tmp/package" "$tmp/packages/${name}_${version}_${arch}.deb" >/dev/null
}
package mixed 1 arm64
package mixed 2 arm64
package mixed 3 amd64
package common 1 all
package desktop 1 amd64

cat > "$tmp/bin/gh" <<'SH'
#!/bin/bash
case "$1:$2" in
    api:--paginate) echo pool ;;
    release:download) cp "$FIXTURE_PACKAGES"/*.deb "$7/" ;;
    *) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" FIXTURE_PACKAGES="$tmp/packages"
unset GITHUB_ACTIONS
KEEP=1 "$tmp/repo/build.sh" > "$tmp/build.log"
cd "$tmp/repo/site"
arm=dists/trixie/main/binary-arm64/Packages
desktop=dists/trixie/main/binary-amd64/Packages
for index in "$arm" "$desktop"; do
    grep -qx 'Architecture: all' "$index"
    grep -qx 'Package: common' "$index"
    gzip -cd "$index.gz" | cmp - "$index"
    xz -cd "$index.xz" | cmp - "$index"
done
grep -qx 'Architecture: arm64' "$arm"
grep -qx 'Architecture: amd64' "$desktop"
grep -qx 'Package: desktop' "$desktop"
if grep -Eq '^Architecture: amd64$|^Package: desktop$|^Version: 3$' "$arm"; then exit 1; fi
if grep -Eq '^Architecture: arm64$|^Version: 2$' "$desktop"; then exit 1; fi
grep -qx 'Version: 2' "$arm"
grep -qx 'Version: 3' "$desktop"
grep -qx 'Architectures: arm64 amd64' dists/trixie/Release
sha256sum --check manifest
echo 'APT architecture indexes passed'

cd "$tmp/repo"
mkdir incoming
package pupinos-system 1 arm64
file=pupinos-system_1_arm64.deb
cp "$tmp/packages/$file" incoming/
printf 'packages\t%s\t%s\n' "$(sha256sum "incoming/$file" | cut -d' ' -f1)" "$file" > approved-os.tsv
reject() {
    if python3 ingest.py "$@" 2>"$tmp/error"; then echo 'unexpected success'; exit 1; fi
    grep -Eq 'Reserved OS asset|Unexpected source|OS approval mismatch|Conflicting package' "$tmp/error"
}
reject drobilica/apt pool incoming
python3 ingest.py drobilica/pupinOS other incoming
test ! -e "dl/$file"
python3 ingest.py drobilica/pupinOS packages incoming
python3 ingest.py verify - dl
cp "dl/$file" incoming/alias_arm64.deb
reject drobilica/pupinUI v1 incoming
mv incoming/alias_arm64.deb incoming/imager.json
reject drobilica/pupin-sdk v1 incoming
mv incoming/imager.json "incoming/$file"
echo changed >> "incoming/$file"
reject drobilica/pupinOS packages incoming
mkdir second
cp "$tmp/packages/common_1_all.deb" second/other_all.deb
reject drobilica/apt pool second
package common 1-0 all
cp "$tmp/packages/common_1-0_all.deb" second/other_all.deb
reject drobilica/apt pool second
echo 'Approval and collision tests passed'
