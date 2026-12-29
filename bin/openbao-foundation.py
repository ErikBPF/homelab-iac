"""Supervised updates to the OpenBao IaC writer policy only."""
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
UNIT = ROOT / "components/openbao/environments/home/runtime-secret-foundation"
PLANS = ROOT / ".openbao-plans"
ADDRESS = "vault_policy.iac_writer"
POLICY = "homelab-iac-ha-harness"
TARGET = "-target=" + ADDRESS


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def operator_env():
    require(not sys.stdin.isatty(), "Pipe the approved operator token on stdin.")
    token = sys.stdin.read(8193).rstrip("\r\n")
    require(0 < len(token) < 8192 and token.isprintable() and not any(c.isspace() for c in token),
            "Expected one operator token on stdin.")
    # Isolate the bootstrap child from ambient AppRole, endpoint and CLI overrides.
    env = {key: os.environ[key] for key in ("HOME", "PATH", "LANG") if key in os.environ}
    for dest, source in (("AWS_ACCESS_KEY_ID", "MINIO_TFSTATE_ROOT_USER"),
                         ("AWS_SECRET_ACCESS_KEY", "MINIO_TFSTATE_ROOT_PASSWORD"),
                         ("TF_VAR_state_passphrase", "UNIFI_STATE_PASSPHRASE")):
        env[dest] = os.getenv(source) or os.getenv(dest)
        require(env[dest], "Load the IaC backend environment with devenv shell.")
    env.update(UNIFI_STATE_PASSPHRASE=env["TF_VAR_state_passphrase"], TG_TF_PATH="tofu",
               VAULT_ADDR="https://openbao.homelab.pastelariadev.com",
               VAULT_ROLE_ID="", VAULT_SECRET_ID="", VAULT_TOKEN=token)
    return env


def run(env, action, *args):
    result = subprocess.run(["terragrunt", action, *args], cwd=UNIT, env=env,
                            stdin=subprocess.DEVNULL, capture_output=True)
    require(result.returncode == 0,
            f"Foundation {action} failed (exit {result.returncode}). Check access, state and toolchain.")
    return result.stdout


def review(env, plan, *, display=True):
    data = json.loads(run(env, "show", "-json", str(plan)))
    require(not data.get("errored") and data.get("complete", True)
            and not data.get("deferred_changes")
            and all(c["actions"] == ["no-op"] for c in data.get("output_changes", {}).values()),
            "Refusing incomplete plan or output changes.")
    changes = [r for r in data.get("resource_changes", []) if r["change"]["actions"] != ["no-op"]]
    if not changes:
        return False
    require(len(changes) == 1 and changes[0]["address"] == ADDRESS,
            "Refusing changes outside the writer policy.")
    change = changes[0]["change"]
    require(change["actions"] == ["update"] and not any(change.get("after_unknown", {}).values()),
            "Only fully known in-place updates are allowed.")
    before, after = change["before"], change["after"]
    require(before["name"] == after["name"] == POLICY and
            all(before.get(k) == after.get(k) for k in (before.keys() | after.keys()) - {"policy"}),
            "Refusing identity or non-policy changes.")
    # The writer uses one exact KV v2 path per line. Reject broader ACL syntax.
    for line in after["policy"].splitlines():
        require(re.fullmatch(r'path "secret/(data|metadata)/[A-Za-z0-9_/-]+" \{ capabilities = '
                             r'\["(read|create|update)"(, "(read|create|update)")*\] \}', line),
                "Refusing wildcard paths or unsupported writer permissions.")
    require(after["policy"].strip(), "Refusing an empty writer policy.")
    if display:
        print("\n".join(difflib.unified_diff(before["policy"].splitlines(), after["policy"].splitlines(),
                                         fromfile=POLICY, tofile=POLICY, lineterm="")))
    return change


def main(args):
    planning = args == ["plan"]
    require(planning or (len(args) == 2 and args[0] == "apply" and re.fullmatch("[0-9a-f]{64}", args[1])),
            "Use just openbao-foundation-plan or just openbao-foundation-apply <reviewed-sha256>.")
    os.umask(0o077)
    env = operator_env()
    PLANS.mkdir(mode=0o700, exist_ok=True)
    require(not PLANS.is_symlink() and PLANS.is_dir() and PLANS.stat().st_uid == os.getuid()
            and PLANS.stat().st_mode & 0o077 == 0, "Expected private .openbao-plans directory.")
    with tempfile.TemporaryDirectory(dir=PLANS) as tmp:
        plan = Path(tmp) / "writer.tfplan"
        if planning:
            run(env, "plan", "-input=false", "-no-color", TARGET, "-out=" + str(plan))
            if not review(env, plan):
                print("No changes to the writer policy.")
                return
            digest = hashlib.sha256(plan.read_bytes()).hexdigest()
            plan.chmod(0o600)
            plan.replace(PLANS / (digest + ".tfplan"))
            print("Review the diff before approving this plan. SHA-256", digest)
            return

        saved = PLANS / (args[1] + ".tfplan")
        require(saved.is_file() and not saved.is_symlink(), "Reviewed plan missing or already consumed.")
        # Review and apply the same private snapshot, even if the saved path changes.
        plan.write_bytes(saved.read_bytes())
        require(hashlib.sha256(plan.read_bytes()).hexdigest() == args[1], "Plan digest mismatch.")
        approved = review(env, plan)
        require(approved, "Refusing an empty plan.")
        # The state serial does not track ACL edits made directly in OpenBao.
        live = Path(tmp) / "live.tfplan"
        run(env, "plan", "-input=false", "-no-color", TARGET, "-out=" + str(live))
        require(review(env, live, display=False) == approved,
                "Writer policy changed. Generate a new plan for fresh review.")
        saved.unlink()
        run(env, "apply", "-input=false", "-no-color", str(plan))
        print("Writer policy applied. Checking for drift.", flush=True)
        run(env, "plan", "-input=false", "-no-color", TARGET, "-detailed-exitcode")
        print("Verified no pending writer policy changes.")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        raise SystemExit("Foundation operation failed. Check local files and saved plan format.") from None
