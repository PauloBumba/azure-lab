variable "location" {
  description = "Região Azure (ex: brazilsouth, eastus)"
  type        = string
  default     = "brazilsouth"
}

variable "project" {
  description = "Prefixo de nomes/tags"
  type        = string
  default     = "lab"
}

variable "vnet_cidr" {
  description = "CIDR da VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "admin_username" {
  description = "Usuário admin das VMs Linux"
  type        = string
  default     = "labadmin"
}

variable "ssh_public_key" {
  description = "Chave pública SSH p/ VMs Linux"
  type        = string
  default     = ""
}

variable "admin_password" {
  description = "Senha admin (obrigatória p/ VMs Windows; opcional p/ Linux se ssh key usada)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "assign_public_ip" {
  description = "Atribuir IP público a cada VM (mais simples p/ lab; NAT Gateway custa ~US$32/mês)"
  type        = bool
  default     = true
}

variable "allowed_ssh_source" {
  description = "CIDR de origem permitido p/ SSH (ex: seu IP público /32)"
  type        = string
  default     = "*"
}

variable "enable_bastion" {
  description = "Criar Azure Bastion (~US$140/mês). Alternativa gratuita: Run Command/Serial Console"
  type        = bool
  default     = false
}

variable "debian_image" {
  description = "Imagem Debian 12 no Azure Marketplace (ver: az vm image list --publisher credativ)"
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = string
  })
  default = {
    publisher = "credativ"
    offer     = "Debian"
    sku       = "12"
    version   = "latest"
  }
}

variable "windows_image" {
  description = "Imagem Windows Server 2022 Datacenter"
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = string
  })
  default = {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-azure-edition"
    version   = "latest"
  }
}

# Segmentos do ambiente empresarial simulado (equivalente às VLANs)
variable "segments" {
  description = "Mapeamento nome->CIDR dos subnets"
  type        = map(string)
  default = {
    management = "10.10.0.0/24" # mgmt
    servers    = "10.20.0.0/24" # servidores linux
    databases  = "10.30.0.0/24" # postgres
    windows    = "10.40.0.0/24" # AD/DFS
    monitor    = "10.50.0.0/24" # prometheus/grafana/zabbix/wazuh
  }
}
