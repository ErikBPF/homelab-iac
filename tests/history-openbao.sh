#!/usr/bin/env bash
# Test a real KV v2 collision inside a disposable network namespace.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cp components/openbao/scripts/history-escrow.py components/openbao/modules/ha-history/*.tf \
  components/openbao/environments/home/ha-history/.terraform.lock.hcl "$dir/"
cd "$dir"
echo 'provider "vault" { skip_child_token = true }' > provider.tf
tofu init -backend=false -lockfile=readonly -input=false >/dev/null
unshare --user --map-root-user --net env -i PATH="$PATH" HOME="$dir" bash <<'DRILL'
set -euo pipefail
ip link set lo up
export BAO_ADDR=http://127.0.0.1:18326 VAULT_ADDR=http://127.0.0.1:18326
BAO_DEV_ROOT_TOKEN_ID=$(openssl rand -hex 24)
export BAO_DEV_ROOT_TOKEN_ID VAULT_TOKEN="$BAO_DEV_ROOT_TOKEN_ID" BAO_TOKEN="$BAO_DEV_ROOT_TOKEN_ID"
bao server -dev -dev-listen-address=127.0.0.1:18326 >bao.log 2>&1 &
pid=$!
trap 'kill "$pid" || true; wait "$pid" || true' EXIT
for _ in {1..40}; do
  if bao status >/dev/null 2>&1; then break; fi
  sleep .25
done
bao status >/dev/null
bao policy write history-bootstrap - >/dev/null <<'POLICY'
path "secret/data/recovery/ha-history" { capabilities = ["create","read"] }
path "secret/data/home-services/ha-history" { capabilities = ["create","read"] }
POLICY
VAULT_TOKEN=$(bao token create -policy=history-bootstrap -ttl=5m -field=token)
export VAULT_TOKEN
python3 - <<'CHECK'
import http.client
import os
import runpy
from pathlib import Path

def connect(host, timeout):
    assert host == "openbao.homelab.pastelariadev.com"
    return http.client.HTTPConnection("127.0.0.1",18326,timeout=timeout)

escrow=runpy.run_path("history-escrow.py")["escrow"]
public=escrow(os.environ["VAULT_TOKEN"], connect)
assert public.startswith(b"-----BEGIN PGP PUBLIC KEY BLOCK-----")
assert escrow(os.environ["VAULT_TOKEN"],connect)==public
Path("public.asc").write_bytes(public)
CHECK
TF_VAR_history_backup_recipient=$(cat public.asc)
export TF_VAR_history_backup_recipient
path=secret/home-services/ha-history
bao kv put "$path" marker=preserve >/dev/null
if VAULT_TOKEN="$BAO_TOKEN" tofu apply -auto-approve -no-color >collision 2>&1; then
  echo 'Unexpected overwrite of the synthetic document' >&2
  exit 1
fi
grep -q 'check-and-set parameter did not match' collision
test "$(bao kv get -field=marker "$path")" = preserve
bao kv metadata delete "$path" >/dev/null
tofu apply -auto-approve -no-color >applylog 2>&1
bao kv get -format=json "$path" |
  jq -e '.data.data | length == 6 and .BACKUP_PASSWORD != .POSTGRES_PASSWORD' >/dev/null
tofu plan -no-color -detailed-exitcode >planlog 2>&1
echo 'Verified collision rejection, fresh bootstrap and clean follow-up plan'
DRILL
