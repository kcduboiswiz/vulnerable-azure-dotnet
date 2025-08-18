# Get built-in role definitions
data "azurerm_role_definition" "contributor" {
  name = "Contributor"
}

data "azurerm_role_definition" "key_vault_admin" {
  name = "Key Vault Administrator"
}

# Assign Contributor role to VM's system-assigned identity
resource "azurerm_role_assignment" "vm_contributor" {
  scope                = azurerm_resource_group.rg.id
  role_definition_name = data.azurerm_role_definition.contributor.name
  principal_id         = azurerm_windows_virtual_machine.vm.identity[0].principal_id

  description = "Grants Contributor role to VM's system-assigned identity"
}

# Assign Key Vault Administrator role to VM's system-assigned identity
resource "azurerm_role_assignment" "vm_keyvault_admin" {
  scope                = azurerm_resource_group.rg.id
  role_definition_name = data.azurerm_role_definition.key_vault_admin.name
  principal_id         = azurerm_windows_virtual_machine.vm.identity[0].principal_id

  description = "Grants Key Vault Administrator role to VM's system-assigned identity"
}

# Assign Key Vault Administrator role to current user
resource "azurerm_role_assignment" "current_user_keyvault_admin" {
  scope                = azurerm_resource_group.rg.id
  role_definition_name = data.azurerm_role_definition.key_vault_admin.name
  principal_id         = data.azurerm_client_config.current.object_id

  description = "Grants Key Vault Administrator role to current configuration user"
}

resource "azurerm_user_assigned_identity" "vm" {
  resource_group_name = azurerm_resource_group.rg.name
  name                = "vm-demo-user-identity"
  location            = var.location
}
