#!/usr/bin/env sh
set -eu

manifest=${1:?usage: export.sh <release-manifest.json> [bundle.tar]}
output=${2:-domainry-code-offline-bundle.tar}
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT

cp "$manifest" "$temporary/release-manifest.json"
jq -r '
  "DOMAINRY_CODE_VERSION=" + .version,
  "DOMAINRY_CONTROL_IMAGE=" + .images.control,
  "DOMAINRY_GUARD_IMAGE=" + .images.guard,
  "DOMAINRY_MODEL_IMAGE=" + .images.model,
  "DOMAINRY_NODE_IMAGE=" + .images.node,
  "DOMAINRY_CONSOLE_IMAGE=" + .images.console,
  "DOMAINRY_RELAY_IMAGE=" + .images.relay,
  "DOMAINRY_RUNTIME_IMAGE=" + .images.runtime,
  "DOMAINRY_SECRET_IMAGE=" + .images.secret,
  "DOMAINRY_USAGE_IMAGE=" + .images.usage
' "$manifest" > "$temporary/versions.env"

set --
for image in $(jq -r '.images.control, .images.guard, .images.model, .images.node, .images.console, .images.relay, .images.runtime, .images.secret, .images.usage' "$manifest"); do
  docker pull "$image"
  set -- "$@" "$image"
done
docker save --output "$temporary/images.tar" "$@"
tar -cf "$output" -C "$temporary" release-manifest.json versions.env images.tar
echo "Offline bundle created: $output"
