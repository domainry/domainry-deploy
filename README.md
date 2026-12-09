# praxis-deploy

Praxis Code 企业版的版本化部署入口。一个发布集合锁定 Console、Guard、Model、Usage、Secret、Control、Node、Relay 和 Runtime；Runtime 由 Node 按用户创建，不作为长期 Compose 或 Kubernetes Workload 启动。

当前仓库仍是开发集成部署，不是可直接交付的生产发行版。以下阻塞项完成前不能把 Compose/Helm 启动成功等同于生产可用：

- Protocol `3.2` 的 Runtime Lease/Control/Node/Relay 消费链尚未完成 Stage B 统一验收和正式版本发布；
- `praxis-identity` 已进入 Compose/Helm 改造范围，但生产 Workload Key、Trust Bundle 轮换与统一 Edge 尚未完成验收；
- Model、Usage、Secret、Guard 与 Control 已切到短期 Praxis Service Principal，但生产轮换和故障演练尚未完成；
- Remote Docker Runtime 已接入 Node 管理的默认拒绝 Egress Broker；Kubernetes 的等价 Egress、Metadata 防线和 Runtime Loopback Ingress 尚未完成；
- `versions.env` 使用开发标签而不是不可变镜像摘要。

## 强制信任边界

Node 是宿主 Docker 的受信控制器，但不是企业业务策略执行点。它只允许持有：

- Node 自己的状态；
- Docker Socket；
- 只用于首次注册的 Node Enrollment Key。

Node 不得挂载、读取或转发 Guard 私钥/Token、Usage、Secret、Notification、Code Event、Runtime Conversation、模型 Provider 或云厂商凭据。Control 管理的 Node 只额外挂载 Guard 的公开 Admission Trust Bundle，并把它只读传入 Runtime；没有该公开信任包时 Node 拒绝接入 Control。Usage/Secret 也不得保留面向 Node 的 caller token。Runtime 只得到用户维度的 Workspace、非敏感 Provider 路由元数据、短期 Runtime 访问事实和公开验签材料，不能取得平台 Service Credential、其他用户 Secret、LLM Token 或云身份。

Control 当前 Go 入口负责租户内 Runtime/Workspace 管理读取和期望状态边界，只接受 Praxis Identity Human Bearer，并从已验证 Principal 派生 Tenant。Control 会持有自己的 Workload 私钥和 Node Enrollment 校验材料：前者只用于换取精确 Audience/Grant 的短期 Service Principal，后者只验证 Node 注册；两者都不得进入 Node、Runtime、Console 或浏览器。Control 不持有 Console Context HMAC、Model Token、Runtime Conversation 私钥或 Relay HMAC。

Relay 是低信任数据面，只持有 Identity 公钥 Trust Bundle，并验证 `praxis-connection+jwt`。Relay 不持有共享 HMAC、签票私钥、Runtime 密钥、Prompt、代码、Provider Token 或用户 Secret。当前 Control 尚未接入正式 Connection Ticket 签发，因此 Relay 服务可以独立验票启动，但不能宣称端到端可用。

Console 是企业壳：负责登录、权限上下文、签名菜单目录和精确 Audience Fetch Broker。页面与 DTO 归各 Source Owner 微服务，Console 不持有 Control 页面、业务授权事实或 Runtime 全局 Code Event Credential。服务端调用凭据不能进入浏览器、Node 或 Runtime。

Tenant 是 Secret 的绝对边界。Tenant-owned Secret 仅表示同一租户内的组织级 Owner，不表示多个租户共享；部署系统也不得提供平台管理员跨 Tenant 读取、复制或重新授权 Secret Value 的捷径。

## 机器门禁

每次修改 Compose 或 Helm 后必须运行：

```bash
./verify-runtime-boundaries.sh
```

门禁同时渲染并检查两种部署目标，至少保证：

- Node 不出现企业平台端点、caller token 或 Runtime 注入凭据；
- Runtime Host Port 只能绑定 Node Loopback；
- Control 不出现 Console HMAC、Node Enrollment、Conversation 或 Relay 密钥；
- Relay 只使用 Identity Issuer 与公钥 Trust Bundle；
- Console 使用 Praxis Control 配置且没有 Runtime 全局应用凭据；
- Usage/Secret 不再声明 Node caller。

其他静态验证：

```bash
docker compose --file compose.yaml config --no-interpolate --quiet
helm lint helm/praxis-code
docker buildx bake --file docker-bake.hcl --print
```

