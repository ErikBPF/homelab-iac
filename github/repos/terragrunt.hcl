include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//repo"
}

locals {
  kindle_release_app_id          = get_env("KINDLE_RELEASE_APP_ID", "")
  kindle_release_installation_id = get_env("KINDLE_RELEASE_INSTALLATION_ID", "")
  kindle_release_private_key_b64 = get_env("KINDLE_RELEASE_PRIVATE_KEY_B64", "")
  kindle_release_ready = alltrue([
    local.kindle_release_app_id != "",
    local.kindle_release_installation_id != "",
    local.kindle_release_private_key_b64 != "",
  ])
  # Both Docker Hub inputs are required to evaluate this unit. A failed
  # OpenBao lookup must stop Terragrunt before planning; omitting the entries
  # instead would plan away already-managed aster Actions secrets.
  dockerhub_username = regex(".+", get_env("DOCKERHUB_USERNAME", "erikbogado"))
  dockerhub_token    = regex(".+", get_env("DOCKERHUB_TOKEN"))
}

# Every active repository owned by ErikBPF. Actions token overrides preserve
# live automation capabilities; all other settings use hardened defaults.
inputs = {
  repos = {
    airflow-mcp = {
      visibility                   = "public"
      allow_auto_merge             = false
      protect_main                 = true
      required_checks              = ["test"]
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
      vulnerability_alerts         = true
    }
    agent-evals = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false # GitHub Free does not support private branch protection.
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    agent-key = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false # GitHub Free does not support private branch protection.
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    ai-server = {
      visibility   = "private"
      protect_main = false # GitHub Free does not support private branch protection.
    }
    # `fmt + clippy + test` is required so the protection block is emitted with
    # strict = true: a pull request then merges only against current main. Without
    # a required check the block is absent, and GitHub may build the PR merge ref
    # against a stale base -- which let aster's bdd backlog ratchet pass in the PR
    # and fail on main.
    aster = {
      visibility                   = "public" # Apache-2.0, published.
      allow_auto_merge             = false
      protect_main                 = true
      required_checks              = ["fmt + clippy + test"]
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    aster-smoke = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false # GitHub Free does not support private branch protection.
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    buzz-flake = {
      protect_main = true
    }
    codex-flake = {
      protect_main                 = true
      required_checks              = ["check", "package-build"]
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
    cognee-homelab = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false # GitHub Free does not support private branch protection.
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    cosmo-notes = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    datafoundation-support-scripts = {
      visibility   = "private"
      protect_main = false
    }
    deepseek-harness-flake = {
      protect_main    = true
      required_checks = ["check", "secrets"]
    }
    desktop-nixos = {
      protect_main = true
      required_checks = [
        "lint", "flake-lock", "k3s-smoke", "eval (pathfinder)",
        "eval (endeavour)", "eval (orion)", "eval (discovery)",
        "eval (kepler)", "eval (apollo)",
      ]
    }
    hermes-flake = {
      protect_main = true
      required_checks = [
        "build (x86_64-linux, ubuntu-latest)",
        "build (aarch64-linux, ubuntu-24.04-arm)",
      ]
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
    hermes-skills = {
      visibility   = "private"
      protect_main = false
    }
    ha-harness = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    home-assistant-config = {
      visibility   = "private"
      protect_main = false
    }
    homelab-gitops = {
      visibility      = "public"
      protect_main    = true
      required_checks = ["secrets"]
    }
    homelab-iac = {
      protect_main    = true
      required_checks = ["lint", "secret-scan"]
    }
    kindle-dash = {
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
      protect_main                 = true
      required_checks              = ["validate", "secrets"]
    }
    klipper-biqu = {
      visibility   = "private"
      protect_main = false
    }
    nanda_colors = {
      visibility   = "private"
      protect_main = false
    }
    nstech-dev-technical-test = {
      protect_main                 = true
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
    nstech-mdm-technical-test = {
      protect_main = true
    }
    ndc = {
      protect_main         = true
      required_checks      = ["harness", "integration", "secrets"]
      vulnerability_alerts = true
    }
    opencode-flake = {
      protect_main                 = true
      required_checks              = ["check", "package-build"]
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
    opencode-tui = {
      archived        = true
      protect_main    = true
      required_checks = ["ci", "secrets"]
    }
    renovate-config = {
      visibility                   = "private"
      protect_main                 = false
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
    romozinha = {
      visibility   = "private"
      protect_main = false
    }
    servarr = {
      visibility                   = "private"
      allow_auto_merge             = false
      protect_main                 = false
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
    }
    spicyphus = {
      protect_main = true
    }

    terraform-provider-adguardhome = {
      protect_main    = true
      required_checks = ["unit", "generated-docs"]
    }
    terraform-provider-litellm = {
      protect_main = true
    }
    terraform-provider-polaris = {
      visibility                   = "public"
      allow_auto_merge             = false
      protect_main                 = true
      required_checks              = ["unit", "generated-docs", "acceptance"]
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
      vulnerability_alerts         = true
      release_approvers            = [26701869] # ErikBPF; verified through the GitHub API.
    }
    vault = {
      visibility   = "private"
      protect_main = false
    }
    yunikorn-caravan = {
      visibility                   = "private" # Apache-2.0; publish when the source is ready.
      allow_auto_merge             = false
      protect_main                 = false # GitHub Free does not support private branch protection.
      default_workflow_permissions = "read"
      can_approve_pull_requests    = false
      vulnerability_alerts         = true
    }
    zmk-config-chary = {
      branch_pattern               = "master"
      protect_main                 = true
      default_workflow_permissions = "write"
      can_approve_pull_requests    = true
    }
  }

  # The Kindle release app's repository selection is owned in its installation
  # settings, not here: github_app_installation_repository needs a user-to-server
  # token, and keeping that credential in the apply path is what expired and
  # 401-ed every merged-main run.

  actions_secrets = merge(
    local.kindle_release_ready ? {
      kindle-release-app-id = {
        repository  = "kindle-dash"
        secret_name = "KINDLE_RELEASE_APP_ID"
        value       = local.kindle_release_app_id
      }
      kindle-release-private-key = {
        repository  = "kindle-dash"
        secret_name = "KINDLE_RELEASE_PRIVATE_KEY"
        value       = base64decode(local.kindle_release_private_key_b64)
      }
    } : {},
    {
      aster-dockerhub-username = {
        repository  = "aster"
        secret_name = "DOCKERHUB_USERNAME"
        value       = local.dockerhub_username
      }
      aster-dockerhub-token = {
        repository  = "aster"
        secret_name = "DOCKERHUB_TOKEN"
        value       = local.dockerhub_token
      }
    },
  )
}
