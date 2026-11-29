include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//netflow"
}

locals {
  fleet = jsondecode(file(find_in_parent_folders("fleet.json")))
}

inputs = {
  server       = local.fleet.hosts.kepler.ip # goflow2 listens there
  network_name = "Main"
}
