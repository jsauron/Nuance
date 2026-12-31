#!/bin/bash
# Only a personal-key TestFlight upload signs at archive time. The standard
# archive and CI dry runs continue to build without signing credentials.
set -euo pipefail
[[ $# == 1 || ( $# == 4 && $1 == true ) ]] || exit 2
[[ $1 == true || $1 == false ]] || exit 2
archive="$RUNNER_TEMP/Nuance.xcarchive"
signing=(CODE_SIGNING_ALLOWED=NO)
if [[ $# == 4 ]]; then
  signing=(CODE_SIGN_STYLE=Manual 'CODE_SIGN_IDENTITY=Apple Distribution'
    "DEVELOPMENT_TEAM=${TEAM_ID:?}" NUANCE_TRIAL_ENTITLEMENTS=Security/PersonalKey.entitlements
    "NUANCE_APP_PROFILE=${2:?}" "NUANCE_KEYBOARD_PROFILE=${3:?}" "NUANCE_QWERTY_PROFILE=${4:?}")
fi

xcodebuild -quiet -project Nuance.xcodeproj -scheme Nuance -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" "${signing[@]}" archive
app="$archive/Products/Applications/Nuance.app"
keyboard="$app/PlugIns/NuanceKeyboard.appex"
qwerty="$app/PlugIns/NuanceQwerty.appex"
test -x "$keyboard/NuanceKeyboard"
test -x "$qwerty/NuanceQwerty"
test -f "$app/Assets.car"
python3 Scripts/internal-trial.py verify "$app" "$1"
for bundle in "$app" "$keyboard" "$qwerty"; do
  test "$(plutil -extract CFBundleVersion raw "$bundle/Info.plist")" = "$GITHUB_RUN_NUMBER"
  test "$(plutil -extract CFBundleShortVersionString raw "$bundle/Info.plist")" = 1.0
  if [[ $# == 4 ]]; then
    codesign --verify --strict "$bundle"
    # The first group is the default for new items. Check the actual signature,
    # never just the source entitlement or the provisioning profile wildcard.
    codesign -d --xml --entitlements - "$bundle" 2>/dev/null | python3 -c '
import os, plistlib, sys
rights = plistlib.loads(sys.stdin.buffer.read())
group = os.environ["TEAM_ID"] + ".fr.jeannesauron.nuance.personal"
if rights.get("keychain-access-groups") != [group]:
    sys.exit("Missing or unexpected signed keychain access group")
'
  fi
done
if [[ $# == 4 ]]; then echo "Signed shared keychain group verified for the app and both keyboards."; fi
