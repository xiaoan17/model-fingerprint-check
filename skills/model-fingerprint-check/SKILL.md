---
name: model-fingerprint-check
description: "Fast local LLM model fingerprint & downgrade check using Dubias (`fpd` / `lm.ikale.io`) through the `astra-check` CLI and an OpenAI/Anthropic/Gemini-compatible endpoint or local gateway (e.g. magpie at `http://127.0.0.1:3425/v1`). Use whenever the user asks to check whether a Codex subscription, local gateway model, or third-party API relay is genuine, degraded, silently routed to a weaker model (e.g. `gpt-5.6-luna`), or recovered ('检测模型指纹', '测一下 Codex 智力恢复了吗', 'astra 有没有降智', '查一下中转站真假', 'Dubias 检测')."
---

# Model Fingerprint Check (`astra-check` / Dubias)

Fast, repeatable LLM fingerprint and silent-downgrade checks using globally installed `fpd` (`lmfpd`, from [Ikaleio/dubias](https://github.com/Ikaleio/dubias)) and the `astra-check` CLI wrapper.

## Default Fast Path (~20s, calibrated)

Always start with a 1-round, 3-parallel, `effort=low` check against the API / local gateway rather than slow multi-round high-effort CLI runs:

```bash
astra-check
```

- Sends 3 fixed multilingual challenges (EN 305, ZH 303, JA 293) in parallel via `fpd`, which is the minimum sample count for Dubias's **calibrated** probability (`reference_calibrated`).
- Appends one structured record (timestamp, status, top-1 candidate, target rank/score, distribution metrics, and optional local magpie quota snapshot) to `~/.local/share/astra-check/history.jsonl`.
- Exit codes: `0` = `OK` (target #1, prob ≥ 80%), `2` = `DEGRADED` / mismatch, `3` = `UNCERTAIN`, `1` = `ERROR`.

## Common Modes

| Need | Command | Typical Time |
|---|---|---|
| Standard fast check (calibrated) | `astra-check` | ~20s |
| Ultra-fast single-sample smoke check | `astra-check --fast` | ~15s |
| Fast check + auto random-prompt recheck if abnormal | `astra-check --verify` | ~20s (or ~40s) |
| Check another provider / model on local gateway | `astra-check -m <provider/model>` | ~20–35s |
| Check an external API endpoint directly | `astra-check -b https://api.example.com/v1 -k "$API_KEY" -a cc -m gpt-6.3-astra` | ~20–35s |
| Side-by-side comparison against a known-good baseline | `astra-check --compare` (uses `compare_model` in `~/.config/astra-check/config.json` or `--compare-model`) | ~50–60s |
| Check high / xhigh reasoning tier | `astra-check --xhigh` (or `--high`) | ~50–80s |
| Full audit (3 rounds + tokenizer + optional baseline) | `astra-check --full` | ~1.5–2m |
| Bypass local proxy directly to `chatgpt.com/backend-api/codex` | `astra-check --direct` | ~25s |
| View historical trend log | `astra-check --history 20` | <1s |
| Machine-readable JSON output (scripts / cron) | `astra-check --json` | ~20s |

## Escalation SOP When `DEGRADED`

Do not draw strong conclusions from a single round. Escalate step-by-step:

1. **Rule out single-round / fixed-prompt variance**: run `astra-check --verify` (adds a fresh random-challenge round).
2. **Rule out prompt-environment or reasoning-tier effects**:
   - `astra-check --compare --compare-model <baseline-provider/model>` — compare against a second known-good channel for the same target model.
   - `astra-check --xhigh` — check whether higher reasoning effort changes routing.
3. **Rule out local proxy/gateway interference**:
   - `astra-check --direct` — bypasses the local gateway via `codex exec -c openai_base_url="https://chatgpt.com/backend-api/codex" -c suppress_unstable_features_warning=true`.

## Known Gotchas & Interpretation Rules

- **Skip `--tokenizer` for same-family checks**: OpenAI models (`gpt-6.3-astra`, `gpt-6.2-astra`, `gpt-6-luna`, `gpt-5.6-luna`) all share the `o200k` tokenizer. Only add `--tokenizer` when checking whether a third-party relay substituted a different model family (e.g. Claude / DeepSeek / Qwen).
- **Distribution sanity check** (printed automatically by `astra-check`):
  - Pure `gpt-6.3-astra` strongly avoids small integers and multiples of 10 (`10倍数 ≈ 6.7%`, `1–5占比 ≈ 0.35%`).
  - `gpt-5.6-luna` is much flatter (`10倍数 ≈ 9.6%`, `1–5占比 ≈ 1.0%`).
- **Codex CLI unstable feature warnings**: If `~/.codex/config.toml` enables experimental features (e.g. `chronicle`), raw `fpd --codex-cli` may mark valid samples failed unless `-c suppress_unstable_features_warning=true` is passed (`astra-check --direct` already sets this).
- **Do not restart the local gateway or modify `~/.codex/config.toml`** unless explicitly requested.
- **Dubias disclaimer boundary**: Fingerprint scores are closed-set statistical rankings against Dubias's reference bank, not cryptographic proof of model weights. Always report them alongside control runs or empirical metrics.
- **Refresh the reference bank periodically**: `bun add -g lmfpd@latest` (or `npm i -g lmfpd@latest`).
