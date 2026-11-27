# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the project-local Flutter SDK with every cache kept inside .tooling\.
$Root = Split-Path -Parent $PSScriptRoot
$env:FLUTTER_ROOT = Join-Path $Root '.tooling\flutter'
$env:PUB_CACHE = Join-Path $Root '.tooling\pub-cache'
$env:GRADLE_USER_HOME = Join-Path $Root '.tooling\gradle'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:DART_SUPPRESS_ANALYTICS = 'true'
if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$env:PATH = "$env:FLUTTER_ROOT\bin;$env:PUB_CACHE\bin;$env:PATH"
& "$env:FLUTTER_ROOT\bin\flutter.bat" @args
exit $LASTEXITCODE
