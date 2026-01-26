variable "gandi_personal_access_token" {
  description = "Gandi Personal Access Token. Can be passed via TF_VAR_gandi_personal_access_token."
  type        = string
  default     = ""
}

variable "domain" {
  description = "Domain to test (zone must exist in Gandi)"
  type        = string
  default     = "centraleparissaclay.fr"
}

variable "ttl" {
  description = "TTL for the test record"
  type        = number
  default     = 300
}
