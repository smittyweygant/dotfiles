# Windows twin of run_after_46-install-aws-elevation-client.sh: installs the
# client for Claude's time-boxed AWS grants. The client lives in the private
# infra-security repo; this repo is public and holds only this call. The
# repo's install.py copies elevate.py and credentials.py to
# %LOCALAPPDATA%\aws-elevation and converts the granted profiles in
# ~/.aws/config to credential_process, so a new grant needs no new login.
#
# Runs on every apply and is idempotent. Every way this can fail to apply is
# a skip with a message, never a failed apply. Written for Windows PowerShell
# 5.1, which is what chezmoi runs (.chezmoi.toml.tmpl).
$ErrorActionPreference = 'Continue'

$repo = if ($env:INFRA_SECURITY_DIR) { $env:INFRA_SECURITY_DIR } else { Join-Path $HOME 'development\infra-security' }
$installer = Join-Path $repo 'services\elevation\install.py'
$slug = 'smittyweygant/infra-security'

function Say($text) { Write-Output "aws elevation client: $text" }

# The Microsoft Store alias named python.exe opens the Store instead of
# running anything, so it does not count.
$python = Get-Command python, python3 -ErrorAction SilentlyContinue |
    Where-Object { $_.Source -notlike '*\WindowsApps\*' } |
    Select-Object -First 1
if (-not $python) {
    Say 'Python not found (winget.json installs Python.Python.3.12; open a new terminal after the first apply); skipped'
    exit 0
}
if (-not (Get-Command aws -ErrorAction SilentlyContinue)) {
    Say 'the AWS CLI is not on PATH yet (winget.json installs Amazon.AWSCLI; open a new terminal). Continuing.'
}

if (-not (Test-Path (Join-Path $repo '.git'))) {
    $cloned = $false
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        $null = gh auth status 2>&1
        if ($LASTEXITCODE -eq 0) {
            # Never prompt: an apply must not hang on a password.
            $env:GIT_TERMINAL_PROMPT = '0'
            New-Item -ItemType Directory -Force -Path (Split-Path $repo) | Out-Null
            $null = gh repo clone $slug $repo -- --quiet 2>&1
            $cloned = ($LASTEXITCODE -eq 0)
        }
    }
    if (-not $cloned) {
        Say "$repo is not cloned and could not be (private repo: needs gh signed in)."
        Say 'skipped. Clone it, then run chezmoi apply again.'
        exit 0
    }
    Say "cloned $repo"
}

if (-not (Test-Path $installer)) {
    Say "$repo has no services\elevation\install.py (pull main); skipped"
    exit 0
}

# The installed copy must be what is on main, not work in progress.
$branch = git -C $repo symbolic-ref --short -q HEAD 2>$null
if ($branch -ne 'main') {
    if (-not $branch) { $branch = 'detached' }
    Say "$repo is on '$branch', not main; left the installed client as it is"
    exit 0
}

$out = & $python.Source $installer 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) {
    Say 'install.py failed; the profiles are unchanged or backed up beside ~/.aws/config'
    $out | ForEach-Object { Write-Output "  $_" }
    exit 0
}
# Quiet when there was nothing to do.
$news = @($out | Where-Object { $_ -notmatch 'up to date$|nothing to change$|^request a grant:' })
if ($news.Count -gt 0) { $out | ForEach-Object { Say $_ } }
exit 0
