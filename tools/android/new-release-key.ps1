# Creates the Android release (upload) key for Paddle Polygon, once.
#
#   .\tools\android\new-release-key.ps1
#
# keytool asks you for a password; type it here, it is not stored anywhere.
# The key is saved OUTSIDE the project (it must never be committed), by
# default in your user folder:  %USERPROFILE%\.android\paddle-polygon-release.keystore
#
# Keep a backup of that file and remember the password: every update you
# upload to the Play Store has to be signed with this same key. (With Play App
# Signing, which Google turns on for new apps, this is the "upload key", and
# Google can reset it for you if it is ever lost.)

param(
	[string]$Keystore = (Join-Path $env:USERPROFILE ".android\paddle-polygon-release.keystore"),
	[string]$Alias = "paddlepolygon"
)

$ErrorActionPreference = "Stop"

function Find-Keytool {
	if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\keytool.exe"))) {
		return (Join-Path $env:JAVA_HOME "bin\keytool.exe")
	}
	$onPath = Get-Command keytool -ErrorAction SilentlyContinue
	if ($onPath) { return $onPath.Source }
	$adoptium = Get-ChildItem "C:\Program Files\Eclipse Adoptium" -Filter keytool.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($adoptium) { return $adoptium.FullName }
	throw "keytool not found. Install Java 17 (JDK) or set JAVA_HOME."
}

if (Test-Path $Keystore) {
	Write-Host "A release key already exists at $Keystore - keeping it." -ForegroundColor Yellow
	Write-Host "(Replacing it would stop you updating an app already signed with it.)"
	exit 1
}

$keytool = Find-Keytool
New-Item -ItemType Directory -Force -Path (Split-Path $Keystore) | Out-Null

Write-Host "Creating the release key. Choose a strong password (at least 6 characters)."
Write-Host "keytool asks for it twice."
& $keytool -genkeypair -v -storetype PKCS12 -keystore $Keystore -alias $Alias `
	-keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Paddle Polygon, O=Gr33nOps"
if ($LASTEXITCODE -ne 0) { throw "keytool failed." }

Write-Host ""
Write-Host "Release key saved to $Keystore (alias: $Alias)." -ForegroundColor Green
Write-Host "Back up this file somewhere safe, and keep the password in your password manager."
Write-Host "Next: .\tools\android\build-release.ps1"
