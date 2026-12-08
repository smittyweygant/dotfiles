# Windows twin of dot_local/bin/executable_aws-sso-setup. Adds the AWS SSO
# sessions and profiles from config.tmpl to ~/.aws/config. Run it by hand from
# the clone; it is not a chezmoi target:
#
#   pwsh init/aws-sso/aws-sso-setup.ps1
#
# It asks for the account ID, the Identity Center region and the access portal
# URL, and appends the profiles only when [sso-session claude] is missing. It
# does not write ~/.config/aws-sso/env: only aws-elevate and
# create-permission-sets.sh read that file, and both are bash. Run them from
# the Mac or WSL.
$ErrorActionPreference = 'Stop'

$template = Join-Path $PSScriptRoot 'config.tmpl'
$awsDir = Join-Path $HOME '.aws'
$awsConfig = Join-Path $awsDir 'config'

function Ask($prompt, $default) {
    $suffix = if ($default) { " [$default]" } else { '' }
    $reply = Read-Host "$prompt$suffix"
    if ($reply) { $reply } else { $default }
}

New-Item -ItemType Directory -Force -Path $awsDir | Out-Null
if (-not (Test-Path $awsConfig)) { New-Item -ItemType File -Path $awsConfig | Out-Null }

if (Select-String -Path $awsConfig -Pattern '^\[sso-session claude\]' -Quiet) {
    Write-Host "$awsConfig already has the SSO profiles; left unchanged."
    exit 0
}

Write-Host 'Find these in the AWS console under IAM Identity Center. The access portal URL is on the dashboard.'
$account = Ask 'Account ID (12 digits)' ''
$region = Ask 'Identity Center region' 'us-west-2'
$startUrl = Ask 'Access portal URL' ''

if ($account -notmatch '^\d{12}$') { throw 'Account ID must be 12 digits.' }
if ($startUrl -notmatch '^https://') { throw 'Access portal URL must start with https://.' }

$profiles = (Get-Content -Raw $template).
    Replace('@ACCOUNT_ID@', $account).
    Replace('@START_URL@', $startUrl).
    Replace('@REGION@', $region).
    Replace("`r`n", "`n")

# UTF-8 without a BOM; Windows PowerShell 5.1's -Encoding UTF8 adds one.
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::AppendAllText($awsConfig, "`n$profiles", $utf8)
Write-Host "Added the claude-dev, claude-elevated, admin and readonly profiles to $awsConfig"
Write-Host 'Next: aws sso login --sso-session claude, then aws sts get-caller-identity --profile claude-dev.'
