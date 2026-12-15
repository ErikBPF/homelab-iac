"""Exercise the optional offline reporter with synthetic issuer observations."""
import json
import runpy
import subprocess
import sys
import time
from pathlib import Path

script = Path(__file__).resolve().parents[1] / "scripts/credential-expiry.py"


def run(payload):
    return subprocess.run([sys.executable, "-B", script], input=payload, check=False,
                          capture_output=True, text=True)


now = int(time.time())
day = 86400
data = {
    "approle": [
        {"collected_at": now, "expires_at": now + 30 * day, "renewal_failed": False},
        {"lifetime_seconds": 30 * day, "renewal_failed": True},
    ],
    "harbor": [
        {"collected_at": now - 2 * day, "expires_at": now - day},
        {"collected_at": now, "expires_at": now + day},
    ],
}
result = run(json.dumps(data))
assert result.returncode == 0, result.stderr
assert json.loads(result.stdout) == {
    "approle": [
        {"collection": "fresh", "expiry": "later", "renewal": "ok"},
        {"collection": "missing", "expiry": "unknown", "renewal": "failed"},
    ],
    "harbor": [
        {"collection": "stale", "expiry": "expired", "renewal": "unknown"},
        {"collection": "fresh", "expiry": "due", "renewal": "unknown"},
    ],
}
for sparse in ({}, {"approle": [{}], "harbor": []}):
    result = run(json.dumps(sparse))
    assert result.returncode == 0
    for kind in ("approle", "harbor"):
        assert json.loads(result.stdout)[kind] == [
            {"collection": "missing", "expiry": "unknown", "renewal": "unknown"}
        ]
assert json.loads(run('{"harbor":[{"never_expires":true}]}').stdout)["harbor"][0]["expiry"] == "never"
for bad in ('{"harbor":[{"never_expires":true,"expires_at":1}]}',
            '{"harbor":[{"never_expires":1}]}', '{"approle":[{"never_expires":true}]}',
            'raw-untrusted', '{"approle":[{"accessor":"untrusted"}]}',
            '{"harbor":[{"expires_at":"untrusted"}]}', '{"harbor":[{"expires_at":false}]}',
            '{"approle":[{"renewal_failed":1}]}', '{"harbor":[{"expires_at":-1}]}',
            '{"harbor":[{"expires_at":1735776000000}]}',
            json.dumps({"approle": [{"collected_at": now + day}]})):
    result = run(bad)
    assert result.returncode == 2 and not result.stdout
    assert result.stderr == "Invalid credential metadata\n"

# Exact cutoffs should be independent of test execution speed.
observe = runpy.run_path(str(script))["observe"]
assert observe({"expires_at": now, "renewal_failed": False}, now) == {
    "collection": "missing", "expiry": "expired", "renewal": "ok"
}
assert observe({"expires_at": now + 7 * day, "collected_at": now - day}, now) == {
    "collection": "stale", "expiry": "due", "renewal": "unknown"
}
