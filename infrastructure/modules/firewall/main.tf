resource "azurerm_firewall" "firewall" {
  name                = var.firewall_name
  resource_group_name = var.resource_group_name
  location            = var.location

  sku_name = var.sku_name
  sku_tier = var.sku_tier

  zones = var.zones

  firewall_policy_id = module.firewall-policy.id

  dynamic "ip_configuration" {
    for_each = toset(var.ip_configuration)
    content {
      name                 = ip_configuration.value.name
      public_ip_address_id = ip_configuration.value.public_ip_address_id
      subnet_id            = ip_configuration.value.firewall_subnet_id
    }
  }

  tags = var.tags
}

module "firewall-policy" {
  source = "../firewall-policy"

  policy_name         = var.policy_name
  resource_group_name = var.resource_group_name
  location            = var.location

  dns_proxy_enabled        = var.dns_proxy_enabled
  dns_servers              = var.dns_servers
  sku                      = var.sku
  threat_intelligence_mode = var.threat_intelligence_mode

  tags = var.tags
}

module "diagnostic-settings" {
  count  = var.diagnostics_enabled ? 1 : 0
  source = "../diagnostic-settings"

  name                           = "${var.firewall_name}-diagnostic-setting"
  target_resource_id             = azurerm_firewall.firewall.id
  log_analytics_workspace_id     = var.log_analytics_workspace_id
  log_analytics_destination_type = var.log_analytics_destination_type
  enabled_log                    = var.monitor_diagnostic_setting_firewall_enabled_logs
  enabled_metric                 = var.monitor_diagnostic_setting_firewall_metrics
}
