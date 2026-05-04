locals {
  # https://www.ovhcloud.com/fr/public-cloud/prices/
  vm_sizes = {
    # 1 coeur, 2Go
    "small"  = "d2-2"
    # 4 coeurs, 8Go
    "normal" = "d2-8"
    # 4 coeurs, 15Go (+stockage et réseau)
    "big"    = "c2-15"
  }
}
