# domainry-deploy

Domainry 编码环境的版本化部署入口。一个发布版本原子锁定 Console、Guard、Model、Usage、Secret、Control、Node、Relay 和 Runtime 九个镜像；Runtime 镜像由 Node 动态创建，不作为长期 Compose/Helm 服务直接启动。

```bash
docker compose --env-file versions.env up -d
helm upgrade --install domainry-code ./helm/domainry-code
```

Console 是浏览器、Desktop 和 Mobile 的唯一企业入口；Control 只接受 Node 注册/Heartbeat 或 Console 签发的短期用户上下文，不再向宿主机发布 `31900`。Relay 仍是独立数据面服务，不塞进 Console 或 Control。

Console 的告警总数直接调用 `domainry-monitoring` 的用户态 `GET /api/monitoring/v2/alerts`，只转发当前 Identity 凭据，不创建 Monitoring 服务 Token。Compose 默认使用宿主机 `http://host.docker.internal:8090`，可通过 `DOMAINRY_MONITORING_ENDPOINT` 覆盖；Helm 使用 `console.monitoringEndpoint` 指向现有 Monitoring Service。调用者缺少 `monitoring.alert.read`、Monitoring 不可达或返回非法契约时，总览显示不可用而不是 0。

模型与凭据不再使用 Node 级固定 Provider 文件。Control 通过 `domainry-model` 解析企业模型策略，命令队列只保存路由事实和 Secret ID；Node 通过 `domainry-secret` 的短期租约取回 Provider 凭据，并从 `domainry-usage` 获取作用域绑定的 Runtime Grant。Runtime 发布编码生命周期事件使用第四份独立的应用凭据：Node 只通过一次性引导文件把它交给 Runtime，Runtime 再向 Console 内的 Identity 换取短期、Tenant 绑定且仅含 `console.code_events.publish` grant 的 Token。各凭据文件权限均为 `0600`：

`node-enrollment-key` 只用于授权新 Node 的首次登记，Control 和 Node 共同挂载。Node 还必须用自己的 Ed25519 私钥签署同一注册事实；Control 在首次登记后锁定该公钥，并拒绝旧注册时间戳重放。Enrollment Key 不得与 Model、Secret、Usage、Guard、Relay、Console Context 或 Runtime Conversation 密钥复用，也不会写入 Control 的 Node 注册 JSON。

```bash
openssl rand -base64 48 > model-control-token
openssl rand -base64 48 > model-console-token
openssl rand -base64 48 > secret-node-token
openssl rand -base64 48 > secret-console-token
openssl rand -base64 48 > usage-node-token
openssl rand -base64 48 > usage-console-token
openssl rand 32 | openssl base64 -A | tr '+/' '-_' | tr -d '=' > code-context-key
openssl rand 32 | openssl base64 -A | tr '+/' '-_' | tr -d '=' > node-enrollment-key
openssl genpkey -algorithm ED25519 -out runtime-conversation.pem
openssl pkey -in runtime-conversation.pem -outform DER | tail -c 32 | openssl base64 -A | tr '+/' '-_' | tr -d '=' > runtime-conversation-signing-key
openssl pkey -in runtime-conversation.pem -pubout -outform DER | tail -c 32 | openssl base64 -A | tr '+/' '-_' | tr -d '=' > runtime-conversation-public-key
openssl rand -base64 32 > secret-master-key
openssl rand -base64 32 > usage-grant-key
openssl rand -base64 48 > runtime-code-event-credential
cp runtime-notification.example.json runtime-notification.json
chmod 600 model-control-token model-console-token secret-node-token secret-console-token usage-node-token usage-console-token code-context-key node-enrollment-key runtime-conversation.pem runtime-conversation-signing-key runtime-conversation-public-key secret-master-key usage-grant-key runtime-code-event-credential runtime-notification.json
export DOMAINRY_MODEL_CONTROL_TOKEN_FILE="$PWD/model-control-token"
export DOMAINRY_MODEL_CONSOLE_TOKEN_FILE="$PWD/model-console-token"
export DOMAINRY_SECRET_NODE_TOKEN_FILE="$PWD/secret-node-token"
export DOMAINRY_SECRET_CONSOLE_TOKEN_FILE="$PWD/secret-console-token"
export DOMAINRY_USAGE_NODE_TOKEN_FILE="$PWD/usage-node-token"
export DOMAINRY_USAGE_CONSOLE_TOKEN_FILE="$PWD/usage-console-token"
export DOMAINRY_CODE_CONTEXT_KEY_FILE="$PWD/code-context-key"
export DOMAINRY_NODE_ENROLLMENT_KEY_FILE="$PWD/node-enrollment-key"
export DOMAINRY_RUNTIME_CONVERSATION_SIGNING_KEY_FILE="$PWD/runtime-conversation-signing-key"
export DOMAINRY_RUNTIME_CONVERSATION_PUBLIC_KEY_FILE="$PWD/runtime-conversation-public-key"
export DOMAINRY_SECRET_MASTER_KEY_FILE="$PWD/secret-master-key"
export DOMAINRY_USAGE_GRANT_KEY_FILE="$PWD/usage-grant-key"
export DOMAINRY_RUNTIME_CODE_EVENT_CREDENTIAL="$(tr -d '\r\n' < runtime-code-event-credential)"
export DOMAINRY_RUNTIME_CODE_EVENT_CREDENTIAL_FILE="$PWD/runtime-code-event-credential"
export DOMAINRY_RUNTIME_NOTIFICATION_FILE="$PWD/runtime-notification.json"
export DOMAINRY_CODE_SESSION_PUBLIC_URL='https://code.example.com/'
```

