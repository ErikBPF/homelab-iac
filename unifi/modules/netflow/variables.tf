variable "server" {
  type        = string
  description = "Collector hostname or IPv4 address."
}

variable "network_name" {
  type        = string
  default     = "Main"
  description = "Network whose traffic is exported. The controller requires at least one."
}