## 本地开发部署

本地开发固定账号为 `admin@example.com`，密码为 `Domainry!123`，并设置 `must_change_password=false`。这些凭据只能用于本机 SQLite 开发环境，不能进入生产 Secret。

Control 不再使用本地 Context Key；它必须连接 Praxis Identity。使用标准库生成一套互不复用的开发密钥、Identity JWKS、最小权限 Workload 注册文件和 Compose 环境文件：

```bash
go run ./tools/generate-development-identity.go -output .local/identity
```

生成器拒绝覆盖既有目录；所有私钥、Guard Admission Signing Key 和 Node Enrollment Key 都是独立 `0600` 文件，目录为 `0700`。Guard 的 `guard-admission-trust-bundle.json` 只含 Ed25519 公钥，供 Node/Runtime 验签；私钥只挂载给 Guard。`service-workloads.json` 只含公钥和最小授权：Control 的 Runtime Bootstrap/Introspection、Guard Evaluate/Consume/Trust Bundle Read、Gateway 的 Workspace Resolve/Secret Use/Usage Admit/Settle/权限目录、Git Broker 的 Repository Resolve/Secret Use、Secret 的 Workspace/Repository 独立复核，以及各服务自己的权限目录发布。它不包含私钥、静态 Bearer Token 或跨租户授权。

Relay、Gateway、Usage 和 Secret 只接受生成的 Identity 公钥 Trust Bundle；Identity 只挂载自己的 Runtime Signing Private Key 和公开 Workload 注册文件。启动命令同时加载版本与生成环境：

```bash
docker compose \
  --env-file versions.env \
  --env-file .local/identity/development.env \
  up -d
```

启动前还必须把 `PRAXIS_RUNTIME_EGRESS_BROKER_IMAGE` 设置为 Node 镜像的不可变
`reference@sha256:...`；Node 不接受标签充当 Egress Broker 身份。本地 Native Model
链路只把显式命名的 `praxis-model-development` Gateway 接入每个 Runtime 的独立内部网络，
并在 Runtime 内固定使用 `http://praxis-model:31940`。该 HTTP 例外不会进入生产 Helm：
生产 Runtime 只接受 HTTPS Gateway，并通过 Node 的目标域名白名单 Egress Broker 连接。

`identity-jwks.json` 只能包含公钥，必须以原子替换方式轮换，不得 group/world 可写。不要再创建或设置以下已删除材料：

- `DOMAINRY_RELAY_SHARED_SECRET`；
- Runtime Conversation Signing/Public Key；
- Runtime Code Event Credential；
- Runtime Notification/Guard 注入文件；
- Secret/Usage Node Token。

Guard 的 Workload Identity 私钥与 Admission Signing Key 是两把独立的 `0600` 密钥：前者只换取最小权限 Service Principal，后者只签发 Runtime Admission Artifact。二者不能复用，也不能进入 Console、Node 或 Runtime；Node/Runtime 只能拿到公开 Trust Bundle。`compose.yaml` 中的 `${NAME:?set NAME}` 是当前剩余变量的事实来源。

这只能验证当前开发服务能启动，不能绕过上面的生产阻塞项，也不能作为 Relay、Egress 或跨服务 Service Identity 已完成的证据。

## Kubernetes

Chart 固定位于 `helm/praxis-code`，服务自有 Repository、Binary、环境变量、镜像和 Kubernetes Resource 统一使用 `praxis-` / `PRAXIS_` 前缀；`github.com/domainry/...` 仅是组织坐标，`domainry-*` 只允许指向正式框架包。部署前至少创建以下 Secret：

```bash
kubectl create secret generic praxis-node-enrollment-key \
  --from-file=key=./praxis-node-enrollment-key
kubectl create secret generic praxis-control-tls \
  --from-file=tls.crt=./praxis-control.crt \
  --from-file=tls.key=./praxis-control.key \
  --from-file=ca.crt=./praxis-control-ca.crt
kubectl create secret generic praxis-identity-runtime-jwks \
  --from-file=identity-jwks.json=./identity-jwks.json
kubectl create secret generic praxis-llm-guard-admission-signing-key \
  --from-file=key=./guard-admission-signing.key
kubectl create configmap praxis-llm-guard-admission-trust-bundle \
  --from-file=admission-trust-bundle.json=./guard-admission-trust-bundle.json
```

