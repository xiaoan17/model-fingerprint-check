#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
SKILL_BASE="${HOME}/.agents/skills"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/astra-check"

INSTALL_SKILL=1
INSTALL_FPD=0

for arg in "$@"; do
  case "$arg" in
    --no-skill) INSTALL_SKILL=0 ;;
    --with-fpd) INSTALL_FPD=1 ;;
    -h|--help)
      cat <<'EOF'
Usage: ./install.sh [--with-fpd] [--no-skill]

Options:
  --with-fpd   Install `lmfpd` (`fpd` binary) globally via bun or npm if missing
  --no-skill   Only install the `astra-check` CLI; skip linking the Agent Skill
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

chmod +x "${REPO_DIR}/bin/astra-check"

mkdir -p "${BIN_DIR}"
ln -sfn "${REPO_DIR}/bin/astra-check" "${BIN_DIR}/astra-check"
echo "[ok] Linked CLI: ${BIN_DIR}/astra-check -> ${REPO_DIR}/bin/astra-check"

if [[ "${INSTALL_SKILL}" -eq 1 ]]; then
  mkdir -p "${SKILL_BASE}"
  if [[ -d "${SKILL_BASE}/model-fingerprint-check" && ! -L "${SKILL_BASE}/model-fingerprint-check" ]]; then
    rm -rf "${SKILL_BASE}/model-fingerprint-check"
  fi
  ln -sfn "${REPO_DIR}/skills/model-fingerprint-check" "${SKILL_BASE}/model-fingerprint-check"
  echo "[ok] Linked Skill: ${SKILL_BASE}/model-fingerprint-check -> ${REPO_DIR}/skills/model-fingerprint-check"
fi

if ! command -v fpd >/dev/null 2>&1 && [[ ! -x "${HOME}/.bun/bin/fpd" ]]; then
  if [[ "${INSTALL_FPD}" -eq 1 ]]; then
    if command -v bun >/dev/null 2>&1; then
      echo "[..] Installing lmfpd globally via bun..."
      bun add -g lmfpd
    elif command -v npm >/dev/null 2>&1; then
      echo "[..] Installing lmfpd globally via npm..."
      npm install -g lmfpd
    else
      echo "[warn] Neither bun nor npm found. Please install lmfpd manually: bun add -g lmfpd" >&2
    fi
  else
    echo "[note] Global 'fpd' binary not found. For fastest startup (<0.7s), run:"
    echo "       bun add -g lmfpd   # or: npm install -g lmfpd"
  fi
else
  echo "[ok] Found global fpd binary."
fi

echo
echo "Done! Try:"
echo "  astra-check --help"
echo "  astra-check"
echo
echo "Optional local config (never committed): ${CONFIG_DIR}/config.json"
echo "See ${REPO_DIR}/config.example.json for available fields."
