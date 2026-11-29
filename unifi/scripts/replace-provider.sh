#!/usr/bin/env bash
# Rewrite unit state to the provider address the modules declare. Run once
# after the source changes, or after restoring state from an older backup.
# Requires the AWS/MinIO and UniFi environment that terragrunt already uses.
set -euo pipefail

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
from=registry.opentofu.org/filipowm/unifi
to=registry.terraform.io/erikbpf/unifi

for unit in dns network reservations wlan netflow; do
  dir="$root/unifi/environments/home/$unit"
  [ -d "$dir" ] || continue
  (
    cd "$dir"
    # A failed or empty pull must not look like "already migrated".
    state=$(terragrunt state pull 2>/dev/null) ||
      { echo ":: $unit: cannot read state" >&2; exit 1; }
    [ -n "$state" ] ||
      { echo ":: $unit: state is empty" >&2; exit 1; }
    if [[ $state == *"$from"* ]]; then
      echo ":: migrating $unit"
      terragrunt state replace-provider -auto-approve "$from" "$to"
    else
      echo ":: $unit already on $to"
    fi
  )
done
