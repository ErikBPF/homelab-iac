# GitHub repo settings as IaC — `github/` component

**Status:** Implemented for all 27 active owned repositories on 2026-07-22.
**Date:** 2026-07-08; fleet hardening expanded 2026-07-22

## Why

The desktop-nixos flake-input repos (`codex-flake`, `opencode-flake`, and
`hermes-flake`) each run a scheduled "auto-update" lane: bump the upstream
version → open a PR → enable auto-merge. On 2026-07-08 the codex and opencode
lanes were failing, in two stages, both caused by **repo settings that had
drifted off out-of-band** (not code):

1. `GitHub Actions is not permitted to create or approve pull requests.` — the
   *Allow GitHub Actions to create and approve pull requests* toggle
   (`can_approve_pull_request_reviews`) was OFF, so `create-pull-request` was
   denied.
2. `GraphQL: Auto merge is not allowed for this repository` — `allow_auto_merge`
   was OFF, so `gh pr merge --auto` failed even after the PR was created.

Both were fixed live via the REST API to unblock CI. This component codifies
them so they **cannot silently drift off again** — a repo-settings toggle in a
web UI is exactly the kind of state that belongs in IaC.

(The parallel hermes-flake failure was a code bug in its updater's version
regex, fixed in that repo — out of scope here.)

## What it manages

`github/` follows the same shape as `cloudflare/`: a `root.hcl` that generates
the provider + encrypted S3/MinIO state, a reusable module under
`modules/repo/`, and one unit `repos/` that instantiates it over a map.

Per repo, three resources:

| Resource | Owns | Fixes |
|---|---|---|
| `github_workflow_repository_permissions` | `default_workflow_permissions` (write) + `can_approve_pull_request_reviews` (true) | break #1 |
| `github_repository` | `allow_auto_merge` + merge-strategy surface | break #2 |
| `github_actions_repository_permissions` | `allowed_actions` (all) | — |

`github_repository` carries `prevent_destroy` + `archive_on_destroy` (never
delete a repo from a stray destroy) and `ignore_changes` on
description/topics/issue-wiki-project-download toggles — this component owns
**only** the merge/auto-merge/permission surface, not repo features.

Branch protection is enabled on every public repository: administrators are
enforced, force-push and deletion are disabled, conversations must resolve,
and proven CI checks remain required. GitHub Free does not offer branch
protection for private repositories; those are explicitly marked unsupported
while still receiving merge-strategy and Actions-permission hardening.
`required_checks` are recorded in the map for when it is turned on.

### NDC onboarding (2026-09-09)

`ndc` is imported into the shared state and uses the public-repository defaults.
Its `main` branch requires a PR, resolved conversations, and up-to-date passing
`harness`, `integration`, and `secrets` checks, including for administrators.
The fleet policy requires zero approving reviews; force-push and deletion are
blocked. Squash-only merging, auto-merge, and merged-branch cleanup are enabled;
Actions defaults remain read-only with PR creation/approval disabled.

`vulnerability_alerts = true` enables Dependabot alerts through the dedicated
`github_repository_vulnerability_alerts` resource. Omit this input to leave
another repository's alert policy unmanaged. Existing secret scanning and push
protection remain enabled. Applied with an NDC-only plan; other fleet resources
were outside this rollout.

## Auth

Provider reads `GITHUB_TOKEN` + `GITHUB_OWNER` from the shell (`.env` via
dotenv), same pattern as `CLOUDFLARE_API_TOKEN`. See `.env.example`. Token
needs Administration:RW + Actions:RW on the three repos.

## Migration — import current state (zero-diff)

Validated locally against live GitHub with a local backend: the seeded map
mirrors current settings, so the import changes nothing real.

```
Plan: 9 to import, 0 to add, 3 to change, 0 to destroy.
```

The "3 to change" are `github_repository` gaining two **TF-only** meta
attributes (`archive_on_destroy`, `ignore_vulnerability_alerts_during_read`) —
neither writes to the GitHub API. No settings change.

Steps (from the devenv shell, after adding `GITHUB_TOKEN`/`GITHUB_OWNER` to
`.env`):

1. In `github/repos/terragrunt.hcl`, flip the `imports` generate block to
   `disable = false`.
2. `cd github/repos && terragrunt init`
3. `terragrunt plan` — confirm `9 to import, 0 to add, 3 to change, 0 to destroy`
   and **no** attribute `->` diffs.
4. `terragrunt apply`
5. Flip `disable = true` again, commit (the imports block is a one-time tool).

