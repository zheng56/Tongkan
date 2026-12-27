#!/bin/zsh
set -eu
cd "${0:A:h}"
bundle="$HOME/Applications/同看.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
swiftc -swift-version 5 -target arm64-apple-macos15.2 -parse-as-library ./*.swift -o "$bundle/MacOS/Tongkan"
cp comfly_pricing.json "$bundle/Resources/"
cp Info.plist "$bundle/"
plutil -lint "$bundle/Info.plist"
codesign --force --sign - "$bundle:h"
codesign --verify --strict "$bundle:h"
