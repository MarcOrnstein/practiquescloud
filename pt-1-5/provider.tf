# =============================================================================
# Configuració de Terraform i del proveïdor AWS
# =============================================================================
# Es fixa la versió mínima de Terraform, el proveïdor oficial d'AWS i la regió
# obtinguda de la variable var.region (mai hardcodejada).
# =============================================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Proveïdor AWS. La regió es defineix amb la variable region.
provider "aws" {
  region = var.region

  # Tags comuns aplicats automàticament a tots els recursos del projecte.
  default_tags {
    tags = {
      Project = var.project_name
      Module  = "pt-1-5"
    }
  }
}
