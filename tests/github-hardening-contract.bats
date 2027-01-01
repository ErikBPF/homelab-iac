#!/usr/bin/env bats

setup() {
  REPO_ROOT=$(CDPATH= cd -- "$BATS_TEST_DIRNAME/.." && pwd)
}

@test "every active GitHub repository is catalogued and protectable repos are protected" {
  run python3 - "$REPO_ROOT/github/repos/terragrunt.hcl" <<'PY'
import pathlib, re, sys

text = pathlib.Path(sys.argv[1]).read_text()
repos = text.split("  repos = {", 1)[1].split("\n  }\n", 1)[0]
expected = {
    "airflow-mcp",
    "agent-evals", "agent-key", "ai-server", "aster", "aster-smoke", "buzz-flake", "codex-flake", "datafoundation-support-scripts",
    "cognee-homelab", "cosmo-notes", "deepseek-harness-flake", "desktop-nixos", "ha-harness", "hermes-flake",
    "hermes-skills", "home-assistant-config",
    "homelab-gitops", "homelab-iac", "kindle-dash", "klipper-biqu",
    "nanda_colors", "nstech-dev-technical-test", "nstech-mdm-technical-test",
    "ndc", "opencode-flake", "opencode-tui", "renovate-config", "romozinha",
    "servarr", "spicyphus", "terraform-provider-adguardhome",
    "terraform-provider-litellm", "terraform-provider-polaris", "vault",
    "yunikorn-caravan", "zmk-config-chary",
}
declared = set(re.findall(r'^\s{4}([a-zA-Z0-9_-]+)\s+=\s+\{', repos, re.M))
assert declared == expected, (sorted(expected - declared), sorted(declared - expected))
private = {name for name in expected if re.search(
    rf"^    {re.escape(name)} = \{{(?:(?!^    \}}).)*visibility\s*=\s*\"private\"",
    repos, re.M | re.S,
)}
for name in expected:
    block = re.search(rf"^    {re.escape(name)} = \{{(?:(?!^    \}}).)*^    \}}", repos, re.M | re.S).group()
    assert f"protect_main = {'false' if name in private else 'true'}" in re.sub(r"\s+", " ", block), name
assert len(private) == 17
PY
  [ "$status" -eq 0 ]
}

@test "ndc requires its observed correctness and secret scans plus dependency alerts" {
  run python3 - "$REPO_ROOT" <<'PY'
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
text = (root / "github/repos/terragrunt.hcl").read_text()
block = re.search(r"^    ndc = \{(?:(?!^    \}).)*^    \}", text, re.M | re.S).group()
assert re.search(r"protect_main\s*=\s*true", block)
checks = re.search(r"required_checks\s*=\s*\[([^]]*)\]", block).group(1)
assert set(re.findall(r'"([^"]+)"', checks)) == {"harness", "integration", "secrets"}
assert re.search(r"vulnerability_alerts\s*=\s*true", block)
module = (root / "github/modules/repo/main.tf").read_text()
assert 'resource "github_repository_vulnerability_alerts" "this"' in module
assert 'if v.vulnerability_alerts != null' in module
assert re.search(r"enabled\s*=\s*each.value.vulnerability_alerts", module)
PY
  [ "$status" -eq 0 ]
}

@test "opencode-tui remains managed with declarative archival" {
  run python3 - "$REPO_ROOT" <<'PY'
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
text = (root / "github/repos/terragrunt.hcl").read_text()
block = re.search(r"^    opencode-tui = \{(?:(?!^    \}).)*^    \}", text, re.M | re.S).group()
assert re.search(r"archived\s*=\s*true", block), "opencode-tui must be archived"
assert re.search(r"protect_main\s*=\s*true", block)
assert re.search(r'required_checks\s*=\s*\["ci", "secrets"\]', block)
variables = (root / "github/modules/repo/variables.tf").read_text()
assert re.search(r"archived\s*=\s*optional\(bool, false\)", variables)
module = (root / "github/modules/repo/main.tf").read_text()
resource = re.search(r'resource "github_repository" "this" \{(?:(?!^}).)*^}', module, re.M | re.S).group()
assert re.search(r"for_each\s*=\s*var.repos", resource)
assert re.search(r"archived\s*=\s*each.value.archived", resource)
assert re.search(r"prevent_destroy\s*=\s*true", resource)
assert re.search(r"archive_on_destroy\s*=\s*true", resource)
PY
  [ "$status" -eq 0 ]
}

@test "branch protection denies bypass-prone mutations" {
  run python3 - "$REPO_ROOT/github/modules/repo/main.tf" <<'PY'
import pathlib, re, sys

text = pathlib.Path(sys.argv[1]).read_text()
for name, value in (
    ("enforce_admins", "true"),
    ("require_conversation_resolution", "each.value.require_conversation_resolution"),
    ("allows_deletions", "false"),
    ("allows_force_pushes", "false"),
    ("required_approving_review_count", "0"),
):
    assert re.search(rf"{name}\s*=\s*{re.escape(value)}", text), name
PY
  [ "$status" -eq 0 ]
}

@test "repository defaults remove merged branches and unsafe merge modes" {
  run python3 - "$REPO_ROOT/github/modules/repo/variables.tf" <<'PY'
import pathlib, sys

text = pathlib.Path(sys.argv[1]).read_text()
for required in (
    'allow_merge_commit     = optional(bool, false)',
    'allow_squash_merge     = optional(bool, true)',
    'allow_rebase_merge     = optional(bool, false)',
    'delete_branch_on_merge = optional(bool, true)',
    'default_workflow_permissions = optional(string, "read")',
    'can_approve_pull_requests    = optional(bool, false)',
):
    assert required in text, required
PY
  [ "$status" -eq 0 ]
}

