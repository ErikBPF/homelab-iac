# AppRole expiry observer

Build with `nix-build scripts/approle-expiry.nix`. This standalone package
does not install units, issue credentials or change ACLs. Require separate
rollout approval. On Discovery verify loopback OpenBao, a root-owned 0755
textfile directory, a root-only runtime credential at the service's
LoadCredential source and a separately managed observer renewal path.
Never install a bootstrap token there. Grant only LIST on each enumerated
role's secret-id endpoint and update for secret-id-accessor/lookup on that
same role. No wildcard, issuance, destruction or data permissions.

The service queries local metadata every six hours when installed. Keep
the package rooted and link both units from that root before enabling the
timer. Confirm fresh series in Prometheus under instance discovery before
enabling GitOps rules. Remove alerts first on rollback, then disable the
timer, remove its textfile and withdraw its dedicated access.

For each fixed alias, homelab_approle_ids is the number listed, zero for
no results including a 404 on LIST, or -1 on an unsuccessful inventory.
homelab_approle_expiry_seconds is the earliest timestamp, zero when unknown.
A failed lookup invalidates the entire role. An old unused ID can cause
an early warning. Neither count nor TTL identifies the active credential.
homelab_approle_collection_seconds is poll time, including partial polls.
Do not authorize issuance based on this data. Reader and publisher roles
are distinct from GitHub, Authentik, LiteLLM and Harbor API credentials.
For supervised LiteLLM rotation follow [provider bootstrap](litellm-provider-bootstrap.md)
and reconcile the separate mirror before considering the change complete.

Run `python3 -B tests/approle-expiry.py` for both scenarios in
[scripts/approle-expiry.feature](../scripts/approle-expiry.feature).
Fixtures exercise the HTTP methods, partial failures and textfile publication
without reading live credentials.
