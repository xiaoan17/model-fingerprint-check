# model-fingerprint-check (`astra-check`)

基于 [Dubias (`Ikaleio/dubias` / `lmfpd`)](https://github.com/Ikaleio/dubias) 封装的**极速模型指纹与静默降级检测工具 + Agent Skill**。

专门解决日常高频痛点：用 **~20 秒** 快速检测你本地 Codex 订阅、本地网关（如 `magpie`）或第三方 API 中转站当前返回的到底是不是目标模型，还是被静默路由/降级到了其他模型（例如请求 `gpt-6.3-astra` 却命中 `gpt-5.6-luna`），并自动记录历史状态以便追踪恢复趋势。

---

## 为什么比直接跑默认检测快得多？

| 检测方式 | 典型耗时 | 说明 |
|---|---:|---|
| `codex exec` + `effort=high` + 3 轮 | ~6 分 30 秒 | 上下文 20K+，高思考耗时极长，且易被 CLI 实验特性警告打断 |
| 默认 `lmfpd` 3 轮 + `--tokenizer` | ~1 分 30 秒 | 22+ 次请求；同厂商内部降级（同用 `o200k`）分词器无法区分 |
| **`astra-check`（默认标准快检）** | **~20 秒** | 全局 `fpd` 秒启动 + `effort=low` + 固定 3 题并发 1 轮，**直接出校准置信度** |
| `astra-check --fast`（单条摸底） | **~15 秒** | 仅 1 次请求，快速看排名与 score 差距 |

## 核心特性

- **极速校准**：默认 1 轮 3 并发（满足 Dubias `reference_calibrated` 校准置信度的最小样本数），~20 秒出绿/红判定。
- **固定多语种题库**：内置 3 题精简多语种挑战（英 305 / 中 303 / 日 293，见 [`challenges/`](challenges/)），跨天复测消除随机抽题方差，也支持 `--random` 随机抽题。
- **内置分布校验**：除 Dubias 模型排名外，自动打印 `10 的倍数占比` 与 `1–5 占比` 等直观分布特征辅助交叉验证。
- **多协议 & 任意中转站**：支持 `responses`（默认）、`chatcompletion` (`cc`)、`message`、`gemini`，以及 `--direct` 绕过本地代理直连 `chatgpt.com/backend-api/codex`。
- **历史流水 & 自动化友好**：自动将结果追加到 `~/.local/share/astra-check/history.jsonl`（若连接本地 `magpie` 网关则自动附带 Codex 账号与 7 天额度快照）；支持 `--json` 与标准退出码（`0=OK`、`2=DEGRADED`、`3=UNCERTAIN`、`1=ERROR`）。
- **开箱即用的 Agent Skill**：内置 [`skills/model-fingerprint-check/SKILL.md`](skills/model-fingerprint-check/SKILL.md)，可一键链接到 `~/.agents/skills/`，让 Codex / Claude Code / Antigravity 等 Agent 直接调用。

---

## 快速安装

依赖：`python3`（标准库，零额外 pip 依赖）和全局安装的 `lmfpd`（`fpd` 命令）。

```bash
# 1. 全局安装 Dubias CLI（推荐 bun，启动 < 0.7s；也可用 npm i -g lmfpd）
bun add -g lmfpd

# 2. 克隆并安装 CLI 软链 + Agent Skill
git clone https://github.com/xiaoan17/model-fingerprint-check.git
cd model-fingerprint-check
./install.sh
```

> 若只需要 CLI、不需要安装 Agent Skill，可运行 `./install.sh --no-skill`；若想由脚本自动安装 `lmfpd`，可运行 `./install.sh --with-fpd`。

确保 `~/.local/bin` 和 `~/.bun/bin` 已在你的 `PATH` 中。

---

## 日常使用

```bash
# 默认：~20秒，通过本地网关 (http://127.0.0.1:3425/v1) 校准检测 codex/gpt-6.3-astra
astra-check

# ~15秒单条闪电摸底（只看排名和得分，不计算校准百分比）
astra-check --fast

# 异常自动复核（若第 1 轮非 OK，自动换随机题补验 1 轮）
astra-check --verify

# 对比主渠道与另一个已知纯正的基线渠道
astra-check --compare --compare-model <baseline-provider/gpt-6.3-astra>

# 验证高推理档位 (high / xhigh) 是否同样异常
astra-check --xhigh
astra-check --high

# 绕过本地网关，直接通过本机 codex exec 连官方 chatgpt.com/backend-api/codex
astra-check --direct

# 检测任意外部 OpenAI 兼容 API / 中转站
astra-check -b https://api.example.com/v1 -k "$API_KEY" -a cc -m gpt-6.3-astra --tokenizer

# 完整深度检测（3 轮 + 分词器探测；如配置了 compare_model 则顺带对照）
astra-check --full

# 查看历史检测趋势表
astra-check --history 20

# 输出 JSON（适合定时巡检或接入通知脚本）
astra-check --json
```

### 退出码（适合 cron / 定时巡检）

| 退出码 | 状态 | 含义 |
|---:|---|---|
| `0` | `OK` | 目标模型排第 1 且校准概率 ≥ 80%（`--fast` 模式为排第 1） |
| `2` | `DEGRADED` | 命中其他模型且置信度 ≥ 80%（高度疑似降级/重路由） |
| `3` | `UNCERTAIN` | 处于边界或置信度不足，建议加 `--verify` 或 `--full` 复测 |
| `1` | `ERROR` | 网络、网关、参数或上游响应失败 |

---

## 本地个性化配置（不入库）

你可以在 `~/.config/astra-check/config.json`（参考 [`config.example.json`](config.example.json)）设置个人默认值，所有敏感信息与私有渠道名均保留在仓库之外：

```json
{
  "base_url": "http://127.0.0.1:3425/v1",
  "api_key": "magpie-local",
  "api": "responses",
  "model": "codex/gpt-6.3-astra",
  "compare_model": "your-baseline-provider/gpt-6.3-astra",
  "effort": "low",
  "tier": "default"
}
```

也支持环境变量覆盖：`ASTRA_CHECK_BASE_URL`、`ASTRA_CHECK_API_KEY`、`ASTRA_CHECK_API`、`ASTRA_CHECK_MODEL`、`ASTRA_CHECK_COMPARE_MODEL`、`ASTRA_CHECK_EFFORT`、`ASTRA_CHECK_TIER`（优先级：命令行参数 > 环境变量 > `config.json` > 内置默认值）。

运行日志保存在 `~/.local/share/astra-check/`：
- `history.jsonl`：历次检测摘要流水
- `last.json`：最近一次完整的 `fpd` 原始 JSON 报告（可直接上传/拖入 `https://lm.ikale.io` 离线复算）

---

## 仓库结构

```text
model-fingerprint-check/
├── bin/
│   └── astra-check                         # 核心 Python CLI（仅用标准库）
├── challenges/
│   ├── challenges-3.json                   # 固定 3 题多语种挑战（英/中/日）
│   └── challenges-1.json                   # 单题挑战（--fast 模式）
├── skills/
│   └── model-fingerprint-check/
│       └── SKILL.md                        # 通用 Agent Skill
├── config.example.json                     # 本地配置模板
├── install.sh                              # 一键软链安装脚本
├── LICENSE                                 # MIT License
└── README.md
```

---

## 致谢与免责声明

- 核心指纹算法与模型参考库由开源项目 [**Ikaleio/dubias**](https://github.com/Ikaleio/dubias)（[lm.ikale.io](https://lm.ikale.io)）提供，遵循 MIT 协议。可通过 `bun add -g lmfpd@latest` 定期更新参考库。
- **免责声明**：指纹检测结果属于封闭参考库内的统计排序，可能受提示词环境、采样参数或未入库模型影响，不能单独作为任何 API 或服务商模型真伪的绝对法律或技术证明。请在固定参数下结合对照渠道和多轮复测综合判断。
