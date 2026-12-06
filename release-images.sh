#!/usr/bin/env bash
set -euo pipefail

release_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
release_version="$(tr -d '[:space:]' < "${release_root}/VERSION")"
release_registry="${DOMAINRY_REGISTRY:-ghcr.io/domainry}"
release_output="${release_root}/dist"

command -v docker >/dev/null
command -v jq >/dev/null
protocol_version="$(tr -d '[:space:]' < "${release_root}/../domainry-code-protocol/VERSION")"
manifest_protocol_version="$(jq -r '.protocolVersion' "${release_root}/release-manifest.json")"
if [[ "${manifest_protocol_version}" != "${protocol_version}" ]]; then
  echo "release-manifest protocol ${manifest_protocol_version} does not match domainry-code-protocol ${protocol_version}" >&2
  exit 1
fi
mkdir -p "${release_output}"

control_ref="${release_registry}/code-control:${release_version}"
guard_ref="${release_registry}/guard:${release_version}"
model_ref="${release_registry}/model:${release_version}"
node_ref="${release_registry}/code-node:${release_version}"
console_ref="${release_registry}/console:${release_version}"
relay_ref="${release_registry}/code-relay:${release_version}"
runtime_ref="${release_registry}/code-runtime:${release_version}"
secret_ref="${release_registry}/secret:${release_version}"
usage_ref="${release_registry}/usage:${release_version}"

VERSION="${release_version}" docker buildx bake \
  --allow=fs.read=.. \
  --file "${release_root}/docker-bake.hcl" \
  --set "control.tags=${control_ref}" \
  --set "guard.tags=${guard_ref}" \
  --set "model.tags=${model_ref}" \
  --set "node.tags=${node_ref}" \
  --set "console.tags=${console_ref}" \
  --set "relay.tags=${relay_ref}" \
  --set "runtime.tags=${runtime_ref}" \
  --set "secret.tags=${secret_ref}" \
  --set "usage.tags=${usage_ref}" \
  --push

image_digest() {
  local reference="$1"
  local digest
  digest="$(docker buildx imagetools inspect "${reference}" | awk '$1 == "Digest:" { print $2; exit }')"
  if [[ ! "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    echo "Cannot resolve immutable digest for ${reference}" >&2
    return 1
  fi
  printf '%s' "${digest}"
}

control_digest="$(image_digest "${control_ref}")"
guard_digest="$(image_digest "${guard_ref}")"
model_digest="$(image_digest "${model_ref}")"
node_digest="$(image_digest "${node_ref}")"
console_digest="$(image_digest "${console_ref}")"
relay_digest="$(image_digest "${relay_ref}")"
runtime_digest="$(image_digest "${runtime_ref}")"
secret_digest="$(image_digest "${secret_ref}")"
usage_digest="$(image_digest "${usage_ref}")"
manifest="${release_output}/release-manifest-${release_version}.json"
temporary_manifest="${manifest}.tmp"

jq -n \
  --arg version "${release_version}" \
  --arg protocolVersion "${protocol_version}" \
  --arg control "${control_ref}@${control_digest}" \
  --arg guard "${guard_ref}@${guard_digest}" \
  --arg model "${model_ref}@${model_digest}" \
  --arg node "${node_ref}@${node_digest}" \
  --arg console "${console_ref}@${console_digest}" \
  --arg relay "${relay_ref}@${relay_digest}" \
  --arg runtime "${runtime_ref}@${runtime_digest}" \
  --arg secret "${secret_ref}@${secret_digest}" \
  --arg usage "${usage_ref}@${usage_digest}" \
  '{
    version: $version,
    protocolVersion: $protocolVersion,
    images: {control: $control, guard: $guard, model: $model, node: $node, console: $console, relay: $relay, runtime: $runtime, secret: $secret, usage: $usage},
    runtime: {workspacePath: "/workspace", servicePort: 3000, uid: 10001, gid: 10001}
  }' > "${temporary_manifest}"
mv "${temporary_manifest}" "${manifest}"
echo "Published one release set: ${manifest}"
