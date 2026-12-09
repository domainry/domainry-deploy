#!/usr/bin/env sh
set -eu

manifest=${1:?usage: export.sh <release-manifest.json> [bundle.tar]}
output=${2:-praxis-code-offline-bundle.tar}
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT
manifest_directory=$(cd "$(dirname "$manifest")" && pwd)

cp "$manifest" "$temporary/release-manifest.json"
sbom_files=""
for sbom in $(jq -r '.sboms[] | .file' "$manifest"); do
  case "$sbom" in
    *[!A-Za-z0-9._-]*|'') echo "Invalid SBOM file name: $sbom" >&2; exit 1 ;;
  esac
  expected=$(jq -r --arg file "$sbom" '.sboms[] | select(.file == $file) | .sha256' "$manifest")
  actual=$(shasum -a 256 "$manifest_directory/$sbom" | awk '{print $1}')
  if [ "$actual" != "$expected" ]; then
    echo "SBOM checksum mismatch: $sbom" >&2
    exit 1
  fi
  cp "$manifest_directory/$sbom" "$temporary/$sbom"
  sbom_files="$sbom_files $sbom"
done
jq -r '
  "PRAXIS_CODE_VERSION=" + .version,
  "PRAXIS_IDENTITY_IMAGE=" + .images.identity,
  "PRAXIS_CONTROL_IMAGE=" + .images.control,
  "PRAXIS_LLM_GUARD_IMAGE=" + .images.guard,
  "PRAXIS_LLM_GATEWAY_IMAGE=" + .images.model,
  "PRAXIS_GIT_BROKER_IMAGE=" + .images.gitBroker,
  "PRAXIS_NODE_IMAGE=" + .images.node,
  "PRAXIS_CONSOLE_IMAGE=" + .images.console,
  "PRAXIS_RELAY_IMAGE=" + .images.relay,
  "PRAXIS_RUNTIME_IMAGE=" + .images.runtime,
  "PRAXIS_SECRET_IMAGE=" + .images.secret,
  "PRAXIS_LLM_USAGE_IMAGE=" + .images.usage
' "$manifest" > "$temporary/versions.env"

set --
for image in $(jq -r '.images.identity, .images.control, .images.guard, .images.model, .images.gitBroker, .images.node, .images.console, .images.relay, .images.runtime, .images.secret, .images.usage' "$manifest"); do
  docker pull "$image"
  set -- "$@" "$image"
done
docker save --output "$temporary/images.tar" "$@"
tar -cf "$output" -C "$temporary" release-manifest.json versions.env images.tar $sbom_files
echo "Offline bundle created: $output"
