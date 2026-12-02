resource "azurerm_eventgrid_system_topic_event_subscription" "eventgrid_system_topic_event_subscription" {
  name                  = var.subscription_name
  system_topic          = var.system_topic_name
  resource_group_name   = var.resource_group_name
  event_delivery_schema = "EventGridSchema"
  included_event_types  = var.included_event_types

  lifecycle {
    precondition {
      condition     = (var.function_endpoint != null) != (var.storage_queue_endpoint != null)
      error_message = "Exactly one of function_endpoint or storage_queue_endpoint must be set."
    }
  }

  dynamic "azure_function_endpoint" {
    for_each = var.function_endpoint != null ? [1] : []
    content {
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

  # Queue delivery authenticates as the system topic identity, which needs Storage Queue Data Message Sender.
  dynamic "delivery_identity" {
    for_each = var.storage_queue_endpoint != null ? [1] : []
    content {
      type = "SystemAssigned"
    }
  }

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
}
