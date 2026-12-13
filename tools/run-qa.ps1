param([string]$Godot = "godot")
$ErrorActionPreference = "Stop"
$prjDir = Split-Path $PSScriptRoot -Parent
$profileDir = Join-Path ([IO.Path]::GetTempPath()) ("meridian-qa-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $profileDir | Out-Null
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$oldCaptures = $env:MOON_QA_CAPTURES
$oldVideo = $env:MERIDIAN_VIDEO
try {
    $env:APPDATA = $profileDir
    $env:LOCALAPPDATA = $profileDir
    $env:MOON_QA_CAPTURES = $profileDir
    $env:MERIDIAN_VIDEO = ""
    & $Godot --headless --path $prjDir --import
    if ($LASTEXITCODE -ne 0) { throw "Godot import failed ($LASTEXITCODE)." }
    & $Godot --headless --path $prjDir --resolution 390x844 --fixed-fps 60 --quit-after 100000 res://tests/ExpeditionQA.tscn
    if ($LASTEXITCODE -ne 0) { throw "Expedition scenario failed ($LASTEXITCODE)." }
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $env:MOON_QA_CAPTURES = $oldCaptures
    $env:MERIDIAN_VIDEO = $oldVideo
}
