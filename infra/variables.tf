variable "location" {
  description = "Azure region. Only five offer Static Web Apps, and West Europe takes no new customers. Pages are served worldwide either way."
  type        = string
  default     = "eastus2"
}

variable "domain" {
  description = "Address of the blog."
  type        = string
  default     = "blog.cloufish.xyz"
}

variable "custom_domain_enabled" {
  description = "Attach the domain. Its DNS record must point to Azure first, so set this to false when building from scratch."
  type        = bool
  default     = true
}
