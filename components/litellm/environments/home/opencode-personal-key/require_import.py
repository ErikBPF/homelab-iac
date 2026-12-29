"""Block personal key creation before Terragrunt invokes OpenTofu apply."""
import json
from pathlib import Path
import subprocess
import sys


def validate(plan):
    keys = [r["change"]["actions"] for r in plan.get("resource_changes", [])
            if r["address"] == "litellm_key.opencode"]
    if keys != [["no-op"]]:
        raise SystemExit("Import the existing personal key and replan. Key changes are forbidden.")


if __name__ == "__main__":
    args = sys.argv[2:]
    if sys.argv[1:2] != ["apply"] or len(args) != 1 or args[0].startswith("-") or not Path(args[0]).is_file():
        raise SystemExit("Use terragrunt apply <reviewed-plan> with no other arguments.")
    result = subprocess.run(["tofu", "show", "-json", args[0]], capture_output=True)
    if result.returncode:
        raise SystemExit("Cannot inspect the saved personal key plan.")
    validate(json.loads(result.stdout))
