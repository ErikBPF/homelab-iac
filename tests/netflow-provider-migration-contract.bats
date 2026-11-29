#!/usr/bin/env bats

setup() {
  REPO_ROOT=$(CDPATH= cd -- "$BATS_TEST_DIRNAME/.." && pwd)
  TREE="$BATS_TEST_TMPDIR/tree"
  mkdir -p "$TREE/unifi/scripts" "$TREE/unifi/environments/home/dns" "$TREE/bin"
  cp "$REPO_ROOT/unifi/scripts/replace-provider.sh" "$TREE/unifi/scripts/"
  : > "$TREE/calls"
  cat > "$TREE/bin/terragrunt" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$TREE/calls"
case $1 in
  state) case $2 in
    pull) printf '%s' "${STUB_STATE-}"; exit "${STUB_PULL_STATUS-0}" ;;
    replace-provider) exit 0 ;;
  esac ;;
esac
STUB
  chmod +x "$TREE/bin/terragrunt"
  export TREE
  PATH="$TREE/bin:$PATH"
}

@test "failed state pull fails the migration instead of reporting success" {
  export STUB_PULL_STATUS=1
  run "$TREE/unifi/scripts/replace-provider.sh"
  [ "$status" -ne 0 ]
  ! grep -q 'replace-provider' "$TREE/calls"
}

@test "empty state fails the migration" {
  export STUB_PULL_STATUS=0 STUB_STATE=''
  run "$TREE/unifi/scripts/replace-provider.sh"
  [ "$status" -ne 0 ]
  ! grep -q 'replace-provider' "$TREE/calls"
}

@test "old provider address in state triggers the rewrite" {
  export STUB_STATE='{"providers":[{"provider":{"provider":"registry.opentofu.org/filipowm/unifi"}}]}'
  run "$TREE/unifi/scripts/replace-provider.sh"
  [ "$status" -eq 0 ]
  grep -q 'state replace-provider -auto-approve registry.opentofu.org/filipowm/unifi registry.terraform.io/erikbpf/unifi' "$TREE/calls"
}

@test "migrated state is skipped" {
  export STUB_STATE='{"providers":[{"provider":{"provider":"registry.terraform.io/erikbpf/unifi"}}]}'
  run "$TREE/unifi/scripts/replace-provider.sh"
  [ "$status" -eq 0 ]
  ! grep -q 'state replace-provider' "$TREE/calls"
}