Helm 从已有 Secret 挂载这些服务凭据和签名/加密密钥：

```bash
kubectl create secret generic domainry-model-control-token --from-file=token=./model-control-token
kubectl create secret generic domainry-model-console-token --from-file=token=./model-console-token
kubectl create secret generic domainry-secret-node-token --from-file=token=./secret-node-token
kubectl create secret generic domainry-secret-console-token --from-file=token=./secret-console-token
kubectl create secret generic domainry-usage-node-token --from-file=token=./usage-node-token
kubectl create secret generic domainry-usage-console-token --from-file=token=./usage-console-token
kubectl create secret generic domainry-code-context-key --from-file=key=./code-context-key
kubectl create secret generic domainry-node-enrollment-key --from-file=key=./node-enrollment-key
kubectl create secret generic domainry-runtime-conversation-key \
  --from-file=signing-key=./runtime-conversation-signing-key \
  --from-file=public-key=./runtime-conversation-public-key
kubectl create secret generic domainry-secret-master-key --from-file=key=./secret-master-key
kubectl create secret generic domainry-usage-grant-key --from-file=key=./usage-grant-key
kubectl create secret generic domainry-runtime-code-events \
  --from-file=service-credential=./runtime-code-event-credential \
  --from-literal=identity-global-credentials="domainry-runtime#code-events=$(tr -d '\r\n' < runtime-code-event-credential)"
```

`service-credential` 是 Node 注入 Runtime 的原始凭据；`identity-global-credentials` 是 Identity 要求的应用凭据记录，二者必须来自同一个随机值。它们不能与 Guard、Model、Secret、Usage 或 Relay Token 复用。Helm 通过 `console.codeEventCredential` 同时把这两个键分别挂给 Console 与 Node；`console.codeSessionPublicURL` 必须是手机能打开的工程师客户端 HTTPS 根地址。

模型目录中先创建只含 `secret_id` 的模型记录和显式 Model Policy；没有匹配策略时 Workspace 启动会按 fail closed 拒绝。Provider Secret Value 必须是环境键到字符串值的 JSON 对象，例如 `{"OPENAI_API_KEY":"..."}`。

Guard 是独立 HTTP 服务，Runtime 不导入检测器源码。部署前分别为 Runtime caller 和 Console 管理面创建服务 Token，不能复用。Guard 与 Node 挂载 Runtime Token；Guard 与 Console 挂载 Console Token。Control 独占 Runtime Conversation Ed25519 私钥签发会话身份上下文，Node 只把公钥注入 Runtime；Runtime 因而只能验签，不能伪造其他用户。该密钥对也不能与 Console→Control 身份 HMAC 复用。客户端不能自行声明 user、device 或 source。Guard 通过 `guard-callers.runtime.json` 把 Runtime 凭据限制为已登记的 Desktop/Web/Mobile/Agent/Automation/Integration/API 来源和 evaluate/admission，把 Console 凭据限制为 evidence/review/feedback/policy/detector：

