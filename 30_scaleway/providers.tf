terraform {
  required_providers {
    scaleway = {
      source = "scaleway/scaleway"
    }
  }
  required_version = ">= 0.13"

  backend "s3" {
    key = "30_scaleway/terraform.tfstate"
  }
}

provider "scaleway" {
  zone       = "fr-par-2"
  region     = "fr-par"
}

