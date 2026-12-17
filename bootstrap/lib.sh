#!/usr/bin/env bash
# Shared bootstrap helpers — sourced by install.sh and bootstrap/*.sh

[[ -n "${_BOOTSTRAP_LIB_LOADED:-}" ]] && return 0
_BOOTSTRAP_LIB_LOADED=1

TTY="/dev/tty"

bold="$(tput bold 2>/dev/null || true)"
reset="$(tput sgr0 2>/dev/null || true)"

info()  { printf "\n${bold}→ %s${reset}\n" "$*"; }
ok()    { printf "✓ %s\n" "$*"; }
warn()  { printf "⚠ %s\n" "$*"; }
error() { printf "✗ %s\n" "$*" >&2; }

require_tty() {
  if [[ ! -t 0 || ! -t 1 ]]; then
    error "This script requires an interactive terminal."
    exit 1
  fi
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

append_if_missing() {
  local line="$1"
  local file="$2"

  mkdir -p "$(dirname "$file")"
  touch "$file"

  grep -Fqs "$line" "$file" || printf '\n%s\n' "$line" >> "$file"
}

ensure_github_username() {
  local chezmoi_dir="${HOME}/.local/share/chezmoi"

  if [[ -z "${GITHUB_USERNAME:-}" && -d "${chezmoi_dir}/.git" ]]; then
    local existing_url
    existing_url="$(git -C "${chezmoi_dir}" remote get-url origin 2>/dev/null || true)"
    if [[ "${existing_url}" =~ github\.com[:/]([^/]+)/ ]]; then
      GITHUB_USERNAME="${BASH_REMATCH[1]}"
    fi
  fi

  if [[ -z "${GITHUB_USERNAME:-}" ]]; then
    require_tty
    printf "GitHub username: "
    read -r GITHUB_USERNAME < "${TTY}"
  fi

  if [[ -z "${GITHUB_USERNAME:-}" ]]; then
    error "GitHub username is required."
    exit 1
  fi

  export GITHUB_USERNAME
  ok "Using GitHub username: ${GITHUB_USERNAME}"
}

resolve_is_work() {
  if [[ -n "${IS_WORK:-}" ]]; then
    return 0
  fi

  local chezmoi_cfg="${HOME}/.config/chezmoi/chezmoi.toml"
  if [[ -f "${chezmoi_cfg}" ]]; then
    if grep -Eq '^[[:space:]]*is_work[[:space:]]*=[[:space:]]*true([[:space:]]|$)' "${chezmoi_cfg}"; then
      IS_WORK=true
      export IS_WORK
      return 0
    elif grep -Eq '^[[:space:]]*is_work[[:space:]]*=[[:space:]]*false([[:space:]]|$)' "${chezmoi_cfg}"; then
      IS_WORK=false
      export IS_WORK
      return 0
    fi
  fi

  require_tty
  local ans
  printf "Is this a work machine? [y/N]: "
  read -r ans < "${TTY}"
  case "${ans}" in
    [yY]|[yY][eE][sS]) IS_WORK=true ;;
    *)                 IS_WORK=false ;;
  esac
  export IS_WORK
}

start_sudo_keepalive() {
  if [[ -n "${_SUDO_KEEPALIVE_PID:-}" ]]; then
    return 0
  fi

  require_tty
  info "Requesting sudo access..."
  sudo -v < "${TTY}"

  (
    while true; do
      sudo -n true
      sleep 60
      kill -0 "$$" || exit
    done
  ) 2>/dev/null &

  _SUDO_KEEPALIVE_PID=$!
  trap 'kill "${_SUDO_KEEPALIVE_PID}" 2>/dev/null || true' EXIT
}
