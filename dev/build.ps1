[CmdletBinding()]
param(
    [string]$Godot = 'godot',
    [switch]$RunTests,
    [switch]$TestSigning
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
Push-Location -LiteralPath $project
$keys = @(
    'GODOT_ANDROID_KEYSTORE_RELEASE_PATH',
    'GODOT_ANDROID_KEYSTORE_RELEASE_USER',
    'GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD'
)
$prior = @{}
foreach ($key in $keys) { $prior[$key] = [Environment]::GetEnvironmentVariable($key,'Process') }

function Invoke-CoastGodot {
    param([string[]]$Arguments)
    & $Godot --headless --path $project @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Godot failed with exit code $LASTEXITCODE." }
}

try {
    $localGodot = Join-Path $project '.tools/Godot_v4.8-stable_win64_console.exe'
    if ($Godot -eq 'godot' -and (Test-Path -LiteralPath $localGodot)) { $Godot = $localGodot }
    $null = New-Item -ItemType Directory -Path 'build' -Force
    if (-not (Test-Path -LiteralPath 'build/.gdignore')) {
        $null = New-Item -ItemType File -Path 'build/.gdignore'
    }
    Invoke-CoastGodot -Arguments @('--editor','--import')
    if ($RunTests) {
        foreach ($name in @('network','roads','gameplay','art','touch')) {
            Invoke-CoastGodot -Arguments @('--script',"tests/$name.gd")
        }
    }
    if ($TestSigning) {
        $candidates = @(
            (Join-Path $project '.tools/editor_data/keystores/debug.keystore'),
            (Join-Path $env:APPDATA 'Godot/keystores/debug.keystore'),
            (Join-Path $HOME '.android/debug.keystore')
        )
        $testKey = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if (-not $testKey) { throw 'No Android debug keystore was found. Configure the signing environment first.' }
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $testKey
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'androiddebugkey'
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = 'android'
    }
    Invoke-CoastGodot -Arguments @('--export-release','Android','build/CoastRush.apk')
    Get-FileHash -Algorithm SHA256 -LiteralPath 'build/CoastRush.apk'
}
finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key,$prior[$key],'Process') }
    Pop-Location
}
