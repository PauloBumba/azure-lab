# make help
AZURE_RG ?= lab-rg
AZURE_LOCATION ?= brazilsouth
MON_VM ?= labadmin@10.50.0.10   # ajuste p/ IP real do mon-prometheus (ver hosts.ini)

.PHONY: help vms sizes gen-monitoring tf-init tf-plan tf-apply ansible monitor-deploy monitor-up monitor-down monitor-status status costs

help: ## Mostra esta ajuda
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-15s %s\n", $$1, $$2}'

vms: ## Lista VMs do resource group
	az vm list -g $(AZURE_RG) -d \
	  --query '[].{Name:name, Power:powerState, Priv:privateIps, Pub:publicIps}' -o table

start: ## Liga todas as VMs do lab
	az vm start -g $(AZURE_RG) -n $$(az vm list -g $(AZURE_RG) --query '[].name' -o tsv)

stop: ## Desliga todas as VMs do lab (para custos pararem de compute)
	az vm deallocate -g $(AZURE_RG) -n $$(az vm list -g $(AZURE_RG) --query '[].name' -o tsv)

gen-monitoring: ## Gera prometheus.yml a partir do inventory
	./scripts/gen-monitoring.sh

tf-init: ## terraform init
	cd terraform && terraform init

tf-plan: ## terraform plan
	cd terraform && terraform plan

tf-apply: ## terraform apply
	cd terraform && terraform apply

ansible: ## Roda playbook principal (gera hosts.ini antes)
	./scripts/gen-inventory.sh
	cd ansible && ansible-playbook -i inventory/hosts.ini playbooks/site.yml

monitor-deploy: gen-monitoring ## Gera prometheus.yml e copia monitoring/ p/ mon-prometheus
	./scripts/gen-monitoring.sh
	rsync -az --delete monitoring/ $(MON_VM):/opt/monitoring/
	ssh $(MON_VM) 'cd /opt/monitoring && docker compose up -d'

monitor-up: monitor-deploy ## Publica e sobe Prometheus + Grafana na VM

monitor-down: ## Derruba Prometheus + Grafana na VM
	ssh $(MON_VM) 'cd /opt/monitoring && docker compose down'

monitor-status: ## Estado dos containers de monitoramento
	ssh $(MON_VM) 'cd /opt/monitoring && docker compose ps'

status: ## Estado das VMs
	$(MAKE) vms

costs: ## Estimativa de custo do resource group (Cost Management)
	az consumption usage list --start-date $$(date -d '-30 days' +%F) --end-date $$(date +%F) \
	  --query "[?contains(instanceName,'$(AZURE_RG)') || contains(resourceGroup,'$(AZURE_RG)')].{Resource:resourceName, Cost:pretaxCost}" \
	  -o table 2>/dev/null || echo "Cost Management requer billing API habilitada"
