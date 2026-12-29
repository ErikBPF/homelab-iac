include "shared" {
  path = "${get_repo_root()}/_shared/root.hcl"
}

include "component" {
  path = find_in_parent_folders("root.hcl")
}

# Use terragrunt plan -out=/absolute/path/grants.tfplan, then terragrunt apply /absolute/path/grants.tfplan.
terraform {
  before_hook "require_import" {
    commands = ["apply"]
    execute  = concat(["python3", "require_import.py"], get_terraform_cli_args())
  }
}
