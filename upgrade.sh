#!/usr/bin/env bash
set -euo pipefail

release_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
manifest=${1:?usage: upgrade.sh <release-manifest.json> [compose|helm] [namespace]}
mode=${2:-compose}
namespace=${3:-default}
release_dir="${release_root}/.releases"
manifest_dir="$(cd "$(dirname "${manifest}")" && pwd)"

command -v jq >/dev/null
command -v shasum >/dev/null
jq -e '
  [.images.identity, .images.control, .images.guard, .images.model, .images.gitBroker, .images.node, .images.console, .images.relay, .images.runtime, .images.secret, .images.usage]
  | all(test("@sha256:[0-9a-f]{64}$"))
' "${manifest}" >/dev/null
jq -e '
  [.sboms.identity, .sboms.control, .sboms.guard, .sboms.model, .sboms.gitBroker, .sboms.node, .sboms.console, .sboms.relay, .sboms.runtime, .sboms.secret, .sboms.usage] as $sboms
  | all($sboms[]; .file | test("^[A-Za-z0-9._-]+[.]cdx[.]json$"))
  and all($sboms[]; .sha256 | test("^[0-9a-f]{64}$"))
' "${manifest}" >/dev/null
while IFS=$'\t' read -r sbom_file expected_sha256; do
  actual_sha256="$(shasum -a 256 "${manifest_dir}/${sbom_file}" | awk '{print $1}')"
  if [[ "${actual_sha256}" != "${expected_sha256}" ]]; then
    echo "SBOM checksum mismatch: ${sbom_file}" >&2
    exit 1
  fi
done < <(jq -r '.sboms[] | [.file, .sha256] | @tsv' "${manifest}")

version="$(jq -r '.version' "${manifest}")"
case "${version}" in
  *[!A-Za-z0-9._-]*|'') echo "Invalid release version" >&2; exit 1 ;;
esac
identity_image="$(jq -r '.images.identity' "${manifest}")"
control_image="$(jq -r '.images.control' "${manifest}")"
guard_image="$(jq -r '.images.guard' "${manifest}")"
model_image="$(jq -r '.images.model' "${manifest}")"
git_broker_image="$(jq -r '.images.gitBroker' "${manifest}")"
node_image="$(jq -r '.images.node' "${manifest}")"
console_image="$(jq -r '.images.console' "${manifest}")"
relay_image="$(jq -r '.images.relay' "${manifest}")"
runtime_image="$(jq -r '.images.runtime' "${manifest}")"
secret_image="$(jq -r '.images.secret' "${manifest}")"
usage_image="$(jq -r '.images.usage' "${manifest}")"

case "${mode}" in
  compose)
    command -v docker >/dev/null
    mkdir -p "${release_dir}"
    candidate="${release_dir}/${version}.env"
    temporary="${candidate}.tmp"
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
    ' "${manifest}" > "${temporary}"
    mv "${temporary}" "${candidate}"
    docker pull "${identity_image}"
    docker pull "${control_image}"
    docker pull "${guard_image}"
    docker pull "${model_image}"
    docker pull "${git_broker_image}"
    docker pull "${node_image}"
    docker pull "${console_image}"
    docker pull "${relay_image}"
    docker pull "${runtime_image}"
    docker pull "${secret_image}"
    docker pull "${usage_image}"
    if [[ -f "${release_dir}/current.env" ]]; then
      cp "${release_dir}/current.env" "${release_dir}/previous.env.tmp"
      mv "${release_dir}/previous.env.tmp" "${release_dir}/previous.env"
    fi
    if ! docker compose --project-directory "${release_root}" --env-file "${candidate}" up -d --wait; then
      if [[ -f "${release_dir}/previous.env" ]]; then
        docker compose --project-directory "${release_root}" --env-file "${release_dir}/previous.env" up -d --wait
      fi
      exit 1
    fi
    cp "${candidate}" "${release_dir}/current.env.tmp"
    mv "${release_dir}/current.env.tmp" "${release_dir}/current.env"
    ;;
  helm)
    command -v helm >/dev/null
    helm upgrade --install praxis-code "${release_root}/helm/domainry-code" \
      --namespace "${namespace}" --create-namespace --atomic --wait \
      --set-string "version=${version}" \
      --set-string "identity.image=${identity_image}" \
      --set-string "control.image=${control_image}" \
      --set-string "guard.image=${guard_image}" \
      --set-string "model.image=${model_image}" \
      --set-string "gitBroker.image=${git_broker_image}" \
      --set-string "node.image=${node_image}" \
      --set-string "node.runtimeEgress.brokerImage=${node_image}" \
      --set-string "console.image=${console_image}" \
      --set-string "relay.image=${relay_image}" \
      --set-string "node.runtimeImage=${runtime_image}" \
      --set-string "secret.image=${secret_image}" \
      --set-string "usage.image=${usage_image}"
    ;;
  *)
    echo "Unsupported deployment mode: ${mode}" >&2
    exit 1
    ;;
esac

echo "Applied Praxis Code release ${version} with ${mode}"
