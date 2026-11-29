data "unifi_network" "this" {
  name = var.network_name
}

# The netflow setting is a site singleton: create and update both issue the
# same update call, so a first apply adopts the live settings without an
# import step.
resource "unifi_setting_netflow" "this" {
  enabled                = var.enabled
  server                 = var.server
  port                   = var.port
  version                = var.export_version
  network_ids            = [data.unifi_network.this.id]
  export_frequency       = var.export_frequency
  refresh_rate           = var.refresh_rate
  sampling_mode          = var.sampling_mode
  auto_engine_id_enabled = true
}
