# event-grid-system-topic-subscription

Creates an Event Grid event subscription on a system topic (for example a storage account topic) that delivers to either an Azure Function or a Storage Queue. For custom topics and other scopes use [event-grid-subscription](../event-grid-subscription/).

## Terraform documentation
For the list of inputs, outputs, resources... check the [terraform module documentation](tfdocs.md).

## Destinations

Exactly one destination must be set:

- **Azure Function** — set `function_endpoint`.
- **Storage Queue** — set `storage_queue_endpoint` (`storage_account_id`, `queue_name`). Delivery uses the system topic's system-assigned identity, so grant it **Storage Queue Data Message Sender** on the storage account.

Use the Storage Queue destination to trigger a [container-app-job](../container-app-job/) via KEDA `azure-queue` scale rules. See that module's README for a full composition example.

### Function destination
```hcl
module "event-grid-system-topic-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-system-topic-subscription"

  subscription_name                          = "function-sub"
  resource_group_name                        = var.resource_group_name
  system_topic_name                          = azurerm_eventgrid_system_topic.example.name
  function_endpoint                          = azurerm_linux_function_app.example.id
  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}
```

### Storage Queue destination
```hcl
module "event-grid-system-topic-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-system-topic-subscription"

  subscription_name   = "queue-sub"
  resource_group_name = var.resource_group_name
  system_topic_name   = azurerm_eventgrid_system_topic.example.name

  storage_queue_endpoint = {
    storage_account_id = module.storage.storage_account_id
    queue_name         = "job-trigger"
  }

  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}
```

## Event filters

Optional. When unset, all event types and subjects are delivered.

- `included_event_types` — filter by event type
- `subject_filter` — filter by event subject prefix and/or suffix

```hcl
module "event-grid-system-topic-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-system-topic-subscription"

  subscription_name   = "filtered-sub"
  resource_group_name = var.resource_group_name
  system_topic_name   = azurerm_eventgrid_system_topic.example.name

  storage_queue_endpoint = {
    storage_account_id = module.storage.storage_account_id
    queue_name         = "job-trigger"
  }

  included_event_types = ["My.Custom.EventType"]

  subject_filter = {
    subject_begins_with = "/resources/orders/"
    subject_ends_with   = ".json"
  }

  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}
```
