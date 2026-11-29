# netflow

Exports the site's flow records to a collector. One resource, one data source.

| input | meaning |
|---|---|
| `server` | collector hostname or IPv4 address |
| `network_name` | network whose traffic is exported (default `Main`) |

The export policy is fixed: IPFIX version 10, UDP 2055, 5-second batches,
template refresh 20, sampling off, automatic engine ID. Deleting this resource
does not stop export — the provider's settings resources have no delete. Set
`enabled = false` in the module when a site must stop exporting.
