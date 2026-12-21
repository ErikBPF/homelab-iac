# Stateless renderer. Aster validates this artifact against its actual inventory.
variable "revision" {
  type     = string
  nullable = false
  validation {
    condition     = can(regex("^[a-zA-Z0-9._:-]{1,128}$", var.revision))
    error_message = "Invalid Aster revision."
  }
}

variable "models" {
  type = map(object({
    model     = string
    base_url  = string
    token_env = string
  }))
  nullable = false
  validation {
    condition = alltrue([for id, m in var.models :
      can(regex("^[a-zA-Z0-9_-]{1,64}$", id)) &&
      can(regex("^[a-zA-Z0-9._:/-]{1,128}$", m.model)) &&
      length(m.base_url) <= 2048 &&
      can(regex("^https://[a-z0-9-]+([.][a-z0-9-]+)*(:[1-9][0-9]{0,4})?(/v1)?$", m.base_url)) &&
      alltrue([for port in regexall(":([0-9]+)", m.base_url) :
        tonumber(port[0]) <= 65535 && port[0] != "443"
      ]) &&
      can(regex("^ASTER_AI_TOKEN_[A-Z0-9_]+$", m.token_env))
    ])
    error_message = "Invalid Aster model ID, name, HTTPS origin or token reference."
  }
}

variable "groups" {
  type = map(object({
    profile  = string
    catalogs = list(string)
    compute  = list(object({ catalog = string, engine = string }))
    ai       = list(object({ model = string, action = string }))
  }))
  nullable = false
  validation {
    condition = alltrue([for id, g in var.groups :
      can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", id)) &&
      contains(["user", "admin"], g.profile) &&
      length(distinct(g.catalogs)) == length(g.catalogs) &&
      length(distinct(g.compute)) == length(g.compute) &&
      length(distinct(g.ai)) == length(g.ai) &&
      alltrue([for c in g.catalogs : can(regex("^[a-zA-Z0-9._:-]{1,128}$", c))]) &&
      alltrue([for pair in g.compute :
        contains(g.catalogs, pair.catalog) && can(regex("^[a-zA-Z0-9._:-]{1,128}$", pair.engine))
      ]) &&
      alltrue([for pair in g.ai : contains(["chat", "generate_sql"], pair.action)])
    ])
    error_message = "Invalid Aster group or grant. Use stable group UUIDs and unique, visible targets."
  }
}

locals {
  policy = jsonencode({
    version  = 1
    revision = var.revision
    models   = var.models
    groups = { for id, g in var.groups : id => {
      profile  = g.profile
      catalogs = sort(g.catalogs)
      compute  = [for s in sort([for pair in g.compute : jsonencode(pair)]) : jsondecode(s)]
      ai       = [for s in sort([for pair in g.ai : jsonencode(pair)]) : jsondecode(s)]
    } }
  })
}

output "policy" {
  value = local.policy
  precondition {
    condition     = alltrue(flatten([for g in var.groups : [for pair in g.ai : contains(keys(var.models), pair.model)]]))
    error_message = "Invalid Aster model reference."
  }
}

output "sha256" {
  value = sha256(local.policy)
}