```bash
openssl rand -base64 48 > guard-service-token
chmod 600 guard-service-token
openssl rand -base64 48 > guard-console-token
chmod 600 guard-console-token
cp runtime-guard.example.json runtime-guard.json
chmod 600 runtime-guard.json
export DOMAINRY_GUARD_SERVICE_TOKEN_FILE="$PWD/guard-service-token"
export DOMAINRY_GUARD_CONSOLE_TOKEN_FILE="$PWD/guard-console-token"
export DOMAINRY_RUNTIME_CONVERSATION_PUBLIC_KEY_FILE="$PWD/runtime-conversation-public-key"
export DOMAINRY_RUNTIME_GUARD_FILE="$PWD/runtime-guard.json"
```

Compose 和 Helm 中的 Runtime 都通过 `host.docker.internal:31930` 调用 Guard；Guard 仍要求 Bearer 服务凭据。不同调用方不得复用 Runtime Token，Console、Automation、Integration、Evaluation 和 Monitoring 启用时必须分别增加 caller 与 Secret。Helm 把单副本 Guard 通过固定 NodePort `31930` 暴露给宿主 Docker，因为 Runtime 容器不属于 Kubernetes Pod DNS，不能使用 ClusterIP Service 名称。Helm 使用同一个 Runtime caller Secret 同时挂载到 Guard 与 Node：

```bash
kubectl create secret generic domainry-guard-service-token \
  --from-file=service-token=./guard-service-token
kubectl create secret generic domainry-guard-console-token \
  --from-file=service-token=./guard-console-token
```

Detector Release 门禁必须使用单独的 Evaluation caller，不能把 Runtime 或
Console Token 交给 CI。默认 Compose 与 Helm 都不装载该凭据；只在专用
Evaluation Tenant 执行发布门禁时显式启用：

```bash
openssl rand -base64 48 > guard-evaluation-token
chmod 600 guard-evaluation-token
export DOMAINRY_GUARD_EVALUATION_TOKEN_FILE="$PWD/guard-evaluation-token"
docker compose -f compose.yaml -f compose.evaluation.yaml up -d guard

kubectl create secret generic domainry-guard-evaluation-token \
  --from-file=service-token=./guard-evaluation-token
helm upgrade --install domainry-code ./helm/domainry-code \
  --set guard.evaluationGate.enabled=true \
  --set-string guard.evaluationGate.token.existingSecret=domainry-guard-evaluation-token
```

该 caller 只允许 `evaluate` 且只能声明 `source=api`。门禁完成后应关闭
`guard.evaluationGate.enabled` 或移除 Compose override；这不会新增服务或端口，
只控制 Guard 是否加载独立 Evaluation Token。GitHub Actions 门禁必须指向专用
Evaluation Tenant 的 HTTPS Origin；本地裸露的 `http://127.0.0.1:31930` 只用于开发，
不能作为 Detector Release 发布证据。

Prompt Injection 分类不是 Guard CLI，也不运行在业务 Agent 里。分类适配器直接内置在唯一的 `domainry-guard` HTTP 进程中，由 Guard 调用配置的 Hugging Face 兼容模型 Endpoint、融合风险并独占 Admission 签发。不存在 `guard-classifier` 容器、sidecar 或 `31931` 端口；分类模型异常、响应过大、标签不受支持或 Release 配置不可用时，消息保持 pending 并 fail closed。

Compose 启动前只准备 Guard→分类模型的上游 Token，并把真实 Endpoint 与 Release ID 写入 `guard-risk-backends.runtime.json`：

```bash
printf '%s\n' 'replace-with-upstream-token' > guard-prompt-injection-model-token
chmod 600 guard-prompt-injection-model-token
export DOMAINRY_GUARD_PROMPT_INJECTION_TOKEN_FILE="$PWD/guard-prompt-injection-model-token"
```

该 Token 不得复用 Runtime→Guard Token。Helm 使用现有 Secret 直接注入 Guard：

```bash
kubectl create secret generic domainry-guard-prompt-injection-model-token \
  --from-file=token=./guard-prompt-injection-model-token
helm upgrade --install domainry-code ./helm/domainry-code \
  --set-string guard.classifier.endpoint=https://classifier.example.com/models/prompt-injection
```

Guard 内置适配器只接受 Hugging Face 兼容的文本分类响应。更换模型必须创建新的 Release ID 并随九镜像发布集合一起升级，不能只在运行中悄悄替换 Endpoint 背后的语义。

