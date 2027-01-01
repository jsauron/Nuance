"""Publish only the named, fictional screenshots from the two simulator galleries."""
import json
from pathlib import Path
import re
import shutil
import sys

GALLERIES = {
    "RemotePreviewTests": ("remote", "remote-share", "remote-blocked"),
    "HomeGallery": ("key", "home", "amitie", "crush", "guide", "trial", "trial-applied",
                    "trial-preview", "trial-confirmed", "trial-masked"),
    "KeyboardGallery": ("auto-on", "auto-preview", "auto-selected", "auto-long",
                        "mac-result", "mac-question", "typing", "suggestion", "review", "pause", "card", "context", "compact",
                        "unselected", "ambiguous", "undo", "import", "relations", "intentions",
                        "keep", "smallcard", "longcard", "axcard", "why", "partial", "invitation", "confidence",
                        "pausecard", "modified", "unconfirmed", "observation", "limit",
                        "exchange", "masked", "mixed", "verified", "overflow", "correction", "smallcontext"),
}
EXPECTED = {f"NuanceUX-{screen}-{theme}": suite for suite, screens in GALLERIES.items()
            for screen in screens for theme in ("light", "dark")}
SIGNATURES = {".png": b"\x89PNG\r\n\x1a\n", ".jpg": b"\xff\xd8\xff", ".jpeg": b"\xff\xd8\xff"}


def export(source, destination):
    selected = {}
    for test in json.loads((source / "manifest.json").read_text()):
        suite = re.fullmatch(r"(?:Nuance(?:UI)?Tests[./])?(\w+)/testScreens(?:\(\))?", test.get("testIdentifier", ""))
        if not suite or suite[1] not in GALLERIES:
            continue
        for attachment in test.get("attachments", []):
            # Xcode can append an index and timestamp to the readable name.
            label = attachment.get("suggestedHumanReadableName", "")
            name = re.fullmatch(r"(NuanceUX-[a-z-]+)(?:_[\w.-]+)?(?:\.(?:png|jpe?g))?", label)
            if not name or EXPECTED.get(name[1]) != suite[1] or attachment.get("isAssociatedWithFailure"):
                continue
            file = source / attachment["exportedFileName"]
            signature = SIGNATURES.get(file.suffix.lower())
            if not signature or file.parent != source or file.is_symlink() or not file.is_file():
                raise SystemExit("Invalid gallery image path or type")
            with file.open("rb") as image:
                if image.read(len(signature)) != signature:
                    raise SystemExit("Invalid gallery image signature")
            if name[1] in selected:
                raise SystemExit("Duplicate gallery screenshot")
            selected[name[1]] = file
    missing = EXPECTED.keys() - selected.keys()
    if missing:
        raise SystemExit("Missing gallery screenshots: " + ", ".join(sorted(missing)))
    destination.mkdir()
    for name, file in selected.items():
        shutil.copyfile(file, destination / (name + file.suffix.lower()))


if __name__ == "__main__":
    export(Path(sys.argv[1]), Path(sys.argv[2]))
