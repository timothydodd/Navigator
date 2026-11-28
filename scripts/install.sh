#!/usr/bin/env bash
# Builds a release Navigator.app and installs it to /Applications (quitting a running copy first).
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/bundle.sh release

if pgrep -f "/Applications/Navigator.app/Contents/MacOS/Navigator" >/dev/null; then
  echo "Quitting running Navigator…"
  osascript -e 'tell application id "dev.tdodd.Navigator" to quit' || true
  sleep 1
fi

rm -rf /Applications/Navigator.app
ditto build/Navigator.app /Applications/Navigator.app
codesign --verify --strict /Applications/Navigator.app
echo "Installed /Applications/Navigator.app"
