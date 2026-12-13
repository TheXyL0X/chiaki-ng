# Signs Windows binaries with the self-signed Replay code-signing certificate
# so that Smart App Control / Device Guard let them run without a prompt.
#
# Required env (set by the workflow from repo secrets):
#   REPLAY_SIGNING_PFX_B64  base64 of the .pfx
#   REPLAY_SIGNING_PWD      password of the .pfx
#
# Usage:
#   pwsh scripts/sign-windows-build.ps1 <file-or-folder> [more paths...]
# Folders are scanned recursively for *.exe and *.dll.

param(
    [Parameter(Mandatory = $true, Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Paths
)

if (-not $env:REPLAY_SIGNING_PFX_B64) {
    Write-Host "No signing certificate secret configured, skipping signing."
    exit 0
}

$pfxPath = Join-Path $env:RUNNER_TEMP "replay-signing.pfx"
[IO.File]::WriteAllBytes($pfxPath, [Convert]::FromBase64String($env:REPLAY_SIGNING_PFX_B64))

# Locate signtool.exe from the Windows SDK, preferring the x64 build.
$signtool = Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin" -Recurse -Filter "signtool.exe" -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\x64\\' } |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $signtool) {
    $signtool = Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin" -Recurse -Filter "signtool.exe" -File -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $signtool) {
    throw "signtool.exe not found - is the Windows SDK installed on the runner?"
}
Write-Host "Using signtool: $signtool"

$count = 0
foreach ($p in $Paths) {
    if (Test-Path $p -PathType Container) {
        $files = @(Get-ChildItem -Recurse -Path $p -Include *.exe,*.dll -File)
    }
    elseif (Test-Path $p) {
        $files = @(Get-Item $p)
    }
    else {
        throw "Path not found: $p"
    }
    foreach ($f in $files) {
        & $signtool sign /fd SHA256 /td SHA256 /tr http://timestamp.digicert.com /f $pfxPath /p $env:REPLAY_SIGNING_PWD "$($f.FullName)" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "signtool failed on $($f.FullName) (exit $LASTEXITCODE)" }
        $count++
    }
}
Write-Host "Signed $count file(s)."
