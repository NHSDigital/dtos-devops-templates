data "azurerm_client_config" "current" {
  count = var.query_exceptions ? 1 : 0
}

data "azurerm_managed_api" "azure_monitor_logs" {
  count = var.query_exceptions ? 1 : 0

  name     = "azuremonitorlogs"
  location = var.location
}

resource "azapi_resource" "azure_monitor_logs" {
  count = var.query_exceptions ? 1 : 0

  type      = "Microsoft.Web/connections@2016-06-01"
  name      = "${var.name}-azuremonitorlogs"
  parent_id = "/subscriptions/${data.azurerm_client_config.current[0].subscription_id}/resourceGroups/${var.resource_group_name}"
  location  = var.location
  # The 2016 connection schema omits the managed-identity parameterValueSet.
  schema_validation_enabled = false
  body = {
    kind = "V1"
    properties = {
      displayName       = "${var.name}-azuremonitorlogs"
      api               = { id = data.azurerm_managed_api.azure_monitor_logs[0].id }
      parameterValueSet = { name = "managedIdentityAuth", values = {} }
    }
  }
}

resource "azurerm_logic_app_workflow" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  lifecycle {
    precondition {
      condition     = !var.query_exceptions || try(var.application_insights_id != "", false)
      error_message = "application_insights_id is required when query_exceptions is true."
    }
  }

  dynamic "identity" {
    for_each = var.query_exceptions ? [true] : []
    content {
      type = "SystemAssigned"
    }
  }

  workflow_parameters = merge({
    "slackWebhookUrl" = jsonencode({
      type         = "SecureString"
      defaultValue = ""
    })
    }, var.query_exceptions ? {
    "$connections" = jsonencode({ type = "Object", defaultValue = {} })
  } : {})

  parameters = merge({
    "slackWebhookUrl" = var.slack_webhook_url
    }, var.query_exceptions ? {
    "$connections" = jsonencode({
      azuremonitorlogs = {
        connectionId         = azapi_resource.azure_monitor_logs[0].id
        connectionName       = azapi_resource.azure_monitor_logs[0].name
        connectionProperties = { authentication = { type = "ManagedServiceIdentity" } }
        id                   = data.azurerm_managed_api.azure_monitor_logs[0].id
      }
    })
  } : {})
}

resource "azurerm_logic_app_trigger_http_request" "this" {
  name         = "When_an_HTTP_request_is_received"
  logic_app_id = azurerm_logic_app_workflow.this.id
  method       = "POST"

  schema = jsonencode({
    "$schema" = "http://json-schema.org/draft-04/schema#"
    type      = "object"
    properties = {
      schemaId = { type = "string" }
      data = {
        type = "object"
        properties = {
          essentials = {
            type = "object"
            properties = {
              alertRule        = { type = "string" }
              severity         = { type = "string" }
              firedDateTime    = { type = "string" }
              resolvedDateTime = { type = "string" }
              monitorCondition = { type = "string" }
              description      = { type = "string" }
              alertTargetIDs = {
                type  = "array"
                items = { type = "string" }
              }
              configurationItems = {
                type  = "array"
                items = { type = "string" }
              }
            }
          }
        }
      }
    }
  })
}

resource "azurerm_role_assignment" "exception_reader" {
  count = var.query_exceptions ? 1 : 0

  scope                = var.application_insights_id
  role_definition_name = "Monitoring Reader"
  principal_id         = azurerm_logic_app_workflow.this.identity[0].principal_id
}

resource "azurerm_logic_app_action_custom" "initialize_exception" {
  count = var.query_exceptions ? 1 : 0

  name         = "Initialize_exception"
  logic_app_id = azurerm_logic_app_workflow.this.id
  body = jsonencode({
    type = "InitializeVariable"
    inputs = {
      variables = [{
        name  = "exception"
        type  = "object"
        value = { message = "Not available.", stack = "Not available." }
      }]
    }
    runAfter = {}
  })

  depends_on = [azurerm_logic_app_trigger_http_request.this]
}

