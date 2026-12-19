# Builds the Android app with its core into dist\Arman-VPN-<version>-android\:
# one APK per ABI (arm64-v8a, armeabi-v7a, x86_64). It first binds the Go
# core into app\android\app\libs\core.aar with gomobile, then builds the
# Flutter app. The version is "major.minor.patch" from app\pubspec.yaml, passed
# to the app (APP_VERSION) and to the core (version.Current).
#
# Needs Go, Flutter, the Android SDK with the NDK named in
# app\android\app\build.gradle.kts, a JDK (JAVA_HOME, else Android
# Studio's), and gomobile and gobind at the x/mobile commit given in
# core\doc\DEVELOPMENT.md.
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$match = Select-String -Path "$root\app\pubspec.yaml" -Pattern '^version:\s*(\d+\.\d+\.\d+)'
if (-not $match) { throw 'No version in app\pubspec.yaml' }
$version = $match.Matches[0].Groups[1].Value
$out = "$root\dist\EvolithVPN-$version-android"

if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk" }
$ndk = (Select-String -Path "$root\app\android\app\build.gradle.kts" -Pattern 'ndkVersion\s*=\s*"([^"]+)"').Matches[0].Groups[1].Value
if (-not $env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME = "$env:ANDROID_HOME\ndk\$ndk" }
# gomobile passes the NDK clang path to cgo without quoting spaces.
if ($env:ANDROID_NDK_HOME -match '\s' -and (Test-Path $env:ANDROID_NDK_HOME)) {
    $fso = New-Object -ComObject Scripting.FileSystemObject
    $env:ANDROID_HOME = $fso.GetFolder($env:ANDROID_HOME).ShortPath
    $env:ANDROID_NDK_HOME = $fso.GetFolder($env:ANDROID_NDK_HOME).ShortPath
}
if (-not $env:JAVA_HOME) {
    $env:JAVA_HOME = @("$env:ProgramFiles\Android\Android Studio\jbr", "$env:ProgramFiles\Java\jdk-17") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}
$env:PATH = "$(go env GOPATH)\bin;$env:JAVA_HOME\bin;$env:PATH"
# gomobile tidies a module of its own, where a Go older than go.mod's would
# switch to the newest patch release and download it (proxy.golang.org
# refuses some countries): the installed Go when it is new enough, else
# go.mod's version.
if (-not $env:GOTOOLCHAIN) {
    $need = (Select-String -Path "$root\core\go.mod" -Pattern '^go\s+(\S+)').Matches[0].Groups[1].Value
    $env:GOTOOLCHAIN = 'local'
    $have = (go env GOVERSION) -replace '^go', ''
    if ([version]$have -lt [version]$need) { $env:GOTOOLCHAIN = "go$need+auto" }
}

$ldflags = "-s -w -X github.com/armanlife/arman-vpn-client/core/internal/version.Current=$version"

$workRoot = $root
$substDrive = $null
if ($root -match '\s') {
    foreach ($letter in @('Z','Y','X','W','V','U','T','S','R','Q','P')) {
        if (-not (Test-Path "${letter}:")) {
            & subst "${letter}:" $root
            if ($LASTEXITCODE -eq 0) {
                $substDrive = "${letter}:"
                $workRoot = "${letter}:\"
                break
            }
        }
    }
}

try {
Push-Location (Join-Path $workRoot 'core')
try {
    gomobile bind -target=android -androidapi 24 -trimpath `
        -ldflags $ldflags `
        -o ..\app\android\app\libs\core.aar ./mobile
    if ($LASTEXITCODE -ne 0) { throw 'gomobile bind failed' }
} finally { Pop-Location }

Push-Location (Join-Path $workRoot 'app')
try {
    # The packages from the local cache when it has them; from pub.dev
    # otherwise (a new machine). pub.dev refuses some requests from some
    # countries (its security advisories), which an offline get avoids.
    flutter pub get --offline
    if ($LASTEXITCODE -ne 0) { flutter pub get }
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }
    flutter build apk --release --no-pub --split-per-abi --obfuscate --split-debug-info=build/debug-info --dart-define=APP_VERSION=$version --dart-define=GITHUB_REPO=ppj30088-hash/firefox-spider-vpn
    if ($LASTEXITCODE -ne 0) { throw 'flutter build failed' }
    flutter build apk --release --no-pub --obfuscate --split-debug-info=build/debug-info --dart-define=APP_VERSION=$version --dart-define=GITHUB_REPO=ppj30088-hash/firefox-spider-vpn
    if ($LASTEXITCODE -ne 0) { throw 'flutter universal apk build failed' }
} finally { Pop-Location }
} finally {
    if ($substDrive) { & subst $substDrive /d | Out-Null }
}

New-Item -ItemType Directory -Force $out | Out-Null
foreach ($apk in Get-ChildItem "$root\app\build\app\outputs\flutter-apk\app-*-release.apk") {
    $name = $apk.Name -replace '^app-', "EvolithVPN-$version-Android-" -replace '-release', ''
    Copy-Item $apk.FullName (Join-Path $out $name) -Force
}
if (Test-Path "$root\app\build\app\outputs\flutter-apk\app-release.apk") {
    Copy-Item "$root\app\build\app\outputs\flutter-apk\app-release.apk" (Join-Path $out "EvolithVPN-$version-Android-universal.apk") -Force
}
Get-ChildItem $out | ForEach-Object { Write-Host ("Built {0} ({1:N1} MB)" -f $_.FullName, ($_.Length / 1MB)) }
