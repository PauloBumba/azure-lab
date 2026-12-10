# Setup Azure — autenticação e primeiro apply

## 1. Login (sem credenciais no git)

```bash
az login
# ou service principal / managed identity
export ARM_SUBSCRIPTION_ID=...   # se tiver mais de uma sub
```

Terraform usa o AzureRM provider que respeita o contexto do `az login`.

## 2. tfvars

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Ajuste:
- `location` — `brazilsouth` é mais barato; `eastus` tem mais SKUs.
- `ssh_public_key` — sua chave pública (o Ansible entra como `labadmin`).
- `admin_password` — só é exigida quando as VMs Windows forem habilitadas.
- `allowed_ssh_source` — seu IP público `/32` (descubra em
  `curl -s ifconfig.me` + `/32`). Não deixe `*` em produção.

## 3. Primeiro apply

```bash
terraform init
terraform plan
terraform apply
```

## 4. Acesso às VMs

### SSH admin (padrão)

Com `assign_public_ip=true` (default), cada VM tem IP público e o NSG libera
SSH do `allowed_ssh_source`. Login como `labadmin` (sudo sem senha nas imagens
Azure):

```bash
ssh -i ~/.ssh/id_ed25519 labadmin@<ip-publico>
```

O IPs saem no `hosts.ini` gerado (gen-inventory prefere IP público).

### Acesso via plataforma (sem SSH)

Três opções, em ordem de custo:

1. **Run Command** (grátis, via CLI/portal) — executa script na VM:
   ```bash
   az vm run-command invoke -g lab-rg -n lab-srv-linux-01 \
     --command-id RunShellScript --scripts 'hostname; uptime'
   ```
2. **Serial Console** (portal → VM → Help → Serial console) — console de
   emergência, requer senha de boot configurada.
3. **Azure Bastion** (`enable_bastion=true` no tfvars, ~US$140/mês) — SSH/RDP
   pelo portal sem IP público nas VMs. A subnet `AzureBastionSubnet` já é
   criada; ligue a flag só se for usar.

## 5. Inventário Ansible

```bash
./scripts/gen-inventory.sh    # gera ansible/inventory/hosts.ini via az vm list
cd ansible && ansible-playbook -i inventory/hosts.ini playbooks/site.yml
```

## 5. Notas operacionais

- **IP público por VM** (`assign_public_ip=true`): mais simples para lab;
  desligue e use NAT Gateway se quiser economizar/melhorar segurança.
- **State**: `terraform.tfstate` local + gitignored. Para time, configure
  backend `azurerm` (storage account) em providers.tf.
- **Windows**: descomente os blocos `win-*` em `terraform/main.tf` e
  forneça `admin_password`. Depois use `windows/*.ps1` para AD DS.
- **Custo**: `make costs` ou `az consumption usage list`.
- **Parar tudo**: `make stop` (deallocate — compute para de cobrar;
  IPs públicos são liberados, então o gen-inventory mudará os IPs no próximo start).
