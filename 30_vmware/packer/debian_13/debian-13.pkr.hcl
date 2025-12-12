packer {
  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = "~> 1.0"
    }
  }
}

source "qemu" "debian" {
  # ISO Configuration
  iso_url      = var.iso_url
  iso_checksum = var.iso_checksum

  # VM Configuration
  vm_name          = "debian-13-template"
  memory           = var.vm_memory
  cpus             = var.vm_cpus
  disk_size        = var.disk_size
  disk_interface   = "virtio"
  format           = "qcow2"
  net_device       = "virtio-net"

  # QEMU Configuration
  accelerator      = var.accelerator
  qemu_binary      = var.qemu_binary
  headless         = var.headless
  display          = var.display

  # Output
  output_directory = "output-debian-13"

  # Boot Configuration
  boot_wait       = var.boot_wait
  boot_key_interval = "10ms"

  boot_command = [
    "<esc><wait>",
    "auto url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "priority=critical ",
    "locale=fr_FR.UTF-8 ",
    "console-setup/layoutcode=fr ",
    "keyboard-configuration/layoutcode=fr ",
    "netcfg/choose_interface=auto ",
    "netcfg/get_hostname=debian ",
    "netcfg/get_domain=local ",
    "debian-installer/allow_unauthenticated_ssl=true ",
    "<enter>"
  ]

  # HTTP server for preseed
  http_directory  = "http"
  http_port_min   = 8000
  http_port_max   = 9000

  # SSH Configuration
  communicator         = "ssh"
  ssh_username         = "debian"
  ssh_password         = "packer"
  ssh_timeout          = var.ssh_timeout
  ssh_wait_timeout     = var.ssh_timeout
  pause_before_connecting = "10s"
  ssh_handshake_attempts  = 100

  # Shutdown
  shutdown_command = "echo 'packer' | sudo -S shutdown -P now"

  # QEMU Args
  qemuargs = [
    ["-cpu", var.cpu_type],
    ["-smp", "cpus=${var.vm_cpus}"],
    ["-m", "${var.vm_memory}M"],
    #["-serial", "stdio"] #local console
    ["-serial", "file:build-console4.log"] # log file in build folder
  ]
}

build {
  name = "debian-13"

  sources = ["source.qemu.debian"]

  provisioner "shell" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y cloud-init",
      "dpkg -l | grep cloud-init"
    ]
  }

  # Wait for cloud-init
  provisioner "shell" {
    inline = [
      "echo 'Waiting for cloud-init to complete...'",
      "sudo cloud-init status --wait || true",
      "echo 'Installing required packages...'",
      "sudo apt-get update",
      "sudo apt-get install -y openssh-server cloud-init open-vm-tools",
      "sudo systemctl enable ssh",
      "sudo systemctl enable open-vm-tools"
    ]
  }

  # Upload cloud-init config
  provisioner "file" {
    source      = "files/cloud-init-config.yaml"
    destination = "/tmp/cloud-init-config.yaml"
  }

  # Configure cloud-init
  provisioner "shell" {
    inline = [
      "sudo mkdir -p /etc/cloud/cloud.cfg.d/",
      "sudo mv /tmp/cloud-init-config.yaml /etc/cloud/cloud.cfg.d/99-packer.cfg"
    ]
  }

  # Run update script
  provisioner "shell" {
    script = "./scripts/update.sh"
  }

  # Run cleanup script
  provisioner "shell" {
    script = "./scripts/cleanup.sh"
  }

  # Convert qcow2 to VMDK for vSphere
  post-processor "shell-local" {
    inline = [
      "cd output-debian-13",
      "qemu-img convert -f qcow2 -O vmdk -o subformat=streamOptimized debian-13-template debian-13-template.vmdk",
      "rm debian-13-template"
    ]
  }

  post-processor "manifest" {
    output     = "manifest.json"
    strip_path = true
  }

  # Shell-local post-processor to create a VMX file, needed for ovftool
  post-processor "shell-local" {
    inline = [
      "cd output-debian-13",
      "cat > debian-13-template.vmx <<EOF",
      ".encoding = \"UTF-8\"",
      "config.version = \"8\"",
      "virtualHW.version = \"14\"",
      "guestOS = \"debian10-64\"",
      "displayName = \"debian-13-template\"",
      "memsize = \"2048\"",
      "numvcpus = \"2\"",
      "scsi0.present = \"TRUE\"",
      "scsi0.virtualDev = \"lsilogic\"",
      "scsi0:0.present = \"TRUE\"",
      "scsi0:0.fileName = \"debian-13-template.vmdk\"",
      "ethernet0.present = \"TRUE\"",
      "ethernet0.virtualDev = \"vmxnet3\"",
      "ethernet0.networkName = \"VM Network\"",
      "ethernet0.addressType = \"generated\"",
      "EOF"
    ]
  }
}
