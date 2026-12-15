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
#
# install.py itself refuses a checkout that is not on main, or has uncommitted
# changes to the client, so work in progress is never installed, and it never
# names a virtualenv's Python in the profiles. When the clone is on a clean
# main this script first fast-forwards it, so a merged fix reaches the machine
# on the next apply.
$ErrorActionPreference = 'Continue'

$repo = if ($env:INFRA_SECURITY_DIR) { $env:INFRA_SECURITY_DIR } else { Join-Path $HOME 'development\infra-security' }
$installer = Join-Path $repo 'services\elevation\install.py'
$slug = 'smittyweygant/infra-security'

function Say($text) { Write-Output "aws elevation client: $text" }

# Never prompt: an apply must not hang on a password or a host-key question.
# gh clones over ssh when its git_protocol says so.
$env:GIT_TERMINAL_PROMPT = '0'
$env:GIT_SSH_COMMAND = 'ssh -o BatchMode=yes -o ConnectTimeout=10'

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
    $why = ''
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        # One host only: `gh auth status` alone fails when any other host or
        # account it knows has a bad token.
        $null = gh auth token --hostname github.com 2>&1
        if ($LASTEXITCODE -eq 0) {
            New-Item -ItemType Directory -Force -Path (Split-Path $repo) | Out-Null
            $why = (gh repo clone $slug $repo -- --quiet 2>&1 | ForEach-Object { "$_" }) -join ' '
        } else {
            $why = 'gh is not signed in to github.com'
        }
    } else {
        $why = 'gh is not installed'
    }
    if (-not (Test-Path (Join-Path $repo '.git'))) {
        Say "$repo is not cloned and could not be (private repo: needs gh signed in)."
        if ($why) { Say "  $($why.Substring(0, [Math]::Min(300, $why.Length)))" }
        Say 'skipped. Clone it, then run chezmoi apply again.'
        exit 0
    }
    Say "cloned $repo"
} else {
    $branch = git -C $repo symbolic-ref --short -q HEAD 2>$null
    $dirty = git -C $repo status --porcelain 2>$null
    if ($branch -eq 'main' -and -not $dirty) {
        # Best effort: offline, or no credentials, leaves the clone where it is.
        $null = git -C $repo pull --ff-only --quiet 2>&1
    }
}

if (-not (Test-Path $installer)) {
    Say "$repo has no services\elevation\install.py (pull main); skipped"
    exit 0
}

$out = @(& $python.Source $installer 2>&1 | ForEach-Object { "$_" })
$code = $LASTEXITCODE
if ($code -ne 0) {
    # 3: the checkout is off main or has uncommitted client changes; the
    # installer's own line says which. Anything else is a failure.
    if ($code -ne 3) { Say "install.py failed (exit $code); the profiles are unchanged or backed up beside ~/.aws/config" }
    $out | ForEach-Object { Say $_ }
    exit 0
}
# Quiet when there was nothing to do.
$news = @($out | Where-Object { $_ -notmatch 'up to date$|nothing to change$' })
if ($news.Count -gt 0) { $out | ForEach-Object { Say $_ } }
exit 0