@test "auto-merge is enabled only where branch protection makes it usable" {
  run grep -E 'allow_auto_merge[[:space:]]*= each.value.protect_main && each.value.allow_auto_merge' \
    "$REPO_ROOT/github/modules/repo/main.tf"
  [ "$status" -eq 0 ]
}

@test "imported Actions secrets are not overwritten implicitly" {
  run python3 - "$REPO_ROOT/github/modules/repo/main.tf" <<'PY'
import pathlib, re, sys

text = pathlib.Path(sys.argv[1]).read_text()
resource = re.search(
    r'resource "github_actions_secret" "this" \{(?:(?!^}).)*^}',
    text,
    re.M | re.S,
).group()
assert re.search(r"ignore_changes\s*=\s*\[\s*value\s*\]", resource)
PY
  [ "$status" -eq 0 ]
}

@test "completed migration leaves no import blocks" {
  run python3 - "$REPO_ROOT/github/repos/terragrunt.hcl" <<'PY'
import pathlib, sys

text = pathlib.Path(sys.argv[1]).read_text()
assert 'generate "imports"' not in text
assert "import {" not in text
PY
  [ "$status" -eq 0 ]
}

@test "Polaris provider releases require an explicit reviewer without changing fleet defaults" {
  run python3 - "$REPO_ROOT" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
repos = (root / "github/repos/terragrunt.hcl").read_text()
block = re.search(r"^    terraform-provider-polaris = \{(?:(?!^    \}).)*^    \}", repos, re.M | re.S)
assert block, "Polaris provider repository must be declared"
assert re.search(r"release_approvers\s*=\s*\[26701869\]", block.group())
variables = (root / "github/modules/repo/variables.tf").read_text()
assert re.search(r"release_approvers\s*=\s*optional\(set\(number\), \[\]\)", variables)
module = (root / "github/modules/repo/main.tf").read_text()
resource = re.search(r'resource "github_repository_environment" "release" \{(?:(?!^}).)*^}', module, re.M | re.S)
assert resource, "Release environment must be managed by IaC"
assert "if length(v.release_approvers) > 0" in resource.group()
assert re.search(r'environment\s*=\s*"production-release"', resource.group())
assert re.search(r"users\s*=\s*each.value.release_approvers", resource.group())
assert re.search(r"can_admins_bypass\s*=\s*false", resource.group())
PY
  [ "$status" -eq 0 ]
}

@test "aster Docker Hub release secrets are declared with required inputs" {
  run python3 - "$REPO_ROOT/github/repos/terragrunt.hcl" <<'PY'
import pathlib, re, sys

text = pathlib.Path(sys.argv[1]).read_text()
assert 'dockerhub_username = regex(".+", get_env("DOCKERHUB_USERNAME", "erikbogado"))' in text
assert 'dockerhub_token    = regex(".+", get_env("DOCKERHUB_TOKEN"))' in text
assert "local.dockerhub_ready" not in text
for secret, key in (
    ("DOCKERHUB_USERNAME", "aster-dockerhub-username"),
    ("DOCKERHUB_TOKEN", "aster-dockerhub-token"),
):
    block = re.search(
        rf"{re.escape(key)}\s*=\s*\{{(?:(?!^      \}}).)*^      \}}",
        text,
        re.M | re.S,
    )
    assert block, f"{key} secret missing"
    assert re.search(r'repository\s*=\s*"aster"', block.group()), key
    assert re.search(rf'secret_name\s*=\s*"{secret}"', block.group()), key
    assert "local.dockerhub_" in block.group(), key
PY
  [ "$status" -eq 0 ]
}

@test "github/repos rejects missing or empty Docker Hub token before planning" {
  for mode in missing empty; do
    if [ "$mode" = missing ]; then
      run env -u DOCKERHUB_TOKEN UNIFI_STATE_PASSPHRASE=dummy GITHUB_TOKEN=dummy \
        terragrunt render --json --non-interactive --no-color --working-dir "$REPO_ROOT/github/repos"
    else
      run env DOCKERHUB_TOKEN= UNIFI_STATE_PASSPHRASE=dummy GITHUB_TOKEN=dummy \
        terragrunt render --json --non-interactive --no-color --working-dir "$REPO_ROOT/github/repos"
    fi
    [ "$status" -ne 0 ]
    [[ "$output" == *DOCKERHUB_TOKEN* || "$output" == *pattern* ]]
  done
}

@test "aster Docker Hub token is read from OpenBao by the iac environment" {
  run python3 - "$REPO_ROOT" <<'PY'
import pathlib, sys

root = pathlib.Path(sys.argv[1])
policy = (root / "components/openbao/modules/runtime-secret-foundation/main.tf").read_text()
block = policy.split('resource "vault_policy" "iac_writer"', 1)[1].split("\n}", 1)[0]
assert r'"path \"secret/data/iac/github\" { capabilities = [\"read\"] }"' in block
assert r'"path \"secret/data/iac/dockerhub\" { capabilities = [\"read\"] }"' in block
spec = (root / "secretspec.toml").read_text()
assert 'DOCKERHUB_TOKEN = { description = "Docker Hub token maintained in OpenBao", ref = { item = "iac/dockerhub", field = "token" }, providers = ["bao_home"] }' in spec
devenv = (root / "devenv.nix").read_text()
assert "secretspec get DOCKERHUB_TOKEN" in devenv
assert "export DOCKERHUB_TOKEN" in devenv
PY
  [ "$status" -eq 0 ]
}
