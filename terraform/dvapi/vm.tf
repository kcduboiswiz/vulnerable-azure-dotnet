resource "azurerm_public_ip" "vm_pip" {
  name                = "pip-win-vm"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface" "vm_nic" {
  name                = "nic-win-vm"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.vm_subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.vm_pip.id
  }
}

resource "random_password" "vm" {
  length  = 20
  upper   = true
  special = true
  numeric = true
}

resource "azurerm_windows_virtual_machine" "vm" {
  name                = "vm-${var.environment}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  size                = "Standard_D2s_v3"
  admin_username      = "adminuser"
  admin_password      = random_password.vm.result
  network_interface_ids = [
    azurerm_network_interface.vm_nic.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-Datacenter"
    version   = "latest"
  }

  identity {
    type         = "SystemAssigned, UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.vm.id]

  }

  user_data = base64encode(file("../../dvcsharp/setup-dvcsharp.ps1"))
}

resource "azurerm_network_security_group" "vm_nsg" {
  name                = "nsg-win-vm"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "RDP"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "AppPort5000"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5000"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface_security_group_association" "vm_nsg_association" {
  network_interface_id      = azurerm_network_interface.vm_nic.id
  network_security_group_id = azurerm_network_security_group.vm_nsg.id
}

# Custom Script Extension for Windows VM
#resource "azurerm_virtual_machine_extension" "custom_script" {
#  name                 = "setup-dvcsharp"
#  virtual_machine_id   = azurerm_windows_virtual_machine.vm.id
#  publisher            = "Microsoft.Compute"
#  type                 = "CustomScriptExtension"
#  type_handler_version = "1.10"
#
#  settings = jsonencode({
#    "fileUris": ["${azurerm_storage_blob.setup_script.url}${data.azurerm_storage_account_blob_container_sas.script_sas.sas}"],
#    "commandToExecute": "powershell.exe -ExecutionPolicy Unrestricted -File setup-dvcsharp.ps1"
#  })
#
#  protected_settings = jsonencode({
#    "managedIdentity" : {}
#  })
#
#  depends_on = [
#    azurerm_storage_blob.setup_script
#  ]
#}
#
