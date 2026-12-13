# Builds the signed Android release of Paddle Polygon.
#
#   .\tools\android\build-release.ps1            # release APK + Play Store bundle
#   .\tools\android\build-release.ps1 -ApkOnly   # just the release APK
#
# It asks for the release key's password (made by new-release-key.ps1) and
# hands it to Godot only for these builds, through Godot's own environment
# variables; it is never written to a file and is cleared afterwards.
#
# Output, in build\android\:
#   paddle-polygon-release.apk  signed APK, to share or install directly
#   paddle-polygon.aab          signed App Bundle, the file the Play Store wants
#
# The first App Bundle build installs Godot's Android build template into
# android\ (git ignores it) and Gradle downloads its build tools from Google
# and Maven Central, so it needs internet and takes a few minutes.
#
# Before each Play Store upload, raise version/code in BOTH Android presets
# (export_presets.cfg): Google refuses a version code it has already seen.

param(
	[string]$Keystore = (Join-Path $env:USERPROFILE ".android\paddle-polygon-release.keystore"),
	[string]$Alias = "paddlepolygon",
	[string]$Godot = $env:GODOT,
	[switch]$ApkOnly
)

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$out = Join-Path $root "build\android"

if (-not $Godot) {
	$Godot = "F:\Game Dev\Godot Games\Godot_v4.7-stable_win64\Godot_v4.7.1-stable_win64_console.exe"
}
if (-not (Test-Path $Godot)) { throw "Godot not found at $Godot. Pass -Godot <path to the Godot console exe> or set GODOT." }
if (-not (Test-Path $Keystore)) { throw "No release key at $Keystore. Run .\tools\android\new-release-key.ps1 first." }

$secure = Read-Host "Release key password" -AsSecureString
$password = [System.Net.NetworkCredential]::new("", $secure).Password
if (-not $password) { throw "No password given." }

New-Item -ItemType Directory -Force -Path $out | Out-Null
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $Keystore
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $Alias
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $password
try {
	Write-Host "Building the release APK..."
	& $Godot --headless --path $root --export-release "Android" (Join-Path $out "paddle-polygon-release.apk")
	if ($LASTEXITCODE -ne 0) { throw "The APK export failed (see above)." }

	if (-not $ApkOnly) {
		Write-Host "Building the Play Store bundle (the first time downloads Gradle and takes a while)..."
		$template = @()
		if (-not (Test-Path (Join-Path $root "android\build"))) { $template = @("--install-android-build-template") }
		& $Godot --headless --path $root @template --export-release "Android Play Store" (Join-Path $out "paddle-polygon.aab")
		if ($LASTEXITCODE -ne 0) { throw "The App Bundle export failed (see above)." }
	}
}
finally {
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_USER -ErrorAction SilentlyContinue
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -ErrorAction SilentlyContinue
	$password = $null
}

Write-Host ""
Write-Host "Done:" -ForegroundColor Green
Get-ChildItem $out -Include "paddle-polygon-release.apk", "paddle-polygon.aab" -Recurse |
	ForEach-Object { Write-Host ("  {0}  ({1:N1} MB)" -f $_.FullName, ($_.Length / 1MB)) }
