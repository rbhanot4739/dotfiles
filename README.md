# dotfiles

Personal dotfiles managed with [chezmoi](https://chezmoi.io) for macOS and Linux (Personal & Work).

## Prerequisites: Read-Only GitHub PAT

Because this repo is private, create a **Fine-Grained Personal Access Token** on GitHub (`Settings → Developer settings → Fine-grained tokens`) scoped to only the `dotfiles` repository with `Contents: Read-only`, and save it in your password manager.

---

## Setup

### 1. Clone the repository

Enter your GitHub username and the Read-Only PAT when prompted:

```bash
git clone https://github.com/rbhanot4739/dotfiles.git ~/.local/share/chezmoi
```

### 2. Run the installer

#### Work Machine (Linux or macOS — Read-Only Default)

```bash
~/.local/share/chezmoi/install.sh --work
```
- **Work Linux:** Skips Xcode and Homebrew (uses Nix).
- **Work macOS:** Installs Xcode CLT, Homebrew, and `Brewfile` + `Brewfile.darwin`.
- **Read-Only (`--ro`):** Leaves `~/.ssh` untouched and disables `git push` on the repo (`no_push`).
- **Work Git & Ignores:** Prompts once for your work email, GitHub domain, and code directory to configure `~/.work-gitconfig`, and skips everything in `work.ignore`.

#### Work Machine — Switch to Read-Write (`--rw`)

To enable pushing dotfile changes from a work machine (now or in the future):

```bash
~/.local/share/chezmoi/install.sh --work --rw
```
- Generates `~/.ssh/id_ed25519_dotfiles` (leaving your default corporate SSH keys untouched) and configures `~/.ssh/config` for `github.com`.
- Prints the public key to the terminal (never uses `gh` on work machines), waits for you to add it to GitHub, and switches the repo remote to SSH.

#### Personal Machine (macOS or Linux — Read-Write Default)

```bash
~/.local/share/chezmoi/install.sh
```
- Installs Xcode CLT (macOS), Homebrew, `gh`, and `chezmoi`.
- Authenticates via `gh auth login`, generates `~/.ssh/id_ed25519`, uploads the key to GitHub, and applies all dotfiles + `Brewfile`s.

---

## Customization & Standalone Scripts

- `work.ignore` — Add any `$HOME`-relative path here to prevent it from deploying on work machines.
- `bootstrap/homebrew.sh` — Run standalone to install Xcode CLT, Homebrew, and base packages.
- `bootstrap/ssh.sh` — Run standalone to set up SSH keys (`id_ed25519_dotfiles` on work, `id_ed25519` on personal).
