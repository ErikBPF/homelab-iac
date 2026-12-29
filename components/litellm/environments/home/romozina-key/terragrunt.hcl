# Scheduled drift checks plan this unit. Only an operator may apply it.
include "shared" {
  path = "${get_repo_root()}/_shared/root.hcl"
}

include "component" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//scoped-key"
}

inputs = {
  key_alias             = "svc-homelab-iac-romozina-model-inference"
  models                = ["qwen4-basalt"]
  max_budget            = 25
  budget_duration       = "30d"
  max_parallel_requests = 1
  rpm_limit             = 20
  tpm_limit             = 1000000
  metadata = {
    consumer                    = "romozina"
    locality                    = "local"
    store_prompts_in_spend_logs = "false"
  }
}
