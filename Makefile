%: 
#	@if [ "$$DIMAIL_ENV" != "ovhprod" -a "$$DIMAIL_ENV" != "ovhdev" -a "$$DIMAIL_ENV" != "osdev" -a "$$DIMAIL_ENV" != "osdev2" -a "$$DIMAIL_ENV" != "osprod" ]; then echo Tu te moques DIMAIL_ENV=$$DIMAIL_ENV n a aucun sens.; exit 1; fi
	@echo $$DIMAIL_CONFIG_PATH - $$DIMAIL_ENV
	@if [ ! -d $(DIMAIL_CONFIG_PATH)/env-$(DIMAIL_ENV) ]; then echo Il manque le repertoire env-$$DIMAIL_ENV pour ton environnement...; exit 1; fi
	@echo Environnement : $$DIMAIL_ENV.
	@echo Env. type: $$DIMAIL_ENVTYPE.
	@echo Hoster: $$DIMAIL_HOSTING.
	@if [ "$$DIMAIL_ENVTYPE" = "prod" ]; then echo "Prod, waiting 5 seconds, please think about what you're doing..."; sleep 5; echo "Go."; fi
	
default: 
	@echo "Usage: make <init|plan|apply|destroy|beauty|test>"

init: 
	@$(MAKE) init_$(DIMAIL_HOSTING)

init-upgrade: 
	@$(MAKE) init_$(DIMAIL_HOSTING)

plan: 
	@$(MAKE) plan_$(DIMAIL_HOSTING)

apply: 
	@$(MAKE) apply_$(DIMAIL_HOSTING)

destroy: 
	@$(MAKE) destroy_$(DIMAIL_HOSTING)

beauty: 
	@$(MAKE) beauty_$(DIMAIL_HOSTING)

test: python_test

python_test:
	cd 40_ansible_single/filter_plugins/ && ./run_tests.sh

-include $(DIMAIL_CONFIG_PATH)/makefiles/$(DIMAIL_HOSTING).mk