resource "azurerm_logic_app_action_custom" "lookup_exceptions" {
  count = var.query_exceptions ? 1 : 0

  name         = "Lookup_exceptions"
  logic_app_id = azurerm_logic_app_workflow.this.id

  body = jsonencode({
    type       = "If"
    expression = "@equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Fired')"
    actions = {
      FetchExceptionLogs = {
        type = "ApiConnection"
        inputs = {
          host = {
            connection = { name = "@parameters('$connections')['azuremonitorlogs']['connectionId']" }
          }
          method = "post"
          path   = "/queryDataV2"
          queries = {
            subscriptions  = split("/", var.application_insights_id)[2]
            resourcegroups = split("/", var.application_insights_id)[4]
            resourcetype   = "Application Insights"
            resourcename   = split("/", var.application_insights_id)[8]
          }
          body = {
            timerangetype = "1"
            timerange = {
              exactTimeRangeFrom = "@addMinutes(triggerBody()?['data']?['essentials']?['firedDateTime'], -10)"
              exactTimeRangeTo   = "@addMinutes(triggerBody()?['data']?['essentials']?['firedDateTime'], 1)"
            }
            query = <<-KQL
              let alertTime = datetime(@{formatDateTime(triggerBody()['data']['essentials']['firedDateTime'], 'o')});
              exceptions
              | where timestamp between ((alertTime - 10m) .. alertTime)
              | extend exceptionDetails = details[0]
              | extend severity = tostring(exceptionDetails["severityLevel"])
              | extend message = tostring(exceptionDetails["message"])
              | extend stack = tostring(exceptionDetails["rawStack"])
              | summarize occurrences = count(), arg_max(timestamp, stack) by message
              | top 5 by occurrences desc
              | project occurrences, message, stack
            KQL
          }
        }
        runAfter = {}
      }
      Validate_exception_results = {
        type = "ParseJson"
        inputs = {
          content = "@body('FetchExceptionLogs')"
          schema = {
            type     = "object"
            required = ["value"]
            not      = { required = ["error"] }
            properties = {
              value = {
                type = "array"
                items = {
                  type = "object"
                  properties = {
                    occurrences = { type = ["integer", "null"] }
                    message     = { type = ["string", "null"] }
                    stack       = { type = ["string", "null"] }
                  }
                }
              }
            }
          }
        }
        runAfter = { FetchExceptionLogs = ["Succeeded"] }
      }
      Select_exception_groups = {
        type = "Select"
        inputs = {
          from   = "@body('Validate_exception_results')['value']"
          select = "@concat(string(item()?['occurrences']), 'x ', coalesce(item()?['message'], 'Unknown'))"
        }
        runAfter = { Validate_exception_results = ["Succeeded"] }
      }
      Format_exception = {
        type     = "Compose"
        inputs   = "@if(empty(body('Validate_exception_results')['value']), json('{\"message\":\"No exceptions found in the five minutes before the alert fired.\",\"stack\":\"Not available.\"}'), addProperty(addProperty(json('{}'), 'message', join(body('Select_exception_groups'), decodeUriComponent('%0A'))), 'stack', coalesce(first(body('Validate_exception_results')['value'])?['stack'], 'Not available.')))"
        runAfter = { Select_exception_groups = ["Succeeded"] }
      }
      Store_exception = {
        type     = "SetVariable"
        inputs   = { name = "exception", value = "@outputs('Format_exception')" }
        runAfter = { Format_exception = ["Succeeded"] }
      }
    }
    else     = { actions = {} }
    runAfter = { Initialize_exception = ["Succeeded"] }
  })

  depends_on = [
    azurerm_logic_app_action_custom.initialize_exception,
    azurerm_role_assignment.exception_reader,
  ]
}

