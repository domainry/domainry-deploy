variable "VERSION" {
  default = "0.1.2"
}

group "default" {
  targets = ["control", "guard", "model", "node", "console", "relay", "runtime", "secret", "usage"]
}

target "guard" {
  context = "../domainry-guard"
  dockerfile = "deploy/Containerfile"
  tags = ["ghcr.io/domainry/guard:${VERSION}"]
}

target "control" {
  context = "../domainry-code-control"
  dockerfile = "deploy/Containerfile"
  tags = ["ghcr.io/domainry/code-control:${VERSION}"]
}

target "model" {
  context = "../domainry-model"
  dockerfile = "Containerfile"
  tags = ["ghcr.io/domainry/model:${VERSION}"]
}

target "node" {
  context = "../domainry-code-node"
  dockerfile = "deploy/Containerfile"
  tags = ["ghcr.io/domainry/code-node:${VERSION}"]
}

target "console" {
  context = "../domainry-console"
  dockerfile = "Containerfile"
  secret = ["id=github_token,env=GITHUB_TOKEN"]
  args = {
    DOMAINRY_CONSOLE_VERSION = "${VERSION}"
  }
  tags = ["ghcr.io/domainry/console:${VERSION}"]
}

target "relay" {
  context = "../domainry-code-relay"
  dockerfile = "deploy/Containerfile"
  tags = ["ghcr.io/domainry/code-relay:${VERSION}"]
}

target "runtime" {
  context = "../domainry-code"
  dockerfile = "deploy/runtime/Containerfile"
  args = {
    DOMAINRY_CODE_VERSION = "${VERSION}"
  }
  tags = ["ghcr.io/domainry/code-runtime:${VERSION}"]
}

target "secret" {
  context = "../domainry-secret"
  dockerfile = "Containerfile"
  tags = ["ghcr.io/domainry/secret:${VERSION}"]
}

target "usage" {
  context = "../domainry-usage"
  dockerfile = "Containerfile"
  tags = ["ghcr.io/domainry/usage:${VERSION}"]
}
