#!/usr/bin/env bash
set -euo pipefail

archive=${1:?Usage: package-ipa.sh ARCHIVE DESTINATION}
destination=${2:?Usage: package-ipa.sh ARCHIVE DESTINATION}
app="$archive/Products/Applications/ShhSchedule.app"
test -f "$app/Info.plist"
test -x "$app/ShhSchedule"

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
mkdir "$staging/Payload"
ditto "$app" "$staging/Payload/ShhSchedule.app"
ditto -c -k --keepParent "$staging/Payload" "$staging/ShhSchedule.ipa"
unzip -tq "$staging/ShhSchedule.ipa"
unzip -p "$staging/ShhSchedule.ipa" Payload/ShhSchedule.app/Info.plist > "$staging/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$staging/Info.plist"
mv "$staging/ShhSchedule.ipa" "$destination"
