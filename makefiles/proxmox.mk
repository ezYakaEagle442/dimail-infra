help_proxmox:
	@echo ""

init_proxmox:
	tofu -chdir=./30_proxmox init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init-upgrade_proxmox:
	tofu -chdir=./30_proxmox init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_proxmox:
	tofu -chdir=./30_proxmox plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_proxmox:
	tofu -chdir=./30_proxmox apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_proxmox:
	tofu -chdir=./30_proxmox destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

#
# TF LINT
#
beauty_proxmox:
	tofu fmt ./30_proxmox
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
	tflint --chdir=./30_proxmox --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

