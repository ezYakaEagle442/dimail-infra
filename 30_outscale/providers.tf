terraform {
  required_providers {
    outscale = {
      source  = "outscale/outscale"
      version = "1.1.3"
    }
    ovh = {
      source  = "ovh/ovh"
      version = "~> 0.51.0"
    }
  }

  backend "s3" {
    key     = "30_outscale/terraform.tfstate"
    encrypt = true
  }
}

locals {
  internal_region_split = regex("^(?<root>.*)[ab]$", var.regions["main"])
  root_region = local.internal_region_split.root
}

# le provider outscale prend les identifiants d'accès à l'API 3DS avec les variables OUTSCALE_ACCESSKEYID et OUTSCALE_ACCESSKEYID
provider "outscale" {
  region = local.root_region

  endpoints {
    api = "api.${local.root_region}.outscale.com"
  }
}

provider "ovh" {
  endpoint = "ovh-eu"
}

