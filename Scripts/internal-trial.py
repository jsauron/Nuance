"""Opt-in beta metadata only in an isolated CI checkout. Default sources stay offline."""
from pathlib import Path
import os
import plistlib
import sys
import tempfile

SOURCES = ("App", "Keyboard", "Qwerty")
PRODUCTS = (".", "PlugIns/NuanceKeyboard.appex", "PlugIns/NuanceQwerty.appex")
FLAG = "NuanceRemoteTrial"
NOTICE = "Relier Nuance à ton Mac en Wi-Fi pour la relecture OpenAI que tu confirmes."
SERVICE = ["_nuance._tcp"]


def manifest(root):
    return root / "Core" / "PrivacyInfo.xcprivacy"


def disclose(root):
    # Unlike the standard local V1, approved text passes through the
    # single-user Mac and may be retained by the provider for abuse monitoring.
    file = manifest(root)
    info = plistlib.loads(file.read_bytes())
    if info["NSPrivacyCollectedDataTypes"] or info["NSPrivacyTracking"]:
        raise SystemExit("Reconcile the standard privacy manifest first")
    for kind in ["EmailsOrTextMessages", "OtherUserContent"]:
        info["NSPrivacyCollectedDataTypes"].append({
            "NSPrivacyCollectedDataType": "NSPrivacyCollectedDataType" + kind,
            "NSPrivacyCollectedDataTypeLinked": True,
            "NSPrivacyCollectedDataTypeTracking": False,
            "NSPrivacyCollectedDataTypePurposes": ["NSPrivacyCollectedDataTypePurposeAppFunctionality"],
        })
    file.write_bytes(plistlib.dumps(info))


def check(root, names, enabled):
    for index, name in enumerate(names):
        info = plistlib.loads((root / name / "Info.plist").read_bytes())
        if names == PRODUCTS:
            expected = plistlib.loads(manifest(Path(".")).read_bytes())
            actual = plistlib.loads((root / name / "PrivacyInfo.xcprivacy").read_bytes())
            if actual != expected or bool(actual["NSPrivacyCollectedDataTypes"]) != enabled:
                raise SystemExit("Unexpected privacy manifest in " + name)
        if info.get(FLAG, False) is not enabled:
            raise SystemExit("Unexpected trial mode")
        if index:
            attrs = info["NSExtension"]["NSExtensionAttributes"]
            if attrs["RequestsOpenAccess"] is not enabled:
                raise SystemExit("Unexpected keyboard permission")
        elif enabled and (info.get("NSLocalNetworkUsageDescription") != NOTICE
                          or info.get("NSBonjourServices") != SERVICE):
            raise SystemExit("Missing local network disclosure")


def prepare(root):
    check(root, SOURCES, False)
    for index, name in enumerate(SOURCES):
        path = root / name / "Info.plist"
        info = plistlib.loads(path.read_bytes())
        info[FLAG] = True
        if index:
            info["NSExtension"]["NSExtensionAttributes"]["RequestsOpenAccess"] = True
        else:
            info.update(NSLocalNetworkUsageDescription=NOTICE, NSBonjourServices=SERVICE)
        path.write_bytes(plistlib.dumps(info))
    disclose(root)
    check(root, SOURCES, True)


if sys.argv[1:] == ["test"]:
    with tempfile.TemporaryDirectory() as temp:
        for source in SOURCES:
            file = Path(source) / "Info.plist"
            (Path(temp) / source).mkdir()
            (Path(temp) / file).write_bytes(file.read_bytes())
        target = manifest(Path(temp))
        target.parent.mkdir()
        target.write_bytes(manifest(Path(".")).read_bytes())
        prepare(Path(temp))
        if len(plistlib.loads(target.read_bytes())["NSPrivacyCollectedDataTypes"]) != 2:
            raise SystemExit("Missing data use in trial")
elif sys.argv[1:] == ["prepare"] and os.getenv("RUNNER_ENVIRONMENT") == "github-hosted" and os.getenv("GITHUB_ACTIONS") == "true":
    prepare(Path("."))
elif len(sys.argv) == 4 and sys.argv[1] == "verify" and sys.argv[3] in ("true", "false"):
    check(Path(sys.argv[2]), PRODUCTS, sys.argv[3] == "true")
else:
    raise SystemExit("Use test locally. Preparation is restricted to ephemeral hosted runners.")