## 编码生命周期通知与 Web Push

Runtime 在 Run 完成、失败或等待审批的权威 SQLite 事务内写入 Outbox，再使用短期应用服务 Token 向 Console 发布脱敏事件。Console 把事件转成 `domainry-notification` 意图；Notification 拥有收件箱、偏好和投递治理，`domainry-integration` 拥有 Web Push 订阅、VAPID 凭据和 Provider 调用。Control、Node 和客户端都不冒充通知 Source Owner。

VAPID 私钥不放进 Compose 环境变量或 Helm values。企业管理员登录 Enterprise Console 的通知页，输入公钥、私钥和 Subject 后，Console 把私钥写入 Integration 的加密 Secret，并启用 `domainry_web_push` Connection。每个浏览器或已安装 PWA 仍需由当前用户点击“启用此设备通知”，浏览器权限不能由管理员或后台服务代替授权。后台 Service Worker 只展示 Notification 已渲染的安全文本，点击后跳转到 `DOMAINRY_CODE_SESSION_PUBLIC_URL` / `console.codeSessionPublicURL` 下带 Workspace 和 Session 参数的工程师入口。

`aws_bedrock` 和 `sagemaker_tgi` 暂不允许作为 Workspace Runtime Provider：它们的现有实现会把 AWS 凭据重新写入进程环境，Agent Shell 存在继承风险。先使用不会把密钥导出给子进程的 Provider。

## 本地闭环验收

验收前必须先通过 Source Owner API 创建 Provider Secret、Model Catalog 和 Model Policy，并确保所选 Goose 模式开启逐工具审批，才能真实覆盖 Mobile 审批，而不是只验证 Agent 自动批准路径：

```bash
export DOMAINRY_MODEL_CONTROL_TOKEN_FILE="$PWD/model-control-token"
export DOMAINRY_SECRET_NODE_TOKEN_FILE="$PWD/secret-node-token"
export DOMAINRY_USAGE_NODE_TOKEN_FILE="$PWD/usage-node-token"
export DOMAINRY_NODE_ENROLLMENT_KEY_FILE="$PWD/node-enrollment-key"
export DOMAINRY_SECRET_MASTER_KEY_FILE="$PWD/secret-master-key"
export DOMAINRY_USAGE_GRANT_KEY_FILE="$PWD/usage-grant-key"
export DOMAINRY_GUARD_SERVICE_TOKEN_FILE="$PWD/guard-service-token"
export DOMAINRY_GUARD_CONSOLE_TOKEN_FILE="$PWD/guard-console-token"
export DOMAINRY_RUNTIME_GUARD_FILE="$PWD/runtime-guard.json"
export DOMAINRY_GUARD_PROMPT_INJECTION_TOKEN_FILE="$PWD/guard-prompt-injection-model-token"
export DOMAINRY_RUNTIME_CODE_EVENT_CREDENTIAL="$(tr -d '\r\n' < runtime-code-event-credential)"
export DOMAINRY_RUNTIME_CODE_EVENT_CREDENTIAL_FILE="$PWD/runtime-code-event-credential"
export DOMAINRY_RUNTIME_NOTIFICATION_FILE="$PWD/runtime-notification.json"
export DOMAINRY_CODE_SESSION_PUBLIC_URL='http://127.0.0.1:31800/'
export DOMAINRY_CONSOLE_BROWSER_RETURN_URLS='http://127.0.0.1:31800/auth/callback,http://localhost:31800/auth/callback'
export DOMAINRY_RELAY_SHARED_SECRET="$(openssl rand -base64 48)"
docker compose --env-file versions.env up -d
```

Console、Control 健康且 Node 已注册后，直接运行 Client 仓库里的验收程序。程序使用本地固定管理员账号登录 Console、用 Ed25519 持有证明登记临时设备，并通过管理员权限把该设备提升为 trusted；不存在 Control 管理 Token：

```bash
export DOMAINRY_CONSOLE_URL='http://127.0.0.1:31800'
export DOMAINRY_CONSOLE_LOGIN='admin@example.com'
export DOMAINRY_CONSOLE_PASSWORD='Domainry!123'
cd ../domainry-client
pnpm acceptance:local
```

