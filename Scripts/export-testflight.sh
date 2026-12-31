#!/bin/bash
set -euo pipefail
umask 077
[[ $# == 1 && ( $1 == true || $1 == false ) ]] || exit 2
trial=$1
: "${APPLE_P12:?}" "${P12_PASSWORD:?}" "${APP_PROFILE:?}" "${KEYBOARD_PROFILE:?}" "${QWERTY_PROFILE:?}"
dir="$(mktemp -d "$RUNNER_TEMP/nuance.XXXXXX")"
chain="$dir/nuance.keychain-db"
password="$(openssl rand -hex 32)"
old="$(security default-keychain -d user | tr -d '"')"
old="${old#"${old%%[![:space:]]*}"}"
cleanup() {
  security list-keychains -d user -s "$old" || true
  security delete-keychain "$chain" || true
  rm -f "$dir/dist.p12" "$dir/profile.plist" "$dir/temp.mobileprovision" "$dir/ExportOptions.plist" "$dir/key.p8"
}
trap cleanup EXIT
security create-keychain -p "$password" "$chain"
security unlock-keychain -p "$password" "$chain"
security list-keychains -d user -s "$chain" "$old"
printf %s "$APPLE_P12" | base64 -D > "$dir/dist.p12"
security import "$dir/dist.p12" -f pkcs12 -k "$chain" -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$chain" > /dev/null
unset APPLE_P12 P12_PASSWORD
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
opts="$dir/ExportOptions.plist"
plutil -create xml1 "$opts"
plutil -insert method -string app-store-connect "$opts"
plutil -insert destination -string upload "$opts"
plutil -insert signingStyle -string manual "$opts"
plutil -insert manageAppVersionAndBuildNumber -bool NO "$opts"
plutil -insert teamID -string "$TEAM_ID" "$opts"
plutil -insert testFlightInternalTestingOnly -bool YES "$opts"
/usr/libexec/PlistBuddy -c 'Add :provisioningProfiles dict' "$opts"
install_profile() {
  printf %s "$2" | base64 -D > "$dir/temp.mobileprovision"
  security cms -D -i "$dir/temp.mobileprovision" -o "$dir/profile.plist"
  local uuid
  uuid="$(plutil -extract UUID raw "$dir/profile.plist")"
  test "$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$dir/profile.plist")" = "$TEAM_ID.$1"
  cp "$dir/temp.mobileprovision" "$profiles/$uuid.mobileprovision"
  /usr/libexec/PlistBuddy -c "Add :provisioningProfiles:$1 string $uuid" "$opts"
  rm -f "$dir/profile.plist"
}
install_profile fr.jeannesauron.nuance "$APP_PROFILE"
install_profile fr.jeannesauron.nuance.keyboard "$KEYBOARD_PROFILE"
install_profile fr.jeannesauron.nuance.qwerty "$QWERTY_PROFILE"
unset APP_PROFILE KEYBOARD_PROFILE QWERTY_PROFILE
if [[ "$trial" == true ]]; then
  # Entitlements must be present in the signed archive that Xcode exports.
  # Keep App Store Connect credentials out of the build environment.
  profile_uuid() {
    /usr/libexec/PlistBuddy -c "Print :provisioningProfiles:$1" "$opts"
  }
  env -u ASC_KEY -u ASC_KEY_ID -u ASC_ISSUER_ID bash Scripts/archive-ios.sh true \
    "$(profile_uuid fr.jeannesauron.nuance)" "$(profile_uuid fr.jeannesauron.nuance.keyboard)" \
    "$(profile_uuid fr.jeannesauron.nuance.qwerty)"
fi
printf '%s\n' "$ASC_KEY" > "$dir/key.p8"
unset ASC_KEY
xcodebuild -exportArchive -archivePath "$RUNNER_TEMP/Nuance.xcarchive" \
  -exportPath "$RUNNER_TEMP/export" -exportOptionsPlist "$opts" \
  -authenticationKeyPath "$dir/key.p8" -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID"
