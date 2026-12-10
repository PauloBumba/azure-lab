terraform {
  required_version = ">= 1.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}

  # Autenticação via `az login` / ARM_* env vars / managed identity.
  # Nunca coloque credenciais no tfvars.
}
