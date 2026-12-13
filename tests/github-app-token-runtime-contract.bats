#!/usr/bin/env bats

@test "GitHub app token refresh stays runtime-only" {
  script=bin/refresh-github-app-token.sh

  grep -Fq 'GITHUB_APP_MANAGEMENT_REFRESH_TOKEN' "$script"
  grep -Fq 'bao kv patch' "$script"
  grep -Fq 'printf %s "$access_token"' "$script"
  ! grep -Fq '.env.sops' "$script"
  ! grep -Fq 'sops set' "$script"
}

@test "No app-installation credential or resource stays in the apply path" {
  root=github/root.hcl
  unit=github/repos/terragrunt.hcl

  # github_app_installation_repository needs a user-to-server token; that grant is
  # owned in the app installation settings, so no app credential belongs here.
  ! grep -Fq 'app_management' "$root"
  ! grep -Fq 'app_auth' "$root"
  ! grep -Fq 'github_app_pem' "$root"
  ! grep -Fq 'github_app_management_token' "$root"
  ! grep -Fq 'app_installation_repositories' "$unit"
  ! grep -Fq 'GITHUB_APP_PEM_FILE' "$unit"
}

@test "Vault agent can rotate only the GitHub app token secret" {
  module=components/openbao/modules/runtime-secret-foundation/main.tf

  grep -Fq 'resource "vault_policy" "github_app_management"' "$module"
  grep -Fq 'secret/data/home/github-app-management' "$module"
  grep -Fq '"github-app-management"' "$module"
}

@test "manual GitHub token rotation keeps both credentials out of curl arguments" {
  cat > "$BATS_TEST_TMPDIR/curl" <<'SH'
#!/usr/bin/env bash
set -eu
[[ "$*" != *synthetic-reader* && "$*" != *synthetic-replacement* ]] || exit 90
while (( $# )); do
  case "$1" in
    --header) grep -Fxq 'X-Vault-Token: synthetic-reader' "${2#@}"; header=1; shift ;;
    --data-binary) [[ "$2" == @- ]]; payload=1; shift ;;
    https://bao.invalid/v1/secret/data/iac/github) target=1 ;;
  esac
  shift
done
[[ "$header" == 1 && "$payload" == 1 && "$target" == 1 && -z ${BAO_TOKEN:-} ]]
jq -e '. == {data:{token:"synthetic-replacement"}}' >/dev/null
touch "$CALLED"
SH
  chmod +x "$BATS_TEST_TMPDIR/curl"
  export PATH="$BATS_TEST_TMPDIR:$PATH" CALLED="$BATS_TEST_TMPDIR/called"
  export BAO_ADDR=https://bao.invalid BAO_TOKEN=synthetic-reader
  run bash scripts/openbao-set-github-token.sh <<< synthetic-replacement
  [ "$status" -eq 0 ]
  [ -e "$CALLED" ]
  [[ "$output" != *synthetic-* ]]
}
