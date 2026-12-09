#!/usr/bin/env sh
set -eu

repository=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
document=$(mktemp)
rendered=$(mktemp -d)
rendered_kubernetes=$(mktemp -d)
trap 'rm -f "$document"; rm -rf "$rendered" "$rendered_kubernetes"' EXIT

docker compose --project-directory "$repository" --file "$repository/compose.yaml" \
  config --no-interpolate --format json > "$document"

jq -e '
  def command($service): (.services[$service].command // []) | join("\n");
  def targets($service): [.services[$service].volumes[]?.target] | join("\n");
  def environment($service): (.services[$service].environment // {});

  ((command("node") | test("usage|notification|code-event|conversation|secret-(endpoint|token)|domainry-secret|praxis-secret|guard-(token|endpoint|signing)"; "i")) | not)
  and ((targets("node") | test("usage|notification|code-event|conversation|domainry-secret|praxis-secret|/run/secrets/praxis-llm-guard"; "i")) | not)
  and (command("node") | contains("--runtime-bind-address\n127.0.0.1"))
  and (command("node") | contains("--development"))
  and (command("node") | contains("--runtime-admission-trust-bundle-file\n/run/config/praxis-llm-guard/admission-trust-bundle.json"))
  and (command("node") | contains("--control-command-trust-bundle-file\n/run/config/praxis-control/command-trust-bundle.json"))
  and (command("node") | contains("--runtime-development-gateway-container\npraxis-model-development"))
  and (command("node") | contains("--runtime-development-git-broker-container\npraxis-git-broker-development"))
  and (command("node") | contains("--runtime-egress-broker-image"))
  and (command("node") | contains("--runtime-egress-destination\napi.openai.com"))
  and (targets("node") | contains("/run/config/praxis-llm-guard/admission-trust-bundle.json"))
  and (targets("node") | contains("/run/config/praxis-control/command-trust-bundle.json"))
  and (command("node") | contains("--node-id\nnode-docker-local"))
  and ((.services.node.depends_on | keys) == ["control", "git-broker", "model"])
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
  and (environment("control") | .PRAXIS_IDENTITY_RUNTIME_ISSUER == "http://localhost:31810/runtime")
  and (environment("control") | .PRAXIS_IDENTITY_TRUST_BUNDLE_FILE == "/run/config/praxis-identity/identity-jwks.json")
  and (targets("control") | contains("/run/config/praxis-identity/identity-jwks.json"))
  and (environment("control") | has("PRAXIS_CONTROL_COMMAND_SIGNING_KEY_ID"))
  and (environment("control") | .PRAXIS_CONTROL_COMMAND_SIGNING_KEY_FILE == "/run/secrets/praxis-control/command-signing.key")
  and (targets("control") | contains("/run/secrets/praxis-control/command-signing.key"))
  and (targets("control") | contains("/run/secrets/praxis-control/node-enrollment.key"))
  and (environment("control") | .PRAXIS_CONTROL_NODE_CONNECTION_POLICY_FILE == "/run/config/praxis-control/node-connections.json")
  and (targets("control") | contains("/run/config/praxis-control/node-connections.json"))
  and (environment("control") | .PRAXIS_CONTROL_RUNTIME_CONFIG_FILE == "/run/config/praxis-control/runtime.json")
  and (environment("control") | .PRAXIS_CONTROL_ARTIFACT_DIR == "/var/lib/praxis-control/artifacts")
  and (targets("control") | contains("/run/config/praxis-control/runtime.json"))
  and (environment("identity") | .APP_ENV == "development")
  and (environment("identity") | .AUTH_DEFAULT_PASSWORD == "Domainry!123")
  and (environment("identity") | .AUTH_INITIAL_CREDENTIAL_ROTATION_REQUIRED == "false")
  and (environment("identity") | .PRAXIS_RUNTIME_SIGNING_KEY_FILE == "/run/secrets/praxis-identity/runtime-signing-key")
  and (environment("identity") | .PRAXIS_IDENTITY_RUNTIME_PUBLIC_ORIGIN == "http://praxis-identity:31810")
  and (environment("identity") | .PRAXIS_IDENTITY_RUNTIME_DEVELOPMENT_PUBLIC_HOST == "praxis-identity")
  and (environment("identity") | .PRAXIS_RUNTIME_AUDIENCE_TOKEN_TTL == "15m")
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
  and (environment("secret") | .PRAXIS_SECRET_DEVELOPMENT_CONTROL_HOST == "control")
  and (environment("secret") | .PRAXIS_CONTROL_SERVICE_ENDPOINT == "http://control:31900")
  and ((.services.secret.depends_on | keys) == ["control", "identity"])
  and (environment("control") | .DATABASE_DRIVER == "sqlite")
  and (environment("control") | .APP_DB_PATH == "/var/lib/praxis-control/control.db")
  and ((environment("control") | has("DATABASE_DSN")) | not)
  and (environment("identity") | .DATABASE_DRIVER == "sqlite")
  and (environment("identity") | .APP_DB_PATH == "/var/lib/praxis-identity/identity.db")
  and ((environment("identity") | has("DATABASE_DSN")) | not)
  and ((.services.identity | has("ports")) | not)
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
  and (environment("model") | .PRAXIS_LLM_GATEWAY_DEVELOPMENT_CONTROL_HOST == "control")
  and (environment("model") | .PRAXIS_CONTROL_SERVICE_ENDPOINT == "http://control:31900")
  and (environment("model") | .PRAXIS_LLM_GUARD_ENDPOINT == "http://guard:31930")
  and ((.services.model.depends_on | keys) == ["control", "guard", "identity", "secret", "usage"])
  and (environment("git-broker") | .DATABASE_DRIVER == "sqlite")
  and (environment("git-broker") | .APP_DB_PATH == "/var/lib/praxis-git-broker/broker.db")
  and ((environment("git-broker") | has("DATABASE_DSN")) | not)
  and (environment("git-broker") | .PRAXIS_GIT_BROKER_DEVELOPMENT == "true")
  and (environment("git-broker") | .PRAXIS_GIT_BROKER_DEVELOPMENT_PUBLIC_HOST == "praxis-git-broker")
  and (environment("git-broker") | .PRAXIS_GIT_BROKER_PUBLIC_ORIGIN == "http://praxis-git-broker:31950")
  and (environment("git-broker") | .PRAXIS_CONTROL_SERVICE_ENDPOINT == "http://control:31900")
  and (environment("git-broker") | .PRAXIS_SECRET_ENDPOINT == "http://secret:31942")
  and ((.services["git-broker"].depends_on | keys) == ["control", "identity", "secret"])
  and (environment("usage") | has("PRAXIS_LLM_USAGE_WORKLOAD_KEY_ID"))
  and (environment("secret") | has("PRAXIS_SECRET_WORKLOAD_KEY_ID"))
' "$document" >/dev/null

if grep -Eiq -- 'IDENTITY_SERVICE_ACCESS_TOKEN|domainry-(model|usage|secret)-(console|node|control)-token|caller_id[^[:cntrl:]]*(domainry-console|domainry-code-node|domainry-code-control)|PRAXIS_LLM_(GATEWAY|USAGE)_DATABASE_(DRIVER|DSN|SCHEMA|PATH)' \
  "$repository/compose.yaml" "$repository/helm/praxis-code/templates/source-owners.yaml"; then
  echo "retired static Source Owner credentials remain in deployment" >&2
  exit 1
fi

helm template praxis-code "$repository/helm/praxis-code" \
  --set networkPolicy.enabled=true \
  --set edge.enabled=false \
  --set control.runtime.driver=remote_docker \
  --set control.commandSigningKey.keyID=control-command-key-1 \
  --set 'control.runtime.imageDigest=sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' \
  --output-dir "$rendered" >/dev/null

helm template praxis-code "$repository/helm/praxis-code" \
  --set networkPolicy.enabled=true \
  --set 'edge.image=caddy@sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc' \
  --set-json 'edge.networkPolicyIngressPeers=[{"namespaceSelector":{"matchLabels":{"kubernetes.io/metadata.name":"ingress-nginx"}}}]' \
  --set control.runtime.driver=kubernetes \
  --set control.commandSigningKey.keyID=control-command-key-1 \
  --set control.runtime.kubernetes.storageClass=encrypted-rwo \
  --set control.runtime.kubernetes.runtimeClass=gvisor \
  --set control.runtime.kubernetes.nodeSelectorValue=dedicated \
  --set control.runtime.kubernetes.tolerationValue=dedicated \
  --set 'control.runtime.kubernetes.egressBrokerImage=ghcr.io/domainry/praxis-node@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb' \
  --set 'control.runtime.imageDigest=sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' \
  --output-dir "$rendered_kubernetes" >/dev/null

if ! grep -Fq 'lookup "v1" "ConfigMap" $runtimeNamespace "praxis-runtime-egress-policy"' \
  "$repository/helm/praxis-code/templates/runtime-infrastructure.yaml"; then
  echo "Helm upgrades do not preserve the live Runtime egress policy" >&2
  exit 1
fi

rendered_file() {
  find "$rendered" -path "*/templates/$1" -type f -print -quit
}

kubernetes_rendered_file() {
  find "$rendered_kubernetes" -path "*/templates/$1" -type f -print -quit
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
git_broker=$(rendered_file git-broker.yaml)
guard=$(rendered_file guard.yaml)
network_policy=$(rendered_file network-policy.yaml)
kubernetes_control=$(kubernetes_rendered_file control.yaml)
kubernetes_edge=$(kubernetes_rendered_file edge-ingress.yaml)
kubernetes_runtime=$(kubernetes_rendered_file runtime-infrastructure.yaml)
kubernetes_network_policy=$(kubernetes_rendered_file network-policy.yaml)

for file in "$node" "$identity" "$control" "$relay" "$console" "$source_owners" "$git_broker" "$guard" "$network_policy"; do
  test -n "$file"
done
for file in "$kubernetes_control" "$kubernetes_edge" "$kubernetes_runtime" "$kubernetes_network_policy"; do
  test -n "$file"
done
if test -n "$(kubernetes_rendered_file node.yaml)"; then
  echo "Kubernetes Runtime mode still deploys the Docker Node" >&2
  exit 1
fi

reject "$node" 'usage|notification|code-event|conversation|secret-(endpoint|token)|domainry-secret|praxis-secret|guard-(token|endpoint|signing)|/run/secrets/praxis-llm-guard'
require "$node" '--runtime-bind-address'
require "$node" '127\.0\.0\.1'
require "$node" '/run/secrets/praxis-node-enrollment-key'
require "$node" '--runtime-admission-trust-bundle-file'
require "$node" '--control-command-trust-bundle-file'
require "$node" '--runtime-egress-broker-image'
require "$node" '--runtime-egress-destination'
require "$node" '/run/config/praxis-llm-guard/admission-trust-bundle\.json'
require "$node" '/run/config/praxis-control/command-trust-bundle\.json'
require "$node" '--node-id'
require "$node" '--control-url'
require "$node" 'https://praxis-control:31900'
require "$node" '--control-ca-bundle-file'
require "$node" '/run/config/praxis-control/ca\.crt'
reject "$node" '--development|http://praxis-control:31900|AWS_ACCESS_KEY_ID|AWS_SECRET_ACCESS_KEY|GOOGLE_APPLICATION_CREDENTIALS'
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
require "$identity" 'PRAXIS_IDENTITY_RUNTIME_PUBLIC_ORIGIN'
require "$identity" 'PRAXIS_RUNTIME_AUDIENCE_TOKEN_TTL'
require "$identity" 'PRAXIS_SERVICE_WORKLOADS_FILE'
require "$identity" 'medium:[[:space:]]+Memory'
require "$identity" 'runAsUser:[[:space:]]+10007'
require "$identity" 'readOnlyRootFilesystem:[[:space:]]+true'
reject "$identity" 'AUTH_DEFAULT_PASSWORD:[[:space:]]*$|AUTH_JWT_SECRET:[[:space:]]*$|IDENTITY_DATA_SECRET_KEY:[[:space:]]*$|IDENTITY_OPERATIONS_ACCESS_TOKEN:[[:space:]]*$'
reject "$control" 'runtime-conversation|relay-public|relay-node|DOMAINRY_RELAY_SHARED_SECRET'
reject "$control" 'model-token|model-endpoint|PRAXIS_MODEL_TOKEN_FILE'
require "$control" 'PRAXIS_CONTROL_COMMAND_SIGNING_KEY_ID'
require "$control" 'PRAXIS_CONTROL_COMMAND_SIGNING_KEY_FILE'
require "$control" '/run/secrets/praxis-control/command-signing\.key'
require "$control" 'IDENTITY_AUDIENCE'
require "$control" 'praxis-control'
require "$control" 'PRAXIS_CONTROL_MANAGEMENT_ALLOWED_ORIGINS'
require "$control" 'PRAXIS_LLM_GUARD_ENDPOINT'
require "$control" 'PRAXIS_RELAY_PUBLIC_ORIGIN'
reject "$control" 'PRAXIS_CONTROL_DEVELOPMENT_IDENTITY_HOST'
reject "$control" 'praxis-control-context-key|console-context-key'
require "$control" 'PRAXIS_CONTROL_WORKLOAD_PRIVATE_KEY_FILE'
require "$control" 'PRAXIS_IDENTITY_RUNTIME_ISSUER'
require "$control" 'PRAXIS_IDENTITY_TRUST_BUNDLE_FILE'
require "$control" '/run/config/praxis-identity/identity-jwks.json'
require "$control" 'PRAXIS_NODE_ENROLLMENT_KEY_FILE'
require "$control" 'PRAXIS_CONTROL_NODE_CONNECTION_POLICY_FILE'
require "$control" 'PRAXIS_CONTROL_ARTIFACT_DIR'
require "$control" '/var/lib/praxis-control/artifacts'
require "$control" 'PRAXIS_CONTROL_TLS_CERT_FILE'
require "$control" 'PRAXIS_CONTROL_TLS_KEY_FILE'
require "$control" '/run/secrets/praxis-control/tls\.crt'
require "$control" '/run/secrets/praxis-control/tls\.key'
require "$control" 'scheme:[[:space:]]+HTTPS'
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
require "$source_owners" 'PRAXIS_CONTROL_SERVICE_ENDPOINT'
require "$source_owners" 'DATABASE_DRIVER'
require "$source_owners" '/var/lib/praxis-llm-gateway/gateway.db'
require "$source_owners" '/var/lib/praxis-llm-usage/usage.db'
require "$source_owners" '/var/lib/praxis-secret/secret.db'
reject "$source_owners" 'PRAXIS_LLM_(GATEWAY|USAGE)_DATABASE_(DRIVER|DSN|SCHEMA|PATH)'
require "$git_broker" 'DATABASE_DRIVER'
require "$git_broker" '/var/lib/praxis-git-broker/broker.db'
require "$git_broker" 'PRAXIS_GIT_BROKER_WORKLOAD_KEY_ID'
require "$git_broker" 'PRAXIS_GIT_BROKER_WORKLOAD_PRIVATE_KEY_FILE'
require "$git_broker" 'PRAXIS_IDENTITY_RUNTIME_ISSUER'
require "$git_broker" 'PRAXIS_IDENTITY_TRUST_BUNDLE_FILE'
require "$git_broker" 'PRAXIS_CONTROL_SERVICE_ENDPOINT'
require "$git_broker" 'PRAXIS_SECRET_ENDPOINT'
require "$git_broker" 'PRAXIS_GIT_BROKER_PUBLIC_ORIGIN'
require "$git_broker" 'PRAXIS_GIT_BROKER_ALLOWED_PRIVATE_HOSTS'
require "$git_broker" 'automountServiceAccountToken:[[:space:]]+false'
require "$git_broker" 'readOnlyRootFilesystem:[[:space:]]+true'
require "$git_broker" 'drop:[[:space:]]+\["ALL"\]'
reject "$git_broker" 'PRAXIS_GIT_BROKER_DEVELOPMENT_PUBLIC_HOST|IDENTITY_SERVICE_ACCESS_TOKEN|serviceAccountName:'
require "$guard" 'DATABASE_DRIVER'
require "$guard" 'APP_DB_PATH'
reject "$guard" 'DATABASE_DSN'

if ! awk '
  /name: praxis-git-broker/ { broker = 1 }
  broker && /^---$/ { exit }
  broker { print }
' "$kubernetes_network_policy" | grep -Fq 'app: praxis-edge'; then
  echo "Git Broker ingress is not restricted to the HTTPS Edge" >&2
  exit 1
fi

if awk '
  /name: praxis-git-broker/ { broker = 1 }
  broker && /^---$/ { exit }
  broker { print }
' "$kubernetes_network_policy" | grep -Eq 'app: praxis-(node|runtime|control|secret|llm-gateway)'; then
  echo "Git Broker NetworkPolicy permits a direct service bypass" >&2
  exit 1
fi

if awk '
  /name: praxis-control/ { control = 1 }
  control && /^---$/ { exit }
  control { print }
' "$kubernetes_network_policy" | grep -Fq 'app: praxis-git-broker'; then
  echo "Git Broker bypasses the HTTPS Edge in the Control NetworkPolicy" >&2
  exit 1
fi

if awk '
  /name: praxis-secret/ { secret = 1 }
  secret && /^---$/ { exit }
  secret { print }
' "$kubernetes_network_policy" | grep -Fq 'app: praxis-git-broker'; then
  echo "Git Broker bypasses the HTTPS Edge in the Secret NetworkPolicy" >&2
  exit 1
fi

if awk '
  /name: praxis-control/ { control = 1 }
  control && /^---$/ { exit }
  control { print }
' "$network_policy" | grep -Fq 'app: praxis-llm-gateway'; then
  echo "Gateway bypasses the HTTPS Edge in the Control NetworkPolicy" >&2
  exit 1
fi

if ! grep -Fq 'Audience: "praxis-control", Grant: grant{Resource: "runtime_workspace", Action: "resolve"}' "$repository/tools/generate-development-identity.go"; then
  echo "Gateway Runtime Workspace permission is missing from generated workload identity" >&2
  exit 1
fi

if ! grep -Fq '{ApplicationKey: "praxis-secret", Permissions: append(catalogPermissions(),' "$repository/tools/generate-development-identity.go"; then
  echo "Secret Runtime Workspace permission is missing from generated workload identity" >&2
  exit 1
fi

require "$kubernetes_control" 'serviceAccountName:[[:space:]]+praxis-control-runtime-driver'
require "$kubernetes_control" 'expirationSeconds:[[:space:]]+600'
require "$kubernetes_control" 'audience:[[:space:]]+https://kubernetes.default.svc'
require "$kubernetes_control" 'PRAXIS_CONTROL_RUNTIME_ACCESS_KEY_FILE'
require "$kubernetes_control" 'PRAXIS_CONTROL_RUNTIME_IDENTITY_ENDPOINT'
require "$kubernetes_control" 'PRAXIS_CONTROL_KUBERNETES_GATEWAY_NAMESPACE'
require "$kubernetes_control" 'PRAXIS_CONTROL_KUBERNETES_RUNTIME_NODE_SELECTOR_KEY'
require "$kubernetes_control" 'PRAXIS_CONTROL_KUBERNETES_RUNTIME_TOLERATION_KEY'
require "$kubernetes_control" 'PRAXIS_RUNTIME_GATEWAY_PUBLIC_ORIGIN'
require "$kubernetes_edge" '@runtimeGateway path /api/runtime/v1/runtimes/\*'
require "$kubernetes_edge" 'praxis-runtime-gateway\.praxis-runtimes\.svc:32110'
require "$kubernetes_edge" 'header_up -Authorization'
require "$kubernetes_edge" 'header_up -Cookie'
require "$kubernetes_edge" '@controlService path /api/control-service/v1/\*'
require "$kubernetes_edge" 'reverse_proxy https://praxis-control:31900'
require "$kubernetes_edge" 'tls_trust_pool file /run/config/praxis-control/ca\.crt'
reject "$kubernetes_edge" '/internal/artifacts|/v1/nodes'
require "$kubernetes_edge" '@gitBroker path /api/git/v1/\*'
require "$kubernetes_edge" 'praxis-git-broker:31950'
require "$kubernetes_edge" 'header_up -X-Forwarded-For'
require "$kubernetes_runtime" 'pod-security.kubernetes.io/enforce:[[:space:]]+restricted'
require "$kubernetes_runtime" 'kind:[[:space:]]+ValidatingAdmissionPolicy'
require "$kubernetes_runtime" 'failurePolicy:[[:space:]]+Fail'
require "$kubernetes_runtime" 'validationActions:[[:space:]]+\[Deny\]'
require "$kubernetes_runtime" 'praxis.io/runtime-namespace:[[:space:]]+"true"'
require "$kubernetes_runtime" 'Praxis Runtime must use the dedicated tainted Runtime node pool'
require "$kubernetes_runtime" 'automountServiceAccountToken:[[:space:]]+false'
require "$kubernetes_runtime" 'resources:[[:space:]]+\["pods/exec"\]'
require "$kubernetes_runtime" 'resourceNames:[[:space:]]+\["praxis-runtime-egress-policy"\]'
require "$kubernetes_runtime" 'verbs:[[:space:]]+\["get", "update"\]'
require "$kubernetes_runtime" 'ghcr.io/domainry/praxis-node@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'
require "$kubernetes_runtime" '--public-policy-file'
require "$kubernetes_runtime" 'name:[[:space:]]+praxis-runtime-gateway'
require "$kubernetes_runtime" '--runtime-namespace'
require "$kubernetes_runtime" 'port:[[:space:]]+32110'
require "$kubernetes_runtime" 'port:[[:space:]]+3000'
require "$kubernetes_runtime" 'readOnlyRootFilesystem:[[:space:]]+true'
require "$kubernetes_runtime" 'drop:[[:space:]]+\["ALL"\]'
require "$kubernetes_runtime" '169\.254\.0\.0/16'
require "$kubernetes_runtime" '10\.0\.0\.0/8'
reject "$kubernetes_runtime" 'resources:[[:space:]]+\["secrets"\]|verbs:[[:space:]]+\["\*"\]|hostPath:|imagePullSecrets:'
reject "$kubernetes_network_policy" 'name:[[:space:]]+praxis-node'

echo "Praxis Runtime deployment boundaries verified"
