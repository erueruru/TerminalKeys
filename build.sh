#!/bin/sh
set -eu
cd "$(dirname "$0")"
output_dir="$PWD/Output"
app="$output_dir/TerminalKeys.app"
build_dir="$(mktemp -d -t terminalkeys)"
trap 'rm -rf "$build_dir"' EXIT
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
# No Swift or Clang module cache is needed.
clang -fobjc-arc -fno-modules -O2 -framework Cocoa -framework QuartzCore MakeIcon.m -o "$build_dir/MakeIcon"
"$build_dir/MakeIcon" "$app/Contents/Resources/AppIcon.icns"
clang -fobjc-arc -fno-modules -fblocks -Wall -Wno-deprecated-declarations -O2 \
  -mmacosx-version-min=13.0 -arch arm64 -arch x86_64 -framework Cocoa -framework CoreGraphics \
  -framework QuartzCore -framework Carbon main.m -o "$app/Contents/MacOS/TerminalKeys"
codesign --force --sign - --timestamp=none --identifier local.eru.terminalkeys "$app"
echo "Built $app"
