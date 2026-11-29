include "shared" {
  path = "${get_repo_root()}/_shared/root.hcl"
}

include "component" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//model"
}

locals {
  manifest = jsondecode(file("${get_terragrunt_dir()}/models.json"))
}

dependency "ha_tts" {
  config_path = "../../../../openbao/environments/home/ha-tts"
  # Offline catalog rendering must never read a real inference credential.
  skip_outputs                            = get_terraform_command() == "render"
  mock_outputs                            = { backend_key = "contract-only-not-a-credential" }
  mock_outputs_allowed_terraform_commands = ["render"]
}

inputs = {
  models                 = local.manifest.models
  model_api_keys         = { "tts-pt-br" = dependency.ha_tts.outputs.backend_key }
  yaml_model_list_cutoff = true
}
