resource "vault_mount" "secret" {
  path = "secret"
  type = "kv"
  options = {
    version = "2"
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_auth_backend" "approle" {
  path = "approle"
  type = "approle"

  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_policy" "home_read" {
  name   = "home-read"
  policy = <<-EOT
    path "secret/data/home/*" {
      capabilities = ["read"]
    }
    path "secret/metadata/home/*" {
      capabilities = ["read", "list"]
    }
  EOT
}

resource "vault_policy" "github_app_management" {
  name   = "github-app-management"
  policy = <<-EOT
    path "secret/data/home/github-app-management" {
      capabilities = ["read", "patch"]
    }
  EOT
}

resource "vault_policy" "iac_writer" {
  name = "homelab-iac-ha-harness"
  policy = join("\n", [
    "path \"secret/data/home-services/ha-tts\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home-services/ha-tts\" { capabilities = [\"read\"] }",
    "path \"secret/data/home/ha-harness-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home/ha-harness-litellm\" { capabilities = [\"read\", \"update\"] }",
    "path \"secret/data/home/voice-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/data/home/romozina-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home/voice-litellm\" { capabilities = [\"read\"] }",
    "path \"secret/metadata/home/romozina-litellm\" { capabilities = [\"read\", \"update\"] }",
    "path \"secret/data/home/ocr-review-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home/ocr-review-litellm\" { capabilities = [\"read\"] }",
    "path \"secret/data/lab/cognee-litellm\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/lab/cognee-litellm\" { capabilities = [\"read\", \"update\"] }",
    "path \"secret/data/platform/authentik\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/platform/authentik\" { capabilities = [\"read\"] }",
    "path \"secret/data/iac/github\" { capabilities = [\"read\"] }",
    "path \"secret/data/iac/cloudflare\" { capabilities = [\"read\"] }",
    "path \"secret/data/iac/dockerhub\" { capabilities = [\"read\"] }",
  ])
}

resource "vault_policy" "litellm_provider" {
  name   = "svc-homelab-iac-openbao-litellm-provider"
  policy = <<-EOT
    path "secret/data/iac/litellm-provider" {
      capabilities = ["read"]
    }
    path "secret/metadata/iac/litellm-provider" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_policy" "harbor_project_iam_publisher" {
  name   = "svc-homelab-iac-openbao-harbor-project-iam-publisher"
  policy = <<-EOT
    path "secret/data/platform/harbor/project-iam-manager" {
      capabilities = ["create", "update", "read"]
    }
    path "secret/metadata/platform/harbor/project-iam-manager" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_policy" "aster_authentik_reader_publisher" {
  name   = "svc-homelab-iac-openbao-aster-authentik-reader-publisher"
  policy = <<-EOT
    path "secret/data/platform/aster/authentik-reader" {
      capabilities = ["create", "update", "read"]
    }
  EOT
}

resource "vault_policy" "aster_authentik_reader_consumer" {
  name   = "svc-homelab-gitops-openbao-aster-authentik-reader"
  policy = <<-EOT
    path "secret/data/platform/aster/authentik-reader" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_policy" "harbor_project_iam_reader" {
  name   = "svc-homelab-iac-openbao-harbor-project-iam-reader"
  policy = <<-EOT
    path "secret/data/platform/harbor/project-iam-manager" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_policy" "eso" {
  name   = "eso"
  policy = <<-EOT
    path "secret/data/lab/*" {
      capabilities = ["read"]
    }
    path "secret/metadata/lab/*" {
      capabilities = ["read", "list"]
    }
    path "secret/data/shared/*" {
      capabilities = ["read"]
    }
  EOT
}

locals {
  gitops_eso_lanes = {
    platform      = "platform/*"
    homelab       = "lab/*"
    home-services = "home-services/*"
  }
  harbor_reader_consumers = toset(["challenger", "discovery", "endeavour", "kepler"])
  erik_user_hosts         = toset(["endeavour", "kepler"])
}

resource "vault_policy" "harbor_fleet_readers_publisher" {
  name = "svc-homelab-iac-openbao-harbor-fleet-readers-publisher"
  policy = join("\n", [
    "path \"secret/data/fleet/harbor/readers/*\" { capabilities = [\"create\", \"update\", \"read\", \"delete\"] }",
    "path \"secret/metadata/fleet/harbor/readers/*\" { capabilities = [\"read\", \"delete\"] }",
    "path \"secret/data/home/cognee-harbor-publisher\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home/cognee-harbor-publisher\" { capabilities = [\"read\"] }",
    "path \"secret/data/home/ha-harness-harbor-publisher\" { capabilities = [\"create\", \"update\", \"read\"] }",
    "path \"secret/metadata/home/ha-harness-harbor-publisher\" { capabilities = [\"read\"] }",
  ])
}

resource "vault_policy" "harbor_fleet_reader" {
  for_each = local.harbor_reader_consumers
  name     = "svc-desktop-nixos-${each.key}-harbor-reader"
  policy   = <<-EOT
    path "secret/data/fleet/harbor/readers/${each.key}" {
      capabilities = ["read"]
    }
  EOT
}

# Per-host reader for Erik's own secrets. Runtime values live under
# secret/users/erik; the host AppRole can also read the shared GitHub token.
# No home/* access, no SSH key material, and no write capability.
resource "vault_policy" "erik_user" {
  for_each = local.erik_user_hosts
  name     = "svc-desktop-nixos-${each.key}-erik-reader"
  policy   = <<-EOT
    path "secret/data/users/erik/*" {
      capabilities = ["read"]
    }
    path "secret/metadata/users/erik/*" {
      capabilities = ["read", "list"]
    }
    path "secret/data/iac/github" {
      capabilities = ["read"]
    }
  EOT
}

# The workstation shell (SecretSpec) and the iac provider both resolve the
# GitHub token from one OpenBao entry. Read-only: the value is written and
# rotated out of band, never from a repo or a Terraform variable.
resource "vault_policy" "github_token_reader" {
  name   = "svc-desktop-nixos-endeavour-github-token-reader"
  policy = <<-EOT
    path "secret/data/iac/github" {
      capabilities = ["read"]
    }
  EOT
}

# The /cr flow on endeavour resolves its LiteLLM review key through the same
# SecretSpec AppRole that already reads the GitHub token: one login, two
# read-only boundaries. The GitHub policy keeps its name; this one names the
# model-inference boundary explicitly.
resource "vault_policy" "endeavour_model_inference_reader" {
  name   = "svc-desktop-nixos-endeavour-model-inference-reader"
  policy = <<-EOT
    path "secret/data/home/ocr-review-litellm" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_policy" "gitops_lane" {
  for_each = local.gitops_eso_lanes
  name     = "eso-${each.key}"
  policy   = <<-EOT
    path "secret/data/${each.value}" {
      capabilities = ["read"]
    }
    path "secret/metadata/${each.value}" {
      capabilities = ["read", "list"]
    }
  EOT
}

resource "vault_policy" "wazuh_agent" {
  name   = "wazuh-agent"
  policy = <<-EOT
    path "secret/data/platform/wazuh/wazuh-authd-pass" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_approle_auth_backend_role" "vault_agent" {
  backend        = vault_auth_backend.approle.path
  role_name      = "vault-agent"
  bind_secret_id = true
  token_policies = ["discord-read", "home-read", "kindle-release-read", "github-app-management"]
  token_ttl      = 3600
  token_max_ttl  = 14400
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "iac_writer" {
  backend        = vault_auth_backend.approle.path
  role_name      = "homelab-iac-ha-harness"
  bind_secret_id = true
  token_policies = ["homelab-iac-ha-harness"]
  token_ttl      = 3600
  token_max_ttl  = 14400
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "litellm_provider" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-iac-openbao-litellm-provider"
  bind_secret_id = true
  token_policies = [vault_policy.litellm_provider.name]
  token_ttl      = 1800
  token_max_ttl  = 3600
  secret_id_ttl  = 2592000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "harbor_project_iam_reader" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-iac-openbao-harbor-project-iam-reader"
  bind_secret_id = true
  token_policies = [vault_policy.harbor_project_iam_reader.name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "harbor_project_iam_publisher" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-iac-openbao-harbor-project-iam-publisher"
  bind_secret_id = true
  token_policies = [vault_policy.harbor_project_iam_publisher.name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "aster_authentik_reader_publisher" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-iac-openbao-aster-authentik-reader-publisher"
  bind_secret_id = true
  token_policies = [vault_policy.aster_authentik_reader_publisher.name]
  token_ttl      = 300
  token_max_ttl  = 300
  # One-time token handoff; issue a fresh SecretID for later rotations.
  secret_id_ttl = 86400
  token_type    = "default"
}

resource "vault_approle_auth_backend_role" "aster_authentik_reader_consumer" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-gitops-openbao-aster-authentik-reader"
  bind_secret_id = true
  token_policies = [vault_policy.aster_authentik_reader_consumer.name]
  token_ttl      = 1200
  token_max_ttl  = 3600
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "harbor_fleet_readers_publisher" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-homelab-iac-openbao-harbor-fleet-readers-publisher"
  bind_secret_id = true
  token_policies = [vault_policy.harbor_fleet_readers_publisher.name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "harbor_fleet_reader" {
  for_each       = local.harbor_reader_consumers
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-desktop-nixos-${each.key}-harbor-reader"
  bind_secret_id = true
  token_policies = [vault_policy.harbor_fleet_reader[each.key].name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "erik_user" {
  for_each       = local.erik_user_hosts
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-desktop-nixos-${each.key}-erik-reader"
  bind_secret_id = true
  token_policies = [vault_policy.erik_user[each.key].name]
  token_ttl      = 600
  token_max_ttl  = 3600
  secret_id_ttl  = 2592000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "github_token_reader" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-desktop-nixos-endeavour-github-token-reader"
  bind_secret_id = true
  token_policies = [vault_policy.github_token_reader.name, vault_policy.endeavour_model_inference_reader.name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "challenger_github_token_reader" {
  backend        = vault_auth_backend.approle.path
  role_name      = "svc-desktop-nixos-challenger-github-token-reader"
  bind_secret_id = true
  token_policies = [vault_policy.github_token_reader.name, vault_policy.endeavour_model_inference_reader.name]
  token_ttl      = 300
  token_max_ttl  = 300
  secret_id_ttl  = 7776000
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "eso" {
  backend        = vault_auth_backend.approle.path
  role_name      = "eso"
  bind_secret_id = true
  token_policies = ["eso"]
  token_ttl      = 1200
  token_max_ttl  = 3600
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "gitops_lane" {
  for_each       = local.gitops_eso_lanes
  backend        = vault_auth_backend.approle.path
  role_name      = "eso-${each.key}"
  bind_secret_id = true
  token_policies = [vault_policy.gitops_lane[each.key].name]
  token_ttl      = 1200
  token_max_ttl  = 3600
  token_type     = "default"
}

resource "vault_approle_auth_backend_role" "wazuh_agent" {
  backend        = vault_auth_backend.approle.path
  role_name      = "wazuh-agent"
  bind_secret_id = true
  token_policies = [vault_policy.wazuh_agent.name]
  token_ttl      = 3600
  token_max_ttl  = 14400
  token_type     = "default"
}
