variable "enabled" {
  type        = bool
  default     = true
  description = "Whether the gateway exports NetFlow/IPFIX records."
}

variable "server" {
  type        = string
  description = "Collector hostname or IPv4 address."
}

variable "port" {
  type        = number
  default     = 2055
  description = "Collector UDP port."
}

variable "export_version" {
  type        = number
  default     = 10
  description = "Export protocol version: 5, 9 or 10 (IPFIX)."
}

variable "network_name" {
  type        = string
  default     = "Main"
  description = "Network whose traffic is exported. The controller requires at least one."
}

variable "export_frequency" {
  type        = number
  default     = 5
  description = "Export interval in seconds."
}

variable "refresh_rate" {
  type        = number
  default     = 20
  description = "Template refresh rate as interpreted by the controller."
}

variable "sampling_mode" {
  type        = string
  default     = "off"
  description = "Sampling mode: off, hash, random or deterministic."
}
