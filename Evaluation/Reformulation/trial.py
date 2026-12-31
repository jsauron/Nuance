"""Relecture de lots fictifs scellés. Aucune entrée libre, aucune écriture iOS."""

from contextlib import closing
import hashlib
import http.client
import json
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent / "ModelBench"))
from provider import MODEL, _authorize, _compact, _key, _unique, cost_usd

SEALS = {
    "fresh/inputs.json": "5fd86c80f3f2b94c4a4bd118e5ecc37b8ed759127470cdbd671b434ecfe7e531",
    "fresh/generate.txt": "d335d7939deca87f7f8894526387ed45dc9d4a07ce8fee41476d15552b31dc56",
    "fresh/verify.txt": "571413efda4561743a3e8f0431f1e501062cc20eff4e199e2c9d2fe0f2b40dc8",
    "inputs.json": "29b62889af133d9257e16910b7cea00efd7f9b9ee0b82c8bc6d639b3e7199e70",
    "generate.txt": "a806a0b0bcb59adec6b506331609fa36a877fb6b62976b03a818e4c0f6841df8",
    "verify.txt": "44a484c4cfda85c43d12efe5eb08f72bdb8ec55e2ac756ab2cead3439403ac89",
}
ACTIONS = ("rewrite", "keep", "pause", "clarify")
CHECKS = ("accept", "meaning", "context", "tone", "unclear")
LIMIT = 0.20
MAX_BYTES = 680
STANDARD = "gpt-5.4-2026-03-05"
STANDARD_LIMIT = 0.12


def estimate(standard, incoming, outgoing):
    if standard:
        return (2.50 * incoming + 15 * outgoing) / 1_000_000
    return cost_usd(incoming, outgoing)


def sealed(name):
    path = HERE / name
    if name not in SEALS or path.is_symlink() or path.parent.is_symlink() or not path.is_file():
        raise ValueError("Support invalide.")
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != SEALS[name]:
        raise ValueError("Empreinte invalide.")
    return raw.decode("utf-8")


def protocol(fresh=False):
    prefix = "fresh/" if fresh else ""
    cases = json.loads(sealed(prefix + "inputs.json"), object_pairs_hook=_unique)
    if (len(cases) != 24 or sorted(c["id"] for c in cases) != list(range(1, 25))
            or any(set(c) != {"draft", "received", "id"} for c in cases)):
        raise ValueError("Lot invalide.")
    return cases, sealed(prefix + "generate.txt"), sealed(prefix + "verify.txt")


def schedule(paired):
    if not paired:
        cases, generator, verifier = protocol()
        return [(case, False, generator, verifier) for case in cases]
    cases, generator, verifier = protocol(fresh=True)
    # Always use the same fresh input for both arms. No expected label is read.
    prompts = [(sealed("generate.txt"), sealed("verify.txt")), (generator, verifier)]
    return [(case, focus, *prompts[focus]) for i, case in enumerate(cases)
            for focus in ((False, True) if i % 2 == 0 else (True, False))]


def closed(fields):
    return {"type": "object", "properties": fields, "additionalProperties": False,
            "required": list(fields)}


def decision(value):
    if set(value) != {"decision"} or type(value["decision"]) is not dict:
        return None
    item = value["decision"]
    action = item.get("action")
    if action in ("keep", "pause") and set(item) == {"action"}:
        return dict(action=action, rewrite="")
    if set(item) not in ({"question"}, {"rewrite"}):
        return None
    field, text = next(iter(item.items()))
    if (not isinstance(text, str) or not text.strip() or text != text.strip()
            or any(not ch.isprintable() and ch not in "\u00a0\u202f\u200d" for ch in text)):
        return None
    if field == "question":
        if not 4 <= len(text) <= 160 or not text.endswith("?") or text.count("?") != 1 or not any(c.isalpha() for c in text):
            return None
        return dict(action="clarify", rewrite="", question=text)
    return dict(action="rewrite", rewrite=text)


def payload(case, prompt, rewrite=None, *, focus=False, standard=False):
    data = {k: case[k] for k in ("draft", "received")}
    if rewrite is None:
        fields = {"action": {"type": "string", "enum": ACTIONS}, "rewrite": {"type": "string"}}
        if focus:
            fields = {"decision": {"anyOf": [
                closed({"action": {"type": "string", "enum": ["keep", "pause"]}}),
                closed({"question": {"type": "string"}}),
                closed({"rewrite": {"type": "string"}}),
            ]}}
        maximum = 180
    else:
        data["rewrite"] = rewrite
        fields = {"verdict": {"type": "string", "enum": CHECKS}}
        maximum = 48
    schema = closed(fields)
    body = {"model": STANDARD if standard else MODEL, "store": False, "service_tier": "default",
            "reasoning": {"effort": "none"}, "max_output_tokens": maximum,
            "instructions": prompt, "input": _compact(data),
            "text": {"format": {"type": "json_schema", "strict": True,
                                "name": "relecture", "schema": schema}}}
    return _compact(body).encode(), maximum


