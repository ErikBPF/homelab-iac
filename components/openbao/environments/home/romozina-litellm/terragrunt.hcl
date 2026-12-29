# Scheduled drift checks plan this unit. Only an operator may apply it.
include "shared" {
  path = "${get_repo_root()}/_shared/root.hcl"
}

include "component" {
  path = find_in_parent_folders("root.hcl")
}

dependency "romozina_key" {
  config_path = "../../../../litellm/environments/home/romozina-key"
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//kv-secret"
}

inputs = {
  mount         = "secret"
  name          = "home/romozina-litellm"
  data          = { ROMOZINA_LITELLM_API_KEY = dependency.romozina_key.outputs.key }
  write_version = 1
}
