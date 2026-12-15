"""Create or verify the backup recovery key. Only the public recipient leaves this process."""

import http.client
import json
import secrets
import subprocess
import sys
import tempfile
from pathlib import Path


def escrow(token, connect=http.client.HTTPSConnection):
    if not token or not token.isascii() or not token.isprintable():
        raise ValueError("operator credential required")

    def request(method, body=None):
        client = connect("openbao.homelab.pastelariadev.com", timeout=15)
        try:
            client.request(
                method,
                "/v1/secret/data/recovery/ha-history",
                body,
                {"X-Vault-Token": token, "Content-Type": "application/json"},
            )
            response = client.getresponse()
            if response.status == 404 and method == "GET":
                return None
            if response.status != 200:
                raise RuntimeError("escrow request failed")
            return json.loads(response.read())["data"]
        finally:
            client.close()

    def gpg(home, *args, data=b""):
        return subprocess.run(
            [
                "gpg",
                "--homedir",
                home,
                "--no-options",
                "--batch",
                "--pinentry-mode",
                "loopback",
                "--passphrase",
                "",
                *args,
            ],
            input=data,
            capture_output=True,
            check=True,
            timeout=60,
        ).stdout

    with tempfile.TemporaryDirectory(dir="/dev/shm") as root:
        original, recovery = (Path(root) / s for s in ("original", "recovery"))
        original.mkdir(mode=0o700)
        recovery.mkdir(mode=0o700)
        try:
            saved = request("GET")
            if saved is None:
                gpg(
                    original,
                    "--quick-gen-key",
                    "HA history backup recovery",
                    "rsa3072",
                    "encr",
                    "0",
                )
                pair = {
                    "private_key": gpg(
                        original, "--armor", "--export-secret-keys"
                    ).decode("ascii"),
                    "public_key": gpg(original, "--armor", "--export").decode("ascii"),
                }
                if not all(pair.values()):
                    raise RuntimeError("empty key")
                request("POST", json.dumps({"options": {"cas": 0}, "data": pair}))
                saved = request("GET")
                if saved["data"] != pair:
                    raise RuntimeError("escrow mismatch")
            pair = saved["data"]
            gpg(recovery, "--import", data=pair["private_key"].encode("ascii"))
            public = pair["public_key"].encode("ascii")
            if gpg(recovery, "--armor", "--export") != public:
                raise RuntimeError("key pair mismatch")
            recipient = Path(root) / "recipient.asc"
            recipient.write_bytes(public)
            challenge = secrets.token_bytes(32)
            cipher = gpg(
                original,
                "--trust-model",
                "always",
                "--recipient-file",
                recipient,
                "--encrypt",
                data=challenge,
            )
            if gpg(recovery, "--decrypt", data=cipher) != challenge:
                raise RuntimeError("decryption failed")
            return public
        finally:
            for home in (original, recovery):
                subprocess.run(
                    ["gpgconf", "--homedir", home, "--kill", "gpg-agent"],
                    check=False,
                    capture_output=True,
                )


if __name__ == "__main__":
    if sys.argv[1:] != ["--apply"] or sys.stdout.isatty():
        sys.exit(
            "Use --apply with token on stdin and a private pipe for public output."
        )
    try:
        sys.stdout.buffer.write(escrow(sys.stdin.readline().strip()))
    except (
        ValueError,
        OSError,
        RuntimeError,
        LookupError,
        TypeError,
        http.client.HTTPException,
        subprocess.SubprocessError,
    ) as error:
        sys.exit(
            f"Escrow verification failed ({type(error).__name__}). Check current version."
        )
