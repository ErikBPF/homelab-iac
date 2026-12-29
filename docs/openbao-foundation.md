# Change OpenBao writer permissions

Use this procedure when the IaC writer needs access to a new KV v2 path
or must lose access to a retired one. A 403 on a secret write warrants
checking the exact data and metadata paths. A 403 when the writer tries
to edit its own policy is expected. Giving it policy administration
rights would let it expand its own permissions.

## Choose the right operation

| Need | Owner and action |
| --- | --- |
| Change the IaC writer's exact secret paths | Use the two supervised recipes below in `homelab-iac`. |
| Store or rotate a runtime value | Use the owning OpenBao unit with its normal AppRole after the policy change. |
| Change a reader, auth mount, AppRole or another policy | Review that foundation change separately with the bootstrap operator. |
| Refresh Discovery after the consumer configuration is deployed | Use the relevant `desktop-nixos` render and verification recipes. Refreshing the agent restarts it. |
| Change model grants or budgets | Use the owning LiteLLM Terraform unit. OpenBao only delivers its credential. |

## 1. Review the source and the operator identity

Work on a trusted wired operator workstation. Start in the reviewed
`homelab-iac` checkout, run `devenv shell` and confirm the revision.
Inspect [the writer policy](../components/openbao/modules/runtime-secret-foundation/main.tf),
including the diff against the deployed revision. Review the recipe and
provider lock before sending a privileged token to this checkout.

Only `vault_policy.iac_writer` (OpenBao name `homelab-iac-ha-harness`)
is in scope. Its entries use exact paths and one statement per line.
Grant only the capabilities required by the consumer. For example,
Romozina's handoff uses the spelling `romozina-litellm`:

```hcl
path "secret/data/home/romozina-litellm" { capabilities = ["create", "update", "read"] }
path "secret/metadata/home/romozina-litellm" { capabilities = ["read", "update"] }
```

[Vault provider 5.10.1](https://github.com/hashicorp/terraform-provider-vault/blob/v5.10.1/vault/resource_kv_secret_v2.go#L229-L244)
can write back custom metadata after it updates the secret data. The writer
therefore needs metadata update access on the HA, Cognee and Romozina
handoffs. This permits changing version retention settings on those paths.
If the metadata write returns 403, check the published credential against
the sensitive Terraform output without printing either value. A clean plan
alone cannot establish that both writes succeeded.

The reviewed checkout must contain the
intended policy edit. Verify obsolete grants independently before removal.
The existing `home-read` policy already covers Discovery's home reader.

The shell supplies the encrypted backend passphrase and MinIO credentials.
Use an authorized short-lived operator token scoped to read and update the
writer ACL and perform its own token lookup where available. The recipes
accept a single token through a pipe and pass it to the existing ephemeral
provider input. They discard inherited Vault credentials and endpoint
overrides. The writer AppRole remains excluded from foundation automation.

## 2. Plan and inspect

Use the approved token source for each command. For an explicitly authorized
bootstrap operation, the existing `desktop-nixos` Sops source can supply
the operator token. Set `BOOTSTRAP_SOPS` to the absolute path of the
approved encrypted `secrets/sops/secrets.yaml` document on the trusted
workstation. This source contains a root credential. Use it only for the
approved operation. Run each whole pipeline in Bash with tracing disabled.
Never run the decryption half alone, log the token, or put it in `.env`,
a command argument, a plan review or a chat.

```bash
set +x
set -o pipefail
sops --decrypt --extract '["vault_root_token"]' "${BOOTSTRAP_SOPS:?set the encrypted document path}" |
  just openbao-foundation-plan
```

If using a short-lived token, substitute the approved token producer on the
left of each pipe. A pipe does not shorten the lifetime of a root token.

Inspect every added and removed path and capability. Stop on unrelated
changes. The plan covers the **entire writer policy**, so an old checkout
can remove newer grants. A clean plan ends here. Otherwise the recipe
prints the SHA-256 of the encrypted plan, saved under
`.openbao-plans/<sha256>.tfplan` with mode 0600. Keep the plan private.
Record the revision and digest with the approval. The digest identifies
the reviewed file. Possessing it does not grant authorization.

## 3. Apply only the approved plan

Use the same checkout and revision. Replace the placeholder with the
64-character digest from the reviewed plan. If the source, live policy,
state or approval changed, discard the old plan and repeat review.

```bash
sops --decrypt --extract '["vault_root_token"]' "${BOOTSTRAP_SOPS:?set the encrypted document path}" |
  just openbao-foundation-apply 'REVIEWED_SHA256'
```

The recipe checks the digest and the saved plan structure, consumes the
plan before the mutation, then runs a targeted verification plan. Success
means zero pending changes to this policy alone. It does not verify other
foundation resources or deploy consumers. A stale plan, failed apply or
failed verification requires a fresh plan and review. Check live permissions
before retrying. Remove unused plan files individually when abandoning a
review. For rollback, review a source change restoring only the intended
previous grants and repeat this procedure.

## 4. Return to the normal identity

End the privileged session. Authenticate as the normal writer and use
`sys/capabilities-self` for the exact data and metadata paths. Check
retired paths are denied. For Romozina, confirm the new paths first,
then plan and apply the dedicated LiteLLM key and OpenBao handoff in
order. Once Discovery has the reviewed template, `just refresh-vault-agent
discovery` in `desktop-nixos` restarts the agent. Its built-in check
covers HA. Use `just verify-hermes-secret-renders` for Hermes metadata,
then verify Romozina can use Apollo and cannot use a cloud route before
switching traffic. Keep credentials out of receipts.

## Verification

[Behavior contract](../bin/openbao-foundation.feature) and
[offline bindings](../tests/openbao-foundation.bats) run with
`bats tests/openbao-foundation.bats` or `just test`. They use synthetic
credentials and a fake Terragrunt executable. No production access is
needed for those tests.

The initial tests failed before the recipe implementation. The complete
`just test` suite then passed with 200 Bats cases. A separate loopback
exercise used a synthetic HTTP endpoint and local encrypted state with
Terragrunt 1.2.2, OpenTofu 1.12.1 and Vault provider 5.10.1. It recorded
one writer policy update, clean verification and a second no-change
plan with separate synthetic credentials. This does not establish live
OpenBao access. No production policy changed.
