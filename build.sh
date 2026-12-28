#!/bin/sh
set -eu
cargo build --release --locked
app=dist/anywhere-input.app
mkdir -p "$app/Contents/MacOS"
cp macos/Info.plist "$app/Contents/"
swiftc -O -import-objc-header macos/Engine.h macos/*.swift macos/Insertion/*.swift tests/Checks.swift target/release/libanywhere_input.a -lc++ -framework Metal -framework Accelerate -o "$app/Contents/MacOS/anywhere-input"
codesign --force --sign - "$app"
"$app/Contents/MacOS/anywhere-input" --check
