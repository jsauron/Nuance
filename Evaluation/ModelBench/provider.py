"""Comparaison hors app, uniquement sur les 48 couples fictifs figés."""

from contextlib import closing
import hashlib
import http.client
import json
import os
from pathlib import Path
import socket
import ssl
import subprocess
import sys
import time


MODEL = "gpt-5.4-mini-2026-03-17"
_INPUTS = "ef733bc6e51bf78c95f17f100ba05e3b9521f0972cfe4507eab2f7a78517605f"
_INSTRUCTION = "68e0ca4aa6517834518b5675a7070d1d02f49720074e53e28eaa38679e8ccff2"
_LIMIT_USD = 0.20
_MAX_OUTPUT = 240
_FIELDS = ("action", "evidence", "advice", "rewrite")
_ACTIONS = ("alert", "keep", "clarify")


def cost_usd(input_tokens: int, output_tokens: int) -> float:
    """Tarif standard sans remise de cache. Voir developers.openai.com/api/docs/models/gpt-5.4-mini."""
    return (0.75 * input_tokens + 4.50 * output_tokens) / 1_000_000


def _authorize():
    if sys.argv[1:] != ["--openai"] or os.getenv("CI") or os.getenv("GITHUB_ACTIONS"):
        raise ValueError("Option --openai seule en exécution locale obligatoire.")


def _read(name, digest):
    raw = Path(__file__).with_name(name).read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("Empreinte du protocole incorrecte.")
    return raw.decode("utf-8")


def _compact(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def _prepare(prompt, items):
    instruction = _read("instruction.txt", _INSTRUCTION).strip()
    cases = json.loads(_read("inputs.json", _INPUTS))
    if (prompt != instruction or not isinstance(items, list) or _compact(items) != _compact(cases)
            or len(cases) != 48
            or len({item["id"] for item in cases}) != 48):
        raise ValueError("Le lot doit correspondre au protocole figé.")

    properties = {field: {"type": "string"} for field in _FIELDS}
    properties["action"]["enum"] = _ACTIONS
    schema = {"type": "object", "properties": properties,
              "required": _FIELDS, "additionalProperties": False}
    requests = []
    # Utiliser la copie vérifiée. Une modification ultérieure des arguments ne change rien.
    for item in cases:
        payload = {
            "model": MODEL, "service_tier": "default", "store": False,
            "reasoning": {"effort": "none"}, "max_output_tokens": _MAX_OUTPUT,
            "instructions": instruction,
            "input": _compact({"draft": item["draft"], "received": item["received"]}),
            "text": {"format": {"type": "json_schema", "name": "review",
                                "strict": True, "schema": schema}},
        }
        # Garder l’ordre de génération guidée utilisé aussi dans AppleTrial.
        raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
        requests.append((item["id"], raw.encode("utf-8")))
    return requests


def _key():
    value = os.getenv("OPENAI_API_KEY", "")
    if not value:
        try:
            result = subprocess.run(
                ["/usr/bin/security", "find-generic-password", "-s", "NuanceLab-OpenAI", "-w"],
                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                check=True, timeout=90,
            )
            value = result.stdout.decode("ascii").rstrip("\r\n")
        except (OSError, subprocess.SubprocessError, UnicodeError):
            return ""
    return value if value.isascii() and value.isprintable() and " " not in value else ""


def _unique(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("Champ en double.")
    return obj


def _parse(raw, row, key):
    response = json.loads(raw.decode("utf-8"), object_pairs_hook=_unique)
    if response.get("error") or response.get("status") == "failed":
        row["status"] = "error"
    usage = response.get("usage")
    if not isinstance(usage, dict):
        return
    counts = {field: usage.get(field) for field in ("input_tokens", "output_tokens")}
    if not all(type(n) is int and 0 <= n <= 400_000 for n in counts.values()):
        return
    row.update(counts)
    if not row["input_tokens"] or response.get("model") != MODEL or row["output_tokens"] > _MAX_OUTPUT:
        row["status"] = "error"
        return
    if row["status"] == "error" or response.get("status") != "completed":
        return
    message, = [item for item in response["output"] if item["type"] != "reasoning"]
    if (message["type"] != "message" or message["role"] != "assistant"
            or message.get("status", "completed") != "completed"):
        return
    part, = message["content"]
    if part["type"] == "refusal":
        row["status"] = "refusal"
        return
    if part["type"] != "output_text" or not isinstance(part["text"], str):
        return
    result = json.loads(part["text"], object_pairs_hook=_unique)
    if (not isinstance(result, dict) or set(result) != set(_FIELDS)
            or not all(isinstance(v, str) and key not in v for v in result.values())
            or result["action"] not in _ACTIONS):
        return
    # Écarter les substituts Unicode isolés avant toute sérialisation du résultat.
    _compact(result).encode("utf-8")
    row.update(result, status="ok")


def run(prompt: str, items: list) -> list:
    """Un appel au plus par cas. Une panne laisse les cas suivants indisponibles."""
    _authorize()
    requests = _prepare(prompt, items)
    # Estimation prudente, un token par octet de JSON et une marge de formatage.
    # Seul le relevé du fournisseur confirme la consommation de chaque réponse.
    estimates = [cost_usd(len(body) + 256, _MAX_OUTPUT) for _, body in requests]
    remaining = sum(estimates)
    if remaining > _LIMIT_USD:
        raise ValueError("Budget estimé dépassé.")
    rows = [dict(id=number, status="unavailable", ms=0.0, input_tokens=0, output_tokens=0,
                 **dict.fromkeys(_FIELDS, "")) for number, _ in requests]
    key = _key()
    if not key:
        return rows

    # Contexte TLS explicite sans export des secrets de session via SSLKEYLOGFILE.
    try:
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        context.load_default_certs()
    except (OSError, ValueError):
        return rows
    spent = 0.0
    for row, (_, body), estimate in zip(rows, requests, estimates):
        if spent + remaining > _LIMIT_USD:
            break
        _authorize()
        started = time.perf_counter()
        # http.client se connecte directement, sans proxy ni suivi de redirections.
        try:
            conn = http.client.HTTPSConnection("api.openai.com", timeout=15, context=context)
            with closing(conn):
                conn.set_debuglevel(0)
                conn.request("POST", "/v1/responses", body=body, headers={
                    "Authorization": "Bearer " + key, "Content-Type": "application/json",
                })
                with conn.getresponse() as reply:
                    row["http"] = reply.status
                    raw = reply.read(65537) if reply.status == 200 else None
            if raw is None:
                row["status"] = "error"
            else:
                row["status"] = "invalid"
                if len(raw) <= 65536:
                    _parse(raw, row, key)
        except (TimeoutError, socket.timeout):
            row["status"] = "timeout"
        except (OSError, http.client.HTTPException):
            row["status"] = "error"
        except (ValueError, TypeError, KeyError, AttributeError, RecursionError):
            row["status"] = "invalid"
        finally:
            row["ms"] = (time.perf_counter() - started) * 1000
        if row["status"] in ("error", "timeout") or not row["input_tokens"]:
            break
        remaining -= estimate
        spent += cost_usd(row["input_tokens"], row["output_tokens"])
    return rows
