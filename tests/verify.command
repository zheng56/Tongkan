#!/bin/zsh
set -eu
setopt extendedglob
cd "${0:A:h}/.."
work=$(mktemp -d "${TMPDIR%/}/tongkan_check.XXXXXXXX")
node --test tests/player.test.js
swiftc -swift-version 5 -parse-as-library ./*.swift~./Tongkan.swift tests/Check.swift tests/APICheck.swift tests/LiveCheck.swift tests/CatalogCheck.swift tests/RevisionCheck.swift -o "$work/check"
"$work/check" "$work/panel.png"
sips -s format jpeg "$work/panel.png" --out "$work/fixture.jpg" >/dev/null
sed 's/FileManager.default.homeDirectoryForCurrentUser/URL(fileURLWithPath:ProcessInfo.processInfo.environment["TEST_HOME"]!)/' Source.swift > "$work/Source.swift"
swiftc -parse-as-library "$work/Source.swift" native_bridge/Bridge.swift -o "$work/host"
swiftc -parse-as-library "$work/Source.swift" Study.swift NoteHTML.swift StudyArchive.swift tests/Connection.swift -o "$work/connected"
node tests/bridge_test.js "$work"
echo "检查记录存于 $work"
