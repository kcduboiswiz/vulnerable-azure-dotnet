# Storage account for VM custom scripts
resource "azurerm_storage_account" "scripts" {
  name                     = "vmscripts${random_string.unique.result}"
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = azurerm_resource_group.rg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  blob_properties {
    versioning_enabled = true
    container_delete_retention_policy {
      days = 7
    }
  }
}

# Container for VM custom scripts
resource "azurerm_storage_container" "scripts" {
  name                  = "vmscripts"
  storage_account_id    = azurerm_storage_account.scripts.id
  container_access_type = "private"
}

# Calculate hash of the script file for change detection
data "local_file" "setup_script" {
  filename = "../../dvcsharp/setup-dvcsharp.ps1"
}

# Upload the PowerShell script to blob storage
resource "azurerm_storage_blob" "setup_script" {
  name                   = "setup-dvcsharp.ps1"
  storage_account_name   = azurerm_storage_account.scripts.name
  storage_container_name = azurerm_storage_container.scripts.name
  type                   = "Block"
  source                 = data.local_file.setup_script.filename
  content_md5            = filemd5(data.local_file.setup_script.filename)

}

# Generate a SAS token for the script blob
data "azurerm_storage_account_blob_container_sas" "script_sas" {
  connection_string = azurerm_storage_account.scripts.primary_connection_string
  container_name    = azurerm_storage_container.scripts.name
  https_only        = true

  start  = timestamp()
  expiry = timeadd(timestamp(), "8760h") # 1 year

  permissions {
    read   = true
    add    = false
    create = false
    write  = false
    delete = false
    list   = false
  }
}
