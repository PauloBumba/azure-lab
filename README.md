# Infra Lab — Azure + Automação

Quarto lab da série — mesmo desenho do
[proxmox-lab](https://github.com/PauloBumba/proxmox-lab),
[vmware-lab](https://github.com/PauloBumba/vmware-lab) e
[aws-lab](https://github.com/PauloBumba/aws-lab), rodando em Azure.

## Arquitetura

```
Azure Subscription
└── Resource Group lab-rg
    └── VNet 10.0.0.0/16
        ├── snet-management 10.10.0.0/24
        ├── snet-servers    10.20.0.0/24   <- srv-linux-01/02
        ├── snet-databases  10.30.0.0/24   <- db-postgres-01/02
        ├── snet-windows    10.40.0.0/24   <- win-dc-01/02 (Fase 6)
        └── snet-monitor    10.50.0.0/24   <- mon-prometheus/zabbix/wazuh
```

## Quickstart

```bash
az login
cd terraform && cp terraform.tfvars.example terraform.tfvars && terraform init && terraform apply
cd .. && ./scripts/gen-inventory.sh && cd ansible && ansible-playbook -i inventory/hosts.ini playbooks/site.yml
```

## Roadmap

1. **Fase 1** — VNet + subnets + 6 VMs Linux no ar
2. **Fase 2** — Ansible: base_linux + PostgreSQL primário/réplica
3. **Fase 3** — Rede: NSGs finos, Azure DNS privado, peering se multi-VNet
4. **Fase 4** — Backup: Azure Backup / snapshots
5. **Fase 5** — Monitoring: Prometheus + Grafana + Zabbix + Wazuh
6. **Fase 6** — Windows: Server 2022 + AD DS via scripts/WinRM

## Aviso de custo

~US$120/mês ligado 24/7. `make stop` para economizar compute.
