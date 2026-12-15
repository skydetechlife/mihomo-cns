# mihomo-cns

Mihomo（Clash Meta）内核的 **CNS 出站协议** 补丁，基于上游 **v1.19.35**。

- CNS 协议（CuteBi Network Server）：https://github.com/mmmdbybyd/CNS
- 补丁原始来源：https://github.com/changliuxian/mihomo-cns（基于 v1.19.30 的同构补丁，共 4 个源文件）
- 本仓库：将该补丁 rebase 到 upstream `v1.19.35`，复核代码、补全构建脚本，并实测（见 `docs/verification.md`）

> 与 MetaCubeX/mihomo 官方无关，非官方补丁；许可证沿用上游 GPL-3.0（见 `LICENSE`）。

## 节点写法

```yaml
proxies:
- name: CNS-某节点
  type: cns
  server: 服务器地址
  port: 50000
  key: Meng                # 对应服务端 Proxy_key，省略时默认 Meng
  password: 你的加密密码    # 对应服务端 Encrypt_password；服务端为空时留空
  flag: httpUDP            # 对应服务端 Udp_flag，省略时默认 httpUDP
  udp: true
  headers:
    Host: dm.toutiao.com   # 伪装 Host
  # dialer-proxy: CNS前置  # 可选，经前置代理拨号
```

说明：`password` 非空时，请求头里的目标地址为 `Base64(XOR(host, password))`（尾部带 NUL）；TCP 隧道与 `httpUDP` 隧道数据流按同一套 XOR 流式加密（每方向独立计数）。

## 变更内容（相对 v1.19.35）

| 文件 | 说明 |
|---|---|
| `adapter/outbound/cns.go` | `Cns` 出站：CONNECT 握手、TCP 转发、`httpUDP`（UDP over TCP） |
| `adapter/outbound/cns_test.go` | 单元测试 |
| `adapter/parser_cns_test.go` | 配置解析测试 |
| `transport/cns/enc.go` | `Xorcrypt` / `EncryptHost` |
| `transport/cns/tcp.go` | `CnsConn`（TCP 流 XOR 加解密） |
| `transport/cns/udp.go` | `OverTCPPacketConn`（httpUDP 帧收发） |
| `transport/cns/*_test.go` | 单元测试 |
| `adapter/parser.go` | 新增 `case "cns"` |
| `constant/adapters.go` | 新增 `Cns` 适配器类型 |

完整 diff 见 `patch/v1.19.35-cns.patch`；同样的源文件也放在 `overlay/` 目录（供构建脚本直接覆盖）。

## 构建

需要 Go 1.26+（本仓库用 `golang:1.27.1` 构建），或 Docker。

```bash
./build.sh                     # 默认构建 android/arm64 → dist/mihomo-android-arm64
GOOS=linux GOARCH=amd64 ./build.sh
USE_DOCKER=0 ./build.sh        # 用本机 go（需自带 Go 1.26+）
```

`build.sh` 会：下载 upstream `v1.19.35` 源码 → 覆盖 `overlay/` → `patch -p1` 应用 `patch/`（若需要）→ 用 `-tags with_gvisor -trimpath -ldflags '-s -w -X .../constant.Version=v1.19.35-cns'` 编译。

## 已验证

见 `docs/verification.md`：

- 单元测试：`go test ./transport/cns/...` 通过
- 与参考 CNS 服务端（mmmdbybyd/CNS）本机端到端：TCP `https://www.gstatic.com/generate_204` → 204；`httpUDP` DNS → 8.8.8.8 返回 A 记录
- Android 真机（arm64，临时实例）：多个 CNS 节点延迟测试通过（72–243 ms），新核心通过 `-t` 配置校验

### 升级自旧版内核时的配置注意

v1.19.35 相较旧版有两处配置校验变严：

1. `global-client-fingerprint` 已被移除，请删掉（改用节点上的 `client-fingerprint`）。
2. `dns.fake-ip-filter` 里的 `+.stun*.*` 这类写法已非法（`*` 必须占满整段），请删掉该行或改成 `+.stun.*`。

否则新内核会报 `configuration test failed`。
