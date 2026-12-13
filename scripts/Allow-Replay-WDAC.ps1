# Allow-Replay-WDAC.ps1
# ---------------------------------------------------------------------------
# Deploys a WDAC *supplemental* policy that allows every binary signed with
# the Replay Dev Signing certificate (scripts/replay-signing.cer), so that
# Device Guard / Smart App Control let the local Replay builds run.
#
# Run ONCE as Administrator, then REBOOT:
#   powershell -ExecutionPolicy Bypass -File scripts\Allow-Replay-WDAC.ps1
#
# Prerequisite: the certificate must be in the TrustedPublisher store:
#   certutil -addstore -f TrustedPublisher "<repo>\scripts\replay-signing.cer"
# ---------------------------------------------------------------------------
$ErrorActionPreference = "Stop"

$repo    = Split-Path -Parent $PSScriptRoot
$exe     = Join-Path $repo "..\replay\chiaki-ng-Win\chiaki.exe"
$cer     = Join-Path $PSScriptRoot "replay-signing.cer"

if (-not (Test-Path $exe)) { throw "Signed exe not found: $exe (download a build first)" }

# 1. Trust the signing certificate (idempotent).
certutil -addstore -f TrustedPublisher $cer | Out-Null

# 2. Build a publisher rule from the signed exe.
$xml = Join-Path $env:TEMP "replay-allow.xml"
$p7b = Join-Path $env:TEMP "replay-allow.p7b"
New-CIPolicy -FilePath $exe -Level Publisher -UserPEs -FilePath $xml -Force | Out-Null

# 3. Turn it into a supplemental policy (adds allows on top of the base policy).
[xml]$doc = Get-Content $xml
$doc.SiPolicy.PolicyType = "Supplemental"
$doc.SiPolicy.PolicyName = "Replay Dev Signing Allow"
$doc.SiPolicy.PolicyID = (New-Guid).Guid.ToUpper()
$doc.Save($xml)

# 4. Convert to binary and deploy into the active CIPolicies folder.
ConvertFrom-CIPolicy -XmlFilePath $xml -BinaryFilePath $p7b | Out-Null
$dest = "C:\Windows\System32\CodeIntegrity\CIPolicies\Active\{$($doc.SiPolicy.PolicyID)}.p7b"
Copy-Item $p7b $dest -Force
Write-Host "Deployed supplemental policy: $dest"
Write-Host "REBOOT the machine, then run run-replay.cmd — the app should start without any block."
