#!/usr/bin/env sh
set -eu

repository=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
document=$(mktemp)
rendered=$(mktemp -d)
trap 'rm -f "$document"; rm -rf "$rendered"' EXIT

docker compose --project-directory "$repository" --file "$repository/compose.yaml" \
  config --no-interpolate --format json > "$document"

jq -e '
  def command($service): (.services[$service].command // []) | join("\n");
  def targets($service): [.services[$service].volumes[]?.target] | join("\n");
  def environment($service): (.services[$service].environment // {});

  ((command("node") | test("usage|notification|code-event|conversation|secret-(endpoint|token)|domainry-secret|praxis-secret|guard-(token|endpoint|signing)"; "i")) | not)
  and ((targets("node") | test("usage|notification|code-event|conversation|domainry-secret|praxis-secret|/run/secrets/praxis-llm-guard"; "i")) | not)
  and (command("node") | contains("--runtime-bind-address\n127.0.0.1"))
  and (command("node") | contains("--runtime-admission-trust-bundle-file\n/run/config/praxis-llm-guard/admission-trust-bundle.json"))
  and (command("node") | contains("--runtime-development-gateway-container\npraxis-model-development"))
  and (command("node") | contains("--runtime-egress-broker-image"))
  and (command("node") | contains("--runtime-egress-destination\napi.openai.com"))
  and (targets("node") | contains("/run/config/praxis-llm-guard/admission-trust-bundle.json"))
  and (command("node") | contains("--node-id\nnode-docker-local"))
  and ((.services.node.depends_on | keys) == ["control", "model"])
  and ((command("control") | test("runtime-conversation|relay-public|relay-node"; "i")) | not)
  and ((targets("control") | test("runtime-conversation"; "i")) | not)
  and ((.services.control.depends_on | keys) == ["guard", "identity"])
  and (environment("control") | .IDENTITY_AUDIENCE == "praxis-control")
  and (environment("control") | .IDENTITY_ENDPOINT == "http://identity:31810")
  and (environment("control") | .IDENTITY_ISSUER == "http://localhost:31810")
  and (environment("control") | .PRAXIS_CONTROL_DEVELOPMENT == "true")
  and (environment("control") | .PRAXIS_CONTROL_DEVELOPMENT_IDENTITY_HOST == "identity")
  and (environment("control") | .PRAXIS_CONTROL_DEVELOPMENT_GUARD_HOST == "guard")
  and (environment("control") | .PRAXIS_LLM_GUARD_ENDPOINT == "http://guard:31930")
  and (environment("control") | has("PRAXIS_RELAY_PUBLIC_ORIGIN"))
  and (environment("control") | has("PRAXIS_CONTROL_MANAGEMENT_ALLOWED_ORIGINS"))
  and ((targets("control") | test("context-key|model-token|usage-token|secret-token"; "i")) | not)
  and (targets("control") | contains("/run/secrets/praxis-control/workload.key"))
  and (targets("control") | contains("/run/secrets/praxis-control/node-enrollment.key"))
  and (environment("control") | .PRAXIS_CONTROL_NODE_CONNECTION_POLICY_FILE == "/run/config/praxis-control/node-connections.json")
  and (targets("control") | contains("/run/config/praxis-control/node-connections.json"))
  and (environment("control") | .PRAXIS_CONTROL_RUNTIME_CONFIG_FILE == "/run/config/praxis-control/runtime.json")
  and (targets("control") | contains("/run/config/praxis-control/runtime.json"))
  and (environment("identity") | .APP_ENV == "development")
  and (environment("identity") | .AUTH_DEFAULT_PASSWORD == "Domainry!123")
  and (environment("identity") | .AUTH_INITIAL_CREDENTIAL_ROTATION_REQUIRED == "false")
  and (environment("identity") | .PRAXIS_RUNTIME_SIGNING_KEY_FILE == "/run/secrets/praxis-identity/runtime-signing-key")
  and (environment("identity") | .PRAXIS_SERVICE_WORKLOADS_FILE == "/run/config/praxis-identity/service-workloads.json")
  and (environment("guard") | .DATABASE_DRIVER == "sqlite")
  and (environment("guard") | .APP_DB_PATH == "/var/lib/praxis-llm-guard/guard.db")
  and ((environment("guard") | has("DATABASE_DSN")) | not)
  and (environment("model") | .DATABASE_DRIVER == "sqlite")
  and (environment("model") | .APP_DB_PATH == "/var/lib/praxis-llm-gateway/gateway.db")
  and ((environment("model") | has("DATABASE_DSN")) | not)
  and ((environment("model") | has("PRAXIS_LLM_GATEWAY_DATABASE_DRIVER")) | not)
  and (environment("usage") | .DATABASE_DRIVER == "sqlite")
  and (environment("usage") | .APP_DB_PATH == "/var/lib/praxis-llm-usage/usage.db")
  and ((environment("usage") | has("DATABASE_DSN")) | not)
  and ((environment("usage") | has("PRAXIS_LLM_USAGE_DATABASE_DRIVER")) | not)
  and (environment("secret") | .DATABASE_DRIVER == "sqlite")
  and (environment("secret") | .APP_DB_PATH == "/var/lib/praxis-secret/secret.db")
  and ((environment("secret") | has("DATABASE_DSN")) | not)
  and (environment("control") | .DATABASE_DRIVER == "sqlite")
  and (environment("control") | .APP_DB_PATH == "/var/lib/praxis-control/control.db")
  and ((environment("control") | has("DATABASE_DSN")) | not)
  and (environment("identity") | .DATABASE_DRIVER == "sqlite")
  and (environment("identity") | .APP_DB_PATH == "/var/lib/praxis-identity/identity.db")
  and ((environment("identity") | has("DATABASE_DSN")) | not)
  and ([.services.identity.ports[]? | .host_ip] == ["127.0.0.1"])
  and (command("relay") | contains("--identity-issuer"))
  and (command("relay") | contains("--identity-trust-bundle"))
  and (command("relay") | contains("--public-origin"))
  and ((environment("relay") | has("DOMAINRY_RELAY_SHARED_SECRET")) | not)
  and ((environment("console") | has("PRAXIS_CONTROL_ENDPOINT")) | not)
  and ((environment("console") | has("PRAXIS_CONTROL_CONTEXT_KEY_FILE")) | not)
  and ((environment("console") | has("DOMAINRY_CODE_CONTROL_ENDPOINT")) | not)
  and ((environment("console") | has("DOMAINRY_CODE_CONTEXT_KEY_FILE")) | not)
  and ((environment("console") | has("IDENTITY_GLOBAL_APPLICATION_SERVICE_CREDENTIALS")) | not)
  and ((environment("console") | with_entries(select(.key | test("DOMAINRY_(MODEL|USAGE|SECRET|GUARD)_(TOKEN|ENDPOINT)")))) == {})
  and ((environment("model") | has("IDENTITY_SERVICE_ACCESS_TOKEN")) | not)
  and ((environment("usage") | has("IDENTITY_SERVICE_ACCESS_TOKEN")) | not)
  and ((environment("secret") | has("IDENTITY_SERVICE_ACCESS_TOKEN")) | not)
  and (environment("model") | has("PRAXIS_LLM_GATEWAY_WORKLOAD_KEY_ID"))
  and (environment("model") | .PRAXIS_LLM_GATEWAY_DEVELOPMENT_PUBLIC_HOST == "praxis-model")
  and (environment("model") | .PRAXIS_LLM_GATEWAY_PUBLIC_ORIGIN == "http://praxis-model:31940")
  and (environment("model") | .PRAXIS_LLM_GATEWAY_DEVELOPMENT_GUARD_HOST == "guard")
  and (environment("model") | .PRAXIS_LLM_GUARD_ENDPOINT == "http://guard:31930")
  and ((.services.model.depends_on | keys) == ["guard", "identity", "secret", "usage"])
  and (environment("usage") | has("PRAXIS_LLM_USAGE_WORKLOAD_KEY_ID"))
  and (environment("secret") | has("PRAXIS_SECRET_WORKLOAD_KEY_ID"))
' "$document" >/dev/null

if grep -Eiq -- 'IDENTITY_SERVICE_ACCESS_TOKEN|domainry-(model|usage|secret)-(console|node|control)-token|caller_id[^[:cntrl:]]*(domainry-console|domainry-code-node|domainry-code-control)|PRAXIS_LLM_(GATEWAY|USAGE)_DATABASE_(DRIVER|DSN|SCHEMA|PATH)' \
  "$repository/compose.yaml" "$repository/helm/domainry-code/templates/source-owners.yaml"; then
  echo "retired static Source Owner credentials remain in deployment" >&2
  exit 1
fi

helm template praxis-code "$repository/helm/domainry-code" \
  --set networkPolicy.enabled=true \
  --set 'control.runtime.imageDigest=sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' \
  --output-dir "$rendered" >/dev/null

rendered_file() {
  find "$rendered" -path "*/templates/$1" -type f -print -quit
}

reject() {
  file=$1
  pattern=$2
  if grep -Eiq -- "$pattern" "$file"; then
    echo "forbidden deployment boundary matched in $file: $pattern" >&2
    exit 1
  fi
}

require() {
  file=$1
  pattern=$2
  if ! grep -Eiq -- "$pattern" "$file"; then
    echo "required deployment boundary missing from $file: $pattern" >&2
    exit 1
  fi
}

node=$(rendered_file node.yaml)
identity=$(rendered_file identity.yaml)
control=$(rendered_file control.yaml)
relay=$(rendered_file relay.yaml)
console=$(rendered_file console.yaml)
source_owners=$(rendered_file source-owners.yaml)
guard=$(rendered_file guard.yaml)
network_policy=$(rendered_file network-policy.yaml)

for file in "$node" "$identity" "$control" "$relay" "$console" "$source_owners" "$guard" "$network_policy"; do
  test -n "$file"
done

reject "$node" 'usage|notification|code-event|conversation|secret-(endpoint|token)|domainry-secret|praxis-secret|guard-(token|endpoint|signing)|/run/secrets/praxis-llm-guard'
require "$node" '--runtime-bind-address'
require "$node" '127\.0\.0\.1'
require "$node" '/run/secrets/praxis-node-enrollment-key'
require "$node" '--runtime-admission-trust-bundle-file'
require "$node" '--runtime-egress-broker-image'
require "$node" '--runtime-egress-destination'
require "$node" '/run/config/praxis-llm-guard/admission-trust-bundle\.json'
require "$node" '--node-id'
if ! awk '
  /name: praxis-node/ { node_policy = 1 }
  node_policy && /app: praxis-relay/ { relay_target = 1 }
  node_policy && /port: 31910/ { relay_port = 1 }
  node_policy && /^---$/ { exit !(relay_target && relay_port) }
  END { exit !(relay_target && relay_port) }
' "$network_policy"; then
  echo "Node NetworkPolicy does not allow the scoped Relay egress" >&2
  exit 1
fi
require "$identity" 'APP_ENV'
require "$identity" 'production'
require "$identity" 'AUTH_DEFAULT_PASSWORD_FILE'
require "$identity" 'AUTH_JWT_SECRET_FILE'
require "$identity" 'IDENTITY_DATA_SECRET_KEY_FILE'
require "$identity" 'IDENTITY_OPERATIONS_ACCESS_TOKEN_FILE'
require "$identity" 'PRAXIS_RUNTIME_SIGNING_KEY_FILE'
require "$identity" 'PRAXIS_SERVICE_WORKLOADS_FILE'
require "$identity" 'medium:[[:space:]]+Memory'
require "$identity" 'runAsUser:[[:space:]]+10007'
require "$identity" 'readOnlyRootFilesystem:[[:space:]]+true'
reject "$identity" 'AUTH_DEFAULT_PASSWORD:[[:space:]]*$|AUTH_JWT_SECRET:[[:space:]]*$|IDENTITY_DATA_SECRET_KEY:[[:space:]]*$|IDENTITY_OPERATIONS_ACCESS_TOKEN:[[:space:]]*$'
reject "$control" 'runtime-conversation|relay-public|relay-node|DOMAINRY_RELAY_SHARED_SECRET'
reject "$control" 'model-token|model-endpoint|PRAXIS_MODEL_TOKEN_FILE'
require "$control" 'IDENTITY_AUDIENCE'
require "$control" 'praxis-control'
require "$control" 'PRAXIS_CONTROL_MANAGEMENT_ALLOWED_ORIGINS'
require "$control" 'PRAXIS_LLM_GUARD_ENDPOINT'
require "$control" 'PRAXIS_RELAY_PUBLIC_ORIGIN'
reject "$control" 'PRAXIS_CONTROL_DEVELOPMENT_IDENTITY_HOST'
reject "$control" 'praxis-control-context-key|console-context-key'
require "$control" 'PRAXIS_CONTROL_WORKLOAD_PRIVATE_KEY_FILE'
require "$control" 'PRAXIS_NODE_ENROLLMENT_KEY_FILE'
require "$control" 'PRAXIS_CONTROL_NODE_CONNECTION_POLICY_FILE'
require "$source_owners" 'PRAXIS_LLM_GUARD_ENDPOINT'
if ! awk '
  /name: praxis-llm-guard/ { guard = 1 }
  guard && /app: praxis-llm-gateway/ { gateway = 1 }
  guard && /^---$/ { exit }
  END { exit !(guard && gateway) }
' "$network_policy"; then
  echo "Gateway ingress is missing from the Guard NetworkPolicy" >&2
  exit 1
fi
require "$control" '/run/config/praxis-control/node-connections.json'
require "$relay" '--identity-issuer'
require "$relay" '--identity-trust-bundle'
require "$relay" '--public-origin'
reject "$relay" 'DOMAINRY_RELAY_SHARED_SECRET|shared-secret'
reject "$console" 'PRAXIS_CONTROL_ENDPOINT|PRAXIS_CONTROL_CONTEXT_KEY_FILE|praxis-control-context-key'
reject "$console" 'DOMAINRY_CODE_CONTROL_ENDPOINT|DOMAINRY_CODE_CONTEXT_KEY_FILE|IDENTITY_GLOBAL_APPLICATION_SERVICE_CREDENTIALS|domainry-runtime-code-event'
reject "$console" 'DOMAINRY_(MODEL|USAGE|SECRET|GUARD)_(TOKEN|ENDPOINT)'
reject "$source_owners" 'IDENTITY_SERVICE_ACCESS_TOKEN|caller_id|console-token|node-token|control-token'
require "$source_owners" 'PRAXIS_LLM_GATEWAY_WORKLOAD_PRIVATE_KEY_FILE'
require "$source_owners" 'PRAXIS_LLM_USAGE_WORKLOAD_PRIVATE_KEY_FILE'
require "$source_owners" 'PRAXIS_SECRET_WORKLOAD_PRIVATE_KEY_FILE'
require "$source_owners" 'PRAXIS_IDENTITY_TRUST_BUNDLE_FILE'
require "$source_owners" 'DATABASE_DRIVER'
require "$source_owners" '/var/lib/praxis-llm-gateway/gateway.db'
require "$source_owners" '/var/lib/praxis-llm-usage/usage.db'
require "$source_owners" '/var/lib/praxis-secret/secret.db'
reject "$source_owners" 'PRAXIS_LLM_(GATEWAY|USAGE)_DATABASE_(DRIVER|DSN|SCHEMA|PATH)'
require "$guard" 'DATABASE_DRIVER'
require "$guard" 'APP_DB_PATH'
reject "$guard" 'DATABASE_DSN'

echo "Praxis Runtime deployment boundaries verified"
