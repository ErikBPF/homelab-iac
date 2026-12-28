"""Synthetic SecretID metadata. Never connect to Discovery."""

import http.client
import json
import runpy
import tempfile
from pathlib import Path
from unittest.mock import patch

script = Path(__file__).resolve().parents[1] / "scripts/approle-expiry.py"
observe = runpy.run_path(str(script))["observe"] if script.exists() else lambda *_: ""


def request(role, accessor):
    if "kepler-erik" in role:
        if accessor is None:
            return {"keys": ["private-a", "private-b"]}
        day = "03" if accessor.endswith("a") else "02"
        return {"expiration_time": f"2027-01-{day}T03:00:00+03:00"}
    if "endeavour-erik" in role:
        return {"keys": []}
    raise OSError("private failure")


out = observe(request, 100)
assert 'homelab_approle_expiry_seconds{reader="kepler-reader"} 1798848000' in out
assert 'homelab_approle_ids{reader="kepler-reader"} 2' in out
assert 'homelab_approle_ids{reader="endeavour-reader"} 0' in out
assert 'homelab_approle_ids{reader="harbor-discovery"} -1' in out
assert 'homelab_approle_expiry_seconds{reader="harbor-discovery"} 0' in out
assert out.count("homelab_approle_expiry_seconds{") == 13
assert "private" not in out and "svc-" not in out
assert "homelab_approle_collection_seconds 100" in out
for bad in ("invalid", "2030-01-01", None, "0001-01-01T00:00:00Z"):

    def invalid(role, accessor, bad=bad):
        return {"keys": ["private"]} if accessor is None else {"expiration_time": bad}

    assert observe(invalid, 200).count("} -1") == 13
print("PASS: Earliest deadline wins / Unavailable evidence cannot pass")


mod = runpy.run_path(str(script))
calls = []


class Local:
    def __init__(self, host, port, timeout):
        assert (host, port) == ("127.0.0.1", 8200)

    def request(self, method, path, body=None, headers=None):
        assert headers["X-Vault-Token"] == "private"
        assert path.startswith("/v1/auth/approle/role/svc-")
        if method == "LIST":
            assert path.endswith("/secret-id") and body is None
            self.row = {"keys": ["private"]}
        else:
            assert method == "POST" and path.endswith("/secret-id-accessor/lookup")
            assert json.loads(body) == {"secret_id_accessor": "private"}
            self.row = {"expiration_time": "2027-01-02T00:00:00Z"}
        calls.append(method)

    def getresponse(self):
        return self

    status = 200

    def read(self, limit):
        return json.dumps({"data": self.row}).encode()

    def close(self):
        pass


with patch.object(http.client, "HTTPConnection", Local):
    output = mod["collect"]("private")
    assert calls == ["LIST", "POST"] * 13 and "private" not in output
    for status in (400, 403, 302, 500):
        Local.status = status
        assert mod["collect"]("private").count("} -1") == 13
    Local.status = 404
    assert mod["collect"]("private").count("} 0") == 26

with tempfile.TemporaryDirectory() as tmp:
    directory = Path(tmp)
    directory.chmod(0o755)
    mod["publish"](directory, output)
    assert (directory / "approle-expiry.prom").read_text() == output
    directory.chmod(0o777)
    try:
        mod["publish"](directory, output)
    except ValueError:
        pass
    else:
        raise AssertionError("unsafe directory accepted")
print("PASS: bounded issuer requests and atomic publication")
