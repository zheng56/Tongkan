#!/bin/zsh
set -eu
cd "${0:A:h}/.."
home="$HOME/Library/Application Support"
host="$home/Tongkan/playback_host"
manifest="$home/Google/Chrome/NativeMessagingHosts/org.noca.tongkan.json"
umask 077
mkdir -p "$host:h" "$manifest:h"
swiftc -parse-as-library -swift-version 5 Source.swift native_bridge/Bridge.swift -o "$host"
codesign --force --sign - "$host"
cat > "$manifest" <<JSON
{
  "name": "org.noca.tongkan",
  "description": "Tongkan video time",
  "path": "$host",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://dgdllhecbfaohhficbkmpehnfjlmkjcp/"]
}
JSON
