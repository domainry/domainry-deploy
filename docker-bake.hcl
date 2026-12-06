variable "VERSION" {
  default = "0.1.0"
}

group "default" {
  targets = ["control", "guard", "model", "node", "console", "relay", "runtime", "secret", "usage"]
}

target "guard" {
  context = ".."
  dockerfile = "domainry-guard/deploy/Containerfile"
  tags = ["domainry/guard:${VERSION}"]
}

target "control" {
  context = ".."
  dockerfile = "domainry-code-control/deploy/Containerfile"
  tags = ["domainry/code-control:${VERSION}"]
}

target "model" {
  context = "../domainry-model"
  dockerfile = "Containerfile"
  tags = ["domainry/model:${VERSION}"]
}

target "node" {
  context = ".."
  dockerfile = "domainry-code-node/deploy/Containerfile"
  tags = ["domainry/code-node:${VERSION}"]
}

target "console" {
  context = "../domainry-console"
  dockerfile = "Containerfile"
  args = {
    DOMAINRY_CONSOLE_VERSION = "${VERSION}"
  }
  tags = ["domainry/console:${VERSION}"]
}

target "relay" {
  context = ".."
  dockerfile = "domainry-code-relay/deploy/Containerfile"
  tags = ["domainry/code-relay:${VERSION}"]
}

target "runtime" {
  context = ".."
  dockerfile = "domainry-code/deploy/runtime/Containerfile"
  args = {
    DOMAINRY_CODE_VERSION = "${VERSION}"
  }
  tags = ["domainry/code-runtime:${VERSION}"]
}

target "secret" {
  context = "../domainry-secret"
  dockerfile = "Containerfile"
  tags = ["domainry/secret:${VERSION}"]
}

target "usage" {
  context = "../domainry-usage"
  dockerfile = "Containerfile"
  tags = ["domainry/usage:${VERSION}"]
}
