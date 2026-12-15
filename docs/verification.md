# 验证记录 — 2026-12-15

环境：x86_64 Linux 主机（Docker `golang:1.27.1`）+ Android arm64 真机（临时实例验证）。

## 1. 单元测试

```
$ go test ./transport/cns/... -count=1
ok  github.com/metacubex/mihomo/transport/cns  0.002s
```

`go build` 全量编译通过（linux/amd64 与 android/arm64）。

## 2. 与参考 CNS 服务端端到端（本机回环）

用 `https://github.com/mmmdbybyd/CNS`（master）编译服务端，`Proxy_key=Meng`、`Encrypt_password=666`、`Listen_addr=127.0.0.1:25000`，mihomo（本补丁）以 `type: cns` 节点指向它：

- TCP：`curl -x http://127.0.0.1:17899 https://www.gstatic.com/generate_204` → **204**（0.26 s）
- 出口：经 SOCKS5 访问 cloudflare trace 返回主机出口 IP（正常）
- UDP（`httpUDP`）：SOCKS5 UDP ASSOCIATE → DNS 查询 `example.com @8.8.8.8:53` → 收到 71 字节应答（A 记录）

## 3. Android 真机（arm64）

- 新内核 `-v`：`Mihomo Meta v1.19.35-cns android arm64 with go1.27.1 2026-12-15T07:00:00Z`，`with_gvisor`
- 临时实例（独立端口/目录，不动生产实例）：
  - 连接真实 CNS 节点：`https://www.gstatic.com/generate_204` → **204**（0.67 s）
  - 用生产配置（按下方"配置修正"删掉 2 行后）`-t` 通过
- 多个真实 CNS 节点延迟测试：72–243 ms 均成功

注：真实 CNS 节点仅特定移动网络侧可达，故真实节点验证在该网络下的真机上完成。

## 4. 旧内核 → v1.19.35 的配置修正

旧版 mihomo 配置里有两行在 v1.19.35 会被拒绝（否则 `-t` 失败），需要删除：

```
# 1) 已移除的配置项
global-client-fingerprint: chrome
# 2) fake-ip-filter 中非法的通配符写法（* 必须占满整个 label）
- +.stun*.*
```

## 5. 构建产物 sha256（2026-12-15 构建）

| 文件 | 大小 | sha256 |
|---|---|---|
| mihomo-android-arm64 | 62,980,390 | `e66ff603032a52ab74ffe1cb8ec5ae6ca1b14d9f2818970c60d14abc8045b4b3` |
| mihomo-linux-amd64 | 61,182,112 | `e9e7c2785ae3c67b428c3c629535e3df65f2bee52b8f1ef9ae4d27e6117b8120` |

## 6. 上游差异审计

4 个新增源文件（`adapter/outbound/cns.go`、`transport/cns/{enc,tcp,udp}.go`）均为自包含实现：仅使用传入的 `net.Conn` 与 `dialer`，无外连、无遥测、无文件/进程访问；`adapter/parser.go` 只加 1 个 `case "cns"`，`constant/adapters.go` 只加 1 个枚举与名称映射。
