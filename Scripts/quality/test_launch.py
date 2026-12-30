import unittest

from launch import direct_launch


class LaunchTests(unittest.TestCase):
    lines = ["KEYBOARD_SETTINGS_CLOSED", "SWITCH_CONFIRMED QWERTY 100",
             "SWITCH_CONFIRMED AZERTY 200",
             "Test Case '-[NuanceUITests.KeyboardLaunch testEnableAndTypeOnFreshSimulator]' passed (245.102 seconds)."]

    def test_complete(self):
        self.assertTrue(direct_launch(["SIM_BOOT", *self.lines, "Test Suite passed"]))

    def test_incomplete_or_repeated(self):
        for i in range(len(self.lines)):
            self.assertFalse(direct_launch(self.lines[:i] + self.lines[i+1:]))
            self.assertFalse(direct_launch(self.lines[:i+1] + self.lines[i:]))
        self.assertFalse(direct_launch([]))

    def test_order(self):
        a, b, c, d = self.lines
        for sequence in ([a, c, b, d], [b, a, c, d], [a, b, d, c],
                         [a, b, c.replace("200", "99"), d], [a, b, c, d.replace("passed", "failed")]):
            self.assertFalse(direct_launch(sequence))

    def test_recovery_even_after_success(self):
        for reason in ("REOPEN", "RETRY", "MENU_MISSING"):
            self.assertFalse(direct_launch([*self.lines, "LAYOUT_" + reason]))
