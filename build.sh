#!/bin/sh
set -eu
cargo build --release --locked
app=dist/anywhere-input.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp macos/Info.plist "$app/Contents/"
plutil -replace CFBundleVersion -string "$(date +%s)" "$app/Contents/Info.plist"
cp macos/AppIcon.icns "$app/Contents/Resources/"
swiftc -O -import-objc-header macos/Engine.h macos/*.swift macos/Insertion/*.swift tests/Checks.swift target/release/libanywhere_input.a -lc++ -framework Metal -framework Accelerate -o "$app/Contents/MacOS/anywhere-input"
codesign --force --sign - "$app"
"$app/Contents/MacOS/anywhere-input" --check

if [ "${1:-}" = --install ]; then
  destination="$HOME/Applications/anywhere-input.app"
  mkdir -p "$HOME/Applications"
  if [ -e "$destination" ] || [ -L "$destination" ]; then
    echo "Quit anywhere-input and move $destination aside before reinstalling." >&2
    exit 1
  fi
  ditto "$app" "$destination"
  codesign --verify "$destination"
  echo "Installed $destination"
fi

if [ "${1:-}" = --dmg ]; then
  stage=$(mktemp -d)
  trap 'rm -rf "$stage"' EXIT
  ditto "$app" "$stage/anywhere-input.app"
  ln -s /Applications "$stage/Applications"
  hdiutil create -ov -volname anywhere-input -srcfolder "$stage" -format UDZO dist/anywhere-input.dmg
  hdiutil verify dist/anywhere-input.dmg
fi

if [ "${1:-}" = --zip ]; then
  ditto -c -k --keepParent "$app" dist/anywhere-input.zip
fi
