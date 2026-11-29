data "unifi_network" "this" {
  name = var.network_name
}

# The netflow setting is a site singleton: create and update both issue the
# same update call, so a first apply adopts the live settings without an
# import step. Deleting the resource is a no-op; set enabled = false to stop
# export, which is why the policy below is fixed rather than variable.
resource "unifi_setting_netflow" "this" {
  enabled                = true
  server                 = var.server
  port                   = 2055
  version                = 10
  network_ids            = [data.unifi_network.this.id]
  export_frequency       = 5
  refresh_rate           = 20
  sampling_mode          = "off"
  auto_engine_id_enabled = true
}
