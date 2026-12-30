"""Compare tracked Swift sources against the PR base. Never modify sources."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SIZES = {"cyclomatic_complexity", "function_body_length", "type_body_length", "file_length"}


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def snapshot(folder, base=None):
    names = (git("ls-tree", "-r", "--name-only", "-z", base) if base else git("ls-files", "-z"))
    for name in names.decode().split("\0"):
        if not name.endswith(".swift"):
            continue
        target = folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if base:
            target.write_bytes(git("show", f"{base}:{name}"))
        else:
            source = ROOT / name
            if source.is_symlink() or ROOT not in source.resolve().parents:
                raise ValueError("Fichier Swift externe")
            if source.exists():
                shutil.copyfile(source, target)


def diagnostics(folder):
    issues = defaultdict(list)
    commands = {
        "SwiftLint": ["swiftlint", "lint", "--disable-sourcekit", "--no-cache", "--lenient",
                      "--config", str(ROOT / ".swiftlint.yml")],
        # Concurrent runs aborted intermittently on this corpus with SwiftFormat 0.64.8.
        "SwiftFormat": ["swiftformat", "--lint", "--lenient", "--cache", "ignore",
                        "--max-concurrent-files", "1",
                        "--config", str(ROOT / ".swiftformat")],
    }
    for tool, command in commands.items():
        report = subprocess.run(command + ["--quiet", "--reporter", "json", "."],
                                cwd=folder, capture_output=True, check=True)
        entries = json.loads(report.stdout)
        warnings = report.stderr.strip()
        if tool == "SwiftFormat" and entries and warnings == b"Source input did not pass lint check.":
            warnings = b""
        if not isinstance(entries, list) or warnings:
            raise ValueError(f"Sortie inattendue de {tool}")
        for entry in entries:
            name = str(Path(entry["file"]).resolve().relative_to(folder.resolve()))
            rule = entry["rule_id"]
            magnitude = 1
            if rule in SIZES:
                # Compare actual complexity and size, not just warning counts.
                magnitude = int(re.findall(r"\d+", entry["reason"])[-1])
            issues[tool, name, rule].append((magnitude, entry["line"]))
    return issues


def increases(before, after):
    for key, rows in after.items():
        previous = sorted(before.get(key, []), reverse=True)
        for index, (value, line) in enumerate(sorted(rows, reverse=True)):
            if index >= len(previous) or value > previous[index][0]:
                yield key, line


def compare_snapshots(base, current):
    # Both invocations use the same tools and configuration from ROOT.
    # Reuse the first result only for identical paths and bytes, never by mtime.
    before = diagnostics(base)
    def sources(folder):
        return {file.relative_to(folder): file.read_bytes() for file in folder.rglob("*.swift") if file.is_file()}
    return before, before if sources(base) == sources(current) else diagnostics(current)


def inspect(base):
    with tempfile.TemporaryDirectory() as tmp:
        original, current = Path(tmp) / "base", Path(tmp) / "current"
        snapshot(original, base)
        snapshot(current)
        results = compare_snapshots(original, current)
    before, after = results
    regressions = list(increases(before, after))
    report = ["### Dette Swift · fichiers suivis", "", "| Indicateur | Base | Proposition |",
              "|---|---:|---:|"]
    for tool, rule, label in [("SwiftLint", None, "SwiftLint"), ("SwiftFormat", None, "SwiftFormat"),
                              ("SwiftLint", "cyclomatic_complexity", "Dont complexité > 10")]:
        counts = [sum(len(rows) for (t, _, r), rows in data.items()
                      if t == tool and (not rule or r == rule)) for data in results]
        report.append(f"| {label} | {counts[0]} | {counts[1]} |")
    print("\n".join(report))
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as output:
            print("\n".join(report), file=output)
    for (tool, name, rule), line in regressions[:30]:
        print(f"{tool} · {ascii(name)} ligne {line} · {rule}")
    if regressions:
        raise SystemExit(f"{len(regressions)} nouvelle(s) alerte(s) ou aggravation(s).")


if __name__ == "__main__":
    if len(sys.argv) != 2 or not re.fullmatch("[0-9a-f]{40}", sys.argv[1]):
        raise SystemExit("Fournir le SHA complet de la base.")
    inspect(sys.argv[1])
