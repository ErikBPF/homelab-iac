"""Publish bounded SecretID inventory from the local Discovery issuer."""

import datetime as dt
import http.client
import json
import os
import stat
import tempfile
import time
from pathlib import Path

ROLES = {
    **{
        f"{h}-reader": f"svc-desktop-nixos-{h}-erik-reader"
        for h in ("kepler", "endeavour")
    },
    **{
        f"harbor-{h}": f"svc-desktop-nixos-{h}-harbor-reader"
        for h in ("kepler", "endeavour", "discovery", "challenger")
    },
    **{
        name: "svc-homelab-iac-openbao-" + name
        for name in (
            "litellm-provider",
            "authentik-config-manager-reader",
            "harbor-project-iam-reader",
            "harbor-project-iam-publisher",
            "harbor-fleet-readers-publisher",
        )
    },
    "github": "svc-desktop-nixos-endeavour-github-token-reader",
    "wazuh": "svc-desktop-nixos-kepler-wazuh-manager-scale-reader",
}


def inventory(request, role):
    keys = request(role, None)["keys"]
    if not isinstance(keys, list) or len(keys) > 128:
        raise ValueError
    deadlines = []
    for key in keys:
        if not isinstance(key, str) or not key:
            raise ValueError
        expiry = dt.datetime.fromisoformat(request(role, key)["expiration_time"])
        if not expiry.tzinfo or expiry.timestamp() <= 0:
            raise ValueError
        deadlines.append(int(expiry.timestamp()))
    return len(keys), min(deadlines, default=0)


def observe(request, now):
    lines = [f"homelab_approle_collection_seconds {now}"]
    for alias, role in ROLES.items():
        try:
            count, expiry = inventory(request, role)
        except (
            OSError,
            http.client.HTTPException,
            ValueError,
            KeyError,
            TypeError,
            OverflowError,
            RecursionError,
        ):
            count, expiry = -1, 0
        lines.extend(
            [
                f'homelab_approle_ids{{reader="{alias}"}} {count}',
                f'homelab_approle_expiry_seconds{{reader="{alias}"}} {expiry}',
            ]
        )
    return "\n".join(lines) + "\n"


def collect(token):
    def request(role, accessor):
        # Fixed loopback only. No environment proxies, redirects or mutation API.
        connection = http.client.HTTPConnection("127.0.0.1", 8200, timeout=5)
        path = "/v1/auth/approle/role/" + role
        headers = {"X-Vault-Token": token, "Content-Type": "application/json"}
        try:
            if accessor is None:
                connection.request("LIST", path + "/secret-id", headers=headers)
            else:
                connection.request(
                    "POST",
                    path + "/secret-id-accessor/lookup",
                    json.dumps({"secret_id_accessor": accessor}),
                    headers,
                )
            response = connection.getresponse()
            if response.status == 404 and accessor is None:
                return {"keys": []}
            if response.status != 200:
                raise ValueError
            return json.loads(response.read(1048576))["data"]
        finally:
            connection.close()

    return observe(request, int(time.time()))


def publish(directory, text):
    info = directory.lstat()
    if info.st_uid != os.geteuid() or info.st_mode != stat.S_IFDIR | 0o755:
        raise ValueError
    with tempfile.NamedTemporaryFile(
        dir=directory, mode="w", delete_on_close=False
    ) as f:
        f.write(text)
        os.fchmod(f.fileno(), 0o644)
        f.close()
        os.replace(f.name, directory / "approle-expiry.prom")


if __name__ == "__main__":
    try:
        token = (
            (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "observer").read_text().strip()
        )
        if not token or not token.isascii() or not token.isprintable():
            raise ValueError
        publish(Path("/var/lib/node-exporter-textfile"), collect(token))
    except (OSError, KeyError, ValueError):
        raise SystemExit(
            "AppRole observer failed. Check local prerequisites."
        ) from None
