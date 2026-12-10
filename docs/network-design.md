# Desenho de Rede — Lab Empresarial (Azure)

## Topologia

```
Internet
   │
   └── VNet 10.0.0.0/16
        ├── snet-management 10.10.0.0/24  (NSG próprio)
        ├── snet-servers    10.20.0.0/24  <- srv-linux-01/02
        ├── snet-databases  10.30.0.0/24  <- db-postgres-01/02
        ├── snet-windows    10.40.0.0/24  <- win-dc-01/02, win-dfs-01 (Fase 6)
        └── snet-monitor    10.50.0.0/24  <- mon-prometheus/zabbix/wazuh
```

Os "segmentos" fazem o papel das VLANs: subnets separadas + NSG por
segmento + tráfego interno liberado só dentro da VNet.

## Equivalências Proxmox/VMware/AWS → Azure

| Conceito        | VMware/Proxmox              | AWS                     | Azure                          |
|-----------------|-----------------------------|-------------------------|--------------------------------|
| Segmento/VLAN   | port group/vlan-aware       | subnet + RT + SG        | subnet + NSG                   |
| Firewall        | CHR/SG                      | Security Group          | NSG                            |
| Roteador/NAT    | CHR VM                      | NAT instance/GW         | NAT Gateway ou IP público      |
| Template        | VM template                 | AMI                     | Shared Image Gallery / marketplace |
| Provisionamento | vmware/vsphere              | hashicorp/aws           | hashicorp/azurerm              |
| Cloud-init      | seed ISO                    | user_data               | custom_data                    |

## Plano de IPs

| Segmento   | Subnet        | Uso                          |
|------------|---------------|------------------------------|
| management | 10.10.0.0/24  | acesso/administração         |
| servers    | 10.20.0.0/24  | srv-linux-01/02              |
| databases  | 10.30.0.0/24  | db-postgres-01/02            |
| windows    | 10.40.0.0/24  | AD DS, DNS, DHCP, DFS        |
| monitor    | 10.50.0.0/24  | Prometheus, Grafana, Zabbix, Wazuh |

IPs privados dinâmicos; se `assign_public_ip=true`, cada VM ganha IP
público Standard (o Ansible acessa direto por ele — ajuste
`allowed_ssh_source` para seu IP público para não expor SSH aberto).

## Segurança

- NSGs: ingress só da VNet + SSH/RDP do `allowed_ssh_source`; egress Internet.
- `disable_password_authentication = true` nas Linux (SSH key only).
- Sem segredos no git: `terraform.tfvars` está no `.gitignore`.

## Custos estimados (tudo ligado, brazilsouth, sem Windows)

| Item                                  | ~USD/mês |
|---------------------------------------|----------|
| 5× B2s + 2× D-series                  | ~90      |
| 7× IP público Standard                | ~21      |
| 7× OS disk 30GB Standard_LRS         | ~11      |
| **Total**                             | **~120** |

Dicas de economia:
- `make stop` (deallocate) para compute; discos continuam cobrando.
- `assign_public_ip=false` + NAT Gateway (~US$32/mês fixo) se for acessar
  via VPN/bastion em vez de IPs públicos.
- B-series é o tier mais barato; D-series só onde precisa (postgres, wazuh).

## Windows na Azure

- Imagem `MicrosoftWindowsServer/WindowsServer/2022-datacenter-azure-edition`.
- `admin_password` via tfvars (sensitive) ou Better: **Azure AD Domain
  Services** / credenciais do Key Vault.
- Para AD DS on-premises-style use os scripts de `windows/` (prep-dc →
  promote-dc → seed-ad) via WinRM/SSH (OpenSSH habilitável por
  custom_data/Run Command).
