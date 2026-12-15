# Smitty's dotfiles

Personal macOS, Linux (including WSL2) and Windows toolchain and configuration, managed with [chezmoi](https://www.chezmoi.io/). Originally forked from [mathiasbynens/dotfiles](https://github.com/mathiasbynens/dotfiles); restructured to be reproducible on a fresh machine.

## What's here

- Shell config (zsh + oh-my-zsh + Powerlevel10k), editor config (vim), git config, and assorted CLI tool dotfiles — all managed as `dot_*` files that chezmoi renders into `$HOME`.
- `private_dot_ssh/config.tmpl` + `dot_config/private_1Password/ssh/agent.toml` — SSH client config and 1Password SSH agent scoping. No private keys are ever tracked here; see [SSH keys](#ssh-keys) below.
- `run_once_before_10-macos-defaults.sh.tmpl` — macOS system preference tweaks (`defaults write` commands), runs once on a fresh machine.
- `run_once_before_05-create-vim-dirs.sh` — creates vim's backup/swap/undo directories.
- `run_once_after_20-install-zsh-framework.sh` — clones oh-my-zsh, Powerlevel10k, and the custom zsh plugins `.zshrc` expects.
- `run_once_after_25-install-awscli.sh` — installs AWS CLI v2 via [AWS's official install script](https://awscli.amazonaws.com/v2/install.sh), not Homebrew (its community `awscli` formula lags behind official releases).
- `run_once_after_26-configure-aws-sso.sh` — prompts for your AWS Identity Center details and adds the SSO profiles; see [AWS credentials](#aws-credentials).
- `run_after_46-install-aws-elevation-client.sh` and its `.ps1` twin — on every apply, install the client for Claude's time-boxed AWS grants from the private `infra-security` clone (macOS, Linux, WSL and Windows); see [AWS credentials](#aws-credentials).
- `run_once_after_30-import-app-settings.sh.tmpl` — iTerm2 color preset and other tweaks that need the apps installed first.
- `run_onchange_after_35-install-iterm-profile.sh.tmpl` — installs `init/iterm-profile.json` as an iTerm2 Dynamic Profile (font, keybindings, cursor, window behavior — everything the `.itermcolors` preset alone doesn't cover). Re-runs when the profile JSON changes. See [iTerm2 profile](#iterm2-profile) for the export flow.
- `dot_config/ghostty/config` — Ghostty's config (theme, font, opacity, quick-terminal key). The app comes from the Brewfile. Mac only; it is on trial next to iTerm2.
- `Brewfile` + `run_onchange_10-install-packages.sh.tmpl` — Homebrew formulae/casks, reinstalled automatically whenever the Brewfile changes.
- `Aptfile` + `run_onchange_10-install-apt-packages.sh.tmpl` — Linux only: apt packages, pyenv, and zsh as the login shell. Re-runs when the Aptfile changes.
- `run_once_after_43-install-claude-code.sh` — Linux only: Claude Code's native installer, run after claude-config.
- `winget.json` + `run_onchange_10-install-winget-packages.ps1.tmpl` — Windows only: the winget package list, imported whenever it changes. `run_once_after_60-install-wsl.ps1` installs WSL2 with Ubuntu 24.04 when no distro exists. `init/windows-terminal.json` + `run_after_12-configure-windows-terminal.ps1` merge a few Windows Terminal settings into its `settings.json` and make the WSL distro the default profile. `.chezmoi.toml.tmpl` records `sourceDir` on every OS and, on Windows, lets chezmoi run `.ps1` scripts past PowerShell's default execution policy.
- `run_onchange_after_15-install-python.sh` — installs the Python version used by project `.python-version` files through pyenv, without changing pyenv's global version.
- `MASfile` + `run_onchange_20-install-mas-apps.sh.tmpl` — Mac App Store apps via [`mas`](https://github.com/mas-cli/mas).
- `APPLICATIONS.md` — apps installed outside Homebrew/the App Store (direct download, MDM) that can't be scripted; a manual-reinstall checklist.
- `init/` — app-specific settings that get consumed by the scripts above: `Solarized Dark.itermcolors` (iTerm color preset), `Solarized Dark xterm-256color.terminal` (Terminal.app color preset — currently unused), `spectacle.json` (Spectacle keybindings — Spectacle itself is retired), and — when populated — `iterm-profile.json` (full iTerm Dynamic Profile export).

Secrets (SSH keys, AWS credentials, API tokens) are **not** stored here — see [Secrets](#secrets) below.

## New machine setup

Prerequisites: signed in to iCloud (Apple ID) and to the **App Store app** (the MAS step below can't sign in for you).

1. **Install Homebrew** (it also installs the Xcode Command Line Tools, and asks for your password):
   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```
   On Apple Silicon Homebrew lives in `/opt/homebrew`, which isn't on `PATH` yet in the current shell — the installer prints a `brew shellenv` line to run; typically:
   ```bash
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```
   (The chezmoi-managed `.zshrc` does this automatically once applied.)
2. **Install 1Password and its CLI, sign in, and enable both the SSH agent and CLI integration** (Settings → Developer). This is the one manual gate — everything else depends on `op` being signed in.
   ```bash
   brew install --cask 1password 1password-cli
   ```
   The **CLI integration** side needs one extra bit beyond the toggle — see [AWS credentials](#aws-credentials) for the full 3-step Full Disk Access dance. It can wait until step 6, but `op read` runs at shell startup, so it's easier to knock out here.
3. **Install chezmoi and apply this repo.** Clone over **HTTPS**, not SSH: the repo is public, and `~/.ssh/config` (which points ssh at the 1Password agent) doesn't exist until this step finishes, so an SSH clone would fail.
   ```bash
   brew install chezmoi
   chezmoi init --apply https://github.com/smittyweygant/dotfiles.git
   ```
   This clones the repo, runs the `run_once_before_` scripts (macOS defaults — prompts for sudo — and vim dirs), renders all `dot_*` files into `$HOME`, then runs the `run_onchange_` Homebrew bundle and MAS installs and the `run_once_after_` scripts (zsh framework, AWS CLI, app settings). The Homebrew bundle is long and some casks (Docker Desktop, Zoom, Microsoft Office) prompt for your password partway through.
   Afterwards, optionally switch the clone to SSH so you can push: `git -C ~/.local/share/chezmoi remote set-url origin git@github.com:smittyweygant/dotfiles.git`
4. **Per-machine files chezmoi deliberately doesn't create** (open a fresh terminal first):
   - `~/.gitconfig.local` — this machine's git identity, e.g. `[user]` / `name = …` / `email = …`. The tracked `~/.gitconfig` includes it last so it overrides the default.
   - `~/.ssh/config.local` — personal hosts; see [SSH keys](#ssh-keys).
   - AWS Identity Center details (prompted by `aws-sso-setup`) and sign-in — see [AWS credentials](#aws-credentials).
5. **Finish by hand**: pick the Solarized Dark preset and Hack Nerd Font in iTerm2, sign in to the installed apps, and log out/in so the macOS defaults fully apply. Work through `APPLICATIONS.md` for anything not scripted (and its "Undecided" list).
6. **Verify**: `brew bundle check --file=$(chezmoi source-path)/Brewfile`, `chezmoi diff` (should be empty), and `ssh -T git@github.com`.

## Linux and WSL2 setup

Ubuntu 24.04, on a dev box or in WSL2. Needs `sudo`.

1. **1Password.** On a Linux box, install the 1Password app and CLI from [1Password's apt repo](https://support.1password.com/install-linux/), sign in, and turn on the SSH agent (Settings → Developer). Its socket is `~/.1password/agent.sock`. In WSL, set up 1Password on Windows instead (Windows step 1) and install nothing 1Password-related in Linux: the CLI is Windows' `op.exe` (aliased to `op`), and the SSH agent reaches WSL through the bridge in step 4.
2. **Install chezmoi and apply.** HTTPS, as on the Mac:
   ```bash
   sudo apt-get install -y curl git
   sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --apply smittyweygant
   ```
   The apt script installs the `Aptfile` and pyenv, and makes zsh the login shell. The shared scripts follow: zsh framework, AWS CLI, SDKMAN, Python, claude-config, Claude Code, then the AWS elevation client (once `infra-security` is cloned; see [AWS credentials](#aws-credentials)).
3. **Per-machine files**, as in step 4 above: `~/.gitconfig.local`, `~/.ssh/config.local`, AWS SSO.
4. **WSL only:** the apply serves the Windows 1Password agent at `~/.1password/agent.sock`, the same path as Linux, so `ssh`, `scp`, `rsync`, git and Claude all use it, approved with Windows Hello. A systemd user socket (`1password-agent.socket`) starts `wsl-ssh-agent-relay` per connection, which runs Windows' `npiperelay.exe` (from `winget.json`) on the agent's named pipe. It needs systemd in WSL (`[boot] systemd=true` in `/etc/wsl.conf`, the Ubuntu default). Hosts and key stubs live in the WSL `~/.ssh/config.local`, as on any Linux box, including the `github-akka` alias that `~/.gitconfig-akka` uses; copy it from another machine. The stub script fills in the `.pub` files through `op.exe`.
5. **Verify:** open a new terminal, then `chezmoi diff` (empty), `SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -l` (lists the 1Password keys; `ssh-add` reads only that variable, while `ssh` reads `IdentityAgent`), `ssh -T git@github.com`, `claude-personal`, `claude-work`.

## Windows setup

The Windows host stays thin: git, the winget list, Windows Terminal, the AWS CLI and the AWS elevation client. Development happens in WSL2, which follows the Linux steps above on its own. Run these in PowerShell.

1. **Install 1Password and its CLI**, sign in, and turn on both the SSH agent and **Integrate with 1Password CLI** (Settings → Developer). This one app serves Windows and WSL: WSL calls `op.exe`, and reaches the SSH agent through `npiperelay.exe`, which step 2's winget import installs.
   ```powershell
   winget install AgileBits.1Password AgileBits.1Password.CLI
   ```
2. **Install git and chezmoi, then apply.** HTTPS, as on the Mac. Open a new terminal first so both are on `PATH`.
   ```powershell
   winget install Git.Git twpayne.chezmoi
   chezmoi init --apply smittyweygant
   ```
   This writes `~/.gitconfig`, `~/.gitconfig-akka` and `~/.editorconfig`, seeds `~/.aws/config` with the default region, imports `winget.json` (packages already present are skipped; the AWS CLI comes from here rather than the shared installer script), merges `init/windows-terminal.json` into Windows Terminal's settings, turns on the repo's git hooks for the clone, installs the AWS elevation client when `infra-security` is cloned (see [AWS credentials](#aws-credentials)), and installs WSL with Ubuntu 24.04 if it is missing (step 4). Nothing POSIX lands here; `chezmoi managed` lists exactly what does.
3. **Per-machine files:** `~/.gitconfig.local` as on the Mac, the Windows `~/.ssh/config`, and the AWS SSO profiles in the Windows `~/.aws/config` (`aws-sso-setup` is bash, so run `pwsh init/aws-sso/aws-sso-setup.ps1` from the clone; it adds the same profiles; then run `chezmoi apply` once more so the elevation client's installer converts the granted ones). chezmoi does not manage the SSH config. It holds the `Host` aliases Windows git needs, `github-akka` included, each with an `IdentityFile` pointing at a `.pub` stub. It sets no `IdentityAgent`: the system `ssh.exe` finds 1Password's pipe by default, and a Mac path copied in here stops it from reaching the agent. WSL does not read this file (Linux step 4). Windows git uses the system `ssh.exe` (`core.sshCommand` in the tracked `.gitconfig`) because the copy bundled with Git for Windows cannot reach 1Password's agent pipe. That is the **OpenSSH Client** optional feature; if `Get-Command ssh` finds nothing, add it with `Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0`.
4. **WSL.** The apply in step 2 also runs `wsl --install -d Ubuntu-24.04` when no distro exists (expect a UAC prompt, and reboot if Windows asks). Open Ubuntu once to create the Linux user, then follow the [Linux and WSL2 setup](#linux-and-wsl2-setup) inside it. Open Windows Terminal once so it discovers the distro, then run `chezmoi apply` again on the Windows side: the Terminal script makes Ubuntu the default profile, as long as the default is still Terminal's own (a default you picked in the UI is left alone).
5. **Verify:** `chezmoi diff` (only the Terminal script, which runs on every apply), `chezmoi managed` (no Mac or Linux files), `ssh -T git@github.com`, and a new Windows Terminal window opens in Ubuntu.

To refresh the winget list from what is installed: `winget export -o winget.json --source winget`, then prune the runtimes and redistributables winget drags along (`Microsoft.VCRedist.*`, `Microsoft.UI.Xaml.*`, `Microsoft.WindowsAppRuntime.*` and the like) and review the diff before committing.

## Day-to-day usage

```bash
chezmoi edit ~/.zshrc      # opens the source file for editing
chezmoi diff               # preview what would change
chezmoi apply -v           # apply changes to $HOME
```

To pick up a package you just installed by hand into the tracked Brewfile:

```bash
brew bundle dump --file=Brewfile --describe --force
```

then review the diff before committing.

### Node.js

The Brewfile installs and links Homebrew's current Node.js as the bootstrap default, along with
pnpm and Yarn. `nvm` remains available for projects that need a different Node version, but a
fresh `chezmoi apply` does not depend on an nvm version already being installed.

Python projects use pyenv. Chezmoi installs Python 3.12.8 for project-local selection, while
leaving the global pyenv version unchanged.

## Secrets

- Shell env secrets (API keys, tokens) are pulled lazily in `dot_zshrc` via `op read 'op://...'` at shell startup — never rendered into the file itself and never committed.
- AWS uses IAM Identity Center sign-in (short-lived role credentials), not a static `~/.aws/credentials` file — see [AWS credentials](#aws-credentials) below.

### SSH keys

All private keys live in the **Development** vault in 1Password — none are stored in `~/.ssh` or this repo. The 1Password SSH agent serves them transparently:

- `private_dot_ssh/config.tmpl` sets `IdentityAgent` to 1Password's socket (`~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock` on the Mac under the catch-all `Host *` block; `~/.1password/agent.sock` on Linux and WSL, where it is a relay to the Windows agent, and only if that socket exists), and includes `github.com` directly (nothing sensitive there). Per-host `IdentityFile` lines point at `.pub` files only — these just pin *which* key to offer for a given host; the agent supplies the actual private material.
- `dot_config/private_1Password/ssh/agent.toml` scopes the agent to the Development vault (`vault = "Development"`). Creating a custom `agent.toml` overrides 1Password's default vault behavior, so every key that should be available over SSH needs to live in that vault — dropping a new key into a different vault silently won't show up in `ssh-add -l` until moved.
- `private_dot_ssh/.gitignore` is a repo-only allowlist (`config` and `*.pub` only) so this directory can never accidentally pick up a real private key, even if something is copied in carelessly later. It's not deployed to `$HOME` itself — chezmoi skips literal dotfiles in the source tree.
- **Personal infra (home LAN IPs, EC2 hostnames, Tailscale FQDN) lives in `~/.ssh/config.local`, gitignored and never part of this public repo at all** — not obfuscated/templated, just not tracked. `private_dot_ssh/config.tmpl` pulls it in via `Include config.local` as the very **first** line in the file — OpenSSH (tested on 10.2p1/LibreSSL) silently ignores an `Include` that comes after any `Host` block, so don't reorder this.

#### Servers: forward the agent, keep no keys

A headless Linux server has no 1Password app, so it gets no agent socket and no `op`. Keep no private key on it. Connect from a workstation with the agent forwarded, and `ssh`, `git` and Claude on the server use the workstation's 1Password, which asks for approval there.

- **On the workstation**, forward per host, for hosts you trust, in `~/.ssh/config.local`. On Linux and WSL name the socket, because `SSH_AUTH_SOCK` is unset and `ForwardAgent yes` would forward nothing: `ForwardAgent ~/.1password/agent.sock`. On the Mac give the Group Containers path, quoted. Never under `Host *`: root on a host you forward to can use the agent while you are connected.
- **On the server**, `chezmoi apply` is enough. The config sets `IdentityAgent` only where 1Password's socket exists, so `ssh` there uses the forwarded agent. The stub script, finding no `op`, writes the `.pub` stubs that `config.local` names from the agent's keys (the comment of each key is its 1Password item title). Run the apply over a connection with the agent forwarded.
- **Check:** on the server `ssh-add -l` lists the keys, and `ls ~/.ssh` shows only `config`, `config.local`, `known_hosts` and `.pub` files.
- **Limits:** it works only while the forwarding connection is open. A `tmux` session reattached from a new connection still points at the old socket; start a new shell, or re-export `SSH_AUTH_SOCK`. Jobs that run unattended need their own narrow key (a read-only deploy key), not yours.
- `run_after_42-sync-ssh-pubkeys.sh` runs on every `chezmoi apply`. It reads `~/.ssh/config.local` for `IdentityFile ~/.ssh/<name>.pub` lines, and for any `.pub` stub that doesn't exist locally yet, looks up a 1Password SSH Key item in the Development vault whose title contains `<name>` and writes the stub from its public key field. Without the matching stub, ssh can't tell the agent which key to offer for that host — it falls back to offering *every* key the agent holds, which can exceed the server's `MaxAuthTries` before reaching the right one (seen first-hand: "Too many authentication failures" with no Touch ID prompt, because the matching key was never tried). The script is a no-op if `config.local` doesn't exist yet, if a stub already exists, or if 1Password's authorization times out (retries silently on the next apply) — it never blocks `chezmoi apply`.

**New machine**: after signing into the 1Password app (step 2 above) and running `chezmoi apply`, `~/.ssh/config` and `agent.toml` land automatically, but `~/.ssh/config.local` does not — it's deliberately never in this repo (not even in git history), so recreate it by hand from memory/your own separate notes before those personal hosts will resolve. Once it's in place, the next `chezmoi apply` (or running `run_after_42-sync-ssh-pubkeys.sh` directly) backfills the `.pub` stubs for any key that's already in the Development vault. The one manual step that's never scriptable: if a key isn't in 1Password yet at all, open it in the 1Password app (or drag the key file onto the window) so it's actually there to match against — the keys themselves live in your 1Password account and sync there, not through this repo.

### AWS credentials

AWS access goes through IAM Identity Center. No long-lived key sits on disk or behind a shell wrapper. Two Identity Center users share one account, each with its own sign-in:

- **You** sign in as your own user (`aws sso login --sso-session admin`) and get the `Admin` permission set.
- **Claude** signs in as a separate `claude` user (`aws sso login --sso-session claude --no-browser`, then open the URL in a private window as that user). It holds `ClaudeDev` (read-only) permanently. `claude`, `claude-personal` and `claude-work` all launch with `AWS_PROFILE=claude-dev`, so a shell signed in with `aws-login` (ReadOnly) or `aws-admin` never hands its role to Claude. Your own sign-in: `aws-login` signs in and sets `readonly` for that terminal; `aws-admin [minutes]` opens a subshell on Admin that exits after the idle time.
- **Anything beyond read** is a time-boxed grant of a purpose-scoped permission set (`ClaudeElevated`, `ClaudeMediaWrite`, ...). Claude runs `aws-grant <set> <minutes> <reason>` (in `~/.local/bin` on macOS, Linux and WSL; on Windows there is no wrapper: `python "$env:LOCALAPPDATA\aws-elevation\elevate.py" request <set> <minutes> <reason>` in PowerShell, or `python "$LOCALAPPDATA/aws-elevation/elevate.py" request ...` in Git Bash). It asks the infra-security elevation service, you approve in Slack, the command reports your answer to Claude, and AWS revokes at the deadline. Asking again while a grant is live extends it. One sign-in lasts the day: a grant that ends needs no logout or new login before the next one. The sets, their limits, the service and the client are defined there, not here; its `docs/elevation-guide.md` covers daily use. No admin sign-in is needed on the laptop.

How it is wired:

- `run_once_after_25-install-awscli.sh` installs the `aws` binary itself on macOS, Linux and WSL (see [What's here](#whats-here)); on Windows it comes from `winget.json` (`Amazon.AWSCLI`). Every platform gets the CLI from `chezmoi apply`.
- `private_dot_aws/create_private_config` seeds `~/.aws/config` with the default region on a new machine and never touches it again (`create_` writes only when the file is missing; `private_` keeps it `0600`). The AWS CLI has no include directive, so this stands in for a `.local` file.
- `run_once_after_26-configure-aws-sso.sh` runs `aws-sso-setup`, which prompts for your organization's account ID, Identity Center instance ARN, identity store ID, portal URL and the two user names. It saves them to `~/.config/aws-sso/env` (never in this repo) and appends the profiles from `init/aws-sso/config.tmpl` to `~/.aws/config`. Re-run `aws-sso-setup` by hand to change an answer.
- `run_after_46-install-aws-elevation-client.sh` (macOS, Linux, WSL) and `run_after_46-install-aws-elevation-client.ps1` (Windows) run on every apply. Each finds `~/development/infra-security` (cloning it when `gh` is signed in, or over SSH on the POSIX side), and runs its `services/elevation/install.py`. That copies the client to `~/.local/share/aws-elevation` (`%LOCALAPPDATA%\aws-elevation` on Windows) and converts the granted profiles in `~/.aws/config` from `sso_role_name` to a `credential_process` line, keeping a backup beside the file. It fast-forwards a clone that is on a clean `main` first. It does nothing when the clone is missing, is not on `main`, or has uncommitted changes to the client, and says so. Profiles added later by `aws-sso-setup` are converted by the next apply. This repo holds only the call: the client is private. `aws-grant` is a thin wrapper over the installed `elevate.py`. WSL has its own home, so the client is installed there separately by WSL's own apply.
- `init/aws-sso/create-permission-sets.sh` is the one-time setup for a new organization: it creates the permission sets and assigns them. Create the two users in the console first. The Claude sets' inline policies are managed as Terraform in a private repo, not here.

**New machine**: after `chezmoi apply` and signing into 1Password, three manual gates the OS/1Password require before `op` can reach the desktop app (needed for `op read` at shell startup) — none are scriptable:

1. **1Password app → Settings (⌘,) → Developer → "Integrate with 1Password CLI"**. Separate toggle from "Use the SSH Agent" (which SSH keys need); `op` needs this one.
2. **System Settings → Privacy & Security → Full Disk Access → add iTerm2** (or whichever terminal you use), then **fully quit** iTerm2 (⌘Q) and reopen. Without this, `op` can't read the desktop app's settings file inside `~/Library/Group Containers/2BUA8C4S2C.com.1password/` and fails with `operation not permitted` (visible via `OP_DEBUG=1 op whoami`) — a plain "close window" isn't enough; the TCC grant only applies to freshly-launched processes.
3. **Run `op signin` once** to trigger the Touch ID unlock and open the session; then `op whoami` should print the account.

`chezmoi apply` then prompts for the organization details (or run `aws-sso-setup` later) and you sign in as above.

**Note**: Claude's deny rules (in the `claude-config` repo) block the admin profile, the SSO token cache and `aws sso login`, but they are guardrails. SSO tokens sit in `~/.aws/sso/cache`, readable by anything running as you. The separate `claude` user means its own token cannot mint admin credentials.

### Claude Code profiles

Claude Code's personal and work **logins** are isolated with `CLAUDE_CONFIG_DIR`, so switching profiles is really switching which Anthropic account — and which plan's quota — a session draws against:

- `claude-personal [args...]` always authenticates as the separate `~/.claude-personal` profile.
- `claude-work [args...]` always authenticates as the separate `~/.claude-work` profile.
- `claude-profile work` makes plain `claude` use the work profile for the rest of the current shell. `claude-profile personal` switches it back, and `claude-profile status` shows the current selection.

Everything except auth is shared between the two: CLAUDE.md, settings, hooks, skills, and full session history live once in `~/.claude-shared` (see the `claude-config` repo's `install.sh`), symlinked into both profile directories. So a thread started under `claude-personal` is just as visible and resumable under `claude-work`, and vice versa — switching profiles only changes which account is paying, not which config or history you see. Only auth credentials and the `akka-mcp-gateway` MCP registration stay genuinely separate per profile, since Claude Code keys both to `$CLAUDE_CONFIG_DIR` itself.

`~/.claude` — the fallback Claude Code uses whenever `$CLAUDE_CONFIG_DIR` isn't set (a bare `claude` in a shell that never ran `claude-profile`, an IDE integration, a background job) — is itself a symlink to `~/.claude-personal`, installed by `claude-config`'s `install.sh`. So any invocation that bypasses the wrapper functions lands on the personal account, never work, by construction rather than convention.

After applying the dotfiles and opening a new shell, run each wrapper once and complete `/login`. Claude creates the profile directories as needed. Project-level `.claude/` files still apply to both.

## iTerm2 profile

Two separate pieces of iTerm state are tracked here:

- **Colors** — `init/Solarized Dark.itermcolors` is a color-preset file, imported by `run_once_after_30-import-app-settings.sh` (opens iTerm which prompts to import). Select it in Settings → Profiles → Colors after import.
- **Everything else** (font, keybindings, cursor, window behavior, session settings) — via iTerm2's **Dynamic Profiles** feature: any JSON file dropped into `~/Library/Application Support/iTerm2/DynamicProfiles/` is auto-loaded at launch. `run_onchange_after_35-install-iterm-profile.sh` installs `init/iterm-profile.json` there when present.

**Populating `init/iterm-profile.json`** (do this once on the machine that has your good profile — the JSON is checked into the public repo, so keep out anything sensitive):

1. iTerm2 → Settings → Profiles → *select your profile* → **Other Actions** ▾ → **Save Profile as JSON**.
2. **Wrap the exported file as `{"Profiles": [ <exported object> ] }`** before saving it as `init/iterm-profile.json`. The export button gives you the bare profile object (the format iTerm uses for copy/paste between installations), but the Dynamic Profiles loader that `run_onchange_after_35` targets only recognizes the array-wrapped form — an unwrapped file is silently ignored, not an error, so it's easy to miss.
3. Save the result to `init/iterm-profile.json` in this repo.
4. Commit + push.
5. On other machines: `chezmoi update`. The `run_onchange` script hashes the JSON and re-runs when it changes, so profile edits propagate on the next apply.

Colors and the Dynamic Profile can coexist: import the color preset once, then in Settings → Profiles select the dynamic profile as default. The dynamic profile picks up whichever color preset is active at export time.

## Thanks to…

This repo started as a fork of [mathiasbynens/dotfiles](https://github.com/mathiasbynens/dotfiles) — see that project for the full list of original credits and inspirations.
