include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/modules//netflow"
}

inputs = {
  enabled        = true
  server         = "192.168.10.230" # kepler LAN address; goflow2 listens there
  network_name   = "Main"
  port           = 2055
  export_version = 10
}
