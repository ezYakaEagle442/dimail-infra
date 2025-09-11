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


# provider "openstack" {
#   auth_url    = "https://auth.cloud.ovh.net/v3/"
#   domain_name = "default"
#   region      = var.regions["main"]
#   tenant_name = var.ovh_openstack_tenant_name
#   tenant_id   = var.ovh_openstack_tenant_id
# }

# provider "ovh" {
#   endpoint = "ovh-eu"
# }

provider "scaleway" {
  zone       = "fr-par-2"
  region     = "fr-par"
#  access_key = var.scw_access_key
#  secret_key = var.scw_secret_key
}

