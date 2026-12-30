"""Read-only preflight for serial reviews. Only a verified head SHA goes to stdout."""
import argparse
import json
import re
import subprocess
import sys
from urllib.parse import urlencode

from pr import missing

REPO = "jsauron/Nuance"
FIELDS = "number,isDraft,baseRefOid,headRefOid,headRefName,mergeStateStatus,mergeable"


class Wait(Exception):
    """The PR needs synchronization or another check must finish."""


def gh(*args):
    # No shell, no PR body or log output. Never expose command stderr on failure.
    return subprocess.run(["gh", *args], check=True, capture_output=True,
                          timeout=45, encoding="utf-8").stdout


def api(path):
    return json.loads(gh("api", f"repos/{REPO}/{path}"))


def latest(pr):
    query = urlencode(dict(event="pull_request", head_sha=pr["headRefOid"],
                           branch=pr["headRefName"], per_page=1))
    runs = api("actions/workflows/atelier06.yml/runs?" + query)["workflow_runs"]
    if not runs:
        return None
    run = runs[0]
    if (run["name"] != "Nuance validation" or run["head_sha"] != pr["headRefOid"]
            or run["event"] != "pull_request"
            or not any(p["number"] == pr["number"] for p in run["pull_requests"])):
        raise Wait(f"Validation non attribuable à la PR #{pr['number']}.")
    return run


def check_validation(run, draft=False):
    jobs = api(f"actions/runs/{run['id']}/jobs?filter=latest&per_page=100")["jobs"]
    checks = [j for j in jobs if j["name"] == "validation"]
    if len(checks) != 1 or checks[0]["conclusion"] != "success":
        raise Wait("Le contrôle validation doit avoir réussi.")
    log = gh("api", "--allow-escape-sequences",
             f"repos/{REPO}/actions/jobs/{checks[0]['id']}/logs")
    if re.findall(r"(?m)\bDRAFT:[ \t]+(true|false)[ \t\r]*$", log) != ["true" if draft else "false"]:
        raise Wait("Le statut de la validation reste à confirmer.")


def preflight(mode, number):
    prs = json.loads(gh("pr", "list", "-R", REPO, "--base", "main", "--state", "open",
                        "--limit", "101", "--json", FIELDS))
    if len(prs) > 100:
        raise Wait("Liste des PR potentiellement incomplète.")
    target = next((p for p in prs if p["number"] == number), None)
    if not target or target["isDraft"] != (mode == "ready"):
        raise Wait("Vérifier le numéro, la base main et le statut brouillon de la PR.")
    main = api("commits/main")["sha"]
    head = target["headRefOid"]
    if (target["baseRefOid"] != main or target["mergeable"] != "MERGEABLE"
            or api(f"compare/{main}...{head}?per_page=1")["status"] != "ahead"):
        raise Wait("Confirmer que la branche contient main et peut être fusionnée.")

    if mode == "ready":
        draft = latest(target)
        if not draft or draft["status"] != "completed" or draft["conclusion"] != "success":
            raise Wait("Attendre le succès de la validation du brouillon courant.")
        check_validation(draft, draft=True)

    candidates = []
    for pr in prs:
        if (pr["isDraft"] or pr["baseRefOid"] != main
                or pr["mergeStateStatus"] in ("BEHIND", "DIRTY")
                or pr["mergeable"] == "CONFLICTING"):
            continue
        try:
            run = latest(pr)
        except Wait:
            if pr["number"] == number:
                raise
            continue
        if not run:
            continue
        if run["status"] != "completed":
            raise Wait(f"Attendre la validation de la PR #{pr['number']}.")
        if run["conclusion"] == "success" and pr["mergeStateStatus"] == "CLEAN":
            # Only a review that can actually proceed reserves the slot.
            if pr["number"] != number:
                if missing(api(f"pulls/{pr['number']}")["body"], pr["headRefOid"]):
                    continue
                try:
                    check_validation(run)
                except Wait:
                    continue
            candidates.append((run["created_at"], pr["number"], run))

    # Concurrent validations must finish first. One deterministic winner
    # avoids a mutual wait when two drafts were made ready simultaneously.
    if candidates:
        _, first, run = min(candidates)
        if first != number:
            raise Wait(f"La PR #{first} est prioritaire pour la fusion.")
        check_validation(run)
    elif mode == "merge":
        raise Wait("La révision doit être verte et fusionnable sur GitHub.")
    errors = missing(api(f"pulls/{number}")["body"], head)
    if errors:
        raise Wait("Compléter la PR · " + ", ".join(errors))
    if not re.fullmatch("[a-f0-9]{40}", head):
        raise ValueError("SHA")
    return head


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("ready", "merge"))
    parser.add_argument("number", type=int)
    args = parser.parse_args()
    try:
        print(preflight(args.mode, args.number))
    except Wait as error:
        print(error, file=sys.stderr)
        return 1
    except (OSError, subprocess.SubprocessError, KeyError, TypeError, ValueError):
        print("Contrôle indisponible. Vérifier gh, les droits et les journaux.", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
