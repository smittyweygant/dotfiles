# Dotfiles (chezmoi) — rules for editing

This repo is the chezmoi source directory and it is **public**. Nothing
personal goes in it: not hosts, key file names, IP addresses, account IDs, or
org details.

## Editing managed files
- Edit the source (`chezmoi source-path`), never the live file in `$HOME`.
  A live-only edit shows up later as "has changed since chezmoi last wrote it".
- Run `chezmoi diff` before and after changing a managed file. After, it
  should show only what you meant to change.
- If `chezmoi diff` shows live content the source lacks, ask which side is
  right before choosing overwrite. Do not default to overwrite.
- Don't commit before checking `git status` and naming the files you stage.

## Where personal data lives
Gitignored or untracked files on each machine, recreated by hand:
- `~/.ssh/config.local` — every SSH `Host` entry, including `github.com` and
  `github-akka` and their `IdentityFile` key names.
  `private_dot_ssh/config.tmpl` may hold only `Host *` blocks and must keep
  `Include config.local` as its first directive.
- `~/.gitconfig.local` — this machine's git identity.
- `~/.config/aws-sso/env` — AWS Identity Center details, written by
  `aws-sso-setup`.
- `~/.aws/config` — seeded once by `create_private_config`; chezmoi never
  overwrites it.
- The Windows `~/.ssh/config` — unmanaged on Windows. Windows git runs the
  system `ssh.exe`, which reads it, so the `Host` aliases and `.pub` stubs
  Windows git needs live there. WSL is separate: its own `~/.ssh/config.local`
  and stubs, reaching the Windows 1Password agent through
  `1password-agent.socket`.

When a task needs a new personal value, add or extend a `.local` file and read
it from a script. Do not template it into a tracked file.

## Enforcement
`init/git-hooks/pre-commit` rejects a commit that puts a `Host` entry other
than `Host *` into `private_dot_ssh/config.tmpl`.
`run_once_after_41-enable-git-hooks.sh` turns the hook on for each clone; its
`.ps1` twin does so on Windows.

## AWS access
Claude's AWS permission sets and their policies are not defined here. They
live as Terraform in the private `infra-security` repo
(`services/permission-sets/`); change them there, never in the console. This
repo holds only the CLI profiles in `init/aws-sso/config.tmpl`, one per
permission set, named `claude-<app>-<access>` after `Claude<App><Access>`.
After adding a profile, re-run `aws-sso-setup` (or the `.ps1` on Windows) on
each machine; it appends only the sections `~/.aws/config` lacks. Then run
`chezmoi apply` there, so the installer below converts the new profile.

The grant client (`elevate.py`, `credentials.py`, `install.py`) is in
`infra-security` too. This repo only calls its installer, from
`run_after_46-install-aws-elevation-client.sh` and the `.ps1` twin, and wraps
the installed `elevate.py` as `aws-grant`. Keep `config.tmpl` in the
`sso_role_name` form: the installer converts the granted profiles to
`credential_process` on each machine, and the paths it writes are
per-machine. Do not copy client code or its paths into this repo.
