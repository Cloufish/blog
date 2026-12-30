variable "location" {
  description = "Azure region. Static Web Apps is only offered in a few."
  type        = string
  default     = "westeurope"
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