Control 证书必须包含 `praxis-control`（以及实际使用的完整 Service DNS）SAN。生产 Control 只监听 TLS 1.3：Node 和 Edge 只信任 `praxis-control-tls` 中显式挂载的 CA，不允许跳过证书验证；Node 不得使用 `--development`。本地 Compose 明文 HTTP 只由显式开发模式开放。快照对象写入 Control PVC 的 `/var/lib/praxis-control/artifacts`，Node 不挂载该目录，也不接收对象存储或云厂商凭据。

Chart 不再接受 Control Context HMAC、Runtime Conversation Key、Relay Shared Secret、Runtime Code Event Credential、Secret Node Token 或 Usage Node Token。`control.identityEndpoint`、`control.identityIssuer` 和 `control.managementOrigins` 是显式配置；其他 Source Owner Secret 仍是当前开发合同的一部分，后续由 Service Identity 改造删除。

生产 Console 的账号密码、JWT、Identity 数据加密、Operations、Audit 和 Integration 密钥必须彼此独立，并通过现有 Kubernetes Secret 文件挂载。Knowledge 原件使用 S3 时优先使用 Pod/Workload Identity；只有基础设施不支持工作负载身份时才挂载专用静态凭据，而且该身份只能访问精确 Bucket/Prefix。

Node DaemonSet 因控制宿主 Docker Socket 以 root 运行。该能力等同宿主机高权限，只能调度到专用、加固的企业 Node；普通业务 Pod、Runtime 和租户代码不能取得该 ServiceAccount、Socket 或宿主路径。当前 NetworkPolicy 只允许 Node 访问 Control 与 DNS，但这不能替代 Runtime 自己尚未完成的 Egress Broker。

Runtime 发布端口强制绑定宿主 Loopback。Kubernetes Control 目前通过 Host IP 访问 Runtime 的路径与 Loopback 绑定不兼容，因此 Chart 还不是完整 Runtime 闭环；不得为了“先跑通”改回 `0.0.0.0`，应由后续受信 Ingress Broker/Node Proxy 解决。

## Workspace 存储

Workspace 磁盘配额只能由支持硬配额的 Docker Volume Driver 承担。未配置 Driver 时，Node 只接受 `workspaceDiskBytes=0` 的本地开发 Workspace，不得把容器 writable layer 或软监控冒充硬配额。

Compose：

```bash
export PRAXIS_WORKSPACE_VOLUME_DRIVER='your-enterprise-volume-driver'
export PRAXIS_WORKSPACE_VOLUME_QUOTA_OPTION='size={bytes}'
export PRAXIS_WORKSPACE_VOLUME_OPTIONS='["backend=workspace-storage"]'
```

Helm 使用 `node.workspaceVolume.driver`、`quotaOption` 和 `options`。Node 会重新核对 Volume Driver、Workspace Owner、Quota Bytes 和配额模式；已有 Volume 不匹配时直接拒绝，不做隐式迁移。

## 构建、升级和离线包

十一个镜像必须由同一次 Bake 产生：

```bash
docker buildx bake --file docker-bake.hcl --set '*.platform=linux/amd64,linux/arm64'
```

正式发布先把同一版本的十一个镜像加载到本机，使用 Syft 生成 CycloneDX SBOM，并用 Grype 对包括无修复版本在内的全部已知漏洞执行零容忍扫描；只有十一个镜像全部通过后才会推送。发布机必须预装 `syft` 与 `grype`：

```bash
PRAXIS_REGISTRY=registry.example.com/domainry ./release-images.sh
```

`dist/release-manifest-<version>.json` 与其中逐项绑定哈希的十一份 `*.cdx.json` 是升级和离线导出的完整发布输入。升级会在拉取镜像前验证每份 SBOM 的 SHA-256；Compose 更新失败时恢复上一份环境文件，Helm 使用 `--atomic --wait`：

```bash
./upgrade.sh dist/release-manifest-0.1.0.json compose
./rollback.sh compose

./upgrade.sh dist/release-manifest-0.1.0.json helm praxis-code
./rollback.sh helm praxis-code

./offline/export.sh dist/release-manifest-0.1.0.json praxis-code-0.1.0-offline.tar
./offline/import.sh praxis-code-0.1.0-offline.tar ./imported-release
```

仓库内 `versions.env` 只是开发占位，不满足不可变发布要求；没有真实 Digest、协议兼容验证和全部生产 Gate 时不得生成“已发布”结论。
