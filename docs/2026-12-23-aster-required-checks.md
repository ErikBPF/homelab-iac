# aster requires its CI check on main (2026-12-23)

**Status:** in code; the `github/repos` apply that mutates the live setting is pending.
**Owner:** homelab-iac.

## What changed

`aster` set `protect_main = true` with no `required_checks`. `github/modules/repo/main.tf`
emits the `required_status_checks` block only when `required_checks` is non-empty, so the
resource rendered branch protection with **no** status checks, and the live branch reported
`GET /branches/main/protection/required_status_checks` -> `404 "Required status checks not
enabled"`. That block is also where `strict = true` lives, so the repository had lost "Require
branches to be up to date before merging" as well.

The consequence was measured. Pull request #34 changed `features/repo-setup.feature`. Its
`pull_request` run checked out a merge ref built against a stale base:

```
HEAD is now at 62219d1 Merge 91aaff793bc46ef4cefe71b0e849aa96046cb0f5 into acd9cd79a1923847d6982927585a13be2ff0edb6
```

`acd9cd79` is two commits behind `main`: the merge predates #33, which added
`tests/bdd-backlog.txt` and the `behavior_map` contract that digests it. The PR's
`cargo test --workspace` therefore had no `behavior_map` target — the name appears **0** times
across the 39 test binaries it ran — so the PR passed and `main` failed the same contract after
the merge, on a digest for the file the PR had edited.

The entry now requires the job that gates that repository:

```hcl
required_checks = ["fmt + clippy + test"]
```

`fmt + clippy + test` is the job name in `aster/.github/workflows/test.yml`. Requiring it is
what makes the module emit `strict = true`.

## Current state

In code only. The value takes effect on the next `terragrunt apply` in `github/repos`, which
writes the live branch protection and needs the GitHub credential; that apply is a live settings
mutation and has not been run.

## Consequences

- A pull request into `aster` merges only when `fmt + clippy + test` passes **and** the branch is
  up to date with `main`, so a base-relative contract can no longer be hidden by a stale merge
  ref. This is the general fix, not one specific to the bdd backlog.
- The cost is the ordinary one for strict checks: every advance of `main` requires the pull
  request to be updated before it can merge.
- The approving-review count is untouched. `required_approving_review_count` is fixed at `0` in
  the module and the fleet policy is zero approving reviews, so an automated review remains
  advisory. Changing that is a module and policy decision, not a per-repository value.

## Same hole elsewhere

The audit of the repository map found six further protected repositories with no
`required_checks` — `buzz-flake`, `nstech-dev-technical-test`, `nstech-mdm-technical-test`,
`spicyphus`, `terraform-provider-litellm`, `zmk-config-chary`. Each needs its own CI job name
verified before it can be filled in; a check that never runs would block every merge. They are
left as a follow-up rather than guessed at here.
