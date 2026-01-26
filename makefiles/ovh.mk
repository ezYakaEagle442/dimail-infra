help_ovh:
	@echo "  init              - Do it first, initialize tofu tools."
	@echo "  plan              - Plan the changes in the OVH environment."
	@echo "  apply             - Apply the changes in the OVH environment."

init_ovh: 
	tofu -chdir=./30_ovh init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure


init-upgrade_ovh: 
	tofu -chdir=./30_ovh init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_ovh: 
	tofu -chdir=./30_ovh plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_ovh: check
	tofu -chdir=./30_ovh apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

beauty_ovh: 
	tofu fmt ./30_ovh
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_ovh.tfvars
	tflint --chdir=./30_ovh --format=compact --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_ovh: 
	tofu -chdir=./30_ovh destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars
