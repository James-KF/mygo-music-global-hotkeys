#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p bin dist
node tests/plugin.mjs
for cpu in amd64 arm64; do
  arch=$cpu
  if [ "$cpu" = amd64 ]; then arch=x86_64; fi
  swiftc -target "$arch-apple-macos13" native/*.swift -o bin/hotkeys -framework Cocoa -framework Carbon
  codesign --force --sign - --identifier dev.mygo.global-hotkeys bin/hotkeys
  codesign --verify --strict bin/hotkeys
  if [ "$arch" = "$(uname -m)" ]; then bin/hotkeys --self-test; fi
  zip -q -X "dist/plugin-darwin-$cpu.zip" plugin.json index.js bin/hotkeys README.md
done
(cd dist && shasum -a 256 plugin-darwin-*.zip > SHA256SUMS)
