terraform {
  required_version = ">= 1.10"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }

  # Filled in from backend.hcl, which stays out of this public repo.
  backend "azurerm" {}
}

provider "azurerm" {
  # Version 5 registers nothing by default, and a new subscription does not
  # have Static Web Apps switched on yet.
  resource_providers_to_register = ["Microsoft.Web"]

  features {}
}
