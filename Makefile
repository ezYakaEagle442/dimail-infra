default: check
init: init_$(DIMAIL_HOSTING)
plan: plan_$(DIMAIL_HOSTING)
init-upgrade: init-upgrade_$(DIMAIL_HOSTING)
beauty: beauty_$(DIMAIL_HOSTING)

init_ovh: check
	terraform -chdir=./10_backend_ovh init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure
	terraform -chdir=./20_network init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure
	terraform -chdir=./30_vms init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init_outscale: check
	terraform -chdir=./30_outscale init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure

init-upgrade_ovh: check
	terraform -chdir=./10_backend_ovh init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade
	terraform -chdir=./20_network init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade
	terraform -chdir=./30_vms init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade

init-upgrade_outscale: check
	terraform -chdir=./30_outscale init -backend-config=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/backend.tfbackend -reconfigure -upgrade


plan_ovh: plan_backend plan_network plan_vms

plan_backend: check
	terraform -chdir=./10_backend_ovh plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/10_backend.tfvars

plan_network: check
	terraform -chdir=./20_network plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/20_network.tfvars

plan_vms: check
	terraform -chdir=./30_vms plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_vms.tfvars

plan_outscale: check
	terraform -chdir=./30_outscale plan -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/outscale.tfvars

apply_backend: check
	terraform -chdir=./10_backend_ovh apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/10_backend.tfvars

apply_network: check
	terraform -chdir=./20_network apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/20_network.tfvars

apply_vms: check
	terraform -chdir=./30_vms apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_vms.tfvars

apply_outscale: check
	terraform -chdir=./30_outscale apply -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/outscale.tfvars

destroy_ovh: check
	terraform -chdir=./30_vms destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_vms.tfvars

destroy_outscale: check
	terraform -chdir=./30_outscale destroy -var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/outscale.tfvars

#
# TF LINT
#
beauty_outscale: check_beauty
	terraform fmt ./30_outscale
	terraform fmt ./env-$(DIMAIL_ENV)/outscale.tfvars
	tflint --chdir=./30_outscale --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/outscale.tfvars

beauty_ovh: beauty_backend beauty_network beauty_vms

beauty_backend: check_beauty
	terraform fmt ./10_backend_ovh
	terraform fmt ./env-$(DIMAIL_ENV)/10_backend.tfvars
	tflint --chdir=./10_backend_ovh --format=compact --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/10_backend.tfvars

beauty_network: check_beauty
	terraform fmt ./20_network
	terraform fmt ./env-$(DIMAIL_ENV)/20_network.tfvars
	tflint --chdir=./20_network --format=compact --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/20_network.tfvars

beauty_vms: check_beauty
	terraform fmt ./30_vms
	terraform fmt ./env-$(DIMAIL_ENV)/30_vms.tfvars
	tflint --chdir=./30_vms --format=compact --var-file=$(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV)/30_vms.tfvars

check:
#	@if [ "$$DIMAIL_ENV" != "ovhprod" -a "$$DIMAIL_ENV" != "ovhdev" -a "$$DIMAIL_ENV" != "osdev" -a "$$DIMAIL_ENV" != "osdev2" -a "$$DIMAIL_ENV" != "osprod" ]; then echo Tu te moques DIMAIL_ENV=$$DIMAIL_ENV n a aucun sens.; exit 1; fi
	@if [ ! -d $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV) ]; then echo Il manque le repertoire env-$$DIMAIL_ENV pour ton environnement...; exit 1; fi
	@echo Environnement : $$DIMAIL_ENV.
	@echo Env. type: $$DIMAIL_ENVTYPE.
	@echo Hoster: $$DIMAIL_HOSTING.
	@if [ "$$DIMAIL_ENVTYPE" = "prod" ]; then echo "Prod, waiting 5 seconds, please think about what you're doing..."; sleep 5; echo "Go."; fi

check_beauty: check
	@echo "pour le moment je ne sais pas m'assurer que tflint est installé"

test: python_test

python_test:
	cd 40_ansible_single/filter_plugins/ && ./run_tests.sh