resource "azurerm_logic_app_action_custom" "post_to_slack" {
  name         = "Post_to_Slack"
  logic_app_id = azurerm_logic_app_workflow.this.id

  body = <<-BODY
    {
      "type": "Http",
      "inputs": {
        "method": "POST",
        "uri": "@parameters('slackWebhookUrl')",
        "headers": {
          "Content-Type": "application/json"
        },
        "body": {
          "blocks": [
            {
              "type": "header",
              "text": {
                "type": "plain_text",
                "text": "@{if(equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Resolved'), concat('✅ Resolved – ', triggerBody()?['data']?['essentials']?['alertRule']), concat('🚨 Alert – ', triggerBody()?['data']?['essentials']?['alertRule']))}",
                "emoji": true
              }
            },
            {
              "type": "section",
              "fields": [
                {
                  "type": "mrkdwn",
                  "text": "@{concat('*Severity*\n', triggerBody()?['data']?['essentials']?['severity'])}"
                },
                {
                  "type": "mrkdwn",
                  "text": "@{concat('*Status*\n', triggerBody()?['data']?['essentials']?['monitorCondition'])}"
                },
                {
                  "type": "mrkdwn",
                  "text": "@{if(equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Resolved'), concat('*Resolved At*\n', triggerBody()?['data']?['essentials']?['resolvedDateTime']), concat('*Fired At*\n', triggerBody()?['data']?['essentials']?['firedDateTime']))}"
                },
                {
                  "type": "mrkdwn",
                  "text": "@{concat('*Resource*\n`', coalesce(triggerBody()?['data']?['essentials']?['configurationItems']?[0], 'N/A'), '`')}"
                }
              ]
            },
            {
              "type": "section",
              "text": {
                "type": "mrkdwn",
                "text": "@{concat('*Description*\n> ', coalesce(triggerBody()?['data']?['essentials']?['description'], 'N/A'))}"
              }
            },
            {
              "type": "section",
              "text": {
                "type": "mrkdwn",
                "text": "@{if(contains(coalesce(triggerBody()?['data']?['essentials']?['alertTargetIDs']?[0], ''), 'microsoft.insights/components'), concat(':mag: <https://portal.azure.com/#resource', triggerBody()?['data']?['essentials']?['alertTargetIDs']?[0], '/failures|View Failures in App Insights>'), concat(':mag: <https://portal.azure.com/#resource', coalesce(triggerBody()?['data']?['essentials']?['alertTargetIDs']?[0], ''), '|View Resource in Azure Portal>'))}"
              }
            }
            %{if var.query_exceptions}
            ,{
              "type": "section",
              "text": {
                "type": "plain_text",
                "text": "@{if(and(equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Fired'), equals(actions('Lookup_exceptions')?['status'], 'Succeeded')), concat('Exceptions (count and message):', decodeUriComponent('%0A'), take(coalesce(variables('exception')?['message'], 'Not available.'), 2800)), if(equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Fired'), 'Exception lookup failed or returned incomplete results. Check the Logic App run history and Application Insights.', 'Exceptions: not queried for non-fired alerts.'))}"
              }
            },
            {
              "type": "section",
              "text": {
                "type": "mrkdwn",
                "text": "@{if(and(equals(triggerBody()?['data']?['essentials']?['monitorCondition'], 'Fired'), equals(actions('Lookup_exceptions')?['status'], 'Succeeded')), concat('*Exception stack (most frequent)*', decodeUriComponent('%0A'), '```', decodeUriComponent('%0A'), take(replace(replace(replace(replace(coalesce(variables('exception')?['stack'], 'Not available.'), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '```', concat('``', decodeUriComponent('%E2%80%8B'), '`')), 2800), decodeUriComponent('%0A'), '```'), 'Exception stack: not available.')}"
              }
            }
            %{endif}
          ]
        }
      },
      "runAfter": ${jsonencode(var.query_exceptions ? { Lookup_exceptions = ["Succeeded", "Failed", "TimedOut", "Skipped"] } : {})}
    }
  BODY

  depends_on = [
    azurerm_logic_app_trigger_http_request.this,
    azurerm_logic_app_action_custom.lookup_exceptions,
  ]
}
