# postgresql-flexible

## Terraform documentation
For the list of inputs, outputs, resources... check the [terraform module documentation](tfdocs.md).

## Usage

```hcl
module "postgres" {
  source = "../modules/dtos-devops-templates/infrastructure/modules/postgresql-flexible"

  name                = module.shared_config.names.postgres-sql-server
  resource_group_name = azurerm_resource_group.main.name
  location            = local.region

  backup_retention_days           = 7
  geo_redundant_backup_enabled    = true
  postgresql_admin_object_id      = data.azuread_group.postgres_sql_admin_group.object_id
  postgresql_admin_principal_name = local.postgres_sql_admin_group
  postgresql_admin_principal_type = "Group"
  administrator_login             = "admin"
  admin_identities                = [module.db_connect_identity]  # List the managed identies modules to give them admin access

  log_analytics_workspace_id                                = module.log_analytics_workspace_audit.id
  monitor_diagnostic_setting_postgresql_server_enabled_logs = ["PostgreSQLLogs", "PostgreSQLFlexSessions", "PostgreSQLFlexQueryStoreRuntime", "PostgreSQLFlexQueryStoreWaitStats", "PostgreSQLFlexTableStats", "PostgreSQLFlexDatabaseXacts"]
  monitor_diagnostic_setting_postgresql_server_metrics      = ["AllMetrics"]

  sku_name     = "B_Standard_B1ms"
  storage_mb   = 32768
  storage_tier = "P4"

  server_version = "16"
  tenant_id      = data.azurerm_client_config.current.tenant_id

  # Private Endpoint Configuration if enabled
  private_endpoint_properties = {
    private_dns_zone_ids_postgresql      = [data.azurerm_private_dns_zone.postgres.id]
    private_endpoint_enabled             = true
    private_endpoint_subnet_id           = module.postgres_subnet.id
    private_endpoint_resource_group_name = azurerm_resource_group.main.name
    private_service_connection_is_manual = false
  }

  databases = {
    db1 = {
      collation   = "en_US.utf8"
      charset     = "UTF8"
      max_size_gb = 10
      name        = "manage_breast_screening"
    }
  }

  depends_on = [
    module.peering_spoke_hub,
    module.peering_hub_spoke
  ]
}
```

## Maintenance window

Set `maintenance_window` to choose when Azure applies scheduled maintenance. Times are UTC.

- `day_of_week`: `0` (Sunday) to `6` (Saturday).
- `start_hour`: `0` to `23`.
- `start_minute`: `0` to `59` (optional, defaults to `0`).
- Defaults to `null`, in which case Azure manages the window (system-managed).

Example, Thursday at 02:00 UTC:
```hcl
module "postgres" {
  ...
  maintenance_window = {
    day_of_week  = 4
    start_hour   = 2
    start_minute = 0
  }
}
```

## Alerts

To enable PostgreSQL alerting:

- Supported usage alerts on `cpu`, `memory` and `storage` metrics.
- Set `enable_alerting = true`.
- Override only the alert window sizes and frequencies you need. Unspecified values default to a `PT5M` window and `PT1M` frequency. Pass in only the metric type you want to set a different value than the default.
- For example to set a memory usage check to run every 5 mins and look back the last 15 mins period use the below configuration. The `cpu` and `storage` usage alerts will default to check every 1 min and a 5 min window.

Example:
```hcl
module "postgres" {
  ...
  enable_alerting                 = true
  action_group_id                 = <action_group_id>
  alert_window_size = {
    memory = "PT15M"
  }
  alert_window_frequency = {
    memory = "PT5M"
  }
  alert_memory_threshold  = 80
  alert_cpu_threshold     = 80
  alert_storage_threshold = 80
}
```
