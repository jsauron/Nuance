#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcodebuild -project Nuance.xcodeproj -scheme Nuance -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
if [[ -n "${SIMULATOR_ID:-}" ]]; then
    xcodebuild -project Nuance.xcodeproj -scheme Nuance -destination "platform=iOS Simulator,id=$SIMULATOR_ID" test
fi
