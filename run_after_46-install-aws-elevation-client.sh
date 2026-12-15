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
#
# install.py itself refuses a checkout that is not on main, or has uncommitted
# changes to the client, so work in progress is never installed. When the
# clone is on a clean main this script first fast-forwards it, so a merged
# fix reaches the machine on the next apply.
set -uo pipefail

REPO="${INFRA_SECURITY_DIR:-$HOME/development/infra-security}"
INSTALLER="$REPO/services/elevation/install.py"
SLUG="smittyweygant/infra-security"

say() { echo "aws elevation client: $*"; }

# Never prompt: an apply must not hang on a password, a passkey or a host-key
# question. gh clones over ssh when its git_protocol says so.
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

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
    why=""
    # One host only: `gh auth status` alone fails when any other host or
    # account it knows has a bad token.
    if command -v gh >/dev/null 2>&1 && gh auth token --hostname github.com >/dev/null 2>&1; then
        why="$(gh repo clone "$SLUG" "$REPO" -- --quiet 2>&1)" || true
    fi
    if [[ ! -d "$REPO/.git" ]]; then
        why="$(git clone --quiet "git@github.com:$SLUG.git" "$REPO" 2>&1 || true)${why:+; gh: $why}"
    fi
    if [[ ! -d "$REPO/.git" ]]; then
        say "$REPO is not cloned and could not be (private repo: needs gh signed in or an SSH key)."
        [[ -n "$why" ]] && say "  $(tr '\n' ' ' <<<"$why" | cut -c1-300)"
        say "skipped. Clone it, then run chezmoi apply again."
        exit 0
    fi
    say "cloned $REPO"
elif [[ "$(git -C "$REPO" symbolic-ref --short -q HEAD)" == main && -z "$(git -C "$REPO" status --porcelain 2>/dev/null)" ]]; then
    # Best effort: offline, or no credentials, leaves the clone where it is.
    git -C "$REPO" pull --ff-only --quiet >/dev/null 2>&1 || true
fi

if [[ ! -f "$INSTALLER" ]]; then
    say "$REPO has no services/elevation/install.py (pull main); skipped"
    exit 0
fi

out="$(python3 "$INSTALLER" 2>&1)"
code=$?
if [[ $code -ne 0 ]]; then
    # 3: the checkout is off main or has uncommitted client changes; the
    # installer's own line says which. Anything else is a failure.
    [[ $code -ne 3 ]] && say "install.py failed (exit $code); the profiles are unchanged or backed up beside ~/.aws/config"
    printf '%s\n' "$out" | sed 's/^/aws elevation client: /'
    exit 0
fi
# Quiet when there was nothing to do, like the other every-apply script.
if grep -qvE 'up to date$|nothing to change$' <<<"$out"; then
    printf '%s\n' "$out" | sed 's/^/aws elevation client: /'
fi
