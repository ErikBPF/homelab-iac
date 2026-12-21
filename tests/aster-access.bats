#!/usr/bin/env bats
setup() {
  cp components/aster/modules/access/*.tf "$BATS_TEST_TMPDIR/"
  fixture="$PWD/tests/fixtures/aster-access.json"
  cd "$BATS_TEST_TMPDIR"
  tofu init -backend=false -input=false > /dev/null
}
render() {
  jq "$1" "$fixture" > input.tfvars.json
  tofu apply -input=false -auto-approve -var-file=input.tfvars.json > /dev/null || return 1
  tofu output -raw policy
}
@test "complete policy is stable across reordering and replaces revoked access" {
  render . > first
  jq -e --slurpfile fixture "$fixture" '.version == 1 and .revision == "r7" and .models == $fixture[0].models and (.groups[]|select(.profile=="user")|.compute|length)==2' first
  test "$(sha256sum first | cut -c1-64)" = "$(tofu output -raw sha256)"
  render '.groups[] |= (.catalogs |= reverse | .compute |= reverse | .ai |= reverse)' > second
  cmp first second
  render '.groups[] |= (.compute = [] | .ai = []) | .revision="r8"' > third
  jq -e '.revision=="r8" and all(.groups[]; .compute==[] and .ai==[])' third
}
@test "malformed and ambiguous policies cannot become active" {
  local changes=(
    '.models["invalid.id"]=.models.summary'
    '.models[("x"*65)]=.models.summary'
    '.models.summary.base_url="https://AI.invalid"'
    '.models.summary.base_url="https://ai.invalid:443/v1"'
    '.models.summary.base_url="https://ai.invalid/"'
    '.models.summary.base_url="https://ai.invalid:65536"'
    '.groups.foo=(.groups|to_entries[0].value)'
    '.groups[].profile="editor"'
    '.groups[].catalogs=[]'
    '.groups[].compute |= .+.'
    '.models={}'
    '.models.summary.base_url="https://user@ai.invalid"'
    '.models.summary.token_env="DATABASE_URL"'
    '.groups[].ai=[{"model":"summary","action":"all"}]'
  )
  for change in "${changes[@]}"; do
    run render "$change"
    test "$status" -ne 0
    [[ "$output" == *"Invalid Aster"* ]]
  done
}
@test "extra model fields cannot smuggle a token into state" {
  render '.models.summary.token="private-sentinel"' > policy
  run grep -q private-sentinel policy terraform.tfstate
  test "$status" -eq 1
}
