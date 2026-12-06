#!/usr/bin/env sh
set -eu

archive=${1:?usage: import.sh <domainry-code-offline-bundle.tar> [output-directory]}
output=${2:-domainry-code-offline}
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT

tar -xf "$archive" -C "$temporary"
docker load --input "$temporary/images.tar"
mkdir -p "$output"
cp "$temporary/release-manifest.json" "$output/release-manifest.json"
cp "$temporary/versions.env" "$output/versions.env"
echo "Images and immutable release metadata imported into: $output"
