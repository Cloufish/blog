variable "location" {
  description = "Azure region. Only five offer Static Web Apps, and West Europe takes no new customers. Pages are served worldwide either way."
  type        = string
  default     = "eastus2"
}

variable "domain" {
  description = "Main address of the blog. www is added next to it."
  type        = string
  default     = "cloufish.xyz"
}

variable "custom_domains_enabled" {
  description = "Attach the domains. Turn on only after the www DNS record points to Azure."
  type        = bool
  default     = false
}
