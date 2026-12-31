"""Inclure les tests hors ligne du laboratoire dans la suite ModelBench existante."""
from pathlib import Path
import sys
import unittest

LAB = Path(__file__).resolve().parents[1] / "Reformulation"
sys.path.insert(0, str(LAB))
import test_candidate
import test_trial


def load_tests(loader, tests, pattern):
    return unittest.TestSuite(loader.loadTestsFromModule(module)
                              for module in (test_candidate, test_trial))
