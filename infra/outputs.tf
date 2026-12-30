output "default_host_name" {
  description = "Azure's own address for the site. Both DNS records point here."
  value       = azurerm_static_web_app.blog.default_host_name
}

output "deployment_token" {
  description = "Lets GitHub Actions deploy. Goes straight into a GitHub secret."
  value       = azurerm_static_web_app.blog.api_key
  sensitive   = true
}

output "apex_validation_token" {
  description = "Value of the TXT record that proves you own the domain."
  value       = one(azurerm_static_web_app_custom_domain.apex[*].validation_token)
}
