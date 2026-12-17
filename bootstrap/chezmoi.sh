#!/usr/bin/env bash
# Internal module: Initialize and apply chezmoi dotfiles + configure ro/rw git remote
# Invoked by install.sh

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=bootstrap/lib.sh
source "${SCRIPT_DIR}/lib.sh"

IS_WORK="${IS_WORK:-}"
ACCESS_MODE="${ACCESS_MODE:-}"

for arg in "$@"; do
  case "$arg" in
    --work)     IS_WORK=true ;;
    --personal) IS_WORK=false ;;
    --ro)       ACCESS_MODE="ro" ;;
    --rw)       ACCESS_MODE="rw" ;;
    -h|--help)
      echo "Usage: $0 [--work | --personal] [--ro | --rw]"
      exit 0
      ;;
    *)
      error "Unknown option: $arg"
      exit 1
      ;;
  esac
done

resolve_is_work

if [[ -z "${ACCESS_MODE}" ]]; then
  if [[ "${IS_WORK}" == "true" ]]; then
    ACCESS_MODE="ro"
  else
    ACCESS_MODE="rw"
  fi
fi

if ! command_exists chezmoi; then
  error "chezmoi is not installed or not in PATH."
  exit 1
fi

CHEZMOI_DIR="${HOME}/.local/share/chezmoi"

# Remove obsolete static dot_work-gitconfig if replaced by dot_work-gitconfig.tmpl
if [[ -f "${CHEZMOI_DIR}/dot_work-gitconfig" && -f "${CHEZMOI_DIR}/dot_work-gitconfig.tmpl" ]]; then
  rm -f "${CHEZMOI_DIR}/dot_work-gitconfig"
fi

ensure_github_username

HTTPS_URL="https://github.com/${GITHUB_USERNAME}/dotfiles.git"
SSH_URL="git@github.com:${GITHUB_USERNAME}/dotfiles.git"

if [[ "${ACCESS_MODE}" == "rw" ]]; then
  TARGET_URL="${SSH_URL}"
else
  TARGET_URL="${HTTPS_URL}"
fi

# 1. Initialize and apply dotfiles
PROMPT_BOOL_ARGS=(--promptBool "Is this a work machine=${IS_WORK},is_work=${IS_WORK}")

if [[ -d "${CHEZMOI_DIR}/.git" ]]; then
  info "Initializing and applying chezmoi from local repo (is_work=${IS_WORK})..."
  chezmoi init --apply "${PROMPT_BOOL_ARGS[@]}"
else
  info "Cloning and applying dotfiles via ${ACCESS_MODE} (${TARGET_URL})..."
  chezmoi init --apply "${PROMPT_BOOL_ARGS[@]}" "${TARGET_URL}"
fi

# 2. Configure origin remote for read-only (--ro) or read-write (--rw)
if [[ -d "${CHEZMOI_DIR}/.git" ]]; then
  if git -C "${CHEZMOI_DIR}" remote get-url origin >/dev/null 2>&1; then
    git -C "${CHEZMOI_DIR}" remote set-url origin "${TARGET_URL}"
  else
    git -C "${CHEZMOI_DIR}" remote add origin "${TARGET_URL}"
  fi

  if [[ "${ACCESS_MODE}" == "ro" ]]; then
    git -C "${CHEZMOI_DIR}" remote set-url --push origin no_push
    ok "Repo access mode: read-only (fetch=${HTTPS_URL}, push=disabled)"
  else
    git -C "${CHEZMOI_DIR}" remote set-url --push origin "${SSH_URL}"
    ok "Repo access mode: read-write (${SSH_URL})"
  fi
fi
