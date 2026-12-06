#!/usr/bin/env bash
set -euo pipefail

release_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mode=${1:?usage: rollback.sh <compose|helm> [namespace] [helm-revision]}
namespace=${2:-default}
revision=${3:-}
release_dir="${release_root}/.releases"

case "${mode}" in
  compose)
    previous="${release_dir}/previous.env"
    current="${release_dir}/current.env"
    test -f "${previous}"
    test -f "${current}"
    cp "${current}" "${release_dir}/rollback-current.env.tmp"
    docker compose --project-directory "${release_root}" --env-file "${previous}" up -d --wait
    cp "${previous}" "${release_dir}/current.env.tmp"
    mv "${release_dir}/current.env.tmp" "${current}"
    mv "${release_dir}/rollback-current.env.tmp" "${previous}"
    ;;
  helm)
    if [[ -n "${revision}" ]]; then
      helm rollback domainry-code "${revision}" --namespace "${namespace}" --wait
    else
      helm rollback domainry-code --namespace "${namespace}" --wait
    fi
    ;;
  *)
    echo "Unsupported deployment mode: ${mode}" >&2
    exit 1
    ;;
esac

echo "Rolled back Domainry Code ${mode} deployment"
