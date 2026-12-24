"""Check the PR record without logging user-authored prose or executing it."""
import json
import os
import re
from pathlib import Path

FIELDS = ("Objectif", "Choix", "Critère", "Technique", "Produit", "IA", "Performance",
          "Confidentialité", "Révision", "Revue indépendante", "Dette et suivi")
CHECK = "Diff relu et blocages traités"


def missing(body, head):
    text = re.sub(r"<!--.*?-->", "", body or "", flags=re.S)
    errors = []
    for field in FIELDS:
        lines = re.findall(r"(?m)^- \*\*" + re.escape(field) + r"\*\*[ \t]*([^\r\n]*)", text)
        value = lines[0].strip().strip("`").strip() if len(lines) == 1 else ""
        if field == "Révision":
            ok = bool(re.fullmatch("[a-f0-9]{40}", head)) and value == head
        else:
            ok = len(value) >= 10 and value.casefold() not in ("à compléter", "sans objet", "non applicable")
            if field in ("Objectif", "Critère", "Technique", "Revue indépendante"):
                ok = ok and not value.casefold().startswith(("sans objet", "non applicable"))
        if not ok:
            errors.append(field)
    if not re.search(r"(?m)^- \[[xX]\] " + CHECK + r"[ \t\r]*$", text):
        errors.append(CHECK)
    return errors


if __name__ == "__main__":
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
    pr = event["pull_request"]
    if not pr["draft"]:
        errors = missing(pr["body"], pr["head"]["sha"])
        if errors:
            raise SystemExit("Compléter la PR et la soumettre à nouveau en revue · " + ", ".join(errors))
        print("Dossier de revue présent pour cette révision. Contrôle de forme uniquement.")
