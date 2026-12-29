set positional-arguments

default:
    @just --list

# Run the same provider and infrastructure contracts as CI.
test:
    python3 -B tests/approle-expiry.py
    python3 -B tests/litellm-provider-bootstrap.py
    GOCACHE="$(go env GOCACHE)" GOMODCACHE="$(go env GOMODCACHE)" bats tests/*.bats
    python3 tests/codex-subscription-routes.py
    python3 tests/glm-personal-route.py
    python3 tests/litellm-market.py
    python3 tests/litellm-pricing.py
    python3 tests/tailscale-discovery-routes-contract.py
    bash tests/adguard-config-model.sh
    bash tests/tailscale-identity.sh

# Resolve only the existing config-manager credential through its OpenBao reader.
authentik-config-manager *args:
    @if [ -f .env ]; then exec just --dotenv-path .env --command bin/authentik-config-manager "$@"; fi; \
      exec bin/authentik-config-manager "$@"

# Review the OpenBao IaC writer policy. Supply an operator token on stdin.
openbao-foundation-plan:
    @python3 bin/openbao-foundation.py plan

# Apply exactly the reviewed writer policy plan. Supply a fresh token on stdin.
openbao-foundation-apply digest:
    @python3 bin/openbao-foundation.py apply "$1"
