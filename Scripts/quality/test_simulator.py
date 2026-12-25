"""Exercise the two CI routes without booting or touching a real simulator."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "simulator.sh"
FIXTURE = "NuanceUITests/KeyboardLaunch/testEnableAndTypeOnFreshSimulator"


class SimulatorTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.trace = root / "calls"
        for name in ("defaults", "xcodebuild", "xcrun"):
            tool = root / name
            tool.write_text("""#!/bin/bash
printf '%s %s\\n' "${0##*/}" "$*" >> "$RUNNER_TEMP/calls"
if [[ "$*" == "simctl list devices available -j" ]]; then echo "$DEVICES"; fi
if [[ "$*" == *"$FAIL_AT"* ]]; then exit 9; fi
if [[ "$*" == "simctl bootstatus "* && "$FAIL_AT" == "second-boot" ]]; then
    if grep -q 'simctl shutdown' "$RUNNER_TEMP/calls"; then exit 9; fi
fi
if [[ "$*" == "simctl list devicetypes -j" ]]; then echo "$TYPES"; fi
if [[ "$*" == "simctl create "* ]]; then echo "created"; fi
""")
            tool.chmod(0o700)
        phone = dict(state="Shutdown", name="iPhone 17 Pro", udid="wanted")
        self.env = dict(PATH=f"{root}:{os.environ['PATH']}", GITHUB_ACTIONS="true",
                        RUNNER_ENVIRONMENT="github-hosted", RUNNER_TEMP=str(root),
                        FAIL_AT="never", TYPES='{"devicetypes":[]}', DEVICES=json.dumps({"devices": {
                            "runtime.iOS-26-4-1": [dict(phone, udid="older")],
                            "runtime.iOS-26-5": [dict(phone, state="Booted", udid="active"), phone],
                            "runtime.iOS-27-0": [dict(phone, udid="newer")],
                        }}))

    def launch(self, suite, expected=0, **overrides):
        self.trace.write_text("")
        result = subprocess.run(["bash", str(SCRIPT), suite], env={**self.env, **overrides},
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, expected, result.stderr)
        return self.trace.read_text().splitlines()

    def test_single_cold_launch_per_suite(self):
        for suite, selector in (("host", "skip"), ("keyboard", "only")):
            calls = self.launch(suite)
            self.assertEqual(sum(line.startswith("defaults ") for line in calls), int(suite == "keyboard"))
            start = next(i for i, line in enumerate(calls) if line.startswith("xcodebuild "))
            build, *prepare, test = calls[start:]
            self.assertTrue(build.startswith("xcodebuild build-for-testing "))
            boot = "xcrun simctl bootstatus wanted -b"
            expected = [boot, "xcrun simctl shutdown wanted", boot] if suite == "keyboard" else [boot]
            self.assertEqual(prepare, expected)
            self.assertTrue(test.startswith("xcodebuild test-without-building "))
            for invocation in (build, test):
                self.assertIn("id=wanted ", invocation)
                self.assertIn("NUANCE_EPHEMERAL_SIM=1", invocation)
                self.assertIn("-parallel-testing-enabled NO", invocation)
                self.assertEqual("-DNUANCE_SWITCH_TRACE" in invocation, suite == "keyboard")
            self.assertIn(f"-{selector}-testing:{FIXTURE} ", test)
            self.assertEqual(sum(line.startswith("xcodebuild ") for line in calls), 2)

    def test_keyboard_profile_stays_on_latest_runtime(self):
        types = json.dumps({"devicetypes": [dict(name="iPhone 11", identifier="compact")]})
        calls = self.launch("keyboard", TYPES=types)
        self.assertIn("xcrun simctl create iPhone 11 compact runtime.iOS-26-5", calls)
        self.assertEqual(calls[-3:-1], ["xcrun simctl shutdown created", "xcrun simctl bootstatus created -b"])
        self.assertIn("id=created ", calls[-1])
        self.assertIn("id=wanted ", self.launch("host", TYPES=types)[-1])
        devices = json.loads(self.env["DEVICES"])
        devices["devices"]["runtime.iOS-26-5"].append(dict(state="Shutdown", name="iPhone 11", udid="existing"))
        calls = self.launch("keyboard", DEVICES=json.dumps(devices))
        self.assertIn("id=existing ", calls[-1])
        self.assertFalse(any("simctl create" in line for line in calls))
        failed = self.launch("keyboard", 1, TYPES=types, FAIL_AT="simctl create")
        self.assertFalse(any("xcodebuild" in line for line in failed))

    def test_fail_closed(self):
        self.assertFalse(self.launch("host", 2, RUNNER_ENVIRONMENT="self-hosted"))
        self.assertFalse(self.launch("other", 2))
        self.assertEqual(len(self.launch("keyboard", 1, DEVICES='{"devices":{}}')), 1)
        for stage in ("build-for-testing", "bootstatus", "simctl shutdown", "test-without-building"):
            calls = self.launch("keyboard", 9, FAIL_AT=stage)
            self.assertIn(stage, calls[-1])
            self.assertEqual(sum(stage in line for line in calls), 1)
        calls = self.launch("keyboard", 9, FAIL_AT="second-boot")
        self.assertEqual(calls[-1], "xcrun simctl bootstatus wanted -b")
        self.assertEqual(calls.count(calls[-1]), 2)
        self.assertFalse(any("test-without-building" in line for line in calls))
