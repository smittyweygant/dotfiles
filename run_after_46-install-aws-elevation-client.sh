#!/usr/bin/env bash
# Installs the client for Claude's time-boxed AWS grants on macOS, Linux and
# WSL. The client lives in the private infra-security repo; this repo is
# public and holds only this call. The repo's install.py copies elevate.py and
# credentials.py to ~/.local/share/aws-elevation and converts the granted
# profiles in ~/.aws/config to credential_process, so a new grant needs no new
# login. ~/.local/bin/aws-grant is the wrapper over what it installs.
#
# Runs on every apply and is idempotent: install.py changes nothing when the
# client and the profiles are already current. Every way this can fail to
# apply is a skip with a message, never a failed apply: a machine without the
# clone still gets the rest of the dotfiles. Windows has a .ps1 twin.
set -uo pipefail

REPO="${INFRA_SECURITY_DIR:-$HOME/development/infra-security}"
INSTALLER="$REPO/services/elevation/install.py"
SLUG="smittyweygant/infra-security"

say() { echo "aws elevation client: $*"; }

if ! command -v python3 >/dev/null 2>&1; then
    say "python3 not found; skipped"
    exit 0
fi
# A first apply installs the CLI in an earlier script, into a directory this
# shell may not have on PATH yet.
if ! command -v aws >/dev/null 2>&1 && [[ ! -x "$HOME/.local/bin/aws" ]]; then
    say "the AWS CLI is missing; run_once_after_25-install-awscli.sh installs it. Continuing."
fi

if [[ ! -d "$REPO/.git" ]]; then
    mkdir -p "$(dirname "$REPO")"
    cloned=no
    # Never prompt: an apply must not hang on a password or a passkey.
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        GIT_TERMINAL_PROMPT=0 gh repo clone "$SLUG" "$REPO" -- --quiet >/dev/null 2>&1 && cloned=yes
    fi
    if [[ "$cloned" == no ]]; then
        GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10" \
            git clone --quiet "git@github.com:$SLUG.git" "$REPO" >/dev/null 2>&1 && cloned=yes
    fi
    if [[ "$cloned" == no ]]; then
        say "$REPO is not cloned and could not be (private repo: needs gh signed in or an SSH key)."
        say "skipped. Clone it, then run chezmoi apply again."
        exit 0
    fi
    say "cloned $REPO"
fi

if [[ ! -f "$INSTALLER" ]]; then
    say "$REPO has no services/elevation/install.py (pull main); skipped"
    exit 0
fi

# The installed copy must be what is on main, not work in progress.
branch="$(git -C "$REPO" symbolic-ref --short -q HEAD || echo detached)"
if [[ "$branch" != main ]]; then
    say "$REPO is on '$branch', not main; left the installed client as it is"
    exit 0
fi

if ! out="$(python3 "$INSTALLER" 2>&1)"; then
    say "install.py failed; the profiles are unchanged or backed up beside ~/.aws/config"
    printf '%s\n' "$out" | sed 's/^/  /'
    exit 0
fi
# Quiet when there was nothing to do, like the other every-apply script.
if grep -qvE 'up to date$|nothing to change$|^request a grant:' <<<"$out"; then
    printf '%s\n' "$out" | sed 's/^/aws elevation client: /'
fi