Rollback: the import only writes state; to abandon, delete the
`github/repos/terraform.tfstate` object from MinIO — no repo settings were
changed.

## After migration

Repo settings drift is now caught by the same `bin/drift-check.sh` sweep that
covers the other components. To onboard another repo: add a key to the `repos`
map (defaults encode the fleet norm), re-enable imports for that key, plan,
apply.

### aster onboarding (2026-09-17)

`aster` (the git-backed SQL notebook platform) is a new private repository, so
it uses the least-privilege private preset — auto-merge off, read-only workflow
token, no PR approval, `protect_main = false` because GitHub Free does not
support branch protection on private repositories. There was no live repository
to import, so no import block was needed: a **targeted**
`terragrunt apply -target='github_repository.this["aster"]'` (plus the two
permission resources) created the three resources and nothing else. The
untargeted plan carried unrelated drift in `agentmemory`, `sail`, `sail-dev`,
`zmk-config-chary`, `desktop-nixos` and `homelab-iac` itself and was deliberately
not applied. `tests/github-hardening-contract.bats` gained `aster` in its
catalogue and its private-repo count moved 16 → 17; all seven tests pass.

### aster-smoke onboarding (2026-09-23)

`aster-smoke` is the disposable private repository reserved as the live GitHub
fixture for Aster's team Git Sync acceptance (`just github-sync-validation`).
It uses the same least-privilege private preset as `aster` — auto-merge off,
read-only workflow token, no PR approval, `protect_main = false`. It has no
committed content; the plan requires a separate scoped App installation and
runtime secret before any live push, so provisioning the repository itself
grants no Aster authority. Create it with a targeted
`terragrunt apply -target='github_repository.this["aster-smoke"]'` plus the two
permission resources. `tests/github-hardening-contract.bats` gained
`aster-smoke` in its catalogue and its private-repo count moved 17 → 18.

### Amendment (2026-10-26): `aster` and `homelab-gitops` are public

`aster` is published under Apache-2.0, not a private repository. Its entry is
now `visibility = "public"` with `protect_main = true` (public repositories get
branch protection on the Free plan); the least-privilege Actions overrides stay.
`homelab-gitops` is public for the same reason. Both live repositories were
already public, so this is code-only: the plan no longer carries a visibility
flip, and the private-repo count in `tests/github-hardening-contract.bats` is 16.

### Amendment (2026-11-03): retire `agentmemory`, `sail` and `sail-dev`

All three repositories were deleted on GitHub, so `github/repos` failed every
drift check: the Actions-permissions read returns 404 for a missing repository
and `bin/drift-check.sh` exits 1, which leaves
`homelab-iac-drift.service` failed on discovery. The entries are removed from
`github/repos/terragrunt.hcl` and `tests/github-hardening-contract.bats` now
declares 33 repositories and a private-repo count of 15 (was 16).

Removing a map key does not remove the resource from the MinIO state, and plan
refreshes orphaned instances before destroying them, which re-issues the same
Actions-permissions 404. The retired instances were removed from state with
`terragrunt state rm` on discovery before the pruned plan ran: the repository,
Actions-permission, workflow-permission and branch-protection instances of all
three keys, 11 addresses in total. `state rm` is a one-time operator action; the
catalogue change itself is code-only. A state backup from before the removal
remains at `/var/lib/homelab-iac-drift/github-repos-state-backup.json`.

### Amendment (2026-12-16): `aster` Docker Hub release secrets

`github/repos` now publishes `DOCKERHUB_USERNAME` (`erikbogado` by default) and
`DOCKERHUB_TOKEN` as Actions secrets on `aster` for its release workflow, which
publishes the Docker Hub image and the OCI Helm chart on `v*` tags. The account
is `https://app.docker.com/accounts/erikbogado`; use a Docker Hub personal
access token with write access.

`DOCKERHUB_TOKEN` lives in OpenBao `secret/iac/dockerhub` field `token`, never
`.env.sops`: the `homelab-iac-ha-harness` policy grants read, SecretSpec
resolves it in the devenv shell, and the discovery merged-main apply resolves
it in its provider environment. `DOCKERHUB_USERNAME` defaults to `erikbogado`.
Both are required when `github/repos` evaluates; a missing or empty token
fails the Terragrunt unit before planning so already-managed `aster` secrets
cannot be planned away. Apply the normal `github/repos` unit. The
`github_actions_secret` resources keep `ignore_changes = [value]`, so an
imported value is never rewritten by a later plan; rotate explicitly with
`-replace`.
