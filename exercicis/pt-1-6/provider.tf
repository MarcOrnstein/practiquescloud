# =============================================================================
# Configuració de Terraform i dels proveïdors
# =============================================================================
# Es fixa la versió mínima de Terraform i les versions dels proveïdors:
#   - aws:    infraestructura (VPC, EC2, EIP, S3...)
#   - tls:    generació de les claus SSH (1 bastió + N privades)
#   - local:  desament de les claus .pem i del fitxer de configuració SSH
#   - random: sufix aleatori per fer únic el nom del bucket S3
# =============================================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }

    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }

    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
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
      Module  = "pt-1-6"
    }
  }
}
