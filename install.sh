#!/usr/bin/env bash
# Dotfiles bootstrap entrypoint
#
# Usage:
#   ./install.sh                  # Personal machine (default: --personal --rw)
#   ./install.sh --work           # Work machine, read-only HTTPS/PAT (default: --work --ro)
#   ./install.sh --work --rw      # Work machine, read-write SSH (creates ~/.ssh/id_ed25519_dotfiles)
#
# Standalone modules in ./bootstrap/:
#   ./bootstrap/homebrew.sh [--work | --personal]
#   ./bootstrap/ssh.sh [--work | --personal]

set -Eeuo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BOOTSTRAP_DIR="${REPO_DIR}/bootstrap"

# Ensure executable bit is set on entrypoint and all bootstrap modules
chmod +x "${REPO_DIR}/install.sh" "${BOOTSTRAP_DIR}"/*.sh 2>/dev/null || true

# shellcheck source=bootstrap/lib.sh
source "${BOOTSTRAP_DIR}/lib.sh"

IS_WORK=false
ACCESS_MODE=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  --work        Work machine setup (defaults to --ro; skips Homebrew on Linux)
  --personal    Personal machine setup (defaults to --rw; installs Homebrew + gh)
  --ro          Read-only repo mode (HTTPS + PAT; disables git push locally)
  --rw          Read-write repo mode (sets up SSH keypair and switches remote to SSH)
  -h, --help    Show this help message
EOF
}

for arg in "$@"; do
  case "$arg" in
    --work)     IS_WORK=true ;;
    --personal) IS_WORK=false ;;
    --ro)       ACCESS_MODE="ro" ;;
    --rw)       ACCESS_MODE="rw" ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      error "Unknown option: $arg"
      usage
      exit 1
      ;;
  esac
done

if [[ -z "${ACCESS_MODE}" ]]; then
  if [[ "${IS_WORK}" == "true" ]]; then
    ACCESS_MODE="ro"
  else
    ACCESS_MODE="rw"
  fi
fi

if [[ "${IS_WORK}" == "true" ]]; then
  PROFILE_FLAG="--work"
  PROFILE_LABEL="work"
else
  PROFILE_FLAG="--personal"
  PROFILE_LABEL="personal"
fi

OS_NAME="$(uname -s)"

echo ""
echo "╔══════════════════════════════════════════════════════╗"
printf "║  dotfiles bootstrap — %-10s (mode: %-2s)          ║\n" "${PROFILE_LABEL}" "${ACCESS_MODE}"
echo "╚══════════════════════════════════════════════════════╝"
echo ""

require_tty

# 1. Homebrew + CLI prerequisites (macOS or personal Linux; work Linux uses Nix)
if [[ "${OS_NAME}" == "Darwin" || "${IS_WORK}" == "false" ]]; then
  bash "${BOOTSTRAP_DIR}/homebrew.sh" "${PROFILE_FLAG}"

  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  elif [[ -x /home/linuxbrew/.linuxbrew/bin/brew ]]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  fi
fi

# 2. SSH key setup (only when --rw mode is requested)
if [[ "${ACCESS_MODE}" == "rw" ]]; then
  bash "${BOOTSTRAP_DIR}/ssh.sh" "${PROFILE_FLAG}"
fi

# 3. Chezmoi init + apply + git remote configuration
bash "${BOOTSTRAP_DIR}/chezmoi.sh" "${PROFILE_FLAG}" "--${ACCESS_MODE}"

echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║  ✓ Bootstrap complete!                               ║"
echo "║  Re-run anytime safely (e.g. --work --rw to switch). ║"
echo "╚══════════════════════════════════════════════════════╝"
echo ""
