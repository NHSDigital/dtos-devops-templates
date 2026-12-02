resource "azurerm_eventgrid_event_subscription" "eventgrid_event_subscription" {
  name  = var.subscription_name
  scope = var.azurerm_eventgrid_id

  lifecycle {
    precondition {
      condition     = (var.function_endpoint != null) != (var.storage_queue_endpoint != null)
      error_message = "Exactly one of function_endpoint or storage_queue_endpoint must be set."
    }
    precondition {
      condition     = var.function_endpoint == null || var.principal_id != null
      error_message = "principal_id is required when function_endpoint is set."
    }
  }

  dynamic "azure_function_endpoint" {
    for_each = var.function_endpoint != null ? [1] : []
    content {
      # This must be the resource ID of the Azure Function
      function_id = var.function_endpoint
    }
  }

  dynamic "storage_queue_endpoint" {
    for_each = var.storage_queue_endpoint != null ? [var.storage_queue_endpoint] : []
    content {
      storage_account_id = storage_queue_endpoint.value.storage_account_id
      queue_name         = storage_queue_endpoint.value.queue_name
    }
  }

  included_event_types = var.included_event_types

  dynamic "subject_filter" {
    for_each = var.subject_filter != null ? [var.subject_filter] : []
    content {
      subject_begins_with = subject_filter.value.subject_begins_with
      subject_ends_with   = subject_filter.value.subject_ends_with
      case_sensitive      = subject_filter.value.case_sensitive
    }
  }

  storage_blob_dead_letter_destination {
    storage_account_id          = var.dead_letter_storage_account_id
    storage_blob_container_name = var.dead_letter_storage_account_container_name
  }

  # tags = var.tags
}

resource "azurerm_role_assignment" "eventgrid_subscription_role" {
  count = var.function_endpoint != null ? 1 : 0

  principal_id         = var.principal_id
  role_definition_name = "EventGrid Data Receiver"
  scope                = var.azurerm_eventgrid_id
}
