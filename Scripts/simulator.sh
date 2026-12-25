#!/bin/bash
# CI only. Never enable a keyboard on a developer's simulator.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]] || exit 2
case "${1:-}" in
  host) filter=-skip-testing:NuanceUITests/KeyboardLaunch/testEnableAndTypeOnFreshSimulator ;;
  keyboard) filter=-only-testing:NuanceUITests/KeyboardLaunch/testEnableAndTypeOnFreshSimulator ;;
  *) exit 2 ;;
esac

device=$(xcrun simctl list devices available -j | python3 -c '
import json, re, subprocess, sys
keyboard = sys.argv[1] == "keyboard"
phones = []
for key, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"\.iOS-(26(?:-\d+)*)$", key)
    if match:
        version = tuple(map(int, match[1].split("-")))
        for device in devices:
            if device["name"].startswith("iPhone") and device["state"] == "Shutdown":
                name = device["name"]
                phones.append((version, keyboard and name == "iPhone 11", name == "iPhone 17 Pro",
                               name, device["udid"], key))
if not phones:
    sys.exit("No unused iOS 26 iPhone simulator")
version, compact, _, name, udid, runtime = max(phones)
# Same runtime, full-screen globe, fewer pixels for the virtual display.
if keyboard and not compact:
    types = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devicetypes", "-j"]))
    target = next((d for d in types["devicetypes"] if d["name"] == "iPhone 11"), None)
    if target:
        name = target["name"]
        udid = subprocess.check_output(["xcrun", "simctl", "create", name, target["identifier"], runtime],
                                       text=True).strip()
        if not udid:
            sys.exit("Missing simulator identifier")
    else:
        print("SIM_PROFILE_UNAVAILABLE iPhone 11", file=sys.stderr)
print("SIMULATOR", name, ".".join(map(str, version)), file=sys.stderr)
print(udid)
' "$1")
if [[ "$1" == keyboard ]]; then
    defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
fi
options=(-scheme KeyboardSimulator -project Nuance.xcodeproj
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO COMPILER_INDEX_STORE_ENABLE=NO
    -derivedDataPath "$RUNNER_TEMP/NuanceDerivedData" NUANCE_EPHEMERAL_SIM=1)

if [[ "$1" == keyboard ]]; then
    options+=('OTHER_SWIFT_FLAGS=$(inherited) -DNUANCE_SWITCH_TRACE')
elif [[ "${NATIVE_UX:-}" == true ]]; then
    options+=('OTHER_SWIFT_FLAGS=$(inherited) -DNUANCE_GALLERY')
fi

# Compile before boot so the simulator's first start doesn't compete with the compiler.
echo "SIM_BUILD $1"
xcodebuild build-for-testing "${options[@]}"
echo "SIM_BOOT $1"
xcrun simctl bootstatus "$device" -b
if [[ "$1" == keyboard ]]; then
    # Complete first-boot migrations independently of the first keyboard activation.
    # At this point Xcode has only built the products, nothing has been installed.
    echo "SIM_REBOOT $1"
    xcrun simctl shutdown "$device"
    xcrun simctl bootstatus "$device" -b
fi
echo "SIM_TEST $1"
xcodebuild test-without-building "${options[@]}" "$filter" -resultBundlePath Sim.xcresult \
    | tee "$RUNNER_TEMP/$1.log"
