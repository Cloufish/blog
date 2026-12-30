resource "azurerm_resource_group" "blog" {
  name     = "rg-blog"
  location = var.location
}

resource "azurerm_static_web_app" "blog" {
  name                = "swa-blog"
  resource_group_name = azurerm_resource_group.blog.name
  location            = azurerm_resource_group.blog.location

  sku_tier = "Free"
  sku_size = "Free"

  preview_environments_enabled = false

  lifecycle {
    # GitHub Actions deploys set these in Azure.
    ignore_changes = [repository_branch, repository_url]
  }
}

resource "azurerm_static_web_app_custom_domain" "www" {
  count = var.custom_domains_enabled ? 1 : 0

  static_web_app_id = azurerm_static_web_app.blog.id
  domain_name       = "www.${var.domain}"
  validation_type   = "cname-delegation"
}

resource "azurerm_static_web_app_custom_domain" "apex" {
  count = var.custom_domains_enabled ? 1 : 0

  static_web_app_id = azurerm_static_web_app.blog.id
  domain_name       = var.domain
  validation_type   = "dns-txt-token"
}
