#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo/.github/workflows" "$tmp/bin"
cp approved-os.tsv ingest.py build.sh source-manifest.sh sources pupinos-archive-keyring.asc *.png "$tmp/repo/"
mkdir "$tmp/repo/tests"
cp tests/preserve-packages.sh "$tmp/repo/tests/"
cp .github/workflows/publish.yml "$tmp/repo/.github/workflows/"
printf 'example/ui\n' > "$tmp/repo/sources"
cat > "$tmp/bin/gh" <<'SH'
#!/bin/bash
case "$3" in
  repos/drobilica/apt/releases*) jq -r "$5" "$POOL" ;;
  repos/example/ui/releases*) cat "$UI" ;;
  *) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" POOL="$tmp/pool.json" UI="$tmp/ui.json"
unset GITHUB_REPOSITORY
echo '[]' > "$POOL"
cat > "$UI" <<'JSON'
[{"tag_name":"v1","draft":false,"prerelease":false,"assets":[{"name":"ui.deb","id":1,"size":4,"updated_at":"now","digest":"sha256:a"},{"name":"ignored.txt","id":2,"size":3}]},{"tag_name":"draft","draft":true,"prerelease":false,"assets":[{"name":"draft.deb","id":3}]}]
JSON
fingerprint() { "$tmp/repo/source-manifest.sh"; }
initial=$(fingerprint)
test "$initial" = "$(fingerprint)"
jq '.[0].assets |= reverse | .[0].assets[0].size = 99 | .[1].assets[0].id = 99' "$UI" > "$tmp/next"
mv "$tmp/next" "$UI"
test "$initial" = "$(fingerprint)"
jq '.[0].assets[] |= if .name=="ui.deb" then .digest="sha256:b" else . end' "$UI" > "$tmp/next"
mv "$tmp/next" "$UI"
changed=$(fingerprint)
test "$initial" != "$changed"
echo '[{"tag_name":"pool","assets":[{"name":"app.deb","id":5,"size":6}]}]' > "$POOL"
test "$changed" != "$(fingerprint)"
before=$(fingerprint)
: > "$tmp/repo/approved-os.tsv"
test "$before" != "$(fingerprint)"
echo "Source manifest tests passed"
