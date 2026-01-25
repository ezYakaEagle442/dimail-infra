help_outscale:
	@echo ""

init_outscale:
	tofu -chdir=./30_outscale init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init-upgrade_outscale:
	tofu -chdir=./30_outscale init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

plan_outscale:
	tofu -chdir=./30_outscale plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

apply_outscale:
	tofu -chdir=./30_outscale apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

destroy_outscale:
	tofu -chdir=./30_outscale destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

#
# TF LINT
#
beauty_outscale:
	tofu fmt ./30_outscale
	tofu fmt $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/outscale.tfvars
	tflint --chdir=./30_outscale --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/architecture.tfvars

