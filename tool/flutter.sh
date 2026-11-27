#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the project-local Flutter SDK with every cache kept inside .tooling/.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export FLUTTER_ROOT="$ROOT/.tooling/flutter"
export PUB_CACHE="$ROOT/.tooling/pub-cache"
export GRADLE_USER_HOME="$ROOT/.tooling/gradle"
export FLUTTER_SUPPRESS_ANALYTICS=true
export DART_SUPPRESS_ANALYTICS=true
: "${ANDROID_HOME:=$HOME/AppData/Local/Android/Sdk}"
export ANDROID_HOME
export PATH="$FLUTTER_ROOT/bin:$PUB_CACHE/bin:$PATH"
exec flutter "$@"
