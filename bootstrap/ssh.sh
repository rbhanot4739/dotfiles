#!/usr/bin/env bash
# Standalone module: SSH key generation, ~/.ssh/config setup, and GitHub key registration
#
# Usage:
#   ./bootstrap/ssh.sh [--work | --personal]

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
ensure_github_username

SSH_DIR="${HOME}/.ssh"
HOSTNAME_SHORT="$(hostname -s 2>/dev/null || hostname)"

if [[ "${IS_WORK}" == "true" ]]; then
  SSH_KEY_NAME="id_ed25519_dotfiles"
else
  SSH_KEY_NAME="id_ed25519"
fi

SSH_KEY="${SSH_DIR}/${SSH_KEY_NAME}"
SSH_PUB="${SSH_KEY}.pub"

mkdir -p "${SSH_DIR}"
chmod 700 "${SSH_DIR}"

# 1. Generate SSH keypair if missing
if [[ ! -f "${SSH_KEY}" ]]; then
  info "Generating SSH key (${SSH_KEY})..."
  ssh-keygen \
    -t ed25519 \
    -C "${GITHUB_USERNAME}@${HOSTNAME_SHORT}" \
    -f "${SSH_KEY}" \
    -N ""
  ok "SSH key generated: ${SSH_KEY}"
else
  ok "SSH key already exists: ${SSH_KEY}"
fi

# 2. Add key to ssh-agent
if [[ -z "${SSH_AUTH_SOCK:-}" ]]; then
  eval "$(ssh-agent -s)" >/dev/null
fi

if [[ "$(uname -s)" == "Darwin" ]]; then
  ssh-add --apple-use-keychain "${SSH_KEY}" >/dev/null 2>&1 || ssh-add "${SSH_KEY}" >/dev/null 2>&1 || true
else
  ssh-add "${SSH_KEY}" >/dev/null 2>&1 || true
fi

# 3. Configure Host github.com in ~/.ssh/config
SSH_CONFIG="${SSH_DIR}/config"
touch "${SSH_CONFIG}"
chmod 600 "${SSH_CONFIG}"

update_ssh_config() {
  local begin_marker="# BEGIN dotfiles github.com"
  local end_marker="# END dotfiles github.com"
  local tmp_file
  tmp_file="$(mktemp)"

  # Strip any previous managed block
  awk -v b="$begin_marker" -v e="$end_marker" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip { print }
  ' "${SSH_CONFIG}" > "${tmp_file}"

  # Only add managed block if no custom Host github.com exists outside it
  if ! grep -Eq '^[[:space:]]*Host[[:space:]]+github\.com([[:space:]]|$)' "${tmp_file}"; then
    {
      [[ -s "${tmp_file}" ]] && printf '\n'
      printf '%s\n' "$begin_marker"
      printf 'Host github.com\n'
      printf '  HostName github.com\n'
      printf '  User git\n'
      printf '  AddKeysToAgent yes\n'
      if [[ "$(uname -s)" == "Darwin" ]]; then
        printf '  UseKeychain yes\n'
      fi
      if [[ "${IS_WORK}" == "true" ]]; then
        printf '  IdentitiesOnly yes\n'
      fi
      printf '  IdentityFile ~/.ssh/%s\n' "${SSH_KEY_NAME}"
      printf '%s\n' "$end_marker"
    } >> "${tmp_file}"
  fi

  mv "${tmp_file}" "${SSH_CONFIG}"
  chmod 600 "${SSH_CONFIG}"
}

update_ssh_config
ok "Configured ~/.ssh/config for github.com (${SSH_KEY_NAME})."

# 4. Register key with GitHub & verify SSH access
github_ssh_ok() {
  local output
  output="$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 || true)"
  grep -Fq "successfully authenticated" <<< "${output}"
}

if [[ "${IS_WORK}" == "true" ]]; then
  if github_ssh_ok; then
    ok "GitHub SSH access already verified."
  else
    require_tty
    info "Add this public key to GitHub (Account SSH keys or Repo Deploy keys):"
    echo ""
    cat "${SSH_PUB}"
    echo ""
    printf "Press Enter once you have added the key to GitHub..."
    read -r _ < "${TTY}"
  fi
else
  if ! command_exists gh; then
    error "gh CLI is required on personal machines to upload SSH key."
    exit 1
  fi

  if gh auth status >/dev/null 2>&1; then
    ok "Already authenticated with GitHub CLI."
  else
    info "GitHub authentication required (a browser window may open)..."
    gh auth login --web --git-protocol ssh
  fi

  PUBKEY_CONTENT="$(awk '{print $1 " " $2}' "${SSH_PUB}")"
  if gh ssh-key list | grep -Fq "${PUBKEY_CONTENT}"; then
    ok "SSH key already uploaded to GitHub."
  else
    info "Uploading SSH key to GitHub..."
    gh ssh-key add "${SSH_PUB}" --title "${HOSTNAME_SHORT}"
    ok "SSH key uploaded."
  fi
fi

info "Verifying GitHub SSH access..."
if github_ssh_ok; then
  ok "GitHub SSH authentication succeeded."
else
  warn "Could not verify GitHub SSH authentication yet (check that the key is added on GitHub)."
fi