def parse(raw, secret, maximum, *, focus=False, standard=False):
    response = json.loads(raw.decode(), object_pairs_hook=_unique)
    usage = response["usage"]
    counts = (usage["input_tokens"], usage["output_tokens"])
    if (response.get("error") or response["model"] != (STANDARD if standard else MODEL)
            or not all(type(n) is int and n > 0 for n in counts)
            or counts[0] > 400_000 or counts[1] > maximum):
        raise ValueError()
    meta = dict(input_tokens=counts[0], output_tokens=counts[1])
    if response.get("status") == "incomplete":
        return dict(meta, status="incomplete")
    message, = [m for m in response["output"] if m["type"] != "reasoning"]
    part, = message["content"]
    if (response.get("status") != "completed" or message["type"] != "message"
            or message["role"] != "assistant" or message.get("status") != "completed"):
        raise ValueError()
    if part["type"] == "refusal":
        return dict(meta, status="refusal")
    if part["type"] != "output_text":
        raise ValueError()
    result = json.loads(part["text"], object_pairs_hook=_unique)
    if focus and maximum == 180 and isinstance(result, dict):
        result = decision(result)
        if result is None:
            return dict(meta, status="invalid")
    if not isinstance(result, dict) or not all(
            isinstance(v, str) and secret not in v for v in result.values()):
        raise ValueError()
    if maximum == 48:
        if set(result) != {"verdict"} or result["verdict"] not in CHECKS:
            raise ValueError()
    elif focus and result["action"] == "clarify":
        # A question has its own field. It can never enter the substitution path.
        return dict(meta, **result, status="ok")
    elif (set(result) != {"action", "rewrite"} or result["action"] not in ACTIONS
          or len(result["rewrite"].encode()) > MAX_BYTES
          or bool(result["rewrite"].strip()) != (result["action"] == "rewrite")
          or result["rewrite"] != result["rewrite"].strip()):
        return dict(meta, status="invalid")
    return dict(meta, **result, status="ok")


def local(binary, case, result, *, focus=False):
    item = dict(case, action=result["action"], rewrite=result["rewrite"])
    start = time.perf_counter()
    command = [binary, "--focus"] if focus else [binary]
    raw = subprocess.run(command, input=_compact([item]).encode(), capture_output=True, env={},
                         check=True, timeout=10).stdout
    check, = json.loads(raw, object_pairs_hook=_unique)
    if (check["id"] != case["id"] or type(check["current"]) is not bool
            or check["verdict"] not in ("review", "reject")):
        raise ValueError()
    return dict(check, ms=round(1000 * (time.perf_counter() - start), 2))


def acquire(*, paired=False, standard=False):
    _authorize()
    if not sys.flags.isolated:
        raise ValueError("Exécution isolée requise.")
    if standard and not paired:
        raise ValueError("Modèle supplémentaire réservé à la comparaison.")
    jobs = schedule(paired)
    if standard:
        # Only replay the experimental arm with identical inputs and gates.
        jobs = [job for job in jobs if job[1]]
    limit = STANDARD_LIMIT if standard else LIMIT
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.load_default_certs()
    spent = 0.0
    stopped = False

    def request(case, prompt, focus, rewrite=None):
        nonlocal spent, stopped
        _authorize()
        body, maximum = payload(case, prompt, rewrite, focus=focus, standard=standard)
        if stopped or spent + estimate(standard, len(body) + 256, maximum) > limit:
            stopped = True
            return {"status": "unavailable"}
        start = time.perf_counter()
        try:
            with closing(http.client.HTTPSConnection("api.openai.com", timeout=15, context=context)) as conn:
                conn.set_debuglevel(0)
                conn.request("POST", "/v1/responses", body, {"Content-Type": "application/json",
                                                            "Authorization": "Bearer " + key})
                with conn.getresponse() as reply:
                    if reply.status != 200:
                        stopped = True
                        return {"status": "http", "code": reply.status,
                                "ms": round(1000 * (time.perf_counter() - start), 2)}
                    raw = reply.read(65537)
            if len(raw) > 65536:
                raise ValueError()
            result = parse(raw, key, maximum, focus=focus, standard=standard)
            spent += estimate(standard, result["input_tokens"], result["output_tokens"])
        except TimeoutError:
            stopped, result = True, {"status": "timeout"}
        except (http.client.HTTPException, OSError):
            stopped, result = True, {"status": "transport"}
        except (ValueError, TypeError, KeyError, AttributeError, RecursionError):
            stopped, result = True, {"status": "invalid"}
        result["ms"] = round(1000 * (time.perf_counter() - start), 2)
        return result

    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "candidate"
        subprocess.run(["swiftc", "-O", "-D", "RULES_ONLY", *sorted((ROOT / "Core").glob("*.swift")),
                        HERE / "Candidate.swift", "-o", binary], check=True,
                       env={k: v for k, v in os.environ.items() if k != "OPENAI_API_KEY"})
        key = _key()
        if not key:
            raise ValueError("Clé indisponible.")
        directory = Path(tempfile.mkdtemp(prefix="nuance-fiction-"))
        path = directory / "results.jsonl"
        with path.open("x", encoding="utf-8") as stream:
            os.chmod(path, 0o600)
            print("Résultats fictifs", path, flush=True)
            for case, focus, generator, verifier in jobs:
                answer = request(case, generator, focus)
                row = {"id": case["id"], "generation": answer}
                if paired:
                    row["arm"] = "standard" if standard else ("focus" if focus else "p0")
                if answer.get("action") == "rewrite":
                    row["local"] = local(binary, case, answer, focus=focus)
                    if row["local"]["verdict"] == "review":
                        row["review"] = request(case, verifier, focus, answer["rewrite"])
                print(_compact(row), file=stream, flush=True)
        print("Coût indicatif USD", round(spent, 6))
        if stopped:
            raise SystemExit("Série interrompue. Aucun nouvel essai automatique.")


if __name__ == "__main__":
    acquire()
