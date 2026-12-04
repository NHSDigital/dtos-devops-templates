# Module documentation

## Required Inputs

The following input variables are required:

### <a name="input_location"></a> [location](#input\_location)

Description: Azure region in which to create the Logic App.

Type: `string`

### <a name="input_name"></a> [name](#input\_name)

Description: Name of the Logic App workflow.

Type: `string`

### <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name)

Description: Resource group in which to create the Logic App.

Type: `string`

### <a name="input_slack_webhook_url"></a> [slack\_webhook\_url](#input\_slack\_webhook\_url)

Description: Slack incoming webhook URL. Stored as a SecureString workflow parameter.

Type: `string`

## Optional Inputs

### <a name="input_application_insights"></a> [application\_insights](#input\_application\_insights)

Description: Application Insights resource to query for exceptions. Mandatory when query_exceptions is true.

Type: `string`

Default: `null`

### <a name="input_query_exceptions"></a> [query\_exceptions](#input\_query\_exceptions)

Description: Query Application Insights for exceptions when an alert fires and include them, aggregated by message, in the Slack message. Requires application_insights_id.

Type: `bool`

Default: `false`

## Outputs

The following outputs are exported:

### <a name="output_trigger_callback_url"></a> [trigger\_callback\_url](#output\_trigger\_callback\_url)

Description: HTTP trigger callback URL to register with an Azure Monitor action group webhook receiver.
## Resources

The following resources are used by this module:

- [azapi_resource.azure_monitor_logs](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) (resource)
- [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) (data source)
- [azurerm_managed_api.azure_monitor_logs](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/managed_api) (data source)
- [azurerm_logic_app_action_custom.post_to_slack](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/logic_app_action_custom) (resource)
- [azurerm_logic_app_action_custom.initialize_exception](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/logic_app_action_custom) (resource)
- [azurerm_logic_app_action_custom.lookup_exceptions](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/logic_app_action_custom) (resource)
- [azurerm_logic_app_trigger_http_request.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/logic_app_trigger_http_request) (resource)
- [azurerm_logic_app_workflow.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/logic_app_workflow) (resource)
- [azurerm_role_assignment.exception_reader](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) (resource)
