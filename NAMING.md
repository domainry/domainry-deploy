# Praxis naming contract

Praxis-owned product artifacts use one canonical service key from end to end. The allowed forms are:

| Artifact | Form | Example |
| --- | --- | --- |
| Repository | `praxis-<service>` | `praxis-control` |
| Cargo package, crate, binary | `praxis-<service>` | `praxis-node` |
| Go module | `github.com/domainry/praxis-<service>` | `github.com/domainry/praxis-identity` |
| Environment variable | `PRAXIS_<SERVICE>_*` | `PRAXIS_CODE_SESSION_PUBLIC_URL` |
| OCI image | `ghcr.io/domainry/praxis-<service>` | `ghcr.io/domainry/praxis-secret` |
| Kubernetes resource or label value | `praxis-<service>` | `praxis-console` |
| Protocol audience or domain separator | `praxis-<purpose>` | `praxis-runtime` |
| Product key | `praxis_<service>` | `praxis_console` |

`github.com/domainry/...` and `ghcr.io/domainry/...` retain `domainry` only as the GitHub organization or registry namespace. Published framework packages such as `domainry-runtime`, `domainry-orm`, and `domainry-identity-sdk` retain their framework names. A Praxis service must not use a `domainry-*` name for its own repository, package, binary, environment variable, image, Kubernetes resource, audience, product key, database file, or runtime path.

Retired names may appear only inside a negative gate that rejects them. There are no compatibility aliases or dual reads because the system has not been released.
