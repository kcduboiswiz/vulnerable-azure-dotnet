# Azure SQL Server
resource "azurerm_mssql_server" "sql" {
  name                          = "sql-${var.environment}-${random_string.unique.result}"
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = azurerm_resource_group.rg.location
  version                       = "12.0"
  administrator_login           = "sqladmin"
  administrator_login_password  = random_password.sql_password.result
  public_network_access_enabled = false
  minimum_tls_version           = "1.2"
}

# Azure SQL Database
resource "azurerm_mssql_database" "db" {
  name           = "db-${var.environment}"
  server_id      = azurerm_mssql_server.sql.id
  collation      = "SQL_Latin1_General_CP1_CI_AS"
  license_type   = "LicenseIncluded"
  max_size_gb    = 2
  sku_name       = "Basic" # Changed from Basic to support long-term retention
  zone_redundant = false
  short_term_retention_policy {
    retention_days = 7
  }

  long_term_retention_policy {
    weekly_retention  = "P1W" # Keep weekly backups for 1 week
    monthly_retention = "P1M" # Keep monthly backups for 1 month
    yearly_retention  = "P1Y" # Keep yearly backups for 1 year
    week_of_year      = 1     # Take yearly backup in week 1
  }
}

# Private endpoint for SQL Server
resource "azurerm_private_endpoint" "sql_pe" {
  name                = "pe-sql-${var.environment}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  subnet_id           = azurerm_subnet.paas_subnet.id

  private_service_connection {
    name                           = "psc-sql-${var.environment}"
    private_connection_resource_id = azurerm_mssql_server.sql.id
    is_manual_connection           = false
    subresource_names              = ["sqlServer"]
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.private_endpoint_dns.id]
  }
}

# Random string for unique SQL server name
resource "random_string" "unique" {
  length  = 8
  special = false
  upper   = false
}

# Random password for SQL admin
resource "random_password" "sql_password" {
  length           = 16
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# Storage account for SQL backups
resource "azurerm_storage_account" "sql_backup" {
  name                          = "sqlbkp${random_string.unique.result}"
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = azurerm_resource_group.rg.location
  account_tier                  = "Standard"
  account_replication_type      = "LRS"
  account_kind                  = "StorageV2"
  public_network_access_enabled = true
  blob_properties {
    versioning_enabled = true
    container_delete_retention_policy {
      days = 7
    }
    delete_retention_policy {
      days = 7
    }
    change_feed_enabled = true # Enable change feed for backup tracking
    restore_policy {
      days = 6 # Must be less than delete_retention_policy days
    }
  }
}

# Container for SQL backups
resource "azurerm_storage_container" "sql_backup" {
  name                  = "sqlbackups"
  storage_account_id    = azurerm_storage_account.sql_backup.id
  container_access_type = "private"
}

# Configure automated database export
resource "azurerm_mssql_database_extended_auditing_policy" "backup_policy" {
  database_id                = azurerm_mssql_database.db.id
  storage_endpoint           = azurerm_storage_account.sql_backup.primary_blob_endpoint
  storage_account_access_key = azurerm_storage_account.sql_backup.primary_access_key
  retention_in_days          = 7
  log_monitoring_enabled     = true
}


