# Packs the exported builds for itch.io into build\itch:
#   paddle-polygon-web-<version>.zip      (upload, tick "played in the browser")
#   paddle-polygon-windows-<version>.zip  (upload, tick Windows)
#   paddle-polygon-android-<version>.apk  (upload, tick Android)
# Export first: Web to build\web\index.html, Windows Desktop to
# build\windows\paddle-polygon.exe and Android to build\android.
#
# With -Push it also uploads them with itch.io's butler tool (install it from
# https://itch.io/docs/butler/ and run `butler login` once), for example:
#   .\tools\itch\package.ps1 -Push -Target yourname/paddle-polygon
param(
    [switch]$Push,
    [string]$Target = ""
)
$ErrorActionPreference = "Stop"
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$build = Join-Path $root "build"
$out = Join-Path $build "itch"

$versionLine = Select-String -Path (Join-Path $root "project.godot") -Pattern '^config/version="(.+)"' | Select-Object -First 1
if (-not $versionLine) { throw "No config/version in project.godot." }
$version = $versionLine.Matches[0].Groups[1].Value

$web = Join-Path $build "web"
$exe = Join-Path $build "windows\paddle-polygon.exe"
$apk = Join-Path $build "android\paddle-polygon-release.apk"
if (-not (Test-Path $apk)) { $apk = Join-Path $build "android\paddle-polygon.apk" }
foreach ($need in @((Join-Path $web "index.html"), $exe, $apk)) {
    if (-not (Test-Path $need)) { throw "Missing $need. Export the builds first." }
}

New-Item -ItemType Directory -Force $out | Out-Null
$webZip = Join-Path $out "paddle-polygon-web-$version.zip"
$winZip = Join-Path $out "paddle-polygon-windows-$version.zip"
$apkOut = Join-Path $out "paddle-polygon-android-$version.apk"
foreach ($old in @($webZip, $winZip, $apkOut)) { if (Test-Path $old) { Remove-Item $old } }

# index.html must sit at the top of the web zip, not inside a folder.
Compress-Archive -Path (Join-Path $web "*") -DestinationPath $webZip
Compress-Archive -Path $exe -DestinationPath $winZip
Copy-Item $apk $apkOut

Write-Host "Packed version $version into $out"
Get-ChildItem $out | Format-Table Name, @{ Name = "MB"; Expression = { [math]::Round($_.Length / 1MB, 1) } }

if ($Push) {
    if (-not $Target) { throw "Give -Target yourname/game-page-name." }
    butler push $webZip "${Target}:web" --userversion $version
    butler push $winZip "${Target}:windows" --userversion $version
    butler push $apkOut "${Target}:android" --userversion $version
}
