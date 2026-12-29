"""Paired offline comparison of frozen ModelBench measurements, with no model calls."""
import json

if __package__:
    from . import bench
else:
    import bench


def outcomes(labels, records, field):
    return {row["id"] for label, row in zip(labels, records) if row[field] == label["action"]}


def summarize(cases, labels, records, field):
    correct = outcomes(labels, records, field)
    decisions = sum(row[field] != "abstain" for row in records)
    flags = {row["id"] for row in records if row[field] == "alert"}
    positives = {label["id"] for label in labels if label["action"] == "alert"}
    with_context = {case["id"] for case in cases if case["received"]}
    matches = len(flags & positives)
    return {
        "correct": len(correct),
        "decisions": decisions,
        "abstentions": len(labels) - decisions,
        "errors_among_decisions": decisions - len(correct),
        "selective_risk": (decisions - len(correct)) / decisions if decisions else None,
        "hits": matches,
        "alerts": len(flags),
        "precision": matches / len(flags) if flags else None,
        "recall": matches / len(positives),
        "missed_including_abstentions": sorted(positives - flags),
        "context_correct": len(correct & with_context),
        "draft_only_correct": len(correct - with_context),
        "pairs": bench.score(cases, labels, records, field)["pairs"],
    }


def compare(apple, remote):
    cases, _, labels = bench.protocol()
    for records in (apple, remote):
        if [r["id"] for r in records] != [c["id"] for c in cases]:
            raise ValueError("Archives décalées.")
        if not all(r["status"] == "ok" and r["raw"] in bench.ACTIONS and
                   r["hybrid"] in (*bench.ACTIONS, "abstain") for r in records):
            raise ValueError("Série incomplète. Examiner le rapport individuel.")
    for first, second in zip(apple, remote):
        if any(first[k] != second[k] for k in ("local", "consult", "automatic", "localRewrite")):
            raise ValueError("Références locales différentes.")
    result = {"rules": summarize(cases, labels, apple, "local")}
    for field in ("raw", "hybrid"):
        initial = outcomes(labels, apple, field)
        new = outcomes(labels, remote, field)
        result[field] = {
            "apple": summarize(cases, labels, apple, field),
            "openai": summarize(cases, labels, remote, field),
            "gains": sorted(new - initial),
            "losses": sorted(initial - new),
            "both_correct": len(initial & new),
            "neither_correct": len(labels) - len(initial | new),
        }
    return result


if __name__ == "__main__":
    measurements = [json.loads((bench.HERE / (mode + ".json")).read_bytes()) for mode in ("apple", "openai")]
    print(json.dumps(compare(*measurements), indent=2, ensure_ascii=False))
