# Voice history database bootstrap

This operator-only unit provisions the database credentials. It remains outside
unattended drift and apply. The home-services ESO policy reads only its own
lane. The recovery key lives outside all declared cluster lanes. No changes to
standing writer permissions are required.

## Provisioning order

1. Verify the effective cluster identities cannot read
   `secret/data/recovery/ha-history`. The runtime document is at
   `secret/data/home-services/ha-history`. Use a short-lived operator token
   with create and read access on those two exact KV v2 paths. Do not grant
   delete, update or wildcard access. Never log values or put them in argv.
2. Run `components/openbao/scripts/history-escrow.py --apply` with the token
   on stdin and stdout piped privately into `TF_VAR_history_backup_recipient`.
   The program generates a dedicated OpenPGP encryption key in a temporary
   memory-backed directory only if the recovery path is absent. It writes
   a create-only document, reads it back, checks the public recipient and
   decrypts a random challenge using a fresh keyring. Reruns verify the same
   key. Stop on any error. Never pass the private key to OpenTofu or ESO.
3. From `components/openbao/environments/home/ha-history`, use the normal
   encrypted Terragrunt backend and the ephemeral `VAULT_TOKEN` input. Review
   a saved plan for two passwords, an ECDSA key, a server certificate and one
   KV v2 document. Apply only the approved plan. Require a clean follow-up
   plan and remove the operator handoff. The script does not configure
   the backend or automatically apply infrastructure.
4. Release the separate GitOps database only after provisioning. Verify ESO
   readiness, TLS, an encrypted backup and isolated recovery. Leave recording
   disabled. The database release contains no HA sender or receiver.

## Recovery

The one-year certificate pins `postgres.ha-history.svc`. Arrange renewal
before expiry. For rotation, obtain separate authorization and use the
inspected current KV version for a reviewed CAS update. Coordinate role
password changes and pod restart with ESO refresh. Re-test recovery.
Preserve the recovery document for every unexpired dump. Restoring OpenBao
is a dependency for database recovery. Never rotate by destroying the unit.
Withhold GitOps deployment on failure.

## Evidence

The initial provider resource overwrote a disposable marker despite zero
CAS. The revised endpoint sends the full KV v2 envelope. A separate read
checks the six values and fails on unexpected changes. Run
`bash tests/history-openbao.sh` with Linux user namespaces, OpenBao,
OpenTofu, Python, GnuPG, jq and OpenSSL. The isolated drill checks escrow,
reuse, rejection of an existing version, preservation of the original marker
value by inspection, fresh creation and an empty repeat plan. No live
credentials or operator session are used by the test.
