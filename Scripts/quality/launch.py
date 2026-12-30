"""Check only the synthetic keyboard launch sequence. Never echo the input log."""
from pathlib import Path
import re
import sys


def direct_launch(lines):
    trace = []
    last = -1
    for raw in lines:
        line = raw.strip()
        if re.search(r"LAYOUT_(REOPEN|RETRY|MENU_MISSING)", line):
            return False
        if line == "KEYBOARD_SETTINGS_CLOSED":
            trace.append("settings")
        elif line.startswith("SWITCH_CONFIRMED"):
            switch = re.fullmatch(r"SWITCH_CONFIRMED (QWERTY|AZERTY) ([0-9]+)", line)
            if not switch or int(switch[2]) <= last:
                return False
            last = int(switch[2])
            trace.append(switch[1])
        elif re.fullmatch(r"Test Case '-\[(?:\w+\.)?KeyboardLaunch testEnableAndTypeOnFreshSimulator\]' passed \([0-9.]+ seconds\)\.", line):
            trace.append("passed")
    return trace == ["settings", "QWERTY", "AZERTY", "passed"]


if __name__ == "__main__":
    with Path(sys.argv[1]).open(encoding="utf-8", errors="replace") as stream:
        if not direct_launch(stream):
            sys.exit("Démarrage direct des deux dispositions non confirmé. Envoi bloqué.")
    print("Réglages fermés, QWERTY puis AZERTY confirmés sans reprise.")
