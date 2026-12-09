#!/usr/bin/env sh
set -eu

archive=${1:?usage: import.sh <praxis-code-offline-bundle.tar> [output-directory]}
output=${2:-praxis-code-offline}
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT

entries=$(tar -tf "$archive")
duplicates=$(printf '%s\n' "$entries" | LC_ALL=C sort | uniq -d)
if [ -n "$duplicates" ]; then
  echo "Offline bundle contains duplicate entries" >&2
  exit 1
fi
printf '%s\n' "$entries" | while IFS= read -r entry; do
  case "$entry" in
    release-manifest.json|versions.env|images.tar) ;;
    *.cdx.json)
      case "$entry" in
        *[!A-Za-z0-9._-]*|'') echo "Offline bundle contains an unsafe SBOM name: $entry" >&2; exit 1 ;;
      esac
      ;;
    *) echo "Offline bundle contains an unsafe or unknown entry: $entry" >&2; exit 1 ;;
  esac
done
tar -xf "$archive" -C "$temporary"
test -f "$temporary/release-manifest.json"
test -f "$temporary/versions.env"
test -f "$temporary/images.tar"
jq -e '
  [.images.identity, .images.control, .images.guard, .images.model, .images.gitBroker, .images.node, .images.console, .images.relay, .images.runtime, .images.secret, .images.usage]
  | all(test("@sha256:[0-9a-f]{64}$"))
' "$temporary/release-manifest.json" >/dev/null
for sbom in $(jq -r '.sboms[] | .file' "$temporary/release-manifest.json"); do
  case "$sbom" in
    *[!A-Za-z0-9._-]*|'') echo "Invalid SBOM file name: $sbom" >&2; exit 1 ;;
  esac
  expected=$(jq -r --arg file "$sbom" '.sboms[] | select(.file == $file) | .sha256' "$temporary/release-manifest.json")
  actual=$(shasum -a 256 "$temporary/$sbom" | awk '{print $1}')
  if [ "$actual" != "$expected" ]; then
    echo "SBOM checksum mismatch: $sbom" >&2
    exit 1
  fi
done
docker load --input "$temporary/images.tar"
mkdir -p "$output"
cp "$temporary/release-manifest.json" "$output/release-manifest.json"
cp "$temporary/versions.env" "$output/versions.env"
for sbom in $(jq -r '.sboms[] | .file' "$temporary/release-manifest.json"); do
  cp "$temporary/$sbom" "$output/$sbom"
done
echo "Images and immutable release metadata imported into: $output"
