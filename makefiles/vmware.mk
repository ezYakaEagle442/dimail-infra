help_vmware:
	@echo ""

init_vmware:
	#tofu -chdir=./30_vmware init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure
	terraform -chdir=./30_vmware init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init-upgrade_vmware:
	#tofu -chdir=./30_vmware init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade
	terraform -chdir=./30_vmware init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_vmware:
	#tofu -chdir=./30_vmware plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
	terraform -chdir=./30_vmware plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_vmware:
	#tofu -chdir=./30_vmware apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
	terraform -chdir=./30_vmware apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_vmware:
	#tofu -chdir=./30_vmware destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
	terraform -chdir=./30_vmware destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

#
# TF LINT
#
beauty_vmware:
	tofu fmt ./30_vmware
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
	tflint --chdir=./30_vmware --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
