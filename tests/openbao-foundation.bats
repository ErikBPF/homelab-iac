#!/usr/bin/env bats

setup() {
  cd "$BATS_TEST_DIRNAME/.."
  root="$BATS_TEST_TMPDIR/checkout"
  mkdir -p "$root/bin" "$root/components/openbao/environments/home/runtime-secret-foundation"
  cp justfile "$root/"
  cp bin/openbao-foundation.py "$root/bin/"
  cd "$root"
  export PATH="$root/bin:$PATH" UNIFI_STATE_PASSPHRASE=test-only
  export MINIO_TFSTATE_ROOT_USER=fixture MINIO_TFSTATE_ROOT_PASSWORD=fixture
  export VAULT_ADDR=https://wrong.invalid TF_CLI_ARGS_apply=-destroy
  cat >bin/terragrunt <<'PY'
#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
assert Path.cwd().name == 'runtime-secret-foundation'
assert os.environ['VAULT_TOKEN'] == 'synthetic-token'
assert os.environ['VAULT_ADDR'] == 'https://openbao.homelab.pastelariadev.com'
assert 'TF_CLI_ARGS_apply' not in os.environ
assert 'synthetic-token' not in str(sys.argv)
root = Path(__file__).resolve().parents[1]
cmd = sys.argv[1]
mode = (root/'mode').read_text().strip() if (root/'mode').exists() else ''
print('synthetic-token', file=sys.stderr)
if cmd == 'plan':
    assert '-target=vault_policy.iac_writer' in sys.argv
    if '-detailed-exitcode' in sys.argv:
        (root/'verified').touch()
        sys.exit(2 if mode == 'drift' else 0)
    if mode == 'failed':
        sys.exit(1)
    path = next(x[5:] for x in sys.argv if x.startswith('-out='))
    Path(path).write_bytes(b'opaque-plan')
elif cmd == 'show':
    assert '-json' in sys.argv and Path(sys.argv[-1]).read_bytes() == b'opaque-plan'
    name = 'homelab-iac-ha-harness'
    path = '*' if mode == 'wildcard' else 'example'
    policy = 'path "secret/data/home/' + path + '" { capabilities = ["read"] }'
    change = dict(actions=['update'], before=dict(name=name, policy=''), after=dict(name=name, policy=policy))
    if mode == 'intervening' and Path(sys.argv[-1]).name == 'live.tfplan':
        change['before']['policy'] = 'changed'
    resource = dict(address='vault_policy.iac_writer', type='vault_policy', change=change)
    if mode == 'destroy':
        change['actions'] = ['delete', 'create']
    if mode == 'unknown':
        change['after_unknown'] = {'policy':True}
    changes = [resource]
    if mode == 'extra':
        changes.append(dict(resource, address='vault_policy.other'))
    print(json.dumps(dict(resource_changes=[] if mode == 'clean' else changes)))
elif cmd == 'apply':
    assert Path(sys.argv[-1]).read_bytes() == b'opaque-plan'
    (root/'applied').touch()
else:
    sys.exit(2)
PY
  chmod +x bin/terragrunt
}

operator() {
  printf '%s\n' synthetic-token | just "$@"
}

@test "Review and apply one encrypted plan" {
  run operator openbao-foundation-plan
  [ "$status" -eq 0 ]
  [[ "$output" == *secret/data/home/example* && "$output" != *synthetic-token* ]]
  digest=$(echo "$output" | grep -Eo '[0-9a-f]{64}' | tail -1)
  [ "$(stat -c '%a' ".openbao-plans/$digest.tfplan")" = 600 ]
  run operator openbao-foundation-apply "$digest"
  [ "$status" -eq 0 ]
  [[ "$output" != *synthetic-token* ]]
  [ -f applied ] && [ -f verified ]
  [ ! -e ".openbao-plans/$digest.tfplan" ]
}

@test "Refuse unsafe or unrelated changes" {
  run just openbao-foundation-plan </dev/null
  [ "$status" -ne 0 ]
  for mode in wildcard extra destroy failed unknown; do
    echo "$mode" >mode
    run operator openbao-foundation-plan
    [ "$status" -ne 0 ]
    [[ "$output" != *synthetic-token* ]]
  done
  echo clean >mode
  run operator openbao-foundation-plan
  [ "$status" -eq 0 ]
  [[ "$output" == *"No changes"* ]]
  [ -z "$(find .openbao-plans -name '*.tfplan')" ]
  echo ok >mode
  run operator openbao-foundation-plan
  [ "$status" -eq 0 ]
  digest=$(echo "$output" | grep -Eo '[0-9a-f]{64}' | tail -1)
  echo extra >mode
  run operator openbao-foundation-apply "$digest"
  [ "$status" -ne 0 ]
  echo ok >mode
  echo changed >>".openbao-plans/$digest.tfplan"
  run operator openbao-foundation-apply "$digest"
  [ "$status" -ne 0 ]
  [ ! -f applied ]
}

@test "Post-apply drift is reported without retry" {
  echo drift >mode
  run operator openbao-foundation-plan
  [ "$status" -eq 0 ]
  digest=$(echo "$output" | grep -Eo '[0-9a-f]{64}' | tail -1)
  run operator openbao-foundation-apply "$digest"
  [ "$status" -ne 0 ]
  [[ "$output" == *"applied"* && "$output" != *synthetic-token* ]]
  [ -f applied ] && [ -f verified ]
}

@test "Intervening writer ACL edits invalidate approval before apply" {
  run operator openbao-foundation-plan
  digest=$(echo "$output" | grep -Eo '[0-9a-f]{64}' | tail -1)
  echo intervening >mode
  run operator openbao-foundation-apply "$digest"
  [ "$status" -ne 0 ]
  [[ "$output" == *"fresh review"* ]]
  [ ! -e applied ]
}
