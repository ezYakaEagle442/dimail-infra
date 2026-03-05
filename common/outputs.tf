variable "file_path" {
    type    = string
    default = "./mon_fichier.txt"
}

variable "template_vars" {
    type    = map(string)
    default = {}
}

resource "local_file" "output" {
    filename = var.
    content  = templatefile("${path.module}/templates/ssh_config.tftpl", var.template_vars)
}