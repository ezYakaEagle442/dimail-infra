help_libvirt:
	@echo ""

init_libvirt:
	tofu -chdir=./30_libvirt init -reconfigure

init-upgrade_libvirt:
	tofu -chdir=./30_libvirt init -reconfigure -upgrade

plan_libvirt:
	tofu -chdir=./30_libvirt plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/libvirt.tfvars

apply_libvirt:
	tofu -chdir=./30_libvirt apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/libvirt.tfvars

destroy_libvirt:
	tofu -chdir=./30_libvirt destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/libvirt.tfvars

#
# TF LINT
#
beauty_libvirt:
	tofu fmt ./30_libvirt
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/libvirt.tfvars
	tflint --chdir=./30_libvirt --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/libvirt.tfvars

