# event-grid-subscription

Creates an Event Grid event subscription that delivers to either an Azure Function or a Storage Queue.

## Terraform documentation
For the list of inputs, outputs, resources... check the [terraform module documentation](tfdocs.md).

## Destinations

Exactly one destination must be set:

- **Azure Function** — set `function_endpoint` and `principal_id` (assigns Event Grid Data Receiver).
- **Storage Queue** — set `storage_queue_endpoint` (`storage_account_id`, `queue_name`). Grant the Event Grid topic identity **Storage Queue Data Message Sender** on the storage account.

Use the Storage Queue destination to trigger a [container-app-job](../container-app-job/) via KEDA `azure-queue` scale rules. See that module's README for a full composition example.

### Function destination
```hcl
module "event-grid-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-subscription"

  subscription_name                          = "function-sub"
  resource_group_name                        = var.resource_group_name
  azurerm_eventgrid_id                       = module.event_grid_topic.id
  function_endpoint                          = azurerm_linux_function_app.example.id
  principal_id                               = azurerm_linux_function_app.example.identity[0].principal_id
  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}
```

### Storage Queue destination
```hcl
module "event-grid-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-subscription"

  subscription_name    = "queue-sub"
  resource_group_name  = var.resource_group_name
  azurerm_eventgrid_id = module.event_grid_topic.id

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

- `included_event_types` — *what* happened (e.g. `BlobCreated`)
- `subject_filter` — *where* / *which files* (container prefix and/or file extension)

```hcl
module "event-grid-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-subscription"

  subscription_name    = "blob-created-sub"
  resource_group_name  = var.resource_group_name
  azurerm_eventgrid_id = azurerm_eventgrid_system_topic.storage.id

  storage_queue_endpoint = {
    storage_account_id = module.storage.storage_account_id
    queue_name         = "blob-trigger"
  }

  included_event_types = ["Microsoft.Storage.BlobCreated"]

  subject_filter = {
    subject_begins_with = "/blobServices/default/containers/uploads/"
    subject_ends_with   = ".csv"
  }

  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}
```

For storage blob events, scope the subscription to a storage **system topic** (or the storage account), not a custom topic.
