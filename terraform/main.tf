locals {
  name = "${var.project}-lab"
  tags = { Project = var.project, ManagedBy = "terraform" }

  # VMs do ambiente empresarial simulado.
  vms = {
    "srv-linux-01" = {
      segment        = "servers"
      os             = "linux"
      vm_size        = "Standard_B2s"
      admin_username = var.admin_username
      description    = "Servidor Linux app-01"
    }
    "srv-linux-02" = {
      segment        = "servers"
      os             = "linux"
      vm_size        = "Standard_B2s"
      admin_username = var.admin_username
      description    = "Servidor Linux app-02"
    }
    "db-postgres-01" = {
      segment        = "databases"
      os             = "linux"
      vm_size        = "Standard_D2s_v3"
      admin_username = var.admin_username
      description    = "PostgreSQL primario"
    }
    "db-postgres-02" = {
      segment        = "databases"
      os             = "linux"
      vm_size        = "Standard_B2s"
      admin_username = var.admin_username
      description    = "PostgreSQL replica streaming"
    }
    "mon-prometheus" = {
      segment        = "monitor"
      os             = "linux"
      vm_size        = "Standard_B2s"
      admin_username = var.admin_username
      description    = "Prometheus + Grafana"
    }
    "mon-zabbix" = {
      segment        = "monitor"
      os             = "linux"
      vm_size        = "Standard_B2s"
      admin_username = var.admin_username
      description    = "Zabbix server"
    }
    "mon-wazuh" = {
      segment        = "monitor"
      os             = "linux"
      vm_size        = "Standard_D4s_v3"
      admin_username = var.admin_username
      description    = "Wazuh manager + indexer (SIEM)"
    }
    # --- Fase 6: Windows ---
    # "win-dc-01" = { segment = "windows", os = "windows", vm_size = "Standard_D4s_v3",
    #                 description = "AD DS + DNS + DHCP (primario)" }
    # "win-dc-02" = { segment = "windows", os = "windows", vm_size = "Standard_D4s_v3",
    #                 description = "AD DS replica + DNS + DHCP failover" }
    # "win-dfs-01" = { segment = "windows", os = "windows", vm_size = "Standard_D4s_v3",
    #                  description = "DFS Namespace + Replication" }
  }
}

# --- Rede ------------------------------------------------------------------

resource "azurerm_resource_group" "lab" {
  name     = "${local.name}-rg"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "lab" {
  name                = "${local.name}-vnet"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  address_space       = [var.vnet_cidr]
  tags                = local.tags
}

resource "azurerm_subnet" "segment" {
  for_each = var.segments

  name                 = "snet-${each.key}"
  resource_group_name  = azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.lab.name
  address_prefixes     = [each.value]
}

# Subnet dedicada do Azure Bastion (nome obrigatório, /26+)
resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.lab.name
  address_prefixes     = ["10.99.0.0/26"]
}

resource "azurerm_public_ip" "bastion" {
  count = var.enable_bastion ? 1 : 0

  name                = "${local.name}-bastion-pip"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

# Azure Bastion — acesso via portal/CLI sem IP público nas VMs
resource "azurerm_bastion_host" "lab" {
  count = var.enable_bastion ? 1 : 0

  name                = "${local.name}-bastion"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags

  ip_configuration {
    name                 = "bastion-ip"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion[0].id
  }
}

# --- NSGs -------------------------------------------------------------------

resource "azurerm_network_security_group" "segment" {
  for_each = var.segments

  name                = "${local.name}-nsg-${each.key}"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags

  # Todo o tráfego interno da VNet
  security_rule {
    name                       = "AllowVnetInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.vnet_cidr
    destination_address_prefix = "*"
  }

  # SSH de fora (se assign_public_ip)
  security_rule {
    name                       = "AllowSSH"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.allowed_ssh_source
    destination_address_prefix = "*"
  }

  # RDP p/ Windows
  security_rule {
    name                       = "AllowRDP"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = var.allowed_ssh_source
    destination_address_prefix = "*"
  }

  # Egress liberado (lab precisa baixar pacotes)
  security_rule {
    name                       = "AllowInternetOut"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "Internet"
  }
}

resource "azurerm_subnet_network_security_group_association" "segment" {
  for_each = var.segments

  subnet_id                 = azurerm_subnet.segment[each.key].id
  network_security_group_id = azurerm_network_security_group.segment[each.key].id
}

# --- VMs --------------------------------------------------------------------

# IP público opcional por VM (lab simples); alternativa: NAT Gateway
resource "azurerm_public_ip" "vm" {
  for_each = var.assign_public_ip ? local.vms : {}

  name                = "${local.name}-${each.key}-pip"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "vm" {
  for_each = local.vms

  name                = "${local.name}-${each.key}-nic"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.segment[each.value.segment].id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = var.assign_public_ip ? azurerm_public_ip.vm[each.key].id : null
  }
}

resource "azurerm_linux_virtual_machine" "vm" {
  for_each = { for k, v in local.vms : k => v if v.os == "linux" }

  name                            = "${local.name}-${each.key}"
  resource_group_name             = azurerm_resource_group.lab.name
  location                        = azurerm_resource_group.lab.location
  size                            = each.value.vm_size
  admin_username                  = var.admin_username
  network_interface_ids           = [azurerm_network_interface.vm[each.key].id]
  disable_password_authentication = true
  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  # custom_data = base64encode(templatefile(...)) # descomente p/ cloud-init customizado

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = var.debian_image.publisher
    offer     = var.debian_image.offer
    sku       = var.debian_image.sku
    version   = var.debian_image.version
  }

  tags = merge(local.tags, {
    Name        = "${local.name}-${each.key}"
    Description = each.value.description
  })
}

# --- Windows (Fase 6) ----------------------------------------------------------

resource "azurerm_windows_virtual_machine" "vm" {
  for_each = { for k, v in local.vms : k => v if v.os == "windows" }

  name                  = "${local.name}-${each.key}"
  resource_group_name   = azurerm_resource_group.lab.name
  location              = azurerm_resource_group.lab.location
  size                  = each.value.vm_size
  admin_username        = "labadmin"
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.vm[each.key].id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 60
  }

  source_image_reference {
    publisher = var.windows_image.publisher
    offer     = var.windows_image.offer
    sku       = var.windows_image.sku
    version   = var.windows_image.version
  }

  tags = merge(local.tags, {
    Name        = "${local.name}-${each.key}"
    Description = each.value.description
  })
}

output "vm_private_ips" {
  description = "IPs privados das VMs (Ansible)"
  value = merge(
    { for k, v in azurerm_linux_virtual_machine.vm : k => v.private_ip_address },
    { for k, v in azurerm_windows_virtual_machine.vm : k => v.private_ip_address }
  )
}

output "vm_public_ips" {
  description = "IPs públicos (se assign_public_ip=true)"
  value       = { for k, v in azurerm_public_ip.vm : k => v.ip_address }
}
