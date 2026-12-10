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

## 4. Inventário Ansible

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
