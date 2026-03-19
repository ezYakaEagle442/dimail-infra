help_scaleway:
	@echo ""

init_scaleway:
	tofu -chdir=./30_scaleway init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init-upgrade_scaleway:
	tofu -chdir=./30_scaleway init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_scaleway:
	tofu -chdir=./30_scaleway plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_scaleway:
	tofu -chdir=./30_scaleway apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_scaleway:
	tofu -chdir=./30_scaleway destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

#
# TF LINT
#
beauty_scaleway:
	tofu fmt ./30_scaleway
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/scaleway.tfvars
	tflint --chdir=./30_scaleway --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/scaleway.tfvars