验收程序要求 Node.js 22 以上，并真实执行以下流程：创建 Workspace/Volume、启动 Runtime、创建 ACP Session 和 Run、在 Run 期间断开 Desktop、由临时 Ed25519 Mobile 设备完成签名审批、确认 Run 继续完成、停止并重启 Runtime、复核代码与 Session 持久化，最后分别从 Desktop 和 Mobile 视角完整重放 Event Log 并逐条比较。成功时输出包含 `workspaceId`、`runtimeId`、`sessionId` 和 `runId` 的 JSON；Workspace 会保留，便于检查证据，不做隐式清理。

Relay 和 Control 必须共享一个至少 32 字节的随机密钥；Node 和 Client 永远拿不到这个密钥。Compose 启动前设置：

```bash
export DOMAINRY_RELAY_SHARED_SECRET="$(openssl rand -base64 48)"
export DOMAINRY_RELAY_PUBLIC_URL='https://relay.example.com'
docker compose --env-file versions.env up -d
```

`DOMAINRY_RELAY_PUBLIC_URL` 是浏览器和手机能访问的 HTTPS 地址，反向代理必须允许 WebSocket Upgrade，并把流量转到 `31910`。Helm 使用 `relay.publicUrl`，共享密钥从 `relay.existingSecret`/`relay.secretKey` 读取：

```bash
kubectl create secret generic domainry-code-relay \
  --from-literal=shared-secret="$(openssl rand -base64 48)"
helm upgrade --install domainry-code ./helm/domainry-code \
  --set-string console.publicURL=https://console.example.com \
  --set-string relay.publicUrl=https://relay.example.com
```

`console.publicURL` 是 Enterprise Console 对浏览器公开的唯一 HTTPS 根地址，Chart 会把它规范为 Identity 的 `<publicURL>/auth/callback`。飞书、OIDC、SAML 登录都先由 Identity 完成 Provider 回调，再把一次性授权码送回这个地址；未登记或与浏览器 Origin 不一致时必须拒绝，不能退回通配回调。Compose 本地默认登记 `localhost` 与 `127.0.0.1:31800`，通过 `DOMAINRY_CONSOLE_BROWSER_RETURN_URLS` 覆盖。

Helm 固定以 `APP_ENV=production` 和 Runtime 单监听模式启动 Console，仍然只有 `31800` 一个 HTTP 服务端口。`console.publicURL` 与 `console.codeSessionPublicURL` 必须是没有路径的 HTTPS 根 Origin；二者会组成精确 CORS allowlist。嵌入式 Identity 不再要求自己的三组监听，但生产账号、JWT、Identity 数据加密、Operations、Audit 与 Integration 密钥仍必须彼此独立，并由一个现有 Secret 以文件方式挂载：

```bash
kubectl create secret generic domainry-console-production \
  --from-file=auth-default-password=./secrets/console-admin-password \
  --from-file=auth-jwt-secret=./secrets/console-jwt-secret \
  --from-file=identity-data-secret-key=./secrets/identity-data-secret \
  --from-file=identity-operations-token=./secrets/identity-operations-token \
  --from-file=audit-export-token-key=./secrets/audit-export-token-key \
  --from-file=integration-secret-key=./secrets/integration-secret-key
```

这些文件不能复用相同材料。Chart 默认从 `console.productionSecrets.existingSecret` 读取它们，并要求首次生产凭据轮换；开发环境的固定 `admin@example.com / Domainry!123` 不作为 Kubernetes 生产密码。

生产 Knowledge 原件固定使用 S3。默认通过 `console.serviceAccountName` 对接 Pod/Workload Identity；设置 `console.knowledge.s3.region`、`bucket`、可选 `prefix`/`endpoint`/`forcePathStyle`。只有不具备工作负载身份时才配置 `console.knowledge.s3.credentials.existingSecret`，其默认键为 `access-key-id`、`secret-access-key` 和可选 `session-token`。静态凭据不会写入 values 文件。

Control 只签短期、限定 Node/Workspace/Runtime 的 Relay 票据。Node 主动建立出站隧道；Client 先尝试 Runtime 直连，网络失败后自动走 Relay。HTTP 路径、请求体和 ACP WebSocket 帧使用 Runtime 短期访问票据派生的 AES-256-GCM 密钥端到端加密，Relay 不持有解密密钥。

