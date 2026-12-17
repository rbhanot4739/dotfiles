#!/usr/bin/env bash
# Standalone module: Xcode CLT (macOS) + Homebrew + bootstrap formulas (chezmoi, gh)
#
# Usage:
#   ./bootstrap/homebrew.sh [--work | --personal]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=bootstrap/lib.sh
source "${SCRIPT_DIR}/lib.sh"

IS_WORK="${IS_WORK:-}"

for arg in "$@"; do
  case "$arg" in
    --work)     IS_WORK=true ;;
    --personal) IS_WORK=false ;;
    -h|--help)
      echo "Usage: $0 [--work | --personal]"
      exit 0
      ;;
    *)
      error "Unknown option: $arg"
      exit 1
      ;;
  esac
done

resolve_is_work

brew_bin() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    echo "/opt/homebrew/bin/brew"
  elif [[ -x /usr/local/bin/brew ]]; then
    echo "/usr/local/bin/brew"
  elif [[ -x /home/linuxbrew/.linuxbrew/bin/brew ]]; then
    echo "/home/linuxbrew/.linuxbrew/bin/brew"
  else
    return 1
  fi
}

brew_install_if_missing() {
  local formula="$1"

  if brew list --formula | grep -Fxq "$formula"; then
    ok "${formula} already installed."
  else
    info "Installing ${formula}..."
    brew install "${formula}"
  fi
}

# 1. Xcode Command Line Tools (macOS only)
if [[ "$(uname -s)" == "Darwin" ]]; then
  if ! xcode-select -p >/dev/null 2>&1; then
    info "Installing Xcode Command Line Tools..."
    xcode-select --install || true

    info "Waiting for Xcode Command Line Tools installation..."
    until xcode-select -p >/dev/null 2>&1; do
      sleep 5
    done
    ok "Xcode Command Line Tools installed."
  else
    ok "Xcode Command Line Tools already installed."
  fi
fi

# 2. Homebrew
if ! command_exists brew && ! brew_bin >/dev/null 2>&1; then
  start_sudo_keepalive
  info "Installing Homebrew..."
  NONINTERACTIVE=1 /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ok "Homebrew installed."
else
  ok "Homebrew already installed."
fi

BREW_BIN="$(brew_bin)"
if [[ -z "${BREW_BIN:-}" ]]; then
  error "brew binary not found after installation."
  exit 1
fi

eval "$("${BREW_BIN}" shellenv)"

# 3. Bootstrap packages required for initial setup
brew_install_if_missing chezmoi
if [[ "${IS_WORK}" == "false" ]]; then
  brew_install_if_missing gh
fi
