# Romozina on Apollo

The dedicated team and key permit one concurrent request to qwen4-basalt.
Keep the existing shared Hermes grants unchanged.

Wait until all related changes land on main before applying or activating
any part of this rollout. Follow the [writer policy runbook](openbao-foundation.md)
with fresh plans. Verify the intended new grants and removal of the retired
harness grants. Then use the ordinary AppRole for the romozina-key and
romozina-litellm units, in that order. Stop on unrelated changes.

Verify the primary agent can render the handoff and reach the local model.
Check that a cloud route is denied before switching traffic. Restore the
previous Discovery configuration before revoking the new key on rollback.

## Retirement evidence and retained history

The December 28, 2026 operator audit recorded successful saved OpenTofu
destroy plans for the Aster and DeepSeek Harness LiteLLM keys. The
post-change inventory confirmed neither key remained active. Both were
retired before their units were removed. The Bats contract checks that
the declarations stay absent. It cannot establish live revocation.

The DeepSeek Harness handoff is retired. Removing its publication unit
stops future writes from this configuration. The old OpenBao document
and historical state were intentionally retained with an invalid credential.
They are not a rollback source. No KV purge was performed or authorized.
The supervised writer policy change still needs a fresh review after merge.
Verify removal of both retired data and metadata grants before enabling
the new handoff. Any future restoration requires a newly issued key.

## Scheduled checks

The pinned Discovery drift job plans both Romozina units. The merged-main
poller excludes them before planning, even with an empty denylist. Review
the key and handoff together before any manual rotation. The handoff uses
a write-only value, so compare it privately after rotation.