Helm 的 `networkPolicy.enabled` 默认关闭，避免在没有声明入口控制器来源时误断客户端连接。启用后，Control 只接受同命名空间 Node 和 Console；外部 Ingress/Gateway 必须通过 `networkPolicy.additionalConsoleIngress` 进入 Console，不能直接加入 Control。Guard、Usage 和 Console 编码事件入口的调用方实际是宿主 Docker Runtime，不具备 Node Pod 标签，因此必须把企业 Node 网段写入 `networkPolicy.runtimeHostCidrs`；该网段会获得 Guard `31930`、Usage `31941` 和 Console `31800` 的入口，其他特殊来源通过对应的 additional ingress 显式加入。Node egress 只允许 Control、Relay、Guard、Secret、Usage 和 DNS，Runtime 的其他流量仍由宿主 Docker 的独立网络策略管理。

Compose 中 Runtime 端口绑定宿主机 `0.0.0.0`，但向同一台电脑上的 PWA 广告 `127.0.0.1`；Helm DaemonSet 则通过 Downward API 广告各 Node 的 Host IP。生产环境必须在宿主防火墙或安全组限制这些随机 Runtime 端口，直连不可达的网络仍需后续 Relay。

Workspace 磁盘配额只由支持硬配额的 Docker Volume Driver 承担。未配置 Driver 时 Node 只接受 `workspaceDiskBytes=0` 的本地开发 Workspace，不会把容器 writable layer 或软监控冒充为 Volume 配额。企业 Compose 通过环境变量配置 Driver：

```bash
export DOMAINRY_WORKSPACE_VOLUME_DRIVER='your-enterprise-volume-driver'
export DOMAINRY_WORKSPACE_VOLUME_QUOTA_OPTION='size={bytes}'
export DOMAINRY_WORKSPACE_VOLUME_OPTIONS='["backend=workspace-storage"]'
docker compose --env-file versions.env up -d
```

Helm 使用 `node.workspaceVolume.driver`、`quotaOption` 和 `options` 配置同一能力。Node 会把硬配额能力上报给 Control；请求大于 0 的磁盘配额时，Control 只选择这类 Node。Volume 创建后，Node 还会校验 Driver、Workspace 所有权、配额字节数和配额模式标签，已有不匹配 Volume 会直接拒绝，不做隐式迁移。

九个镜像必须由同一次 bake 产生，避免 Console、Guard、Model、Usage、Secret、Relay、Node、Control 和 Runtime 版本错配：

```bash
docker buildx bake --file docker-bake.hcl --set '*.platform=linux/amd64,linux/arm64'
```

正式发布使用同一个版本一次推送九个镜像，并在全部推送成功后生成只包含不可变 digest 的发布锁文件：

```bash
DOMAINRY_REGISTRY=registry.example.com/domainry ./release-images.sh
```

`dist/release-manifest-<version>.json` 是部署和离线导出的唯一发布输入。任意一个镜像构建、推送或 digest 解析失败都不会产出发布锁文件，避免把部分成功的镜像集合当成可用版本。

升级只接受九个镜像都带不可变 digest 的发布清单。Compose 会先拉齐镜像、等待服务健康，再原子更新当前发布指针；失败时恢复上一份环境文件。Helm 使用 `--atomic --wait`，失败自动回滚：

```bash
./upgrade.sh dist/release-manifest-0.1.0.json compose
./rollback.sh compose

./upgrade.sh dist/release-manifest-0.1.0.json helm domainry-code
./rollback.sh helm domainry-code
```

发布升级不会中断正在运行的 Workspace Runtime。Control 锁定新的 Runtime digest 后，各 Workspace 在下一次停止并启动时由 Node 保留 Volume、重建容器并切换版本；回滚同理。

离线包同样从该锁文件生成，包内同时保存镜像、digest 清单和可直接交给 Compose 的 `versions.env`：

```bash
./offline/export.sh dist/release-manifest-0.1.0.json domainry-code-0.1.0-offline.tar
./offline/import.sh domainry-code-0.1.0-offline.tar ./imported-release
```

`release-manifest.json` 是开发版本描述，`VERSION` 是发布版本事实来源；当前协议版本为 `2.8.0`。开发阶段不伪造摘要，正式部署和升级只接受发布脚本产生的 digest 锁文件。仓库内 `versions.env` 只是开发占位，不满足不可变发布要求。

