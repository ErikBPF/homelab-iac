resource "litellm_team" "consumer" {
  team_alias = var.metadata["consumer"]
  models     = var.models
}

resource "litellm_key" "rotation" {
  team_id               = litellm_team.consumer.id
  key_alias             = "${var.key_alias}-green"
  max_budget            = var.max_budget
  models                = var.models
  max_parallel_requests = var.max_parallel_requests
  rpm_limit             = var.rpm_limit
  tpm_limit             = var.tpm_limit
  budget_duration       = var.budget_duration
  metadata              = var.metadata
}
