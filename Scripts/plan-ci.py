"""Select iOS suites for the complete merge diff. Unknown paths fail closed."""
import argparse
import subprocess
import unittest


def suites(paths):
    result = set()
    for path in paths:
        if path.startswith(("Docs/", "Evaluation/")) or path in (
            "README.md", "AGENTS.md", ".gitignore"
        ):
            continue
        if path.startswith("Tests/"):
            result.add("host")
        elif path.startswith("App/") and path not in ("App/NuanceApp.swift", "App/Info.plist"):
            result.update(("host", "build"))
        else:
            # The trial editor, project, shared code and CI can affect both processes.
            return {"build", "host", "keyboard"}
    return result


def measure_core(paths):
    return any(path.startswith("Core/") or path in (
        "Scripts/quality/Performance.swift", "Scripts/quality/performance.sh"
    ) for path in paths)


class RoutingTests(unittest.TestCase):
    def test_performance(self):
        self.assertFalse(measure_core(["Docs/PROJECT_STATE.md", "Evaluation/Benchmark.swift"]))
        self.assertTrue(measure_core(["Core/Review.swift"]))
        self.assertTrue(measure_core(["Scripts/quality/Performance.swift"]))
        self.assertTrue(measure_core(["Scripts/quality/performance.sh"]))

    def test_docs(self):
        self.assertFalse(suites(["README.md", "Docs/Product/VISION.md"]))

    def test_host(self):
        self.assertEqual(suites(["App/NuanceHome.swift"]), {"host", "build"})
        self.assertEqual(suites(["Tests/InteractionTests.swift"]), {"host"})

    def test_shared(self):
        for path in ("App/NuanceApp.swift", "App/Info.plist", "Keyboard/New.swift",
                     "Qwerty/Info.plist", "Core/Typing.swift", "project.yml", "UITests/K.swift",
                     ".github/workflows/host.yml", "Future/Library.swift"):
            self.assertEqual(suites(["README.md", path]), {"build", "host", "keyboard"})

    def test_mixed(self):
        self.assertEqual(suites(["Keyboard/Old.swift", "Docs/Old.md"]), {"build", "host", "keyboard"})


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--base")
    parser.add_argument("--test", action="store_true")
    args = parser.parse_args()
    if args.test:
        unittest.main(argv=["plan-ci"])
    else:
        chosen = {"host", "keyboard", "build"}
        performance = True
        if args.base:
            files = subprocess.check_output(
                ["git", "diff", "--name-only", "--no-renames", "-z", args.base, "HEAD", "--"]
            ).decode().split(chr(0))
            chosen = suites(filter(None, files))
            performance = measure_core(files)
        print(f"performance={str(performance).lower()}")
        for suite in ("host", "keyboard", "build"):
            print(f"{suite}={str(suite in chosen).lower()}")
