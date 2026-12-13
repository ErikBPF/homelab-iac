# Both unattended runners must reject an empty scope or a Terragrunt filter expression.
UNITS_FILE=tests/fixtures/drift-monitored-units.txt
if ! mapfile -t monitored_units < "$UNITS_FILE" || (( ${#monitored_units[@]} == 0 )); then
  echo "homelab-iac: missing or empty monitored unit list" >&2
  return 1
fi
declare -A seen=()
for unit in "${monitored_units[@]}"; do
  if [[ ! "$unit" =~ ^[a-z0-9][a-z0-9_-]*(/[a-z0-9][a-z0-9_-]*)+$ ||
        ! -f "$unit/terragrunt.hcl" || -n "${seen[$unit]:-}" ]]; then
    echo "homelab-iac: invalid, missing or duplicate monitored unit" >&2
    return 1
  fi
  seen[$unit]=1
done
