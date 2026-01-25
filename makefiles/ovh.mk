help_ovh:
	@echo "  init              - Do it first, initialize tofu tools."
	@echo "  plan              - Plan the changes in the OVH environment."
	@echo "  apply             - Apply the changes in the OVH environment."

init_ovh: 
	tofu -chdir=./30_vms init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure


init-upgrade_ovh: 
	tofu -chdir=./30_vms init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_ovh: 
	tofu -chdir=./30_vms plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_ovh: check
	tofu -chdir=./30_vms apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

beauty_ovh: 
	tofu fmt ./30_vms
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_vms.tfvars
	tflint --chdir=./30_vms --format=compact --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_ovh: 
	tofu -chdir=./30_vms destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
